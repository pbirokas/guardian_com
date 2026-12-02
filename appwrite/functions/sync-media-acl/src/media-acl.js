/**
 * Gemeinsame Logik der Media-Bucket-Härtung (docs/security/media-bucket-hardening.md).
 * Genutzt von der Function `sync-media-acl` und vom Migrationsskript
 * `appwrite/harden-media.js`. Die Functions `on-new-message`,
 * `conversation-action` und `self-service` enthalten bewusst eine kleine Kopie
 * von `fileIdFromUrl`/`uploadersOf` (jede Function wird einzeln gepackt).
 *
 * Grundregel: Eine Datei bekommt nur Leser dazu, wenn ihr Uploader
 * (`delete("user:X")` in der Datei-ACL — setzt nur der Client für sich selbst)
 * derjenige ist, der sie referenziert. Sonst könnte jemand eine fremde
 * Datei-URL als Profil-/Gruppenbild setzen und der Server öffnete sie für eine
 * ganze Org.
 */

const BUCKET_MEDIA = '6a02e524000954c9f1de';

/** File-ID aus einer View-URL des Media-Buckets, sonst null. */
function fileIdFromUrl(url, bucketId = BUCKET_MEDIA) {
  const m = String(url ?? '').match(/\/storage\/buckets\/([^/?\s]+)\/files\/([^/?\s]+)\/view(?:\?|$)/);
  if (!m || m[1] !== bucketId) return null;
  return m[2];
}

/** UIDs, die die Datei hochgeladen haben (laut `delete("user:…")`). */
function uploadersOf(file) {
  return (file?.$permissions ?? [])
    .map((p) => p.match(/^delete\("user:([^"/]+)"\)$/)?.[1])
    .filter(Boolean);
}

const isRead = (p) => p.startsWith('read(');

/**
 * Neue Datei-ACL: alle Nicht-read-Rechte bleiben (delete des Uploaders!),
 * die read-Rechte werden genau durch [readRoles] ersetzt (`user:…`, `team:…`).
 */
function withReads(currentPerms, readRoles) {
  const keep = (currentPerms ?? []).filter((p) => !isRead(p));
  const reads = [...new Set(readRoles)].sort().map((r) => `read("${r}")`);
  return [...reads, ...keep];
}

/** Gleiche Rechte unabhängig von der Reihenfolge? */
function samePerms(a, b) {
  const s = (x) => [...new Set(x ?? [])].sort().join('|');
  return s(a) === s(b);
}

/** read-Rollen einer Chat-Datei (Bild, Voice, Datei, Gruppenbild). */
function chatMediaReadRoles(convIds, uploaderUids) {
  return [
    ...[].concat(convIds).filter(Boolean).map((c) => `team:${c}`),
    ...[].concat(uploaderUids).filter(Boolean).map((u) => `user:${u}`),
  ];
}

/**
 * read-Rollen eines Profilbilds von [uid]:
 *  - der Nutzer selbst
 *  - je aktiver Mitgliedschaft das Org-Team `org_<orgId>` (alle, die das
 *    Member-Doc mit der photoUrl lesen) und die Guardians dieses Member-Docs
 *    (lesen es per `read user(<guardian>)`, auch ohne Org-Mitgliedschaft)
 *  - verifizierte Eltern/Kinder aus dem eigenen users-Doc (listRelatives zeigt
 *    deren Avatar; das Doc ist nur serverseitig beschreibbar)
 * [memberDocs] = alle Member-Docs des Nutzers, [userDoc] = sein users-Doc.
 */
function profilePhotoReadRoles(uid, userDoc, memberDocs) {
  const roles = new Set([`user:${uid}`]);
  for (const m of memberDocs ?? []) {
    if (m.uid !== uid || (m.status ?? 'active') !== 'active' || !m.orgId) continue;
    roles.add(`team:org_${m.orgId}`);
    for (const g of m.guardianUids ?? []) if (g) roles.add(`user:${g}`);
  }
  for (const x of [...(userDoc?.verifiedParentUids ?? []), ...(userDoc?.verifiedChildUids ?? [])]) {
    if (x) roles.add(`user:${x}`);
  }
  return [...roles];
}

/** Alle Member-Docs eines Nutzers (paginiert). */
async function loadMemberDocs(db, Query, dbId, uid) {
  const out = [];
  let cursor = null;
  for (;;) {
    const qs = [Query.equal('uid', uid), Query.limit(100)];
    if (cursor) qs.push(Query.cursorAfter(cursor));
    const page = await db.listDocuments(dbId, 'members', qs);
    out.push(...page.documents);
    if (page.documents.length < 100) return out;
    cursor = page.documents[page.documents.length - 1].$id;
  }
}

/**
 * Bringt die ACL des Profilbilds von [uid] auf Soll.
 * Rückgabe: 'updated' | 'unchanged' | 'no-photo' | 'not-owner' | 'missing'.
 */
async function syncProfilePhoto({ db, storage, Query, dbId = 'guardian', uid, log = () => {} }) {
  let user;
  try {
    user = await db.getDocument(dbId, 'users', uid);
  } catch (e) {
    if (e?.code === 404) return 'missing';
    throw e;
  }
  const fileId = fileIdFromUrl(user.photoUrl);
  if (!fileId) return 'no-photo';
  let file;
  try {
    file = await storage.getFile(BUCKET_MEDIA, fileId);
  } catch (e) {
    if (e?.code === 404) return 'missing';
    throw e;
  }
  if (!uploadersOf(file).includes(uid)) {
    log(`Profilbild ${fileId} von ${uid} stammt nicht von ihm — ACL unverändert`);
    return 'not-owner';
  }
  const members = await loadMemberDocs(db, Query, dbId, uid);
  const next = withReads(file.$permissions, profilePhotoReadRoles(uid, user, members));
  if (samePerms(next, file.$permissions)) return 'unchanged';
  await storage.updateFile(BUCKET_MEDIA, fileId, undefined, next);
  log(`Profilbild ${fileId} von ${uid}: ${next.filter(isRead).length} Leserollen`);
  return 'updated';
}

module.exports = {
  BUCKET_MEDIA,
  fileIdFromUrl,
  uploadersOf,
  withReads,
  samePerms,
  chatMediaReadRoles,
  profilePhotoReadRoles,
  loadMemberDocs,
  syncProfilePhoto,
};
