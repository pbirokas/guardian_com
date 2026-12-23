const crypto = require('node:crypto');
const { Client, TablesDB, Teams, Query, Permission, Role } = require('node-appwrite');
const { sendToUsers } = require('./fcm');
const { withSettingOn } = require('./notification-settings');

const DB_ID = 'guardian';
const COL_USERS = 'users';
const COL_MEMBERS = 'members';
const COL_ORGS = 'organizations';
const COL_CONVS = 'conversations';

// ACL-Einträge `<recht>("user:<uid>")` eines Docs → Set „recht:uid“.
function aclSet(perms) {
  const out = new Set();
  for (const p of perms ?? []) {
    const m = /^(\w+)\("user:([^"/]+)"\)$/.exec(p);
    if (m) out.add(`${m[1]}:${m[2]}`);
  }
  return out;
}

async function activeMember(db, orgId, uid) {
  if (!uid) return null;
  try {
    const m = await db.getRow(DB_ID, COL_MEMBERS, `${orgId}_${uid}`);
    if (m.uid !== uid || (m.status ?? 'active') !== 'active') return null;
    return m;
  } catch (_) {
    return null;
  }
}

/**
 * Prüft eine genehmigte Eltern-Zustimmung gegen Live-Daten:
 *  - Kind ist ein Kind-Konto mit verifizierten Eltern; parentUids im Doc sind
 *    nicht leer und alle echte verifizierte Eltern dieses Kindes.
 *  - Das Doc stammt von inviteByEmail: jedes Elternteil hat `update` in der ACL
 *    (ein Client kann beim Anlegen nur Rechte für sich selbst vergeben) und
 *    sonst hat niemand `update` (der Einladende darf nicht selbst genehmigen).
 *  - approvedBy ist eines dieser Elternteile.
 *  - Der Einladende ist LIVE aktiver Admin/Moderator der Org.
 *  - Nicht abgelaufen.
 *  - Guardians: nur aktive Nicht-Kind-Mitglieder der Org, mindestens einer.
 */
/**
 * HMAC über die Felder, die Eltern nicht ändern dürfen — identisch zu
 * admin-member-action/consentSignature (Release-Review 224, K-B): Eltern
 * haben `update` auf das ganze Doc (für den Status) und könnten sonst
 * orgId/invitedByUid/Guardians/Ablauf umschreiben.
 */
function consentSignature(c) {
  const key = process.env.CONSENT_SIGNING_KEY || process.env.APPWRITE_API_KEY || '';
  const payload = JSON.stringify([
    c.childUid, c.orgId, c.invitedByUid,
    [...(c.proposedGuardianUids ?? [])].sort(),
    [...(c.parentUids ?? [])].sort(),
    // Appwrite liefert Datumswerte als …+00:00, beim Anlegen steht …Z.
    c.expiresAt ? new Date(c.expiresAt).toISOString() : null,
  ]);
  return crypto.createHmac('sha256', key).update(payload).digest('hex');
}

function signatureValid(c) {
  if (typeof c.sig !== 'string' || c.sig.length !== 64) return false;
  const want = Buffer.from(consentSignature(c), 'hex');
  const got = Buffer.from(c.sig, 'hex');
  return got.length === want.length && crypto.timingSafeEqual(got, want);
}

/**
 * Gemeinsame Herkunftsprüfung für approved UND vetoed: Signatur gültig und
 * der Einladende steht mit read+delete in der ACL (nur inviteByEmail kann ihm
 * diese Rollen geben — Eltern können fremde Rollen nicht granten).
 */
function vetOrigin(consent) {
  if (!signatureValid(consent)) return 'invalid or missing signature';
  const acl = aclSet(consent.$permissions);
  const inv = consent.invitedByUid;
  if (!inv || !acl.has(`read:${inv}`) || !acl.has(`delete:${inv}`)) {
    return 'inviter not bound in acl';
  }
  return null;
}

async function vetConsent(db, consent, childData) {
  const { childUid, orgId, invitedByUid } = consent;
  const origin = vetOrigin(consent);
  if (origin) return { reject: origin };
  if (!childData) return { reject: `child ${childUid} not found` };
  if (childData.isChild !== true) return { reject: 'target is not a child account' };
  const verified = new Set(childData.verifiedParentUids ?? []);
  const parentUids = [...new Set(consent.parentUids ?? [])];
  if (parentUids.length === 0) return { reject: 'no parents on consent' };
  if (parentUids.some((u) => !verified.has(u))) return { reject: 'parentUids are not verified parents' };

  const acl = aclSet(consent.$permissions);
  if (parentUids.some((u) => !acl.has(`update:${u}`))) return { reject: 'acl lacks parent update (not server-created)' };
  const otherUpdaters = [...acl].filter((e) => e.startsWith('update:') && !parentUids.includes(e.slice(7)));
  if (otherUpdaters.length > 0) return { reject: `non-parent update rights: ${otherUpdaters.join(',')}` };
  if (!parentUids.includes(consent.approvedBy)) return { reject: `approvedBy ${consent.approvedBy || '-'} is not a parent` };

  const inviter = await activeMember(db, orgId, invitedByUid);
  if (!inviter || (inviter.role !== 'admin' && inviter.role !== 'moderator')) {
    return { reject: `inviter ${invitedByUid || '-'} is not an active admin/mod of ${orgId}` };
  }
  if (consent.expiresAt && new Date(consent.expiresAt).getTime() < Date.now()) {
    return { reject: 'consent expired' };
  }

  const guardianUids = [];
  for (const g of new Set(consent.proposedGuardianUids ?? [])) {
    const m = await activeMember(db, orgId, g);
    if (m && m.role !== 'child' && g !== childUid) guardianUids.push(g);
  }
  if (guardianUids.length === 0) return { reject: 'no valid guardian' };
  return { guardianUids };
}

module.exports = async ({ req, res, log, error }) => {
  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const db = new TablesDB(client);
  const teams = new Teams(client);

  const consent = req.body;
  if (!consent || !consent.$id) {
    error('No document in payload');
    return res.empty();
  }

  const { status, childUid, orgId, invitedByUid } = consent;

  // Nur bei approved oder vetoed verarbeiten
  if (status !== 'approved' && status !== 'vetoed') {
    log(`Status is "${status}", skipping`);
    return res.empty();
  }

  // Bereits verarbeitet: nach Zustimmung/Veto entzieht diese Function allen
  // das update-Recht (unten). Unser eigenes ACL-Update löst ein weiteres
  // Event aus → still überspringen; wiederholte Freigaben sind so unmöglich.
  if (!(consent.$permissions ?? []).some((p) => /^update\("user:/.test(p))) {
    log(`Consent ${consent.$id} already finalized, skipping`);
    return res.empty();
  }

  // Namen für Pushes aus Live-Docs statt aus dem (eltern-beschreibbaren) Doc.
  const liveNames = async () => {
    const [child, org] = await Promise.all([
      db.getRow(DB_ID, COL_USERS, childUid).catch(() => null),
      db.getRow(DB_ID, COL_ORGS, orgId).catch(() => null),
    ]);
    return { childName: child?.displayName || 'dem Kind', orgName: org?.name || '' };
  };

  if (status === 'approved') {
    const memberId = `${orgId}_${childUid}`;

    const [childData, existingMember] = await Promise.all([
      db.getRow(DB_ID, COL_USERS, childUid).catch(() => null),
      db.getRow(DB_ID, COL_MEMBERS, memberId).catch(() => null),
    ]);

    // Das Consent-Doc ist (noch) client-beschreibbar → nichts darin ist ein
    // Nachweis. Alles gegen Live-Daten prüfen (Release-Review 182, K2).
    const verdict = await vetConsent(db, consent, childData);
    if (verdict.reject) {
      error(`Consent ${consent.$id} rejected: ${verdict.reject}`);
      return res.empty();
    }
    const { guardianUids } = verdict;

    if (!existingMember) {
      await db.createRow(DB_ID, COL_MEMBERS, memberId, {
        orgId,
        uid: childUid,
        displayName: childData?.displayName ?? '',
        // Keine E-Mail von Kindern in Member-Docs (für alle lesbar, DSGVO).
        email: '',
        photoUrl: childData?.photoUrl ?? null,
        role: 'child',
        joinedAt: new Date().toISOString(),
        guardianUids,
        status: 'active',
        childAlertInterval: 'hourly',
        notificationsEnabled: true,
      }, memberDocPerms(orgId, childUid, guardianUids));
      log(`Created member doc for child ${childUid} in org ${orgId}`);
    } else if (existingMember.status !== 'active') {
      await db.updateRow(DB_ID, COL_MEMBERS, memberId, { status: 'active' });
      log(`Activated member ${childUid} in org ${orgId}`);
    }

    await addToOrgTeam(teams, orgId, childUid, error);
    // Bestehende Chats wieder lesbar (Wiederaufnahme nach Entfernen). Ein neu
    // angelegtes Member-Doc deckt sync-supervisor-team beim create ab.
    if (existingMember && existingMember.status !== 'active') {
      await rejoinConversationTeams(db, teams, orgId, childUid, log, error);
    }

    // Kind in org.memberUids eintragen (für watchMyOrganizations)
    try {
      const org = await db.getRow(DB_ID, COL_ORGS, orgId);
      const memberUids = [...(org.memberUids ?? [])];
      if (!memberUids.includes(childUid)) {
        memberUids.push(childUid);
        await db.updateRow(DB_ID, COL_ORGS, orgId, { memberUids });
        log(`Added ${childUid} to org.memberUids`);
      }
    } catch (e) {
      error(`Failed to update org.memberUids: ${e.message}`);
    }

    // membershipsJson des Kindes aktualisieren
    try {
      const parsed = childData?.membershipsJson ? JSON.parse(childData.membershipsJson) : [];
      const memberships = Array.isArray(parsed) ? parsed : [];
      if (!memberships.some((m) => m.orgId === orgId)) {
        memberships.push({ orgId, role: 'child' });
        await db.updateRow(DB_ID, COL_USERS, childUid, {
          membershipsJson: JSON.stringify(memberships),
        });
        log(`Updated membershipsJson for child ${childUid}`);
      }
    } catch (e) {
      error(`Failed to update membershipsJson: ${e.message}`);
    }

    await finalize(db, consent, log, error);
    const { childName, orgName } = await liveNames();
    await sendToUsers(
      db,
      await withSettingOn(db, [invitedByUid], 'memberInvites'),
      'Einladung genehmigt',
      `Die Eltern von ${childName} haben der Einladung in ${orgName || 'der Organisation'} zugestimmt.`,
      { type: 'consent_approved', orgId },
      log,
      error,
    );
  } else {
    // vetoed — auch hier Herkunft prüfen, sonst Push an beliebige uid mit
    // frei gewähltem Text.
    const origin = vetOrigin(consent);
    if (origin) {
      error(`Consent ${consent.$id} veto ignored: ${origin}`);
      return res.empty();
    }
    await finalize(db, consent, log, error);
    const { childName, orgName } = await liveNames();
    await sendToUsers(
      db,
      await withSettingOn(db, [invitedByUid], 'memberInvites'),
      'Einladung abgelehnt',
      `Die Eltern von ${childName} haben die Einladung in ${orgName || 'der Organisation'} abgelehnt.`,
      { type: 'consent_vetoed', orgId },
      log,
      error,
    );
  }

  log(`on-parent-consent: status=${status} child=${childUid} org=${orgId}`);
  return res.empty();
};

// Nach Zustimmung/Veto: niemand darf das Doc mehr ändern (sonst erneute
// Freigabe nach Entfernen des Kindes, verlängertes expiresAt …).
async function finalize(db, consent, log, error) {
  const perms = [
    Permission.read(Role.user(consent.invitedByUid)),
    Permission.delete(Role.user(consent.invitedByUid)),
    ...[...new Set(consent.parentUids ?? [])].map((u) => Permission.read(Role.user(u))),
  ];
  try {
    await db.updateRow(DB_ID, 'org_invite_consents', consent.$id, {}, perms);
    log(`Consent ${consent.$id} finalized (no update rights)`);
  } catch (e) {
    error(`Consent ${consent.$id}: finalize failed: ${e.message}`);
  }
}

// ── Phase 2: Org-Team + Member-Doc-Rechte (gleich in admin-member-action,
// process-my-invitations, on-parent-consent, self-service, sync-supervisor-team)
function memberDocPerms(orgId, uid, guardianUids = []) {
  return [
    Permission.read(Role.team(`org_${orgId}`)),
    Permission.read(Role.user(uid)),
    ...[...new Set(guardianUids)].filter((g) => g && g !== uid).map((g) => Permission.read(Role.user(g))),
  ];
}

/**
 * Kopie von `rejoinConversationTeams` aus sync-supervisor-team: ein Mitglied,
 * das (wieder) aktiv wird, zurück in die Chat-Teams seiner bestehenden Chats
 * der Org nehmen — als Teilnehmer nur bei genehmigten/archivierten, als
 * Guardian immer. sync-supervisor-team macht das nur beim Anlegen eines
 * Member-Docs; Kinder starten aber als `pending` und werden per Update aktiv
 * (Release-Review 338, M2). Fehler werden geloggt, nicht geworfen.
 */
async function rejoinConversationTeams(db, teams, orgId, uid, log, error) {
  if (!uid) return;
  for (const field of ['participantUids', 'guardianUids']) {
    let cursor = null;
    try {
      do {
        const q = [Query.equal('orgId', orgId), Query.contains(field, [uid]), Query.limit(100)];
        if (cursor) q.push(Query.cursorAfter(cursor));
        const convs = await db.listRows(DB_ID, COL_CONVS, q);
        for (const conv of convs.rows) {
          const restricted = conv.status === 'pending' || conv.status === 'rejected';
          if (field === 'participantUids' && restricted) continue;
          try {
            await teams.createMembership(conv.$id, ['member'], undefined, uid);
            log(`Team ${conv.$id}: re-added ${uid}`);
          } catch (e) {
            if (e.code !== 409 && e.code !== 404) error(`Team ${conv.$id}: re-add ${uid} failed: ${e.message}`);
          }
        }
        cursor = convs.rows.length === 100 ? convs.rows.at(-1).$id : null;
      } while (cursor);
    } catch (e) {
      error(`rejoinConversationTeams ${orgId}_${uid} (${field}): ${e.message}`);
    }
  }
}

async function addToOrgTeam(teams, orgId, uid, logError) {
  const teamId = `org_${orgId}`;
  try {
    try {
      await teams.get(teamId);
    } catch (e) {
      if (e.code !== 404) throw e;
      await teams.create(teamId, `Org ${orgId}`);
    }
    await teams.createMembership(teamId, ['member'], undefined, uid);
  } catch (e) {
    if (e.code === 409) return;
    // Nicht fatal: sync-supervisor-team gleicht beim members-Event ab.
    logError(`addToOrgTeam ${teamId}/${uid}: ${e?.message}`);
  }
}
