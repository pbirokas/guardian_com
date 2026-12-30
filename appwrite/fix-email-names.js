/**
 * Release-Review 254 — Anzeigenamen, die eine E-Mail-Adresse sind, auf den
 * Teil vor dem @ kürzen.
 *
 * Konten ohne Profilnamen bekamen bisher ihre volle E-Mail als `displayName`
 * (self-service/ensureUserDoc). Der Name steht in jedem Member-Doc (org-weit
 * lesbar), in Schach-Partien, Systemhinweisen und Pushes — damit war die
 * E-Mail trotz `hideEmail` bzw. bei Kindern für alle sichtbar. Neue Konten
 * bekommen seit Review 254 nur noch den Teil vor dem @.
 *
 * Geändert werden (nur wenn der Name wie eine E-Mail aussieht):
 *   users.displayName, members.displayName, chess_games.whiteName/blackName
 * Seit Release-Review 338 außerdem die kopierten Namen in org-weit bzw. im
 * Chat sichtbaren Daten ohne Ablauf:
 *   announcements.authorName (Pinnwand), polls.createdByName,
 *   scheduled_messages.senderName, invitations.inviterName,
 *   audit_log.actorName, chat_messages.senderName/replyToSenderName/
 *   archivedByName (nur normale Nachrichten)
 * Bewusst nicht:
 *   - Systemnachrichten (`type: 'system'`): ihre Namen sind signiert
 *     (functions/_shared/system-sig.js) — eine Änderung ließe on-new-message
 *     sie als Fälschung löschen. Sie verschwinden mit der Aufbewahrungsfrist.
 *   - claim_requests / org_invite_consents: kurzlebig, nur für die Beteiligten
 *     sichtbar, und ihre update-Events lösen on-claim-confirmed bzw.
 *     on-parent-consent aus.
 *
 * Idempotent & wiederholbar. Standardmäßig Dry-Run.
 *
 * Nutzung (aus appwrite/, .env wie setup.js):
 *   node fix-email-names.js                                  Dry-Run
 *   node fix-email-names.js --confirm=<projectId>            ausführen (Backup nach backups/email-names-<ts>.json)
 *   node fix-email-names.js --rollback=<backup.json> --confirm=<projectId>
 */

import { config } from 'dotenv';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Client, TablesDB, Query } from 'node-appwrite';

config();

const DB_ID = 'guardian';
const projectId = process.env.APPWRITE_PROJECT_ID;
const args = process.argv.slice(2);
const argValue = (name) => args.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3);
const confirmArg = argValue('confirm');
const CONFIRMED = confirmArg !== undefined && confirmArg === projectId;
const DRY = !CONFIRMED;
const ROLLBACK_FILE = argValue('rollback');

if (confirmArg !== undefined && !CONFIRMED) {
  console.error(`✗ --confirm stimmt nicht mit APPWRITE_PROJECT_ID (${projectId}) überein. Abbruch.`);
  process.exit(1);
}

const db = new TablesDB(new Client()
  .setEndpoint(process.env.APPWRITE_ENDPOINT)
  .setProject(projectId)
  .setKey(process.env.APPWRITE_API_KEY));

const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
/** Neuer Name, wenn [name] eine E-Mail ist, sonst null. */
function shortened(name) {
  const n = String(name ?? '').trim();
  if (!EMAIL_RE.test(n)) return null;
  return n.split('@')[0] || 'Mitglied';
}

async function eachDocument(col, queries, fn) {
  let cursor = null;
  for (;;) {
    const q = [...queries, Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const page = await db.listRows(DB_ID, col, q);
    for (const d of page.rows) await fn(d);
    if (page.rows.length < 100) break;
    cursor = page.rows.at(-1).$id;
  }
}

const FIELDS = {
  users: ['displayName'],
  members: ['displayName'],
  chess_games: ['whiteName', 'blackName'],
  announcements: ['authorName'],
  polls: ['createdByName'],
  scheduled_messages: ['senderName'],
  invitations: ['inviterName'],
  audit_log: ['actorName'],
  chat_messages: ['senderName', 'replyToSenderName', 'archivedByName'],
};
/** Zeilen, die nicht angefasst werden dürfen (siehe Kopf). */
const SKIP = {
  chat_messages: (d) => d.type === 'system' || d.senderUid === 'system',
};

async function main() {
  console.log(`=== fix-email-names — Projekt ${projectId} — ${DRY ? 'DRY RUN' : 'LIVE'} ===\n`);

  if (ROLLBACK_FILE) {
    const backup = JSON.parse(readFileSync(ROLLBACK_FILE, 'utf8'));
    if (backup.projectId !== projectId) throw new Error(`Backup gehört zu ${backup.projectId}`);
    for (const e of backup.entries) {
      console.log(`  ↩ ${e.col}/${e.id} ${Object.keys(e.from).join(', ')}`);
      if (!DRY) await db.updateRow(DB_ID, e.col, e.id, e.from);
    }
    return;
  }

  const plan = [];
  for (const [col, fields] of Object.entries(FIELDS)) {
    let total = 0;
    await eachDocument(col, [], async (d) => {
      total++;
      if (SKIP[col]?.(d)) return;
      const from = {};
      const to = {};
      for (const f of fields) {
        const s = shortened(d[f]);
        if (s !== null) { from[f] = d[f]; to[f] = s; }
      }
      if (Object.keys(to).length) plan.push({ col, id: d.$id, from, to });
    });
    console.log(`${col}: ${total} geprüft`);
  }

  console.log(`\n${plan.length} Änderung(en):`);
  for (const p of plan) {
    // Keine Adressen ausgeben — nur Feld und Länge.
    console.log(`~ ${p.col}/${p.id}  ${Object.keys(p.to).join(', ')}`);
  }

  if (DRY) {
    if (plan.length) console.log(`\nAusführen: node fix-email-names.js --confirm=${projectId}`);
    return;
  }

  const dir = join(dirname(fileURLToPath(import.meta.url)), 'backups');
  mkdirSync(dir, { recursive: true });
  const file = join(dir, `email-names-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  writeFileSync(file, JSON.stringify({ projectId, createdAt: new Date().toISOString(),
    entries: plan.map((p) => ({ col: p.col, id: p.id, from: p.from })) }, null, 2));
  console.log(`\nBackup: ${file}`);

  let ok = 0;
  for (const p of plan) {
    try {
      await db.updateRow(DB_ID, p.col, p.id, p.to);
      ok++;
    } catch (e) {
      console.error(`✗ ${p.col}/${p.id}: ${e.message}`);
    }
  }
  console.log(`✓ ${ok}/${plan.length} umbenannt`);
}

main().catch((e) => { console.error(e); process.exit(1); });
