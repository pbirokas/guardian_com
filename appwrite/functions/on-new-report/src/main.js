const { Client, Databases, Query, Permission, Role } = require('node-appwrite');
const { sendToUsers } = require('./fcm');

const DB_ID = 'guardian';
const COL_MEMBERS = 'members';
const COL_ORGANIZATIONS = 'organizations';
const COL_REPORTS = 'reports';
const COL_MESSAGES = 'chat_messages';
const COL_CONVERSATIONS = 'conversations';

module.exports = async ({ req, res, log, error }) => {
  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const db = new Databases(client);

  const report = req.body;
  if (!report || !report.$id) {
    error('No document in payload');
    return res.empty();
  }

  const event = req.headers['x-appwrite-event'] || '';

  // Update-Event (z. B. „als geprüft markiert"): nur den Zähler neu berechnen.
  // Der Client darf das Org-Dokument nicht mehr selbst schreiben (keine
  // Collection-Level-Update-Rechte). Recount statt ±1 → idempotent, heilt Drift.
  // Unsere eigene ACL-/Feld-Änderung unten löst ebenfalls ein Update-Event aus —
  // harmlos, da nur der Zähler (Org-Doc) geschrieben wird, nie der Report.
  if (event.endsWith('.update')) {
    if (report.orgId) await recountPendingReports(db, report.orgId, log, error);
    return res.empty();
  }

  // ── Meldung gegen Live-Daten prüfen (Release-Review 182) ─────────────────
  // Alle Felder stammen vom Client: orgId/convId/Empfänger/Text könnten frei
  // gewählt sein (Push-Spam an fremde Aufsicht, gefälschter Text). Daher:
  // Melder = einziger `user:`-Eintrag der Client-ACL; Nachricht → Conversation
  // → Org müssen zusammenpassen; der Melder muss den Chat lesen dürfen.
  const verdict = await vetReport(db, report);
  if (verdict.reject) {
    error(`Report ${report.$id} rejected: ${verdict.reject} — deleted`);
    try { await db.deleteDocument(DB_ID, COL_REPORTS, report.$id); } catch (_) { /* egal */ }
    return res.empty();
  }
  const { orgId, convId, senderName, messageText } = verdict;

  // Aufsicht = aktive Admins + Moderatoren laut Member-Docs (nie orgAdminUid
  // aus dem Report).
  const membersResult = await db.listDocuments(DB_ID, COL_MEMBERS, [
    Query.equal('orgId', orgId),
    Query.equal('role', ['admin', 'moderator']),
    Query.limit(200),
  ]);
  const alertUids = [...new Set(membersResult.documents
    .filter((d) => (d.status ?? 'active') === 'active')
    .map((d) => d.uid)
    .filter(Boolean))];

  // Gespeicherte Felder durch die echten Werte ersetzen (Anzeige im Meldungs-Tab).
  try {
    await db.updateDocument(DB_ID, COL_REPORTS, report.$id, {
      orgId, convId, messageText, messageSenderName: senderName,
    });
  } catch (e) {
    error(`Report ${report.$id}: Felder konnten nicht gesetzt werden: ${e.message}`);
  }

  // Report-ACL auf die Aufsicht (Admin + Moderatoren) beschränken. Der Melder
  // kann diese Rollen selbst nicht setzen (Appwrite: Client darf nur eigene
  // Rollen granten), daher überschreiben wir die client-gesetzte ACL hier
  // serverseitig. Zusätzlich darf der Melder seine eigene Meldung lesen.
  // Team `sup_<orgId>` (aktive Admins + Mods, gepflegt von sync-supervisor-team)
  // statt einer Momentaufnahme einzelner uids: abgesetzte Moderatoren verlieren
  // den Zugriff, neue bekommen ihn (Release-Review 224).
  const perms = reportPerms(orgId, report.reportedByUid);
  try {
    await db.updateDocument(DB_ID, COL_REPORTS, report.$id, {}, perms);
    log(`Report ${report.$id}: ACL auf team(sup_${orgId}) gesetzt`);
  } catch (e) {
    error(`Report ${report.$id}: ACL konnte nicht gesetzt werden: ${e.message}`);
  }

  // Push ohne Nachrichtentext (wie alle Pushes: kein Inhalt an Google/FCM).
  await sendToUsers(
    db,
    alertUids,
    '🚩 Nachricht gemeldet',
    `Eine Nachricht von ${senderName || 'Unbekannt'} wurde gemeldet.`,
    { convId: convId ?? '', reportId: report.$id },
    log,
    error,
  );

  log(`on-new-report: sent to ${alertUids.length} recipient(s) for report ${report.$id}`);

  // pendingReportsCount auf der Org neu berechnen → Badge aktualisiert sich per Org-Realtime.
  await recountPendingReports(db, orgId, log, error);

  return res.empty();
};

async function recountPendingReports(db, orgId, log, error) {
  try {
    const pending = await db.listDocuments(DB_ID, COL_REPORTS, [
      Query.equal('orgId', orgId),
      Query.equal('status', 'pending'),
      Query.limit(1),
    ]);
    const count = pending.total ?? 0;
    const org = await db.getDocument(DB_ID, COL_ORGANIZATIONS, orgId);
    if ((org.pendingReportsCount ?? 0) === count) return;
    await db.updateDocument(DB_ID, COL_ORGANIZATIONS, orgId, { pendingReportsCount: count });
    log(`Org ${orgId}: pendingReportsCount = ${count}`);
  } catch (e) {
    error(`Failed to recount pendingReportsCount: ${e.message}`);
  }
}

function reportPerms(orgId, reporterUid) {
  const perms = [
    Permission.read(Role.team(`sup_${orgId}`)),
    Permission.update(Role.team(`sup_${orgId}`)),
  ];
  if (reporterUid) perms.push(Permission.read(Role.user(reporterUid)));
  return perms;
}

function aclUsers(perms) {
  const uids = new Set();
  for (const p of perms ?? []) {
    const m = /^\w+\("user:([^"/]+)"\)$/.exec(p);
    if (m) uids.add(m[1]);
  }
  return [...uids];
}

async function vetReport(db, report) {
  const reporters = aclUsers(report.$permissions);
  if (reporters.length !== 1 || reporters[0] !== report.reportedByUid) {
    return { reject: `acl ${reporters.join(',') || '-'} != reportedByUid ${report.reportedByUid || '-'}` };
  }
  const reporter = reporters[0];
  if (!report.msgId) return { reject: 'no msgId' };
  const msg = await db.getDocument(DB_ID, COL_MESSAGES, report.msgId).catch(() => null);
  if (!msg) return { reject: `message ${report.msgId} not found` };
  const conv = await db.getDocument(DB_ID, COL_CONVERSATIONS, msg.convId).catch(() => null);
  if (!conv) return { reject: `conversation ${msg.convId} not found` };
  if (report.convId && report.convId !== conv.$id) return { reject: 'convId mismatch' };
  if (report.orgId && report.orgId !== conv.orgId) return { reject: 'orgId mismatch' };

  // Darf der Melder den Chat lesen? Teilnehmer, Guardian oder aktive Aufsicht.
  const inConv = (conv.participantUids ?? []).includes(reporter) || (conv.guardianUids ?? []).includes(reporter);
  if (!inConv) {
    const m = await db.getDocument(DB_ID, COL_MEMBERS, `${conv.orgId}_${reporter}`).catch(() => null);
    const sup = m && m.uid === reporter && (m.status ?? 'active') === 'active'
      && (m.role === 'admin' || m.role === 'moderator');
    if (!sup) return { reject: `reporter ${reporter} cannot read conversation ${conv.$id}` };
  }

  const sender = await db.getDocument(DB_ID, COL_MEMBERS, `${conv.orgId}_${msg.senderUid}`).catch(() => null);
  return {
    orgId: conv.orgId,
    convId: conv.$id,
    senderName: sender?.displayName ?? msg.senderName ?? '',
    messageText: String(msg.text ?? '').substring(0, 2000),
  };
}
