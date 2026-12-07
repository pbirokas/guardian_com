const { Client, Databases, Query } = require('node-appwrite');
const { sendToUsers } = require('./fcm');

const DB_ID = 'guardian';
const COL_USERS = 'users';
const COL_MEMBERS = 'members';

module.exports = async ({ req, res, log, error }) => {
  const endpoint = process.env.APPWRITE_ENDPOINT;
  const client = new Client()
    .setEndpoint(endpoint)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const db = new Databases(client);

  const claimRequest = req.body;
  if (!claimRequest || !claimRequest.$id) {
    error('No document in payload');
    return res.empty();
  }

  // Nur bei status=confirmed verarbeiten
  if (claimRequest.status !== 'confirmed') {
    log(`Status is "${claimRequest.status}", skipping`);
    return res.empty();
  }
  // Schon einmal verarbeitet → nie erneut verknüpfen (Release-Review 224).
  if (claimRequest.linkedAt) {
    log(`Claim ${claimRequest.$id} already processed (linkedAt), skipping`);
    return res.empty();
  }

  const parentUid = claimRequest.fromUid;
  const childUid = claimRequest.toUid;

  if (!parentUid || !childUid) {
    error('Missing fromUid or toUid');
    return res.empty();
  }

  // Bestätigt haben darf nur das Kind. Nachweis über die ACL, die
  // on-claim-request gesetzt hat: der Anfragende hat `delete`, aber KEIN
  // `update` (kann den Status also nicht selbst setzen). Trägt das Doc noch
  // die Default-ACL des Erstellers (update für den Anfragenden), stammt die
  // Bestätigung womöglich von ihm selbst → ignorieren.
  // Seit Release-Review 224 (K-A) hat NIEMAND update auf Claims — den Status
  // setzt nur self-service/respondClaim (API-Key). Jede `update("user:…")`-
  // Rolle heißt: ein Client hätte toUid/status umschreiben können → ignorieren.
  // Außerdem muss das Ziel in der Server-ACL stehen (read user(toUid)).
  const perms = claimRequest.$permissions ?? [];
  if (!perms.includes(`delete("user:${parentUid}")`) ||
      !perms.includes(`read("user:${childUid}")`) ||
      perms.some((p) => /^update\("user:/.test(p))) {
    error(`Claim ${claimRequest.$id}: ACL not hardened (client could have rewritten it) → ignored`);
    return res.empty();
  }
  if (parentUid === childUid) {
    error(`Claim ${claimRequest.$id}: fromUid == toUid → ignored`);
    return res.empty();
  }
  if (claimRequest.expiresAt && new Date(claimRequest.expiresAt) < new Date()) {
    log(`Claim ${claimRequest.$id} expired, skipping`);
    return res.empty();
  }

  // Sperren aus self-service/respondClaim hier erneut prüfen (Verteidigung in
  // der Tiefe): Anfragender ist kein Kind; Ziel hat keine eigenen Kinder und
  // ist nirgends aktiv Admin/Moderator.
  const parentUser = await db.getDocument(DB_ID, COL_USERS, parentUid).catch(() => null);
  if (!parentUser || parentUser.isChild === true) {
    error(`Claim ${claimRequest.$id}: requester ${parentUid} missing or a child → ignored`);
    return res.empty();
  }
  const targetUser = await db.getDocument(DB_ID, COL_USERS, childUid).catch(() => null);
  if (targetUser && (targetUser.verifiedChildUids ?? []).length > 0) {
    error(`Claim ${claimRequest.$id}: target ${childUid} is a parent → ignored`);
    return res.empty();
  }
  const { documents: supRoles } = await db.listDocuments(DB_ID, COL_MEMBERS, [
    Query.equal('uid', childUid),
    Query.equal('role', ['admin', 'moderator']),
    Query.limit(5),
  ]);
  if (supRoles.some((m) => (m.status ?? 'active') === 'active')) {
    error(`Claim ${claimRequest.$id}: target ${childUid} is admin/moderator → ignored`);
    return res.empty();
  }

  // Idempotenz-Check: falls Verknüpfung bereits besteht, überspringen
  let childUser;
  try {
    childUser = await db.getDocument(DB_ID, COL_USERS, childUid);
  } catch (e) {
    error(`Child user ${childUid} not found: ${e.message}`);
    return res.empty();
  }

  if ((childUser.verifiedParentUids ?? []).includes(parentUid)) {
    log(`Link already exists for ${parentUid} → ${childUid}, skipping`);
    await db.updateDocument(DB_ID, 'claim_requests', claimRequest.$id, { linkedAt: new Date().toISOString() })
      .catch((e) => error(`Claim ${claimRequest.$id}: linkedAt not set: ${e.message}`));
    return res.empty();
  }

  log(`Processing claim: parent=${parentUid} child=${childUid}`);

  // 1. Gegenseitige Verknüpfung setzen + isChild=true
  await db.updateDocument(DB_ID, COL_USERS, childUid, {
    verifiedParentUids: [...(childUser.verifiedParentUids ?? []), parentUid],
    isChild: true,
  });

  try {
    const parentUser = await db.getDocument(DB_ID, COL_USERS, parentUid);
    if (!(parentUser.verifiedChildUids ?? []).includes(childUid)) {
      await db.updateDocument(DB_ID, COL_USERS, parentUid, {
        verifiedChildUids: [...(parentUser.verifiedChildUids ?? []), childUid],
      });
    }
  } catch (e) {
    error(`Failed to update parent ${parentUid}: ${e.message}`);
  }

  // 2. Alle Org-Memberships des Kindes auf role=child downgraden
  const membershipsRaw = childUser.membershipsJson
    ? JSON.parse(childUser.membershipsJson)
    : [];

  const updatedMemberships = membershipsRaw.map((m) => ({ ...m, role: 'child' }));

  // Member-Docs in allen Orgs updaten — über `uid` statt `membershipsJson`
  // (das ist bei Kindern unvollständig) und paginiert. E-Mail leeren: Member-
  // Docs sind org-weit lesbar, Kinder zeigen nie ihre E-Mail (Release-Review 254).
  let cursor = null;
  for (;;) {
    const page = await db.listDocuments(DB_ID, COL_MEMBERS, [
      Query.equal('uid', childUid),
      Query.limit(100),
      ...(cursor ? [Query.cursorAfter(cursor)] : []),
    ]);
    for (const m of page.documents) {
      if (m.role === 'child' && !m.email) continue;
      try {
        await db.updateDocument(DB_ID, COL_MEMBERS, m.$id, { role: 'child', email: '' });
        log(`Downgraded role in org ${m.orgId}`);
      } catch (err) {
        error(`Failed to downgrade role in org ${m.orgId}: ${err.message}`);
      }
    }
    if (page.documents.length < 100) break;
    cursor = page.documents[page.documents.length - 1].$id;
  }

  // membershipsJson auf user doc aktualisieren
  if (updatedMemberships.length > 0) {
    await db.updateDocument(DB_ID, COL_USERS, childUid, {
      membershipsJson: JSON.stringify(updatedMemberships),
    });
  }

  await sendToUsers(
    db,
    [parentUid],
    'Verknüpfung bestätigt',
    `${childUser.displayName} hat deine Verknüpfungsanfrage bestätigt.`,
    { type: 'claim_confirmed', childUid },
    log,
    error,
  );

  // Als verarbeitet markieren: spätere update-Events (z. B. ACL-Migration)
  // dürfen eine inzwischen aufgehobene Verknüpfung nicht wiederherstellen.
  try {
    await db.updateDocument(DB_ID, 'claim_requests', claimRequest.$id, { linkedAt: new Date().toISOString() });
  } catch (e) {
    error(`Claim ${claimRequest.$id}: linkedAt not set: ${e.message}`);
  }

  log(`onClaimConfirmed done: parent=${parentUid} child=${childUid}`);
  return res.empty();
};
