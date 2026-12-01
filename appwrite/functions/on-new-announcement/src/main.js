const { Client, Databases, Query, Permission, Role } = require('node-appwrite');
const { sendToUsers } = require('./fcm');

const DB_ID = 'guardian';
const COL_ORGANIZATIONS = 'organizations';
const COL_MEMBERS = 'members';
const COL_ANNOUNCEMENTS = 'announcements';

module.exports = async ({ req, res, log, error }) => {
  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const db = new Databases(client);

  const announcement = req.body;
  if (!announcement || !announcement.$id) {
    error('No document in payload');
    return res.empty();
  }

  const { orgId, title, content, authorUid } = announcement;
  if (!orgId) {
    error('Missing orgId');
    return res.empty();
  }

  // Autor prüfen: Ankündigungen dürfen nur aktive Admins/Moderatoren anlegen.
  // Ab Phase 2 legt sie `org-action` an (authorUid = geprüfter Aufrufer);
  // ältere Apps legen sie noch direkt an (Collection-create bis Stufe 3) —
  // dann ist authorUid nur eine Behauptung, mindestens aber muss sie auf eine
  // echte Aufsicht der Org zeigen. Sonst: löschen, kein Push.
  let author = null;
  try {
    author = await db.getDocument(DB_ID, COL_MEMBERS, `${orgId}_${authorUid}`);
  } catch (_) { /* kein Mitglied */ }
  const authorOk = author && author.orgId === orgId && author.uid === authorUid &&
    (author.status ?? 'active') === 'active' && ['admin', 'moderator'].includes(author.role);
  if (!authorOk) {
    try {
      await db.deleteDocument(DB_ID, COL_ANNOUNCEMENTS, announcement.$id);
    } catch (e) {
      error(`Failed to delete invalid announcement ${announcement.$id}: ${e.message}`);
    }
    error(`Announcement ${announcement.$id}: author ${authorUid} is no active supervisor of ${orgId} → deleted`);
    return res.empty();
  }

  // Leserecht auf die Org-Mitglieder beschränken (ältere Apps setzen read("users")).
  const desiredPerms = [Permission.read(Role.team(`org_${orgId}`))];
  const perms = announcement.$permissions ?? [];
  if (perms.length !== desiredPerms.length || perms[0] !== desiredPerms[0]) {
    try {
      await db.updateDocument(DB_ID, COL_ANNOUNCEMENTS, announcement.$id, {
        authorName: (author.displayName ?? '').slice(0, 100),
      }, desiredPerms);
    } catch (e) {
      error(`Failed to normalize announcement ${announcement.$id}: ${e.message}`);
    }
  }

  // Org-Name + memberUids laden
  let org;
  try {
    org = await db.getDocument(DB_ID, COL_ORGANIZATIONS, orgId);
  } catch (_) {
    error(`Org ${orgId} not found`);
    return res.empty();
  }

  const orgName = org.name ?? '';
  const memberUids = (org.memberUids ?? []).filter((uid) => uid !== authorUid);
  if (memberUids.length === 0) {
    log('No recipients');
    return res.empty();
  }

  // Nur Mitglieder mit aktivierten Benachrichtigungen
  const membersResult = await db.listDocuments(DB_ID, COL_MEMBERS, [
    Query.equal('orgId', orgId),
    Query.equal('notificationsEnabled', true),
    Query.limit(500),
  ]);
  const enabledUids = new Set(membersResult.documents.map((d) => d.uid));
  const eligibleUids = memberUids.filter((uid) => enabledUids.has(uid));

  if (eligibleUids.length === 0) {
    log('All notifications disabled, skipping');
    return res.empty();
  }

  const body = content && content.length > 100 ? content.substring(0, 100) + '…' : (content ?? '');

  await sendToUsers(
    db,
    eligibleUids,
    `📢 ${orgName}: ${title ?? ''}`,
    body,
    { type: 'new_announcement', orgId, announcementId: announcement.$id },
    log,
    error,
  );

  log(`on-new-announcement: sent to ${eligibleUids.length} recipient(s)`);
  return res.empty();
};
