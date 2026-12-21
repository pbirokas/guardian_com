/**
 * admin-member-action — Cloud Function für alle privilegierten Mitglied-Operationen.
 *
 * Aktionen (body.action):
 *  - inviteByEmail  : Einladen per E-Mail inkl. Lookup (Admin/Mod) — Client liest keine fremden users-Docs
 *  - inviteByUid    : Einladen aus dem Adressbuch per uid (Admin/Mod) — nur sichtbare Kontakte
 *                     (gemeinsame aktive Org oder gegenseitig verifizierte Eltern/Kind-Verknüpfung)
 *  - updateRole     : Rolle eines Mitglieds ändern (Admin/Mod)
 *  - transferAdmin  : Admin-Rolle übertragen (nur Admin)
 *  - approveChild   : ausstehende Kind-Einladung bestätigen (Admin/Mod)
 *  - updateGuardians: Guardians eines Kindes aktualisieren (Admin/Mod)
 *  - removeMember   : Mitglied entfernen (Admin/Mod)
 *  - leaveOrg       : Organisation verlassen (eigener Aufruf)
 *  - deleteOrg      : Organisation komplett löschen (nur Admin)
 *  - deleteConversation: Chat inkl. fremder Nachrichten/Medien löschen (Admin/Mod)
 *  - rejectChild    : ausstehende Kind-Einladung ablehnen (Guardian oder Admin/Mod)
 *
 * Sicherheit:
 *  - Caller wird über x-appwrite-user-id identifiziert (Appwrite setzt diesen Header)
 *  - Berechtigung wird serverseitig gegen den members-Doc des Callers geprüft
 *  - DB-Operationen laufen mit API-Key (umgeht collection-level Permissions)
 *  - Die Function schreibt den Audit-Eintrag IMMER (Akteur aus dem Member-Doc;
 *    `audit: true` alter Apps wird ignoriert).
 *  - Neue Member-Docs: `read team(org_<orgId>)` + `read user(uid)` +
 *    `read user(guardian)`; aktive Mitglieder kommen sofort ins Org-Team
 *    (sync-supervisor-team gleicht danach ab).
 */

const { Client, TablesDB, Storage, Teams, Query, ID, Permission, Role } = require('node-appwrite');

const DB_ID          = 'guardian';
const BUCKET_MEDIA   = '6a02e524000954c9f1de';
const COL_ORGS          = 'organizations';
const COL_MEMBERS       = 'members';
const COL_USERS         = 'users';
const COL_CONVS         = 'conversations';
const COL_MESSAGES      = 'chat_messages';
const COL_POLLS         = 'polls';
const COL_SCHEDULED     = 'scheduled_messages';
const COL_RECEIPTS      = 'read_receipts';
const COL_ANNOUNCEMENTS = 'announcements';
const COL_INVITATIONS   = 'invitations';
const COL_CONSENTS      = 'org_invite_consents';
const COL_AUDIT         = 'audit_log';
const COL_REPORTS       = 'reports';
const COL_CHESS         = 'chess_games';

module.exports = async ({ req, res, log, error }) => {
  const callerId = req.headers['x-appwrite-user-id'];
  if (!callerId) return res.json({ error: 'Unauthenticated' }, 401);

  let body = req.body ?? {};
  if (typeof body === 'string') {
    try { body = JSON.parse(body); } catch (_) { body = {}; }
  }

  const { action, orgId, targetUid, payload = {} } = body;
  if (!action || !orgId) return res.json({ error: 'action and orgId required' }, 400);

  const client = new Client()
    .setEndpoint((process.env.APPWRITE_ENDPOINT || '').replace(/^http:\/\//, 'https://'))
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const db      = new TablesDB(client);
  const storage = new Storage(client);
  const teams   = new Teams(client);

  // Caller-Mitglied laden
  const callerMemberId = `${orgId}_${callerId}`;
  let callerMember;
  try {
    callerMember = await db.getRow(DB_ID, COL_MEMBERS, callerMemberId);
  } catch (_) {
    if (action === 'leaveOrg') {
      // Mitglied existiert vielleicht nicht mehr — kein Fehler
      return res.json({ ok: true, alreadyGone: true });
    }
    return res.json({ error: 'Not a member of this organization' }, 403);
  }

  // Rolle nur aus dem LIVE-Member-Doc und nur, wenn es aktiv ist. `org.adminUid`
  // zählt nie als Nachweis — das Org-Doc ist (bis Phase 2) für alle Nutzer
  // beschreibbar (Release-Review 182, K3).
  const callerActive = (callerMember.status ?? 'active') === 'active' && callerMember.uid === callerId;
  const callerRole  = callerActive ? (callerMember.role ?? null) : null;
  const isAdmin     = callerRole === 'admin';
  const isAdminOrMod = isAdmin || callerRole === 'moderator';
  // Audit IMMER serverseitig (Release-Review 224): früher nur mit
  // `audit: true` — ein direkter API-Aufruf ohne den Schalter blieb so
  // unprotokolliert. Clients können audit_log seit Phase 2 nicht mehr schreiben,
  // doppelte Einträge alter Apps gibt es also nicht.
  const audit = (auditAction, details) => writeAudit(db, orgId, callerMember, auditAction, details, error);

  switch (action) {
    // addMember wurde entfernt (Release-Review 338): nahm jede uid ohne
    // Kontaktprüfung und ohne Elternzustimmung an — ein Fremder konnte ein Kind
    // in seine eigene Org holen, sich als Guardian eintragen und per
    // approveChild freischalten. Die App nutzt seit Build 165 nur
    // inviteByEmail/inviteByUid; unbekannte Aktionen → 400.

    // ── inviteByEmail ────────────────────────────────────────────────────────
    // Phase 3 der Collection-Härtung: der Client darf fremde users-Docs nicht
    // mehr lesen → E-Mail-Lookup, Einladung, Eltern-Zustimmung und direktes
    // Hinzufügen laufen komplett hier.
    case 'inviteByEmail': {
      if (!isAdminOrMod) return res.json({ error: 'Forbidden' }, 403);
      const [result, status] = await inviteByEmail(
        db, { teams, orgId, callerId, callerMember, payload, isAdmin, log, error });
      if (status === 200 && result.result === 'added') {
        await audit('memberConfirmed', {
          targetUid: result.targetUid, targetName: result.targetName ?? '', role: result.role ?? '',
        });
      }
      // Abgelehnte Einladungen sonst ohne Spur im Execution-Log (keine E-Mail loggen).
      if (status !== 200) log(`inviteByEmail: ${status} ${result.error} (org ${orgId}, caller ${callerId})`);
      return res.json(result, status);
    }

    // ── inviteByUid ──────────────────────────────────────────────────────────
    // Einladen aus dem Adressbuch. Dort fehlt die E-Mail, wenn sie verborgen
    // ist (hideEmail, Kind-Konto, Rolle child) — die App schickt deshalb die
    // uid, der Server kennt das Konto. Erlaubt nur für Kontakte, die der
    // Einladende ohnehin sieht; sonst ließen sich beliebige uids einladen.
    case 'inviteByUid': {
      if (!isAdminOrMod) return res.json({ error: 'Forbidden' }, 403);
      const [result, status] = await inviteByUid(
        db, { teams, orgId, callerId, callerMember, targetUid, payload, isAdmin, log, error });
      if (status === 200 && result.result === 'added') {
        await audit('memberConfirmed', {
          targetUid: result.targetUid, targetName: result.targetName ?? '', role: result.role ?? '',
        });
      }
      if (status !== 200) log(`inviteByUid: ${status} ${result.error} (org ${orgId}, caller ${callerId})`);
      return res.json(result, status);
    }

    // ── updateRole ───────────────────────────────────────────────────────────
    case 'updateRole': {
      if (!isAdminOrMod) return res.json({ error: 'Forbidden' }, 403);
      const { newRole } = payload;
      if (!targetUid || !newRole) {
        return res.json({ error: 'targetUid and newRole required' }, 400);
      }
      const validRoles = ['admin', 'moderator', 'member', 'child'];
      if (!validRoles.includes(newRole)) return res.json({ error: 'Invalid role' }, 400);
      if (!isAdmin && (newRole === 'admin' || newRole === 'moderator')) {
        return res.json({ error: 'Only admin can grant admin/moderator role' }, 403);
      }
      if (targetUid === callerId) return res.json({ error: 'Cannot change own role' }, 400);

      const memberId = `${orgId}_${targetUid}`;
      let memberDoc;
      try {
        memberDoc = await db.getRow(DB_ID, COL_MEMBERS, memberId);
      } catch (_) {
        return res.json({ error: 'Member not found' }, 404);
      }
      const oldRole = memberDoc.role;
      if (oldRole === newRole) return res.json({ ok: true }); // idempotent
      // Moderatoren dürfen Admin/Moderatoren nicht herabstufen.
      if (!isAdmin && (oldRole === 'admin' || oldRole === 'moderator')) {
        return res.json({ error: 'Only admin can change admin/moderator roles' }, 403);
      }

      // Kind-Konten dürfen nie eine andere Rolle als `child` haben. Bisher nur
      // client-seitig geprüft (las dafür fremde users-Docs) → jetzt hier.
      const targetUser = await db.getRow(DB_ID, COL_USERS, targetUid).catch(() => null);
      if (newRole !== 'child' && targetUser?.isChild) {
        return res.json({ error: 'child_account_role_locked' }, 400);
      }
      // Ein Erwachsenen-Konto zum Kind machen (→ Guardians lesen seine Chats
      // mit) darf nur der Admin, nicht ein Moderator (Release-Review 224).
      if (newRole === 'child' && !isAdmin && !targetUser?.isChild) {
        return res.json({ error: 'Only admin can set child role for adult accounts' }, 403);
      }
      // Wer selbst Verantwortung trägt, wird nie Kind: eigene (verknüpfte)
      // Kinder, Guardian eines Kindes in dieser Org oder irgendwo aktiv
      // Admin/Moderator — sonst bekämen Fremde über die Guardian-Rolle Einblick
      // in die Chats von Eltern bzw. Aufsicht (Release-Review 224).
      if (newRole === 'child' && !targetUser?.isChild) {
        const blocked = await childRoleBlocker(db, orgId, targetUid, targetUser);
        if (blocked) return res.json({ error: 'child_role_blocked', reason: blocked }, 400);
      }

      // Guardians gibt es nur für Kinder: wer nicht mehr Kind ist, verliert sie
      // — sonst lesen sie über die Conv-Teams weiter mit (Release-Review 224).
      const roleUpdate = { role: newRole };
      if (oldRole === 'child' && newRole !== 'child' && (memberDoc.guardianUids ?? []).length) {
        roleUpdate.guardianUids = [];
      }
      // Kind-Rollen speichern keine E-Mail (DSGVO, wie beim Anlegen).
      if (newRole === 'child' && memberDoc.email) roleUpdate.email = '';
      await db.updateRow(DB_ID, COL_MEMBERS, memberId, roleUpdate);

      await removeMembership(db, targetUid, orgId, oldRole, log);
      await addMembership(db, targetUid, orgId, newRole, log);

      log(`updateRole: ${targetUid} ${oldRole} → ${newRole} in ${orgId} by ${callerId}`);
      await audit('roleChanged', {
        targetUid, targetName: memberDoc.displayName ?? targetUid, oldRole, newRole,
      });
      return res.json({ ok: true, oldRole });
    }

    // ── transferAdmin ────────────────────────────────────────────────────────
    case 'transferAdmin': {
      if (!isAdmin) return res.json({ error: 'Only admin can transfer admin role' }, 403);
      if (!targetUid) return res.json({ error: 'targetUid required' }, 400);
      if (targetUid === callerId) return res.json({ error: 'Cannot transfer to yourself' }, 400);

      const newAdminMemberId = `${orgId}_${targetUid}`;
      let newAdminDoc;
      try {
        newAdminDoc = await db.getRow(DB_ID, COL_MEMBERS, newAdminMemberId);
      } catch (_) {
        return res.json({ error: 'Target member not found' }, 404);
      }
      // Kind-Konten dürfen nie Admin werden; nur aktive Mitglieder.
      if (newAdminDoc.role === 'child' || (newAdminDoc.status ?? 'active') !== 'active') {
        return res.json({ error: 'child_account_role_locked' }, 400);
      }
      try {
        const targetUser = await db.getRow(DB_ID, COL_USERS, targetUid);
        if (targetUser.isChild) return res.json({ error: 'child_account_role_locked' }, 400);
      } catch (_) { /* kein users-Doc → kein Kind-Konto bekannt */ }
      const oldTargetRole = newAdminDoc.role;

      // Rollen tauschen
      await db.updateRow(DB_ID, COL_MEMBERS, callerMemberId, { role: 'member' });
      await db.updateRow(DB_ID, COL_MEMBERS, newAdminMemberId, { role: 'admin' });
      await db.updateRow(DB_ID, COL_ORGS, orgId, { adminUid: targetUid });

      // membershipsJson beider Nutzer aktualisieren
      await removeMembership(db, callerId, orgId, 'admin', log);
      await addMembership(db, callerId, orgId, 'member', log);
      await removeMembership(db, targetUid, orgId, oldTargetRole, log);
      await addMembership(db, targetUid, orgId, 'admin', log);

      log(`transferAdmin: ${callerId} → ${targetUid} in ${orgId}`);
      await audit('adminTransferred', {
        newAdminUid: targetUid, newAdminName: newAdminDoc.displayName ?? targetUid,
      });
      return res.json({ ok: true });
    }

    // ── approveChild ─────────────────────────────────────────────────────────
    case 'approveChild': {
      if (!targetUid) return res.json({ error: 'targetUid required' }, 400);
      const memberId = `${orgId}_${targetUid}`;
      const childDoc = await db.getRow(DB_ID, COL_MEMBERS, memberId).catch(() => null);
      if (!childDoc || childDoc.uid !== targetUid) return res.json({ error: 'Member not found' }, 404);
      // Bestätigen nur Admin/Mod (Guardians können nur ablehnen, die App zeigt
      // ihnen keinen Bestätigen-Button mehr). Nur für ausstehende Kinder
      // (Release-Review 224).
      if (!isAdminOrMod) return res.json({ error: 'Forbidden' }, 403);
      if (childDoc.role !== 'child' || childDoc.status !== 'pending') {
        return res.json({ error: 'not_pending_child' }, 400);
      }

      await db.updateRow(DB_ID, COL_MEMBERS, memberId, { status: 'active' });
      await addToOrgTeam(teams, orgId, targetUid, error);
      await rejoinConversationTeams(db, teams, orgId, targetUid, log, error);

      const orgDoc = await db.getRow(DB_ID, COL_ORGS, orgId);
      const memberUids = [...(orgDoc.memberUids ?? [])];
      if (!memberUids.includes(targetUid)) {
        memberUids.push(targetUid);
        await db.updateRow(DB_ID, COL_ORGS, orgId, { memberUids });
      }

      log(`approveChild: ${targetUid} approved in ${orgId} by ${callerId}`);
      return res.json({ ok: true });
    }

    // ── updateGuardians ──────────────────────────────────────────────────────
    case 'updateGuardians': {
      if (!isAdminOrMod) return res.json({ error: 'Forbidden' }, 403);
      if (!targetUid) return res.json({ error: 'targetUid required' }, 400);
      if (!Array.isArray(payload.guardianUids)) {
        return res.json({ error: 'guardianUids array required' }, 400);
      }
      const check = await validGuardians(db, orgId, payload.guardianUids);
      if (check.error) return res.json({ error: check.error }, 400);
      const { guardianUids } = check;

      // Guardians gibt es nur für Kinder — sonst könnte ein Moderator einem
      // Erwachsenen eine „Aufsicht“ zuordnen, die dann dessen Chats mitliest
      // (Release-Review 182, H2).
      const memberId = `${orgId}_${targetUid}`;
      const targetMember = await db.getRow(DB_ID, COL_MEMBERS, memberId).catch(() => null);
      if (!targetMember) return res.json({ error: 'Member not found' }, 404);
      if (targetMember.role !== 'child') return res.json({ error: 'guardians_only_for_children' }, 400);
      if (guardianUids.includes(targetUid)) return res.json({ error: 'invalid_guardians' }, 400);
      await db.updateRow(DB_ID, COL_MEMBERS, memberId, { guardianUids });

      log(`updateGuardians: ${targetUid} in ${orgId} by ${callerId}`);
      await audit('guardiansChanged', {
        childUid: targetUid, childName: targetMember.displayName ?? targetUid, guardianUids,
      });
      return res.json({ ok: true });
    }

    // ── removeMember ─────────────────────────────────────────────────────────
    case 'removeMember': {
      if (!isAdminOrMod) return res.json({ error: 'Forbidden' }, 403);
      if (!targetUid) return res.json({ error: 'targetUid required' }, 400);
      if (targetUid === callerId) return res.json({ error: 'Use leaveOrg to remove yourself' }, 400);

      const memberId = `${orgId}_${targetUid}`;
      let memberDoc;
      try {
        memberDoc = await db.getRow(DB_ID, COL_MEMBERS, memberId);
      } catch (_) {
        return res.json({ error: 'Member not found' }, 404);
      }
      const memberRole = memberDoc.role;

      // Mod kann keinen Admin entfernen
      if (!isAdmin && memberRole === 'admin') {
        return res.json({ error: 'Forbidden: moderator cannot remove admin' }, 403);
      }

      await db.deleteRow(DB_ID, COL_MEMBERS, memberId);
      // Chat-Teams und Guardian-Einträge abräumen — sonst liest der Entfernte
      // weiter mit (Release-Review 224, H-1).
      await detachFromOrg(db, teams, orgId, targetUid, log, error);

      // org.memberUids aktualisieren
      try {
        const orgDoc = await db.getRow(DB_ID, COL_ORGS, orgId);
        const memberUids = (orgDoc.memberUids ?? []).filter(u => u !== targetUid);
        await db.updateRow(DB_ID, COL_ORGS, orgId, { memberUids });
      } catch (e) {
        error(`removeMember: failed to update memberUids: ${e?.message}`);
      }

      // membershipsJson aktualisieren
      await removeMembership(db, targetUid, orgId, memberRole, log);

      log(`removeMember: ${targetUid} removed from ${orgId} by ${callerId}`);
      await audit('memberRemoved', {
        targetUid, targetName: memberDoc.displayName ?? targetUid, role: memberRole ?? '',
      });
      return res.json({ ok: true, removedRole: memberRole });
    }

    // ── leaveOrg ─────────────────────────────────────────────────────────────
    case 'leaveOrg': {
      // Eigene (auch inaktive) Rolle — hier geht es nur ums Austragen.
      const ownRole = callerMember.role ?? null;
      if (ownRole === 'admin') {
        return res.json({
          error: 'Als Admin kannst du die Organisation nicht verlassen. '
               + 'Übertrage zuerst die Admin-Rolle an ein anderes Mitglied.',
        }, 403);
      }

      await db.deleteRow(DB_ID, COL_MEMBERS, callerMemberId);
      await detachFromOrg(db, teams, orgId, callerId, log, error);

      // org.memberUids aktualisieren
      try {
        const orgDoc = await db.getRow(DB_ID, COL_ORGS, orgId);
        const memberUids = (orgDoc.memberUids ?? []).filter(u => u !== callerId);
        await db.updateRow(DB_ID, COL_ORGS, orgId, { memberUids });
      } catch (e) {
        error(`leaveOrg: failed to update memberUids: ${e?.message}`);
      }

      // membershipsJson aktualisieren
      await removeMembership(db, callerId, orgId, ownRole, log);

      log(`leaveOrg: ${callerId} left ${orgId} (role=${ownRole})`);
      return res.json({ ok: true });
    }

    // ── deleteOrg ────────────────────────────────────────────────────────────
    case 'deleteOrg': {
      // Nur ein aktiver Admin laut Member-Doc. Kein Fallback auf org.adminUid
      // mehr: das Feld ist client-beschreibbar (Release-Review 182, K3).
      if (!isAdmin) return res.json({ error: 'Only admin can delete the organization' }, 403);

      try {
        // Status markieren, damit das Cleanup-Script halbgelöschte Orgs
        // erkennt und bei erneutem Lauf abräumt (Idempotenz bei Absturz).
        await db.updateRow(DB_ID, COL_ORGS, orgId, { deletionStatus: 'deleting' });

        // 1. Mitglieder entfernen + Memberships bereinigen
        while (true) {
          const { rows: documents } = await db.listRows(DB_ID, COL_MEMBERS, [
            Query.equal('orgId', orgId), Query.limit(100),
          ]);
          if (documents.length === 0) break;
          await Promise.all(documents.map((doc) =>
            Promise.all([
              db.deleteRow(DB_ID, COL_MEMBERS, doc.$id),
              removeMembership(db, doc.uid, orgId, doc.role, log),
            ])
          ));
          if (documents.length < 100) break;
        }

        // 2. Conversations und ihre Sub-Collections löschen (Datenschutz: Nachrichten
        //    haben Permission.read(Role.users()) — ohne Löschung wären sie für alle
        //    angemeldeten Nutzer weiter lesbar auch nach Org-Löschung).
        while (true) {
          const { rows: convs } = await db.listRows(DB_ID, COL_CONVS, [
            Query.equal('orgId', orgId), Query.limit(20),
          ]);
          if (convs.length === 0) break;
          for (const conv of convs) {
            // Sub-Collections parallel löschen, dann erst den Conv-Doc
            await Promise.all([
              deleteMessageBatch(db, storage, [Query.equal('convId', conv.$id)]),
              deleteBatch(db, COL_POLLS,     [Query.equal('convId', conv.$id)]),
              deleteBatch(db, COL_SCHEDULED, [Query.equal('convId', conv.$id)]),
              deleteBatch(db, COL_RECEIPTS,  [Query.equal('convId', conv.$id)]),
              deleteBatch(db, COL_CHESS,     [Query.equal('convId', conv.$id)]),
            ]);
            await db.deleteRow(DB_ID, COL_CONVS, conv.$id);
          }
          if (convs.length < 20) break;
        }

        // 3. Org-weite Collections parallel löschen
        await Promise.all([
          deleteBatch(db, COL_ANNOUNCEMENTS, [Query.equal('orgId', orgId)]),
          deleteBatch(db, COL_INVITATIONS,   [Query.equal('orgId', orgId)]),
          deleteBatch(db, COL_CONSENTS,      [Query.equal('orgId', orgId)]),
          deleteBatch(db, COL_AUDIT,         [Query.equal('orgId', orgId)]),
          deleteBatch(db, COL_REPORTS,       [Query.equal('orgId', orgId)]),
          deleteBatch(db, COL_CHESS,         [Query.equal('orgId', orgId)]),
        ]);

        await db.deleteRow(DB_ID, COL_ORGS, orgId);
        // Org-Teams entsorgen (Phase 2: org_ = Leserechte, sup_ = Audit/Detektor).
        for (const t of [`org_${orgId}`, `sup_${orgId}`]) {
          await teams.delete(t).catch(() => {});
        }
      } catch (e) {
        error(`deleteOrg failed: ${e?.message}`);
        return res.json({ error: 'Internal server error' }, 500);
      }

      log(`deleteOrg: ${orgId} deleted by ${callerId}`);
      return res.json({ ok: true });
    }

    // ── deleteConversation ───────────────────────────────────────────────────
    // Admin/Mod löscht einen Chat samt Nachrichten (auch fremden), Polls,
    // geplanten Nachrichten, Lesebestätigungen und Mediendateien. Muss
    // serverseitig laufen: die Nachrichten-ACL gibt nur dem Autor delete, und
    // Collection-Level-delete("users") gibt es nicht mehr.
    case 'deleteConversation': {
      if (!isAdminOrMod) return res.json({ error: 'Forbidden' }, 403);
      const { convId } = payload;
      if (!convId) return res.json({ error: 'payload.convId required' }, 400);

      let conv;
      try {
        conv = await db.getRow(DB_ID, COL_CONVS, convId);
      } catch (_) {
        return res.json({ ok: true, alreadyGone: true });
      }
      if (conv.orgId !== orgId) return res.json({ error: 'convId/orgId mismatch' }, 400);

      try {
        await Promise.all([
          deleteMessageBatch(db, storage, [Query.equal('convId', convId)]),
          deleteBatch(db, COL_POLLS,     [Query.equal('convId', convId)]),
          deleteBatch(db, COL_SCHEDULED, [Query.equal('convId', convId)]),
          deleteBatch(db, COL_RECEIPTS,  [Query.equal('convId', convId)]),
          deleteBatch(db, COL_CHESS,     [Query.equal('convId', convId)]),
        ]);
        // Team wird von sync-conversation-permissions beim delete-Event entsorgt.
        await db.deleteRow(DB_ID, COL_CONVS, convId);
      } catch (e) {
        error(`deleteConversation ${convId} failed: ${e?.message}`);
        return res.json({ error: 'Internal server error' }, 500);
      }

      log(`deleteConversation: ${convId} in ${orgId} deleted by ${callerId}`);
      return res.json({ ok: true });
    }

    // ── rejectChild ──────────────────────────────────────────────────────────
    // Guardian (oder Admin/Mod) lehnt eine ausstehende Kind-Einladung ab →
    // pending Member-Doc des Kindes löschen. Der Member-Doc gehört per ACL dem
    // Kind; ohne Collection-Level-delete braucht der Guardian diesen Weg.
    case 'rejectChild': {
      if (!targetUid) return res.json({ error: 'targetUid required' }, 400);
      const memberId = `${orgId}_${targetUid}`;
      let memberDoc;
      try {
        memberDoc = await db.getRow(DB_ID, COL_MEMBERS, memberId);
      } catch (_) {
        return res.json({ ok: true, alreadyGone: true });
      }
      const isGuardian = (memberDoc.guardianUids ?? []).includes(callerId);
      if (!isGuardian && !isAdminOrMod) return res.json({ error: 'Forbidden' }, 403);
      if (memberDoc.status !== 'pending') {
        return res.json({ error: 'Member is not pending' }, 400);
      }
      await db.deleteRow(DB_ID, COL_MEMBERS, memberId);
      log(`rejectChild: ${targetUid} rejected in ${orgId} by ${callerId}`);
      return res.json({ ok: true });
    }

    default:
      return res.json({ error: `Unknown action: ${action}` }, 400);
  }
};

// ── Hilfsfunktionen ────────────────────────────────────────────────────────────

// ── inviteByEmail / inviteByUid ───────────────────────────────────────────────

/**
 * Mitglied direkt anlegen (Ziel ist registriert). Gibt [body, status] zurück.
 * memberData vom Client wird NICHT übernommen (sonst könnte ein Moderator
 * jemanden direkt als Admin anlegen) — nur role/guardianUids als Wunsch, der
 * Rest kommt aus dem users-Doc des Ziels.
 */
async function addMemberCore(db, { teams, orgId, targetUid, requested, isAdmin, log, error }) {
  if (!targetUid) return [{ error: 'targetUid required' }, 400];
  const memberId = `${orgId}_${targetUid}`;

  // Bereits Mitglied?
  try {
    await db.getRow(DB_ID, COL_MEMBERS, memberId);
    return [{ error: 'already_member' }, 409];
  } catch (e) {
    if ((e?.code ?? 0) !== 404) {
      error(`addMember getRow error: ${e?.message}`);
      return [{ error: 'Internal server error' }, 500];
    }
  }

  let targetUser;
  try {
    targetUser = await db.getRow(DB_ID, COL_USERS, targetUid);
  } catch (_) {
    return [{ error: 'User not found' }, 404];
  }

  let role = requested.role ?? 'member';
  if (!['admin', 'moderator', 'member', 'child'].includes(role)) {
    return [{ error: 'Invalid role' }, 400];
  }
  if (role === 'admin') return [{ error: 'Use transferAdmin' }, 400];
  if (!isAdmin && role === 'moderator') {
    return [{ error: 'Only admin can grant admin/moderator role' }, 403];
  }
  if (targetUser.isChild && role !== 'child') {
    return [{ error: 'child_account_role_locked' }, 400];
  }
  const childBlock = await adultChildRoleBlock(db, orgId, targetUid, targetUser, role, isAdmin);
  if (childBlock) return childBlock;
  const isChild = role === 'child';

  let guardianUids = [];
  if (isChild) {
    const check = await validGuardians(db, orgId, requested.guardianUids);
    if (check.error) return [{ error: check.error }, 400];
    guardianUids = check.guardianUids;
  }

  const memberData = {
    orgId,
    uid: targetUid,
    // Nie die volle E-Mail als Namen (Release-Review 254).
    displayName: targetUser.displayName || String(targetUser.email ?? '').split('@')[0] || 'Mitglied',
    // Email nur für Nicht-Kinder (DSGVO) und nur ohne hideEmail (Review 224).
    email: isChild || targetUser.hideEmail ? '' : (targetUser.email ?? ''),
    ...(targetUser.photoUrl ? { photoUrl: targetUser.photoUrl } : {}),
    role,
    joinedAt: new Date().toISOString(),
    guardianUids,
    status: isChild ? 'pending' : 'active',
    childAlertInterval: 'hourly',
    notificationsEnabled: true,
    messageAlertInterval: 'always',
    hideEmail: targetUser.hideEmail ?? false,
    lastChildAlertAtJson: '{}',
  };

  try {
    // Nur lesbar — Member-Docs schreiben ausschließlich Server-Functions
    // (Selbst-Eskalation über `role`, siehe self-service).
    await db.createRow(DB_ID, COL_MEMBERS, memberId, memberData,
      memberDocPerms(orgId, targetUid, guardianUids));
  } catch (e) {
    if ((e?.code ?? 0) === 409) return [{ error: 'already_member' }, 409];
    error(`addMember createRow error: ${e?.message}`);
    return [{ error: 'Internal server error' }, 500];
  }

  if (!isChild) {
    // Sofort ins Org-Team (Leserecht auf Org, Mitglieder, Pinnwand).
    await addToOrgTeam(teams, orgId, targetUid, error);
    // org.memberUids aktualisieren
    const orgDoc = await db.getRow(DB_ID, COL_ORGS, orgId);
    const memberUids = [...(orgDoc.memberUids ?? [])];
    if (!memberUids.includes(targetUid)) {
      memberUids.push(targetUid);
      await db.updateRow(DB_ID, COL_ORGS, orgId, { memberUids });
    }
    // membershipsJson aktualisieren
    await addMembership(db, targetUid, orgId, role, log);
  }

  return [{ ok: true, role, targetName: memberData.displayName }, 200];
}

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

/**
 * Einladen per E-Mail (Admin/Mod). Ergebnis `result`:
 *  - 'invited'          : nicht registriert → invitations-Doc (on-new-invitation mailt)
 *  - 'consentRequested' : registriert mit verifizierten Eltern → org_invite_consents-Doc
 *  - 'added'            : registriert → Member-Doc direkt
 * Der Client erfährt vom Ziel nur, was er bisher auch sah (Ergebnis + Name bei
 * 'added'); E-Mail-Lookup und users-Doc bleiben serverseitig.
 */
async function inviteByEmail(db, { teams, orgId, callerId, callerMember, payload, isAdmin, log, error }) {
  const email = String(payload.email ?? '').toLowerCase().trim();
  if (email.length > 254 || !EMAIL_RE.test(email)) return [{ error: 'invalid_email' }, 400];

  const prep = await prepareInvite(db, orgId, payload, isAdmin);
  if (prep.fail) return prep.fail;
  const { role, org } = prep;
  const inviterName = callerMember?.displayName ?? '';
  const now = new Date();

  const { rows: found } = await db.listRows(DB_ID, COL_USERS, [
    Query.equal('email', email),
    Query.limit(1),
  ]);
  const target = found[0];

  // ── Noch nicht registriert → Einladung ────────────────────────────────────
  if (!target) {
    let guardianUids = [];
    if (role === 'child') {
      const check = await validGuardians(db, orgId, payload.guardianUids);
      if (check.error) return [{ error: check.error }, 400];
      guardianUids = check.guardianUids;
    }
    const { rows: pending } = await db.listRows(DB_ID, COL_INVITATIONS, [
      Query.equal('email', email),
      Query.equal('orgId', orgId),
      Query.equal('status', 'pending'),
      Query.limit(1),
    ]);
    if (pending.length > 0) return [{ error: 'invitation_exists' }, 409];

    await db.createRow(DB_ID, COL_INVITATIONS, ID.unique(), {
      email,
      orgId,
      orgName: org.name ?? '',
      role,
      guardianUids,
      inviterName,
      invitedByUid: callerId,
      status: 'pending',
      createdAt: now.toISOString(),
    }, [
      // Einladender: lesen, zurückziehen (status cancelled), löschen. Rolle
      // und E-Mail prüft process-my-invitations trotzdem neu (Release-Review
      // 182, H1). Guardians lesen die Einladung (Liste „ausstehende
      // Kind-Einladungen“) — nicht über Collection-Rechte.
      Permission.read(Role.user(callerId)),
      Permission.update(Role.user(callerId)),
      Permission.delete(Role.user(callerId)),
      ...guardianUids.filter((g) => g !== callerId).map((g) => Permission.read(Role.user(g))),
    ]);
    log(`inviteByEmail: invitation for org ${orgId} by ${callerId}`);
    return [{ ok: true, result: 'invited' }, 200];
  }

  return inviteRegistered(db, { teams, orgId, org, callerId, inviterName, target, role, payload, isAdmin, now, log, error });
}

/**
 * Einladen aus dem Adressbuch per uid (Admin/Mod). Gleiche Ergebnisse wie
 * inviteByEmail bei registrierten Konten ('consentRequested' | 'added'). Das
 * Ziel muss ein Kontakt sein, den der Einladende sehen darf (isVisibleContact);
 * eine unbekannte uid und ein fremdes Konto geben dieselbe Antwort, damit sich
 * nicht prüfen lässt, ob eine uid existiert.
 */
async function inviteByUid(db, { teams, orgId, callerId, callerMember, targetUid, payload, isAdmin, log, error }) {
  if (typeof targetUid !== 'string' || !targetUid) return [{ error: 'targetUid required' }, 400];

  const prep = await prepareInvite(db, orgId, payload, isAdmin);
  if (prep.fail) return prep.fail;
  const { role, org } = prep;

  let target = null;
  try {
    target = await db.getRow(DB_ID, COL_USERS, targetUid);
  } catch (e) {
    if ((e?.code ?? 0) !== 404) throw e;
  }
  if (!target || targetUid === callerId || !(await isVisibleContact(db, callerId, target))) {
    return [{ error: 'not_a_contact' }, 403];
  }

  return inviteRegistered(db, {
    teams, orgId, org, callerId, inviterName: callerMember?.displayName ?? '',
    target, role, payload, isAdmin, now: new Date(), log, error,
  });
}

/** Rolle prüfen und Org laden — gemeinsam für inviteByEmail/inviteByUid. */
async function prepareInvite(db, orgId, payload, isAdmin) {
  const role = payload.role ?? 'member';
  if (!['moderator', 'member', 'child'].includes(role)) return { fail: [{ error: 'Invalid role' }, 400] };
  if (!isAdmin && role === 'moderator') {
    return { fail: [{ error: 'Only admin can grant admin/moderator role' }, 403] };
  }
  try {
    return { role, org: await db.getRow(DB_ID, COL_ORGS, orgId) };
  } catch (_) {
    return { fail: [{ error: 'Organization not found' }, 404] };
  }
}

/**
 * Darf der Aufrufer dieses Konto sehen? Wie das Adressbuch der App: Mitglied
 * einer Org, in der beide aktiv sind (Member-Docs sind für aktive Mitglieder
 * lesbar), oder gegenseitig verifizierte Eltern/Kind-Verknüpfung (wie
 * self-service/listRelatives — einseitige Einträge zählen nicht).
 */
async function isVisibleContact(db, callerId, target) {
  const caller = await db.getRow(DB_ID, COL_USERS, callerId).catch(() => null);
  const parentOf = (p, c) =>
    (p?.verifiedChildUids ?? []).includes(c.$id) && (c?.verifiedParentUids ?? []).includes(p.$id);
  if (caller && (parentOf(caller, target) || parentOf(target, caller))) return true;

  const activeOrgIds = async (uid) => {
    const ids = [];
    let cursor = null;
    for (;;) {
      const { rows: documents } = await db.listRows(DB_ID, COL_MEMBERS, [
        Query.equal('uid', uid),
        Query.limit(100),
        ...(cursor ? [Query.cursorAfter(cursor)] : []),
      ]);
      for (const m of documents) {
        if (m.uid === uid && (m.status ?? 'active') === 'active') ids.push(m.orgId);
      }
      if (documents.length < 100) return ids;
      cursor = documents[documents.length - 1].$id;
    }
  };
  const mine = new Set(await activeOrgIds(callerId));
  if (mine.size === 0) return false;
  return (await activeOrgIds(target.$id)).some((o) => mine.has(o));
}

/**
 * Registriertes Konto einladen: Eltern-Zustimmung (verifizierte Eltern) oder
 * direkt als Mitglied anlegen. Gemeinsamer Teil von inviteByEmail/inviteByUid.
 */
async function inviteRegistered(db, { teams, orgId, org, callerId, inviterName, target, role, payload, isAdmin, now, log, error }) {
  const targetUid = target.$id;
  if (target.isChild && role !== 'child') return [{ error: 'child_account_role_locked' }, 400];
  const childBlock = await adultChildRoleBlock(db, orgId, targetUid, target, role, isAdmin);
  if (childBlock) return childBlock;

  try {
    await db.getRow(DB_ID, COL_MEMBERS, `${orgId}_${targetUid}`);
    return [{ error: 'already_member' }, 409];
  } catch (e) {
    if ((e?.code ?? 0) !== 404) throw e;
  }

  let guardianUids = [];
  if (role === 'child') {
    const check = await validGuardians(db, orgId, payload.guardianUids);
    if (check.error) return [{ error: check.error }, 400];
    guardianUids = check.guardianUids;
  }

  // Verifizierte Eltern → deren Zustimmung einholen (on-child-org-invite
  // benachrichtigt, on-parent-consent legt das Mitglied an).
  const parentUids = (target.verifiedParentUids ?? []).filter((u) => typeof u === 'string' && u);
  if (parentUids.length > 0) {
    const { rows: open } = await db.listRows(DB_ID, COL_CONSENTS, [
      Query.equal('childUid', targetUid),
      Query.equal('orgId', orgId),
      Query.equal('status', 'pending'),
      Query.limit(1),
    ]).catch(() => ({ rows: [] }));
    if (open.length > 0) return [{ error: 'consent_pending' }, 409];

    const consentData = {
      childUid: targetUid,
      childName: target.displayName ?? '',
      orgId,
      orgName: org.name ?? '',
      invitedByUid: callerId,
      invitedByName: inviterName,
      proposedGuardianUids: guardianUids,
      parentUids,
      status: 'pending',
      createdAt: now.toISOString(),
      expiresAt: new Date(now.getTime() + 7 * 24 * 3600 * 1000).toISOString(),
    };
    // Eltern dürfen das Doc ändern (Status) — Appwrite kennt keine
    // Feld-Rechte. Die Signatur bindet alle übrigen Felder; on-parent-consent
    // prüft sie (Release-Review 224, K-B).
    consentData.sig = consentSignature(consentData);
    await db.createRow(DB_ID, COL_CONSENTS, ID.unique(), consentData, [
      // Einladender: lesen + zurückziehen, aber KEIN update — sonst könnte er
      // `status: approved` selbst setzen (Release-Review 182, K2).
      Permission.read(Role.user(callerId)),
      Permission.delete(Role.user(callerId)),
      // Eltern stimmen direkt am Doc zu bzw. legen ein Veto ein
      ...parentUids.flatMap((u) => [Permission.read(Role.user(u)), Permission.update(Role.user(u))]),
    ]);
    log(`invite: consent for ${targetUid} in org ${orgId}`);
    return [{ ok: true, result: 'consentRequested' }, 200];
  }

  const [result, status] = await addMemberCore(db, {
    teams,
    orgId, targetUid, requested: { role, guardianUids }, isAdmin, log, error,
  });
  if (status !== 200) return [result, status];
  return [{ ...result, result: 'added', targetUid }, 200];
}

// Guardians eines Kindes: mindestens einer, alle aktive Nicht-Kind-Mitglieder
// der Org (sonst könnte man beliebige Konten zu Mitlesern eines Kindes machen).
// Member-Doc lesbar für die aktiven Mitglieder der Org (Team org_<orgId>), das
// Mitglied selbst (auch solange es aussteht) und seine Guardians.
/**
 * Grund, warum ein Erwachsenen-Konto nicht die Rolle `child` bekommen darf,
 * oder null. Gleiche Sperren wie bei Eltern-Anfragen (assertCanBecomeChild in
 * self-service): eigene Kinder, aktive Admin/Mod-Rolle in irgendeiner Org;
 * zusätzlich Guardian eines Kindes in dieser Org.
 */
/**
 * Ein Erwachsenen-Konto beim Einladen/Hinzufügen gleich als `child` anlegen:
 * gleiche Regeln wie `updateRole` — nur der Admin, und nie bei eigenen
 * Kindern, Guardian-Rolle in der Org oder aktiver Admin/Mod-Rolle irgendwo
 * (Release-Review 338; sonst liest der Einladende als Guardian alle Chats
 * eines Erwachsenen mit). Liefert [body, status] oder null.
 */
async function adultChildRoleBlock(db, orgId, uid, user, role, isAdmin) {
  if (role !== 'child' || user?.isChild) return null;
  if (!isAdmin) return [{ error: 'Only admin can set child role for adult accounts' }, 403];
  const blocked = await childRoleBlocker(db, orgId, uid, user);
  return blocked ? [{ error: 'child_role_blocked', reason: blocked }, 400] : null;
}

async function childRoleBlocker(db, orgId, uid, user) {
  if ((user?.verifiedChildUids ?? []).length > 0) return 'has_children';
  const { rows: sup } = await db.listRows(DB_ID, COL_MEMBERS, [
    Query.equal('uid', uid),
    Query.equal('role', ['admin', 'moderator']),
    Query.limit(25),
  ]);
  if (sup.some((m) => (m.status ?? 'active') === 'active')) return 'is_supervisor';
  const { rows: wards } = await db.listRows(DB_ID, COL_MEMBERS, [
    Query.equal('orgId', orgId),
    Query.contains('guardianUids', [uid]),
    Query.limit(1),
  ]);
  if (wards.length > 0) return 'is_guardian';
  return null;
}

/**
 * Nach Entfernen/Verlassen: `uid` aus allen Chat-Teams der Org nehmen und als
 * Guardian bei allen Kindern der Org austragen (Release-Review 224, H-1).
 * participantUids bleiben stehen (Chat-Verlauf/Titel der anderen), aber die
 * sync-Functions nehmen nur noch aktive Mitglieder ins Team auf.
 * Fehler werden geloggt, nicht geworfen — das Entfernen selbst ist erfolgt.
 */
async function detachFromOrg(db, teams, orgId, uid, log, error) {
  // 1. Guardian-Einträge bei Kindern entfernen (members.update →
  //    sync-supervisor-team korrigiert die Member-ACL, on-member-guardians-
  //    changed die guardianUids der Chats).
  try {
    let cursor = null;
    do {
      const q = [Query.equal('orgId', orgId), Query.contains('guardianUids', [uid]), Query.limit(100)];
      if (cursor) q.push(Query.cursorAfter(cursor));
      const page = await db.listRows(DB_ID, COL_MEMBERS, q);
      for (const m of page.rows) {
        await db.updateRow(DB_ID, COL_MEMBERS, m.$id, {
          guardianUids: (m.guardianUids ?? []).filter((g) => g !== uid),
        });
      }
      cursor = page.rows.length === 100 ? page.rows.at(-1).$id : null;
    } while (cursor);
  } catch (e) {
    error(`detachFromOrg ${orgId}/${uid}: guardians: ${e.message}`);
  }

  // 2. Aus allen Chat-Teams der Org nehmen (Teilnehmer oder Guardian).
  let removed = 0;
  for (const field of ['participantUids', 'guardianUids']) {
    try {
      let cursor = null;
      do {
        const q = [Query.equal('orgId', orgId), Query.contains(field, [uid]), Query.limit(100)];
        if (cursor) q.push(Query.cursorAfter(cursor));
        const page = await db.listRows(DB_ID, COL_CONVS, q);
        for (const conv of page.rows) {
          try {
            const { memberships } = await teams.listMemberships(conv.$id, [
              Query.equal('userId', uid), Query.limit(10),
            ]);
            for (const m of memberships.filter((x) => x.userId === uid)) {
              await teams.deleteMembership(conv.$id, m.$id);
              removed++;
            }
          } catch (e) {
            if (e.code !== 404) error(`detachFromOrg: team ${conv.$id}: ${e.message}`);
          }
        }
        cursor = page.rows.length === 100 ? page.rows.at(-1).$id : null;
      } while (cursor);
    } catch (e) {
      error(`detachFromOrg ${orgId}/${uid}: ${field}: ${e.message}`);
    }
  }
  log(`detachFromOrg: ${uid} removed from ${removed} chat team(s) in ${orgId}`);
}

/**
 * HMAC über alle Felder einer Eltern-Zustimmung, die Eltern nicht ändern
 * dürfen (identisch in on-parent-consent). Schlüssel: CONSENT_SIGNING_KEY,
 * sonst der Function-API-Key (beide Functions haben ihn).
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
  return require('node:crypto').createHmac('sha256', key).update(payload).digest('hex');
}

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

async function addToOrgTeam(teams, orgId, uid, error) {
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
    error(`addToOrgTeam ${teamId}/${uid}: ${e?.message}`);
  }
}

async function writeAudit(db, orgId, actor, action, details, error) {
  let detailsJson = '{}';
  try { detailsJson = JSON.stringify(details ?? {}); } catch (_) { /* leer */ }
  if (detailsJson.length > 4096) detailsJson = '{}';
  try {
    await db.createRow(DB_ID, COL_AUDIT, ID.unique(), {
      orgId,
      actorUid: actor.uid,
      actorName: (actor.displayName ?? '').slice(0, 100) || actor.uid,
      action,
      detailsJson,
      timestamp: new Date().toISOString(),
    }, [Permission.read(Role.team(`sup_${orgId}`))]);
  } catch (e) {
    error(`audit ${action} for ${orgId} failed: ${e?.message}`);
  }
}

async function validGuardians(db, orgId, raw) {
  const guardianUids = [...new Set((Array.isArray(raw) ? raw : [])
    .filter((u) => typeof u === 'string' && u.length > 0))];
  if (guardianUids.length === 0) return { error: 'guardian_required' };
  const docs = await Promise.all(guardianUids.map((u) =>
    db.getRow(DB_ID, COL_MEMBERS, `${orgId}_${u}`).catch(() => null)));
  const bad = guardianUids.filter((u, i) => {
    const d = docs[i];
    return !d || d.uid !== u || d.role === 'child' || (d.status ?? 'active') !== 'active';
  });
  if (bad.length > 0) return { error: `invalid_guardians: ${bad.join(',')}` };
  return { guardianUids };
}

async function addMembership(db, uid, orgId, role, log) {
  try {
    const userDoc = await db.getRow(DB_ID, COL_USERS, uid);
    const memberships = parseMembershipsJson(userDoc.membershipsJson);
    if (!memberships.some(m => m.orgId === orgId)) {
      memberships.push({ orgId, role });
      await db.updateRow(DB_ID, COL_USERS, uid, {
        membershipsJson: JSON.stringify(memberships),
      });
    }
  } catch (e) {
    if (log) log(`addMembership(${uid}, ${orgId}, ${role}) failed: ${e?.message}`);
  }
}

async function removeMembership(db, uid, orgId, role, log) {
  try {
    const userDoc = await db.getRow(DB_ID, COL_USERS, uid);
    const memberships = parseMembershipsJson(userDoc.membershipsJson);
    const updated = memberships.filter(m => !(m.orgId === orgId && m.role === role));
    await db.updateRow(DB_ID, COL_USERS, uid, {
      membershipsJson: JSON.stringify(updated),
    });
  } catch (e) {
    if (log) log(`removeMembership(${uid}, ${orgId}, ${role}) failed: ${e?.message}`);
  }
}

function parseMembershipsJson(raw) {
  if (!raw) return [];
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch (_) {
    return [];
  }
}

async function deleteBatch(db, col, queries) {
  while (true) {
    const { rows: documents } = await db.listRows(DB_ID, col, [...queries, Query.limit(100)]);
    if (documents.length === 0) break;
    await Promise.all(documents.map(d => db.deleteRow(DB_ID, col, d.$id)));
    if (documents.length < 100) break;
  }
}

// Wie deleteBatch, löscht zusätzlich alle Storage-Dateien (Bilder, Audio,
// Dateianhänge) die in den Message-Dokumenten referenziert sind.
async function deleteMessageBatch(db, storage, queries) {
  while (true) {
    const { rows: documents } = await db.listRows(DB_ID, COL_MESSAGES, [...queries, Query.limit(100)]);
    if (documents.length === 0) break;
    await Promise.all(documents.map(async (msg) => {
      await deleteMessageFiles(storage, msg);
      await db.deleteRow(DB_ID, COL_MESSAGES, msg.$id);
    }));
    if (documents.length < 100) break;
  }
}

// Löscht die Storage-Dateien einer Nachricht — aber nur solche, die der Autor
// der Nachricht selbst hochgeladen hat. Die URLs in einer Nachricht sind
// Client-Daten: ohne diese Prüfung könnte jemand die Datei-ID einer fremden
// Datei in eine eigene Nachricht schreiben und sie mit API-Key löschen lassen.
// Der Autor wird aus der Dokument-ACL gelesen (ein Client kann dort nur seine
// eigene `user:`-Rolle setzen), nicht aus dem frei beschreibbaren `senderUid`.
// Uploads tragen `delete("user:<uploader>")` (siehe chat_service.dart).
async function deleteMessageFiles(storage, msg) {
  const authorPerms = (msg.$permissions ?? [])
    .map((p) => p.match(/^(?:update|delete)\("user:([^"/]+)/)?.[1])
    .filter(Boolean)
    .map((uid) => `delete("user:${uid}")`);
  if (authorPerms.length === 0) return;
  const fileIds = [...new Set(
    [msg.imageUrl, ...(msg.imageUrls ?? []), msg.audioUrl, msg.fileUrl]
      .filter(Boolean)
      .map(extractStorageFileId)
      .filter(Boolean),
  )];
  // Fehler ignorieren — Datei kann bereits weg sein oder nie existiert haben.
  await Promise.allSettled(fileIds.map(async (id) => {
    const file = await storage.getFile(BUCKET_MEDIA, id);
    if (!file.$permissions.some((p) => authorPerms.includes(p))) return;
    await storage.deleteFile(BUCKET_MEDIA, id);
  }));
}

// Extrahiert die Appwrite-File-ID aus einer Storage-View-URL.
// Format: .../storage/buckets/<bucketId>/files/<fileId>/view?...
function extractStorageFileId(url) {
  const m = url && url.match(/\/files\/([^/?]+)\/view/);
  return m ? m[1] : null;
}
