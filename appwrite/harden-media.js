/**
 * Media-Bucket-Härtung: Datei-ACLs auf Soll bringen und danach das
 * Bucket-`read(any)` entziehen. Plan, Rollout und Tests:
 * docs/security/media-bucket-hardening.md (§5).
 *
 * Soll je Datei (Leserechte; Nicht-read-Rechte wie `delete user(uploader)`
 * bleiben unverändert):
 *  - Chat-Anhang (imageUrl/imageUrls/audioUrl/fileUrl): `team(convId)` je Chat,
 *    in dem der Uploader sie gepostet hat, + `user(uploader)`
 *  - Gruppenbild (conversations.imageUrl): `team(convId)` + `user(uploader)`,
 *    wenn der Uploader Mitglied des Conv-Teams ist
 *  - Profilbild (users.photoUrl): wie sync-media-acl (Org-Teams aktiver
 *    Mitgliedschaften, Guardians, verifizierte Verwandte, der Nutzer selbst)
 *  - nirgends referenziert: nur `user(uploader)` (--orphans=keep lässt sie)
 * Eine Referenz zählt nur, wenn der Referenzierende die Datei selbst
 * hochgeladen hat (`delete("user:X")`). Dateien ganz ohne Uploader (alte
 * Server-Migrationen) übernehmen die Chats ihrer Nachrichten und werden
 * gesondert gemeldet.
 *
 * Idempotent & wiederholbar. Standardmäßig Dry-Run (nur lesen + Bericht).
 *
 * Nutzung (aus appwrite/, .env wie setup.js; API-Key braucht databases.read,
 * files.read/files.write, buckets.read/buckets.write, teams.read):
 *   node harden-media.js                                   Dry-Run: Ist vs. Soll (Dateien + Bucket)
 *   node harden-media.js --step=files --confirm=<projectId>
 *                                                          Datei-ACLs setzen; vorher Backup nach
 *                                                          backups/media-acl-<ts>.json
 *   node harden-media.js --step=bucket --confirm=<projectId>
 *                                                          Bucket nur noch create(users) — SCHARF.
 *                                                          Verweigert, solange Dateien noch read(any)/
 *                                                          read(users) tragen (--force übergeht das)
 *   node harden-media.js --step=bucket --rollback --confirm=<projectId>
 *                                                          Bucket wieder read(any) (sofortiger Rollback)
 *   node harden-media.js --step=bucket --rollback --bucket-read=users --confirm=<projectId>
 *                                                          Zwischenstufe: nur eingeloggte Accounts
 *   node harden-media.js --rollback=<backup.json> [--confirm=<projectId>]
 *                                                          Datei-ACLs aus dem Backup zurück
 *   --orphans=keep    unreferenzierte Dateien nicht anfassen
 *   --verbose         jede geänderte Datei einzeln ausgeben
 */

import { config } from 'dotenv';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Client, Databases, Storage, Teams, Query } from 'node-appwrite';

const require = createRequire(import.meta.url);
const acl = require('./functions/sync-media-acl/src/media-acl.js');

config();

const DB_ID = 'guardian';
const BUCKET = acl.BUCKET_MEDIA;
const BUCKET_TARGET = ['create("users")'];

const projectId = process.env.APPWRITE_PROJECT_ID;
const args = process.argv.slice(2);
const argValue = (name) => args.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3);
const confirmArg = argValue('confirm');
const CONFIRMED = confirmArg !== undefined && confirmArg === projectId;
const DRY = !CONFIRMED;
const STEP = argValue('step');
const ROLLBACK_FILE = argValue('rollback');
const ROLLBACK_BUCKET = args.includes('--rollback');
const BUCKET_READ = argValue('bucket-read') ?? 'any';
const KEEP_ORPHANS = argValue('orphans') === 'keep';
const FORCE = args.includes('--force');
const VERBOSE = args.includes('--verbose');

if (confirmArg !== undefined && !CONFIRMED) {
  console.error(`✗ --confirm stimmt nicht mit APPWRITE_PROJECT_ID (${projectId}) überein. Abbruch.`);
  process.exit(1);
}
if (STEP && !['files', 'bucket'].includes(STEP)) {
  console.error('✗ --step=files oder --step=bucket');
  process.exit(1);
}
if (!['any', 'users'].includes(BUCKET_READ)) {
  console.error('✗ --bucket-read=any oder --bucket-read=users');
  process.exit(1);
}
if (CONFIRMED && !STEP && !ROLLBACK_FILE) {
  console.error('✗ Mit --confirm bitte --step=files bzw. --step=bucket angeben (oder --rollback=<backup.json>).');
  process.exit(1);
}

const client = new Client()
  .setEndpoint(process.env.APPWRITE_ENDPOINT)
  .setProject(projectId)
  .setKey(process.env.APPWRITE_API_KEY);
const db = new Databases(client);
const storage = new Storage(client);
const teams = new Teams(client);

const isPublicRead = (p) => p === 'read("any")' || p === 'read("users")';

async function eachPage(list, fn) {
  let cursor = null;
  do {
    const q = [Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const page = await list(q);
    const items = page.documents ?? page.files;
    for (const item of items) await fn(item);
    cursor = items.length === 100 ? items.at(-1).$id : null;
  } while (cursor);
}
const eachDocument = (col, fn) => eachPage((q) => db.listDocuments(DB_ID, col, q), fn);
const eachFile = (fn) => eachPage((q) => storage.listFiles(BUCKET, q), fn);

/** Autor einer Nachricht laut ACL (wie on-new-message), sonst senderUid nicht vertrauen. */
function messageAuthor(msg) {
  return (msg.$permissions ?? [])
    .map((p) => p.match(/^(?:update|delete)\("user:([^"/]+)"\)$/)?.[1])
    .find(Boolean) ?? null;
}

const teamMemberCache = new Map();
async function isConvTeamMember(convId, uid) {
  const key = `${convId}|${uid}`;
  if (!teamMemberCache.has(key)) {
    try {
      const r = await teams.listMemberships(convId, [Query.equal('userId', uid), Query.limit(1)]);
      teamMemberCache.set(key, r.memberships.length > 0);
    } catch (e) {
      if (e?.code !== 404) throw e;
      teamMemberCache.set(key, false);
    }
  }
  return teamMemberCache.get(key);
}

// ── Plan berechnen ───────────────────────────────────────────────────────────

async function buildPlan() {
  const chatRefs = new Map(); // fileId -> [{convId, author}]
  const groupRefs = new Map(); // fileId -> [convId]
  const profileRefs = new Map(); // fileId -> uid
  const addRef = (map, id, v) => map.set(id, [...(map.get(id) ?? []), v]);

  let messages = 0;
  await eachDocument('chat_messages', async (m) => {
    const urls = [m.imageUrl, ...(m.imageUrls ?? []), m.audioUrl, m.fileUrl].filter(Boolean);
    if (!urls.length || !m.convId) return;
    messages++;
    const author = messageAuthor(m);
    for (const u of urls) {
      const id = acl.fileIdFromUrl(u);
      if (id) addRef(chatRefs, id, { convId: m.convId, author });
    }
  });
  await eachDocument('conversations', async (c) => {
    const id = acl.fileIdFromUrl(c.imageUrl);
    if (id) addRef(groupRefs, id, c.$id);
  });
  const users = new Map();
  await eachDocument('users', async (u) => {
    users.set(u.$id, u);
    const id = acl.fileIdFromUrl(u.photoUrl);
    if (id) profileRefs.set(id, u.$id);
  });
  const membersByUid = new Map();
  await eachDocument('members', async (m) => {
    if (m.uid) membersByUid.set(m.uid, [...(membersByUid.get(m.uid) ?? []), m]);
  });
  console.log(`Referenzen: ${messages} Nachrichten mit Anhang, ${groupRefs.size} Gruppenbilder, ${profileRefs.size} Profilbilder`);

  const stats = { files: 0, publicBefore: 0, chat: 0, group: 0, profile: 0, orphan: 0, noUploader: 0, foreignRef: 0, unchanged: 0 };
  const changes = [];
  const warnings = [];

  await eachFile(async (file) => {
    stats.files++;
    const before = file.$permissions ?? [];
    if (before.some(isPublicRead)) stats.publicBefore++;
    const uploaders = acl.uploadersOf(file);
    const reads = new Set(uploaders.map((u) => `user:${u}`));
    let referenced = false;

    for (const { convId, author } of chatRefs.get(file.$id) ?? []) {
      referenced = true;
      if (uploaders.length === 0 || (author && uploaders.includes(author))) {
        reads.add(`team:${convId}`);
      } else {
        stats.foreignRef++;
        warnings.push(`Datei ${file.$id} in Chat ${convId} von ${author ?? '?'} gepostet, Uploader ${uploaders.join(',')} — nicht geöffnet`);
      }
    }
    if (chatRefs.has(file.$id)) stats.chat++;

    for (const convId of groupRefs.get(file.$id) ?? []) {
      referenced = true;
      let ok = uploaders.length === 0;
      for (const u of uploaders) if (!ok && await isConvTeamMember(convId, u)) ok = true;
      if (ok) reads.add(`team:${convId}`);
      else {
        stats.foreignRef++;
        warnings.push(`Gruppenbild ${file.$id} von Chat ${convId}: Uploader ${uploaders.join(',')} nicht im Conv-Team — nicht geöffnet`);
      }
    }
    if (groupRefs.has(file.$id)) stats.group++;

    const owner = profileRefs.get(file.$id);
    if (owner) {
      referenced = true;
      stats.profile++;
      if (uploaders.includes(owner)) {
        for (const r of acl.profilePhotoReadRoles(owner, users.get(owner), membersByUid.get(owner))) reads.add(r);
      } else {
        stats.foreignRef++;
        warnings.push(`Profilbild ${file.$id} von ${owner}: Uploader ${uploaders.join(',') || '–'} — nicht geöffnet`);
      }
    }

    if (uploaders.length === 0) stats.noUploader++;
    if (!referenced) {
      stats.orphan++;
      if (KEEP_ORPHANS) return;
    }

    const after = acl.withReads(before, [...reads]);
    if (acl.samePerms(after, before)) {
      stats.unchanged++;
      return;
    }
    changes.push({ id: file.$id, name: file.name, before, after, referenced });
  });

  return { stats, changes, warnings };
}

// ── Schritte ─────────────────────────────────────────────────────────────────

function backupDir() {
  const dir = join(dirname(fileURLToPath(import.meta.url)), 'backups');
  mkdirSync(dir, { recursive: true });
  return dir;
}

async function filesStep(plan) {
  const { stats, changes, warnings } = plan;
  console.log(`\nDateien: ${stats.files}  davon öffentlich (read any/users): ${stats.publicBefore}`);
  console.log(`  Chat-Anhänge: ${stats.chat}  Gruppenbilder: ${stats.group}  Profilbilder: ${stats.profile}`);
  console.log(`  unreferenziert: ${stats.orphan}${KEEP_ORPHANS ? ' (--orphans=keep: unverändert)' : ' (→ nur Uploader)'}`);
  console.log(`  ohne Uploader-ACL: ${stats.noUploader}  fremde Referenzen (nicht geöffnet): ${stats.foreignRef}`);
  console.log(`  schon auf Soll: ${stats.unchanged}  zu ändern: ${changes.length}`);
  for (const w of warnings.slice(0, 50)) console.log(`  ! ${w}`);
  if (warnings.length > 50) console.log(`  ! … ${warnings.length - 50} weitere`);
  if (VERBOSE) {
    for (const c of changes) console.log(`  ~ ${c.id} (${c.name}): ${c.before.join(' ')}  →  ${c.after.join(' ')}`);
  }

  if (DRY || STEP !== 'files' || !changes.length) return;
  const file = join(backupDir(), `media-acl-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  writeFileSync(file, JSON.stringify({
    projectId,
    bucketId: BUCKET,
    createdAt: new Date().toISOString(),
    files: changes.map((c) => ({ id: c.id, permissions: c.before })),
  }, null, 2));
  console.log(`\nBackup: ${file}`);
  let ok = 0;
  for (const c of changes) {
    try {
      await storage.updateFile(BUCKET, c.id, undefined, c.after);
      ok++;
    } catch (e) {
      console.error(`  ✗ ${c.id}: ${e.message}`);
    }
  }
  console.log(`✓ ${ok}/${changes.length} Datei-ACLs gesetzt`);
}

async function bucketStep(plan) {
  const bucket = await storage.getBucket(BUCKET);
  const target = ROLLBACK_BUCKET
    ? [`read("${BUCKET_READ}")`, ...BUCKET_TARGET]
    : BUCKET_TARGET;
  console.log(`\nBucket ${BUCKET} (${bucket.name}): fileSecurity=${bucket.fileSecurity}`);
  console.log(`  Ist:  ${bucket.$permissions.join(' ') || '–'}`);
  console.log(`  Soll: ${target.join(' ')}${ROLLBACK_BUCKET ? '  (ROLLBACK)' : ''}`);
  if (!bucket.fileSecurity) console.log('  ! fileSecurity ist aus — Datei-ACLs würden ignoriert, wird eingeschaltet');
  if (acl.samePerms(bucket.$permissions, target) && bucket.fileSecurity) {
    console.log('  ✓ schon auf Soll');
    return;
  }
  if (!ROLLBACK_BUCKET && plan) {
    const stillPublic = plan.changes.filter((c) => c.before.some(isPublicRead)).length;
    if (stillPublic > 0) {
      console.log(`  ! ${stillPublic} Datei(en) tragen noch read(any)/read(users) → erst --step=files`);
      if (STEP === 'bucket' && !DRY && !FORCE) {
        console.error('✗ Abbruch (--force übergeht das).');
        process.exit(1);
      }
    }
  }
  if (DRY || STEP !== 'bucket') return;
  // Alle übrigen Bucket-Einstellungen unverändert mitgeben (sonst Defaults).
  await storage.updateBucket(BUCKET, bucket.name, target, true, bucket.enabled,
    bucket.maximumFileSize, bucket.allowedFileExtensions, bucket.compression,
    bucket.encryption, bucket.antivirus);
  console.log(`✓ Bucket-Rechte gesetzt: ${target.join(' ')}`);
  console.log(ROLLBACK_BUCKET
    ? '  Medien sind wieder ohne Datei-ACL lesbar.'
    : `  Rollback: node harden-media.js --step=bucket --rollback --confirm=${projectId}`);
}

async function rollbackFiles() {
  const backup = JSON.parse(readFileSync(ROLLBACK_FILE, 'utf8'));
  if (backup.projectId !== projectId || backup.bucketId !== BUCKET) {
    console.error(`✗ Backup gehört zu ${backup.projectId}/${backup.bucketId}, nicht ${projectId}/${BUCKET}. Abbruch.`);
    process.exit(1);
  }
  console.log(`Rollback aus ${ROLLBACK_FILE}: ${backup.files.length} Dateien${DRY ? ' (Dry-Run)' : ''}`);
  if (DRY) return;
  let ok = 0;
  for (const f of backup.files) {
    try {
      await storage.updateFile(BUCKET, f.id, undefined, f.permissions);
      ok++;
    } catch (e) {
      console.error(`  ✗ ${f.id}: ${e.message}`);
    }
  }
  console.log(`✓ ${ok}/${backup.files.length} Datei-ACLs zurückgesetzt`);
}

async function main() {
  console.log(`=== harden-media — Projekt ${projectId} — ${DRY ? 'DRY RUN' : 'LIVE'}${STEP ? ` — step=${STEP}` : ''} ===\n`);
  if (ROLLBACK_FILE) return rollbackFiles();
  // Bucket-Rollback braucht keinen Plan (soll im Notfall sofort greifen).
  const plan = STEP === 'bucket' && ROLLBACK_BUCKET ? null : await buildPlan();
  // Bericht immer; geschrieben wird nur bei --step=files.
  if (plan) await filesStep(plan);
  await bucketStep(plan);
  if (DRY) {
    console.log('\nDry-Run — nichts geändert. Reihenfolge: --step=files, Tests, --step=bucket (siehe Doku §5).');
  }
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
