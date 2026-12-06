const { Client, Databases, Teams, Query, Permission, Role } = require('node-appwrite');

const DB_ID = 'guardian';
const COL_MEMBERS = 'members';
const COL_ORGS = 'organizations';
const COL_CONVERSATIONS = 'conversations';

// `sup_<orgId>` = aktive Admins + Moderatoren der Org. Zwei Aufgaben:
//  - Detektor: ändert sich der Satz nicht, sparen wir die teure Iteration über
//    alle Org-Conversations.
//  - ACL-Team (Phase 2): Audit-Log-Einträge tragen `read team(sup_<orgId>)`.
function supTeamId(orgId) {
  return `sup_${orgId}`;
}

// `org_<orgId>` = aktive Mitglieder der Org (Phase 2). Lesen von Org-Doc,
// Member-Docs und Pinnwand läuft darüber, nicht mehr über `read("users")`.
function orgTeamId(orgId) {
  return `org_${orgId}`;
}

/**
 * Propagiert Aufsichts-Rollen (Admin/Moderator) in die Conv-Teams der Org.
 *
 * Trigger: databases.guardian.collections.members.documents.*.(create|update|delete)
 *
 * Aufsicht muss in JEDEM Conv-Team der Org sein, weil Nachrichten-ACLs nur
 * `team(convId)` kennen. Ändert sich der Supervisor-Satz (Beförderung/
 * Degradierung/Admin-Wechsel/Entfernen), werden alle Conv-Teams der Org
 * nachgezogen — sonst früher Ausstieg.
 *
 * Phase 2 (Org-Daten): hält außerdem das Team `org_<orgId>` (aktive Mitglieder)
 * und die ACL des Member-Docs (`read team(org_…)` + `read user(uid)` +
 * `read user(guardian)`) aktuell; beim Anlegen/Löschen auch die des Org-Docs.
 */
module.exports = async ({ req, res, log, error }) => {
  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const db = new Databases(client);
  const teams = new Teams(client);

  const member = req.body;
  const orgId = member?.orgId;
  if (!orgId) {
    error('No orgId in member payload');
    return res.empty();
  }

  const event = req.headers['x-appwrite-event'] || '';

  // Guard: Member-Docs legen seit der Härtung nur Server-Functions an (ohne
  // `update("user:…")`). Ein Doc MIT dieser Rolle stammt von einem Client
  // (Collection-`create`, solange nicht entzogen) — z. B. `{fremdeOrg}_{self}`
  // mit `role: "admin"`, was ihn zur Aufsicht machen würde. Einzig legitimer
  // Fall: eine alte App legt beim Erstellen der eigenen Org ihr Admin-Doc an.
  if (event.endsWith('.create')) {
    const verdict = await guardClientCreatedMember(db, member, log, error);
    if (verdict === 'deleted') return res.empty();
  }

  // Org wird gerade gelöscht (admin-member-action/deleteOrg setzt
  // deletionStatus und entfernt danach Member-Docs und die Teams org_/sup_)
  // oder ist schon weg → nichts abzugleichen; sonst Rennen mit dem
  // Team-Löschen („Team … could not be found“).
  const org = await db.getDocument(DB_ID, COL_ORGS, orgId).catch(() => null);
  if (!org || org.deletionStatus === 'deleting') {
    log(`Org ${orgId} deleted or being deleted — skipping`);
    return res.empty();
  }

  await syncOrgAccess(db, teams, member, event, log, error);

  // Wieder beigetreten (leaveOrg/removeMember löschen das Member-Doc, ein
  // erneuter Beitritt legt es neu an): `detachFromOrg` hatte den Nutzer aus
  // allen Chat-Teams genommen — bestehende Chats, in denen er noch Teilnehmer
  // oder Guardian ist, sonst unlesbar bis zur nächsten Nachricht
  // (Release-Review 254).
  if (event.endsWith('.create') && (member.status ?? 'active') === 'active') {
    await rejoinConversationTeams(db, teams, member, log, error);
  }

  // Früh-Ausstieg: ein NEU erstelltes Mitglied ohne Aufsichtsrolle ändert den
  // Supervisor-Satz nie → häufigster Fall (Beitritte) ohne weitere Arbeit.
  if (event.endsWith('.create') && !['admin', 'moderator'].includes(member.role)) {
    return res.empty();
  }

  // Aktuellen Supervisor-Satz bestimmen.
  const supervisorUids = await orgSupervisors(db, orgId);

  // Mit dem Cache (`sup_<orgId>`) vergleichen. Unverändert → nichts zu tun.
  const cacheTeam = supTeamId(orgId);
  await ensureTeam(teams, cacheTeam, `Supervisors ${orgId}`, log);
  const known = await membershipUids(teams, cacheTeam);
  if (setsEqual(known, supervisorUids)) {
    log(`Supervisors unchanged for org ${orgId} — skipping conv propagation`);
    return res.empty();
  }

  // Cache aktualisieren …
  await reconcileTeamMembers(teams, cacheTeam, supervisorUids, log, error);

  // … und den neuen Supervisor-Satz in ALLE Conv-Teams der Org einpflegen.
  // Nur aktive Mitglieder (Teilnehmer/Guardians) — gleiche Regel wie
  // sync-conversation-permissions (Release-Review 224, H-1).
  const activeUids = await activeMemberUids(db, orgId);
  let cursor = null;
  let convCount = 0;
  do {
    const q = [Query.equal('orgId', orgId), Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const convs = await db.listDocuments(DB_ID, COL_CONVERSATIONS, q);
    for (const conv of convs.documents) {
      convCount++;
      // Nicht genehmigte Chats: Teilnehmer nicht ins Team (H4, siehe
      // sync-conversation-permissions/isRestricted).
      const restricted = conv.status === 'pending' || conv.status === 'rejected';
      const desired = [
        ...new Set([
          ...(restricted ? [] : (conv.participantUids ?? []).filter((u) => activeUids.has(u))),
          ...(conv.guardianUids ?? []).filter((u) => activeUids.has(u)),
          ...supervisorUids,
        ]),
      ].filter(Boolean);
      await ensureTeam(teams, conv.$id, `Conversation ${conv.$id}`, log);
      await reconcileTeamMembers(teams, conv.$id, desired, log, error);
    }
    cursor = convs.documents.length === 100 ? convs.documents.at(-1).$id : null;
  } while (cursor);

  log(`Propagated supervisor change to ${convCount} conversation(s) in org ${orgId}`);
  return res.empty();
};

/**
 * Liefert 'deleted', wenn ein client-angelegtes Member-Doc ungültig war und
 * entfernt wurde; normalisiert die ACL eines legitimen (Org-Gründer-)Docs.
 */
async function guardClientCreatedMember(db, member, log, error) {
  const creator = (member.$permissions ?? [])
    .map((p) => p.match(/^update\("user:([^"/]+)"\)$/)?.[1])
    .find(Boolean);
  if (!creator) return 'ok'; // server-angelegt

  let legit = false;
  if (creator === member.uid && member.$id === `${member.orgId}_${member.uid}` &&
      member.role === 'admin') {
    try {
      const org = await db.getDocument(DB_ID, COL_ORGS, member.orgId);
      const others = await db.listDocuments(DB_ID, COL_MEMBERS, [
        Query.equal('orgId', member.orgId),
        Query.notEqual('uid', member.uid),
        Query.limit(1),
      ]);
      legit = org.adminUid === member.uid && others.total === 0;
    } catch (_) {
      legit = false;
    }
  }

  if (!legit) {
    try {
      await db.deleteDocument(DB_ID, COL_MEMBERS, member.$id);
      error(`Guard: deleted client-created member doc ${member.$id} (creator ${creator}, role ${member.role})`);
    } catch (e) {
      error(`Guard: failed to delete ${member.$id}: ${e.message}`);
    }
    return 'deleted';
  }

  // Org-Gründer: Felder normalisieren, Schreibrechte entziehen.
  try {
    await db.updateDocument(DB_ID, COL_MEMBERS, member.$id,
      { guardianUids: [], status: 'active' },
      memberDocPerms(member.orgId, member.uid, []));
    member.guardianUids = [];
    member.status = 'active';
    member.$permissions = memberDocPerms(member.orgId, member.uid, []);
    log(`Guard: normalized founder member doc ${member.$id}`);
  } catch (e) {
    error(`Guard: failed to normalize ${member.$id}: ${e.message}`);
  }
  return 'ok';
}

async function orgSupervisors(db, orgId) {
  const result = await db.listDocuments(DB_ID, COL_MEMBERS, [
    Query.equal('orgId', orgId),
    Query.equal('role', ['admin', 'moderator']),
    Query.limit(200),
  ]);
  // Nur aktive — sup_ ist jetzt auch ACL-Team (Audit-Log).
  return result.documents
    .filter((d) => (d.status ?? 'active') === 'active')
    .map((d) => d.uid)
    .filter(Boolean);
}

// ── Phase 2: Org-Team + Doc-Rechte ──────────────────────────────────────────

function memberDocPerms(orgId, uid, guardianUids = []) {
  return [
    Permission.read(Role.team(orgTeamId(orgId))),
    Permission.read(Role.user(uid)),
    ...[...new Set(guardianUids)].filter((g) => g && g !== uid).map((g) => Permission.read(Role.user(g))),
  ];
}

function orgDocPerms(orgId) {
  return [Permission.read(Role.team(orgTeamId(orgId)))];
}

function samePerms(a, b) {
  if ((a?.length ?? 0) !== b.length) return false;
  const sa = [...a].sort();
  const sb = [...b].sort();
  return sa.every((v, i) => v === sb[i]);
}

// Mitgliedschaften eines Nutzers im Org-Team — gezielte Query (ein Aufruf; die
// Function läuft bei jedem Member-Update, z. B. Alarm-Zeitstempeln). Legt das
// Team an, falls es fehlt.
async function orgTeamMemberships(teams, teamId, uid, log, createIfMissing) {
  try {
    const r = await teams.listMemberships(teamId, [Query.equal('userId', uid), Query.limit(25)]);
    return (r.memberships ?? []).filter((m) => m.userId === uid);
  } catch (e) {
    if (e.code === 404) {
      // Beim Löschen (z. B. deleteOrg) kein leeres Team neu anlegen.
      if (createIfMissing) await ensureTeam(teams, teamId, `Org ${teamId.slice(4)}`, log);
      return [];
    }
    // Fallback, falls der Server die userId-Query ablehnt.
    return (await listAllMemberships(teams, teamId)).filter((m) => m.userId === uid);
  }
}

/**
 * Org-Team-Mitgliedschaft und Doc-ACLs für ein members-Event.
 * Fehler sind nicht fatal (die Supervisor-Propagation soll trotzdem laufen);
 * `restrict-org-data.js` gleicht den Bestand ab.
 */
async function syncOrgAccess(db, teams, member, event, log, error) {
  const orgId = member.orgId;
  const uid = member.uid;
  if (!uid) return;
  const teamId = orgTeamId(orgId);
  const deleted = event.endsWith('.delete');
  try {
    const shouldBeIn = !deleted && (member.status ?? 'active') === 'active';
    const existing = await orgTeamMemberships(teams, teamId, uid, log, shouldBeIn);
    if (shouldBeIn && existing.length === 0) {
      try {
        await teams.createMembership(teamId, ['member'], undefined, uid);
        log(`Team ${teamId}: added ${uid}`);
      } catch (e) {
        if (e.code !== 409 && e.code !== 404) throw e;
      }
    } else if (!shouldBeIn) {
      for (const m of existing) {
        await teams.deleteMembership(teamId, m.$id);
        log(`Team ${teamId}: removed ${uid}`);
      }
    }

    if (!deleted) {
      const desired = memberDocPerms(orgId, uid, member.guardianUids ?? []);
      if (!samePerms(member.$permissions ?? [], desired)) {
        await db.updateDocument(DB_ID, COL_MEMBERS, member.$id, {}, desired);
        log(`Member ${member.$id}: ACL updated`);
      }
    }

    // Org-Doc nur bei create/delete prüfen (häufige Member-Updates wie
    // Benachrichtigungs-Zeitstempel sollen keinen Extra-Lesezugriff kosten).
    if (event.endsWith('.create') || deleted) {
      const org = await db.getDocument(DB_ID, COL_ORGS, orgId).catch(() => null);
      if (org && !samePerms(org.$permissions ?? [], orgDocPerms(orgId))) {
        await db.updateDocument(DB_ID, COL_ORGS, orgId, {}, orgDocPerms(orgId));
        log(`Org ${orgId}: ACL updated`);
      }
    }
  } catch (e) {
    error(`syncOrgAccess ${member.$id}: ${e?.message}`);
  }
}

// Alle Mitgliedschaften eines Teams (paginiert). Ohne Query liefert Appwrite
// nur die erste Seite (25) — größere Chat-Teams würden sonst nie bereinigt,
// entfernte Mitglieder behielten den Lesezugriff (Release-Review 182, H3).
async function listAllMemberships(teams, teamId) {
  const all = [];
  let cursor = null;
  for (;;) {
    const queries = [Query.limit(100)];
    if (cursor) queries.push(Query.cursorAfter(cursor));
    const page = await teams.listMemberships(teamId, queries);
    const items = page.memberships ?? [];
    all.push(...items);
    if (items.length < 100) break;
    cursor = items[items.length - 1].$id;
  }
  return all;
}

/**
 * Nimmt ein (wieder) aktives Mitglied in die Teams der Chats seiner Org auf,
 * in denen es Teilnehmer (nur genehmigte/archivierte Chats) oder Guardian ist.
 * Fügt nur hinzu, entfernt nie. Fehler sind nicht fatal.
 */
async function rejoinConversationTeams(db, teams, member, log, error) {
  const { orgId, uid } = member;
  if (!uid) return;
  for (const field of ['participantUids', 'guardianUids']) {
    let cursor = null;
    try {
      do {
        const q = [Query.equal('orgId', orgId), Query.contains(field, [uid]), Query.limit(100)];
        if (cursor) q.push(Query.cursorAfter(cursor));
        const convs = await db.listDocuments(DB_ID, COL_CONVERSATIONS, q);
        for (const conv of convs.documents) {
          const restricted = conv.status === 'pending' || conv.status === 'rejected';
          if (field === 'participantUids' && restricted) continue;
          try {
            await ensureTeam(teams, conv.$id, `Conversation ${conv.$id}`, log);
            await teams.createMembership(conv.$id, ['member'], undefined, uid);
            log(`Team ${conv.$id}: re-added ${uid}`);
          } catch (e) {
            if (e.code !== 409 && e.code !== 404) error(`Team ${conv.$id}: re-add ${uid} failed: ${e.message}`);
          }
        }
        cursor = convs.documents.length === 100 ? convs.documents.at(-1).$id : null;
      } while (cursor);
    } catch (e) {
      error(`rejoinConversationTeams ${member.$id} (${field}): ${e.message}`);
    }
  }
}

/** UIDs aller aktiven Mitglieder einer Org (paginiert). */
async function activeMemberUids(db, orgId) {
  const out = new Set();
  let cursor = null;
  do {
    const q = [Query.equal('orgId', orgId), Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const page = await db.listDocuments(DB_ID, COL_MEMBERS, q);
    for (const m of page.documents) {
      if (m.uid && (m.status ?? 'active') === 'active') out.add(m.uid);
    }
    cursor = page.documents.length === 100 ? page.documents.at(-1).$id : null;
  } while (cursor);
  return out;
}

async function membershipUids(teams, teamId) {
  const current = await listAllMemberships(teams, teamId);
  return current.map((m) => m.userId).filter(Boolean);
}

function setsEqual(a, b) {
  if (a.length !== b.length) return false;
  const sb = new Set(b);
  return a.every((x) => sb.has(x));
}

async function ensureTeam(teams, teamId, name, log) {
  try {
    await teams.get(teamId);
  } catch (e) {
    if (e.code === 404) {
      await teams.create(teamId, name);
      log(`Created team ${teamId}`);
    } else {
      throw e;
    }
  }
}

async function reconcileTeamMembers(teams, teamId, desiredUids, log, error) {
  const current = await listAllMemberships(teams, teamId);
  const currentByUid = new Map();
  for (const m of current) {
    if (m.userId) currentByUid.set(m.userId, m.$id);
  }
  const desiredSet = new Set(desiredUids);

  for (const uid of desiredSet) {
    if (currentByUid.has(uid)) continue;
    try {
      await teams.createMembership(teamId, ['member'], undefined, uid);
      log(`Team ${teamId}: added ${uid}`);
    } catch (e) {
      if (e.code === 409) continue;
      if (e.code === 404) continue; // verwaister UID
      error(`Team ${teamId}: failed to add ${uid}: ${e.message}`);
    }
  }

  for (const [uid, membershipId] of currentByUid) {
    if (desiredSet.has(uid)) continue;
    try {
      await teams.deleteMembership(teamId, membershipId);
      log(`Team ${teamId}: removed ${uid}`);
    } catch (e) {
      error(`Team ${teamId}: failed to remove ${uid}: ${e.message}`);
    }
  }
}
