/**
 * Release-Review 224, Paket 2 — Bestand an die neuen Server-Regeln anpassen:
 *
 *   reports  Meldungs-ACL = read/update team(sup_<orgId>) + read user(Melder)
 *            (vorher Momentaufnahme einzelner Admin/Mod-uids → abgesetzte
 *            Moderatoren behielten Zugriff). Wie on-new-report.
 *   emails   Member-Docs ohne E-Mail, wenn das Mitglied `hideEmail` gesetzt
 *            hat oder Kind ist (Rolle `child`). Das Member-Doc ist für die
 *            ganze Org per API lesbar; ein reines Anzeige-Flag schützt nichts.
 *
 * Idempotent & wiederholbar. Standardmäßig Dry-Run.
 *
 * Nutzung (aus appwrite/, .env wie setup.js):
 *   node harden-review-224.js [--step=reports|emails]                Dry-Run
 *   node harden-review-224.js [--step=…] --confirm=<projectId>       ausführen (Backup nach backups/review224-<ts>.json)
 *   node harden-review-224.js --rollback=<backup.json> --confirm=<projectId>
 *                                                                    alte ACLs/E-Mails zurück
 */

import { config } from 'dotenv';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Client, Databases, Permission, Role, Query } from 'node-appwrite';

config();

const DB_ID = 'guardian';
const projectId = process.env.APPWRITE_PROJECT_ID;
const args = process.argv.slice(2);
const argValue = (name) => args.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3);
const confirmArg = argValue('confirm');
const CONFIRMED = confirmArg !== undefined && confirmArg === projectId;
const DRY = !CONFIRMED;
const STEP = argValue('step');
const ROLLBACK_FILE = argValue('rollback');

if (confirmArg !== undefined && !CONFIRMED) {
  console.error(`✗ --confirm stimmt nicht mit APPWRITE_PROJECT_ID (${projectId}) überein. Abbruch.`);
  process.exit(1);
}
if (STEP && !['reports', 'emails'].includes(STEP)) {
  console.error('✗ --step muss reports oder emails sein');
  process.exit(1);
}

const db = new Databases(new Client()
  .setEndpoint(process.env.APPWRITE_ENDPOINT)
  .setProject(projectId)
  .setKey(process.env.APPWRITE_API_KEY));

const reportPerms = (orgId, reporterUid) => [
  Permission.read(Role.team(`sup_${orgId}`)),
  Permission.update(Role.team(`sup_${orgId}`)),
  ...(reporterUid ? [Permission.read(Role.user(reporterUid))] : []),
];

function samePerms(a, b) {
  if ((a?.length ?? 0) !== b.length) return false;
  const sa = [...a].sort();
  const sb = [...b].sort();
  return sa.every((v, i) => v === sb[i]);
}

async function eachDocument(col, queries, fn) {
  let cursor = null;
  for (;;) {
    const q = [...queries, Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const page = await db.listDocuments(DB_ID, col, q);
    for (const d of page.documents) await fn(d);
    if (page.documents.length < 100) break;
    cursor = page.documents.at(-1).$id;
  }
}

async function main() {
  console.log(`=== harden-review-224 — Projekt ${projectId} — ${DRY ? 'DRY RUN' : 'LIVE'} ===\n`);

  if (ROLLBACK_FILE) {
    const backup = JSON.parse(readFileSync(ROLLBACK_FILE, 'utf8'));
    if (backup.projectId !== projectId) throw new Error(`Backup gehört zu ${backup.projectId}`);
    for (const e of backup.entries) {
      console.log(`  ↩ ${e.col}/${e.id}`);
      if (DRY) continue;
      if (e.col === 'reports') await db.updateDocument(DB_ID, 'reports', e.id, {}, e.permissions);
      else await db.updateDocument(DB_ID, 'members', e.id, { email: e.email });
    }
    return;
  }

  const plan = [];

  if (!STEP || STEP === 'reports') {
    let total = 0;
    await eachDocument('reports', [], async (r) => {
      total++;
      if (!r.orgId) { console.log(`! reports/${r.$id}: ohne orgId — nicht geändert`); return; }
      const want = reportPerms(r.orgId, r.reportedByUid);
      if (samePerms(r.$permissions ?? [], want)) return;
      plan.push({ col: 'reports', id: r.$id, from: r.$permissions ?? [], to: want });
    });
    console.log(`reports: ${total} geprüft`);
  }

  if (!STEP || STEP === 'emails') {
    let total = 0;
    const seen = new Set();
    const consider = async (m) => {
      if (seen.has(m.$id)) return;
      seen.add(m.$id);
      total++;
      if (m.email && (m.hideEmail === true || m.role === 'child')) {
        plan.push({ col: 'members', id: m.$id, email: m.email, reason: m.role === 'child' ? 'child' : 'hideEmail' });
      }
    };
    await eachDocument('members', [Query.equal('hideEmail', true)], consider);
    await eachDocument('members', [Query.equal('role', 'child')], consider);
    console.log(`members: ${total} mit hideEmail/Kind-Rolle geprüft`);
  }

  console.log(`\n${plan.length} Änderung(en):`);
  for (const p of plan) {
    if (p.col === 'reports') console.log(`~ reports/${p.id}  ${JSON.stringify(p.from)} → ${JSON.stringify(p.to)}`);
    else console.log(`~ members/${p.id}  E-Mail entfernen (${p.reason})`);
  }

  if (DRY) {
    if (plan.length) console.log(`\nAusführen: node harden-review-224.js${STEP ? ` --step=${STEP}` : ''} --confirm=${projectId}`);
    return;
  }

  const dir = join(dirname(fileURLToPath(import.meta.url)), 'backups');
  mkdirSync(dir, { recursive: true });
  const file = join(dir, `review224-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  writeFileSync(file, JSON.stringify({ projectId, createdAt: new Date().toISOString(),
    entries: plan.map((p) => (p.col === 'reports'
      ? { col: p.col, id: p.id, permissions: p.from }
      : { col: p.col, id: p.id, email: p.email })) }, null, 2));
  console.log(`\nBackup: ${file}`);

  let ok = 0;
  for (const p of plan) {
    try {
      if (p.col === 'reports') await db.updateDocument(DB_ID, 'reports', p.id, {}, p.to);
      else await db.updateDocument(DB_ID, 'members', p.id, { email: '' });
      ok++;
    } catch (e) {
      console.error(`✗ ${p.col}/${p.id}: ${e.message}`);
    }
  }
  console.log(`✓ ${ok}/${plan.length} umgestellt`);
}

main().catch((e) => { console.error(e); process.exit(1); });
