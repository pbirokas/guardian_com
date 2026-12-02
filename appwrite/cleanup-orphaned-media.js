/**
 * Löscht Dateien im Media-Bucket, die in keinem Dokument mehr referenziert
 * sind (Waisen). Hintergrund: Bis Dezember 2026 löschte `cleanup-old-messages`
 * bei der Aufbewahrungsfrist nur die Nachrichten, nicht deren Anhänge; dazu
 * kommen Uploads aus Migration/Testphase (Mai/Juni 2026). Bilder und
 * Sprachnachrichten dürfen die zugesagte Löschfrist nicht überleben.
 * Doku/Testanleitung: docs/security/media-retention.md
 *
 * Referenz = File-ID in einer Storage-URL (`/files/<id>/view|download|preview`)
 * irgendwo in einem Dokument dieser Collections. Bewusst das ganze Dokument
 * statt einzelner Felder (bekannt: chat_messages.imageUrl/imageUrls/audioUrl/
 * fileUrl, conversations.imageUrl, users.photoUrl, members.photoUrl), damit ein
 * künftiges URL-Feld nicht zum Löschen eines genutzten Bildes führt.
 *
 * Ausgenommen sind Dateien jünger als --min-age-hours (Default 24): zwischen
 * Upload und Anlegen der Nachricht/des Profils ist eine Datei kurz unreferenziert.
 *
 * Nutzung (aus appwrite/, .env wie setup.js; API-Key braucht databases.read,
 * files.read, files.write):
 *   node cleanup-orphaned-media.js                         Dry-Run: Bericht (Anzahl, MB, Monate)
 *   node cleanup-orphaned-media.js --list                  Dry-Run + jede Waise einzeln
 *   node cleanup-orphaned-media.js --confirm=<projectId>   LÖSCHT. Vorher Liste nach
 *                                                          backups/orphaned-media-<ts>.json
 *   --min-age-hours=<n>   Mindestalter der Datei (Default 24, Minimum 1)
 *   --before=<ISO-Datum>  nur Dateien, die vor diesem Zeitpunkt hochgeladen wurden
 *                         (z. B. --before=2026-07-01 für die Altlasten aus Mai/Juni)
 *   --max=<n>             höchstens n Dateien löschen (Probelauf in kleinen Schritten)
 *
 * ACHTUNG: Gelöschte Dateien lassen sich nicht wiederherstellen. Das Backup
 * enthält nur Metadaten (ID, Name, Größe, Datum, ACL) zur Nachvollziehbarkeit.
 * Bricht ab, wenn keine einzige Referenz gefunden wird (falsches Projekt,
 * fehlende Rechte o. ä.) — sonst würde der ganze Bucket als verwaist gelten.
 */

import { config } from 'dotenv';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { Client, Databases, Storage, Query } from 'node-appwrite';

export const BUCKET_MEDIA = '6a02e524000954c9f1de';
const DB_ID = 'guardian';

// Alle Collections, in denen eine Storage-URL stehen kann (oder künftig
// könnte). Fehlt eine Collection auf dem Server, bricht das Skript ab.
export const REFERENCE_COLLECTIONS = [
  'chat_messages', 'conversations', 'users', 'members',
  'scheduled_messages', 'announcements', 'polls', 'reports', 'organizations',
];

const FILE_REF = /\/files\/([^/?#"\\]+)\/(?:view|download|preview)/g;

/** Alle File-IDs, die in einem Dokument (beliebiges Feld) per Storage-URL vorkommen. */
export function extractFileIds(doc) {
  const ids = new Set();
  for (const m of JSON.stringify(doc).matchAll(FILE_REF)) ids.add(m[1]);
  return ids;
}

/** Uploader einer Datei laut ACL (`delete("user:X")`). */
export function uploadersOf(file) {
  return (file.$permissions ?? [])
    .map((p) => p.match(/^delete\("user:([^"/]+)"\)$/)?.[1])
    .filter(Boolean);
}

/**
 * Teilt die Dateien in zu löschende Waisen und Gründe fürs Behalten.
 * Reine Funktion (Mock-Test in test-functions-mock.cjs).
 */
export function planOrphans(files, referenced, { now = Date.now(), minAgeHours = 24, before = null, max = Infinity } = {}) {
  const minAgeMs = Math.max(1, minAgeHours) * 3600 * 1000;
  const beforeMs = before ? Date.parse(before) : null;
  const stats = { files: 0, referenced: 0, tooYoung: 0, afterBefore: 0, orphans: 0, overMax: 0 };
  const orphans = [];
  for (const f of files) {
    stats.files++;
    if (referenced.has(f.$id)) { stats.referenced++; continue; }
    const created = Date.parse(f.$createdAt);
    // Unbekanntes Datum → behalten (lieber eine Waise zu viel als ein Bild zu wenig).
    if (!Number.isFinite(created) || now - created < minAgeMs) { stats.tooYoung++; continue; }
    if (beforeMs !== null && !(created < beforeMs)) { stats.afterBefore++; continue; }
    if (orphans.length >= max) { stats.overMax++; continue; }
    stats.orphans++;
    orphans.push(f);
  }
  return { orphans, stats };
}

// ── Ausführung ───────────────────────────────────────────────────────────────

const argValue = (args, name) => args.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3);

async function main() {
  config();
  const projectId = process.env.APPWRITE_PROJECT_ID;
  const args = process.argv.slice(2);
  const confirmArg = argValue(args, 'confirm');
  if (confirmArg !== undefined && confirmArg !== projectId) {
    console.error(`✗ --confirm stimmt nicht mit APPWRITE_PROJECT_ID (${projectId}) überein. Abbruch.`);
    process.exit(1);
  }
  const DRY = confirmArg === undefined;
  const LIST = args.includes('--list');
  const minAgeHours = Number(argValue(args, 'min-age-hours') ?? 24);
  const before = argValue(args, 'before') ?? null;
  const max = argValue(args, 'max') !== undefined ? Number(argValue(args, 'max')) : Infinity;
  if (!Number.isFinite(minAgeHours) || minAgeHours < 1) {
    console.error('✗ --min-age-hours muss ≥ 1 sein.'); process.exit(1);
  }
  if (before !== null && !Number.isFinite(Date.parse(before))) {
    console.error('✗ --before braucht ein ISO-Datum, z. B. 2026-07-01.'); process.exit(1);
  }
  if (!(max > 0)) { console.error('✗ --max muss > 0 sein.'); process.exit(1); }

  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(projectId)
    .setKey(process.env.APPWRITE_API_KEY);
  const db = new Databases(client);
  const storage = new Storage(client);

  async function eachPage(list, fn) {
    let cursor = null;
    do {
      const q = [Query.limit(100)];
      if (cursor) q.push(Query.cursorAfter(cursor));
      const page = await list(q);
      const items = page.documents ?? page.files;
      for (const item of items) fn(item);
      cursor = items.length === 100 ? items.at(-1).$id : null;
    } while (cursor);
  }

  console.log(DRY
    ? 'DRY-RUN — es wird nichts gelöscht. Mit --confirm=<projectId> löschen.\n'
    : '⚠ LÖSCHEN aktiv — unreferenzierte Dateien werden endgültig entfernt.\n');

  // 1. Referenzen sammeln. Zuerst, damit jede Datei, die danach noch
  //    hochgeladen wird, über --min-age-hours geschützt ist.
  const referenced = new Set();
  for (const col of REFERENCE_COLLECTIONS) {
    let docs = 0; let refs = 0;
    await eachPage((q) => db.listDocuments(DB_ID, col, q), (doc) => {
      docs++;
      for (const id of extractFileIds(doc)) { referenced.add(id); refs++; }
    });
    console.log(`  ${col.padEnd(20)} ${String(docs).padStart(6)} Docs, ${refs} Datei-Referenzen`);
  }
  console.log(`Referenzierte Dateien: ${referenced.size}\n`);

  // 2. Bucket lesen.
  const files = [];
  await eachPage((q) => storage.listFiles(BUCKET_MEDIA, q), (f) => files.push(f));

  if (referenced.size === 0 && files.length > 0) {
    console.error('✗ Keine einzige Referenz gefunden, aber Dateien im Bucket — falsches Projekt/fehlende Rechte? Abbruch.');
    process.exit(1);
  }

  const { orphans, stats } = planOrphans(files, referenced, { minAgeHours, before, max });
  const mb = (list) => (list.reduce((s, f) => s + (f.sizeOriginal ?? 0), 0) / 1024 / 1024).toFixed(1);
  const byMonth = {};
  for (const f of orphans) {
    const m = String(f.$createdAt).slice(0, 7);
    byMonth[m] ??= { n: 0, bytes: 0 };
    byMonth[m].n++; byMonth[m].bytes += f.sizeOriginal ?? 0;
  }
  const fileIds = new Set(files.map((f) => f.$id));
  const missingRefs = [...referenced].filter((id) => !fileIds.has(id)).length;

  console.log(`Dateien im Bucket:        ${stats.files} (${mb(files)} MB)`);
  console.log(`  referenziert:           ${stats.referenced}`);
  console.log(`  jünger als ${minAgeHours} h:       ${stats.tooYoung} (behalten)`);
  if (before) console.log(`  nach ${before}:   ${stats.afterBefore} (behalten, --before)`);
  if (stats.overMax) console.log(`  über --max:             ${stats.overMax} (diesmal nicht)`);
  console.log(`  ZU LÖSCHEN:             ${stats.orphans} (${mb(orphans)} MB), davon ohne Uploader-ACL: ${orphans.filter((f) => uploadersOf(f).length === 0).length}`);
  for (const [m, v] of Object.entries(byMonth).sort()) {
    console.log(`    ${m}: ${String(v.n).padStart(5)}  ${(v.bytes / 1024 / 1024).toFixed(1)} MB`);
  }
  if (missingRefs) console.log(`Hinweis: ${missingRefs} referenzierte File-IDs fehlen im Bucket (kaputte Anzeige, nicht Teil dieses Skripts).`);
  if (LIST) {
    for (const f of orphans) console.log(`  ${f.$id}  ${f.$createdAt}  ${f.mimeType}  ${f.sizeOriginal} B  uploader=${uploadersOf(f).join(',') || '-'}`);
  }

  if (DRY || orphans.length === 0) return;

  // 3. Backup (Metadaten) schreiben, dann löschen.
  const dir = join(dirname(fileURLToPath(import.meta.url)), 'backups');
  mkdirSync(dir, { recursive: true });
  const file = join(dir, `orphaned-media-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  writeFileSync(file, JSON.stringify({
    projectId, bucketId: BUCKET_MEDIA, createdAt: new Date().toISOString(), minAgeHours, before,
    files: orphans.map((f) => ({
      $id: f.$id, name: f.name, mimeType: f.mimeType, sizeOriginal: f.sizeOriginal,
      $createdAt: f.$createdAt, $permissions: f.$permissions,
    })),
  }, null, 2));
  console.log(`\nBackup (Metadaten): ${file}`);

  let deleted = 0; let gone = 0; let failed = 0;
  for (let i = 0; i < orphans.length; i += 5) {
    const results = await Promise.allSettled(
      orphans.slice(i, i + 5).map((f) => storage.deleteFile(BUCKET_MEDIA, f.$id)),
    );
    for (const [k, r] of results.entries()) {
      if (r.status === 'fulfilled') deleted++;
      else if (r.reason?.code === 404) gone++;
      else { failed++; console.error(`  ✗ ${orphans[i + k].$id}: ${r.reason?.message}`); }
    }
    if ((i / 5) % 40 === 0) console.log(`  … ${deleted + gone + failed}/${orphans.length}`);
  }
  console.log(`\nGelöscht: ${deleted}, schon weg: ${gone}, Fehler: ${failed}`);
  if (failed) process.exitCode = 1;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch((e) => { console.error(e); process.exit(1); });
}
