/**
 * Alte Google-Avatare (`https://lh3.googleusercontent.com/…`, aus der Zeit mit
 * Google-Login) in den Media-Bucket übernehmen und die Adressen umbiegen.
 *
 * Warum: Jede Anzeige eines solchen Profilbilds lädt es direkt von Google —
 * die IP-Adressen aller Betrachter gehen an Dritte. Neue fremde Bild-URLs
 * lehnt der Server seit Release-Review 224 ab; dieser Altbestand bleibt sonst.
 *
 * Je Nutzer mit Google-photoUrl:
 *   1. Bild EINMAL von diesem Rechner aus laden, möglichst in 256 px (nur Host
 *      lh3.googleusercontent.com, nur image/*, max. 5 MB)
 *   2. als Datei in den Media-Bucket hochladen — ACL wie ein selbst
 *      hochgeladenes Profilbild: delete user(uid) (= Uploader, damit Lösch-
 *      und ACL-Pfade sie als seine Datei erkennen) + Leser nach
 *      profilePhotoReadRoles (Org-Teams, Guardians, verifizierte Verwandte;
 *      dieselbe Logik wie sync-media-acl)
 *   3. users.photoUrl und alle Member-Docs mit DERSELBEN Google-URL auf die
 *      neue Adresse setzen (Member-Docs ohne Foto bleiben unverändert)
 * Nicht mehr abrufbare Bilder werden nur gemeldet (nichts geändert), außer mit
 * --clear-missing: dann photoUrl = null (Initialen statt Bild).
 *
 * Standardmäßig Dry-Run (lädt die Bilder testweise, lädt nichts hoch).
 * Nutzung (aus appwrite/, .env wie setup.js):
 *   node migrate-google-avatars.js                          Dry-Run
 *   node migrate-google-avatars.js --confirm=<projectId>    ausführen (Backup nach backups/google-avatars-<ts>.json)
 *   node migrate-google-avatars.js --rollback=<backup.json> --confirm=<projectId>
 *        alte URLs zurück und hochgeladene Dateien löschen
 */

import { config } from 'dotenv';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Client, Databases, ID, Permission, Query, Role, Storage } from 'node-appwrite';
import { InputFile } from 'node-appwrite/file';

config();

const require = createRequire(import.meta.url);
const { BUCKET_MEDIA, profilePhotoReadRoles } =
  require('./functions/sync-media-acl/src/media-acl.js');

const DB_ID = 'guardian';
const GOOGLE_PREFIX = 'https://lh3.googleusercontent.com/';
const MAX_BYTES = 5 * 1024 * 1024;

const projectId = process.env.APPWRITE_PROJECT_ID;
const endpoint = String(process.env.APPWRITE_ENDPOINT || '').replace(/\/$/, '');
const args = process.argv.slice(2);
const argValue = (name) => args.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3);
const confirmArg = argValue('confirm');
const CONFIRMED = confirmArg !== undefined && confirmArg === projectId;
const DRY = !CONFIRMED;
const ROLLBACK_FILE = argValue('rollback');
const CLEAR_MISSING = args.includes('--clear-missing');

if (confirmArg !== undefined && !CONFIRMED) {
  console.error(`✗ --confirm stimmt nicht mit APPWRITE_PROJECT_ID (${projectId}) überein. Abbruch.`);
  process.exit(1);
}

const client = new Client().setEndpoint(endpoint).setProject(projectId).setKey(process.env.APPWRITE_API_KEY);
const db = new Databases(client);
const storage = new Storage(client);

const viewUrl = (fileId) =>
  `${endpoint}/storage/buckets/${BUCKET_MEDIA}/files/${fileId}/view?project=${projectId}`;

async function listAll(col, queries) {
  const out = [];
  let cursor = null;
  for (;;) {
    const q = [...queries, Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const page = await db.listDocuments(DB_ID, col, q);
    out.push(...page.documents);
    if (page.documents.length < 100) return out;
    cursor = page.documents.at(-1).$id;
  }
}

/** Lädt das Bild; null + Grund bei Fehler. Folgt Weiterleitungen nur innerhalb Google. */
async function fetchAvatar(url) {
  if (!url.startsWith(GOOGLE_PREFIX)) return { error: 'kein Google-Host' };
  let res;
  try {
    res = await fetch(url, { redirect: 'follow' });
  } catch (e) {
    return { error: `Netzwerk: ${e.message}` };
  }
  const finalHost = new URL(res.url).host;
  if (!finalHost.endsWith('.googleusercontent.com')) return { error: `Weiterleitung nach ${finalHost}` };
  if (!res.ok) return { error: `HTTP ${res.status}` };
  const type = (res.headers.get('content-type') || '').split(';')[0].trim();
  if (!type.startsWith('image/')) return { error: `kein Bild (${type || '?'})` };
  const buf = Buffer.from(await res.arrayBuffer());
  if (buf.length === 0 || buf.length > MAX_BYTES) return { error: `Größe ${buf.length} B` };
  const ext = { 'image/png': 'png', 'image/webp': 'webp', 'image/gif': 'gif' }[type] ?? 'jpg';
  return { buf, type, ext };
}

async function main() {
  console.log(`=== migrate-google-avatars — Projekt ${projectId} — ${DRY ? 'DRY RUN' : 'LIVE'} ===\n`);

  if (ROLLBACK_FILE) {
    const backup = JSON.parse(readFileSync(ROLLBACK_FILE, 'utf8'));
    if (backup.projectId !== projectId) throw new Error(`Backup gehört zu ${backup.projectId}`);
    for (const e of backup.entries) {
      console.log(`  ↩ ${e.uid}: ${e.members.length} Member-Doc(s)${e.fileId ? `, Datei ${e.fileId} löschen` : ''}`);
      if (DRY) continue;
      await db.updateDocument(DB_ID, 'users', e.uid, { photoUrl: e.oldUrl });
      for (const m of e.members) await db.updateDocument(DB_ID, 'members', m, { photoUrl: e.oldUrl });
      if (e.fileId) await storage.deleteFile(BUCKET_MEDIA, e.fileId).catch((x) => console.error(`  ✗ ${e.fileId}: ${x.message}`));
    }
    return;
  }

  const users = await listAll('users', [Query.startsWith('photoUrl', GOOGLE_PREFIX)]);
  console.log(`${users.length} Nutzer mit Google-Avatar\n`);

  const plan = [];
  for (const u of users) {
    const members = await listAll('members', [Query.equal('uid', u.$id)]);
    const sameUrl = members.filter((m) => m.photoUrl === u.photoUrl).map((m) => m.$id);
    // Google liefert per `=s96-c` nur 96 px; größere Variante anfragen, sonst Original.
    const big = u.photoUrl.replace(/=s\d+-c$/, '=s256-c');
    let img = big !== u.photoUrl ? await fetchAvatar(big) : { error: 'skip' };
    if (img.error) img = await fetchAvatar(u.photoUrl);
    const roles = profilePhotoReadRoles(u.$id, u, members);
    plan.push({ user: u, members: sameUrl, img, roles });
    console.log(img.error
      ? `! ${u.$id}: ${img.error}${CLEAR_MISSING ? ' → photoUrl = null' : ' → unverändert'}`
      : `~ ${u.$id}: ${img.type}, ${img.buf.length} B, ${sameUrl.length} Member-Doc(s), ${roles.length} Leserolle(n)`);
  }

  if (DRY) {
    console.log(`\nAusführen: node migrate-google-avatars.js${CLEAR_MISSING ? ' --clear-missing' : ''} --confirm=${projectId}`);
    return;
  }

  const dir = join(dirname(fileURLToPath(import.meta.url)), 'backups');
  mkdirSync(dir, { recursive: true });
  const file = join(dir, `google-avatars-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  const entries = [];
  const save = () => writeFileSync(file, JSON.stringify({ projectId, createdAt: new Date().toISOString(), entries }, null, 2));
  console.log(`\nBackup: ${file}`);

  let ok = 0;
  let cleared = 0;
  for (const p of plan) {
    const uid = p.user.$id;
    const oldUrl = p.user.photoUrl;
    try {
      let newUrl = null;
      let fileId = null;
      if (p.img.error) {
        if (!CLEAR_MISSING) continue;
      } else {
        const perms = [
          ...p.roles.map((r) => Permission.read(r.startsWith('team:') ? Role.team(r.slice(5)) : Role.user(r.slice(5)))),
          Permission.delete(Role.user(uid)),
        ];
        const created = await storage.createFile(BUCKET_MEDIA, ID.unique(),
          InputFile.fromBuffer(p.img.buf, `avatar_${uid}.${p.img.ext}`), perms);
        fileId = created.$id;
        newUrl = viewUrl(fileId);
      }
      // Backup VOR dem Umschreiben (Rollback braucht fileId + alte URL).
      entries.push({ uid, oldUrl, fileId, members: p.members });
      save();
      await db.updateDocument(DB_ID, 'users', uid, { photoUrl: newUrl });
      for (const m of p.members) await db.updateDocument(DB_ID, 'members', m, { photoUrl: newUrl });
      if (newUrl) ok++; else cleared++;
    } catch (e) {
      console.error(`✗ ${uid}: ${e.message}`);
    }
  }
  console.log(`✓ ${ok} übernommen, ${cleared} geleert, ${plan.length - ok - cleared} unverändert`);
}

main().catch((e) => { console.error(e); process.exit(1); });
