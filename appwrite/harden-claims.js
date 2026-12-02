/**
 * Release-Review 224 (K-A): Eltern-Kind-Anfragen (`claim_requests`) dürfen
 * für niemanden `update` tragen — sonst schreibt das angefragte Konto
 * `toUid` auf ein Opfer um und macht es per `status: confirmed` zum
 * Kind-Konto. Den Status setzt nur `self-service/respondClaim` (API-Key).
 *
 * Soll je Doc: read+delete user(fromUid), read user(toUid). Sonst nichts.
 * Docs, bei denen fromUid/toUid fehlen, werden nur gemeldet.
 *
 * Bestätigte Claims bekommen dabei `linkedAt` (Attribut vorher per
 * `node setup.js` anlegen!), damit on-claim-confirmed sie nie erneut
 * verarbeitet.
 *
 * Idempotent & wiederholbar. Standardmäßig Dry-Run. Das ACL-Update löst ein
 * update-Event aus; on-claim-confirmed ignoriert alles außer `confirmed`
 * (und bereits verknüpfte Paare).
 *
 * Nutzung (aus appwrite/, .env wie setup.js):
 *   node harden-claims.js                              Dry-Run
 *   node harden-claims.js --confirm=<projectId>        umstellen (Backup nach backups/claims-acl-<ts>.json)
 *   node harden-claims.js --rollback=<backup.json> --confirm=<projectId>
 *                                                      alte ACLs zurück (öffnet die Lücke wieder — nur Notfall)
 */

import { config } from 'dotenv';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Client, Databases, Permission, Role, Query } from 'node-appwrite';

config();

const DB_ID = 'guardian';
const COL = 'claim_requests';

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

const db = new Databases(new Client()
  .setEndpoint(process.env.APPWRITE_ENDPOINT)
  .setProject(projectId)
  .setKey(process.env.APPWRITE_API_KEY));

const desiredPerms = (c) => [
  Permission.read(Role.user(c.fromUid)),
  Permission.delete(Role.user(c.fromUid)),
  Permission.read(Role.user(c.toUid)),
];

function samePerms(a, b) {
  if ((a?.length ?? 0) !== b.length) return false;
  const sa = [...a].sort();
  const sb = [...b].sort();
  return sa.every((v, i) => v === sb[i]);
}

async function main() {
  console.log(`=== harden-claims — Projekt ${projectId} — ${DRY ? 'DRY RUN' : 'LIVE'} ===\n`);

  if (ROLLBACK_FILE) {
    const backup = JSON.parse(readFileSync(ROLLBACK_FILE, 'utf8'));
    if (backup.projectId !== projectId) throw new Error(`Backup gehört zu ${backup.projectId}`);
    for (const e of backup.entries) {
      console.log(`  ↩ ${e.id}`);
      if (!DRY) await db.updateDocument(DB_ID, COL, e.id, {}, e.permissions);
    }
    return;
  }

  const plan = [];
  const broken = [];
  let cursor = null;
  let total = 0;
  for (;;) {
    const q = [Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const page = await db.listDocuments(DB_ID, COL, q);
    for (const c of page.documents) {
      total++;
      if (!c.fromUid || !c.toUid) { broken.push(c); continue; }
      const want = desiredPerms(c);
      // Bestätigte Claims im SELBEN Schreibvorgang als verarbeitet markieren:
      // das ACL-Update löst on-claim-confirmed aus, und ohne linkedAt würde
      // eine inzwischen aufgehobene Verknüpfung wiederhergestellt.
      const data = c.status === 'confirmed' && !c.linkedAt ? { linkedAt: c.$updatedAt } : {};
      if (!samePerms(c.$permissions ?? [], want) || Object.keys(data).length) {
        plan.push({ id: c.$id, status: c.status, from: c.$permissions ?? [], to: want, data });
      }
    }
    if (page.documents.length < 100) break;
    cursor = page.documents.at(-1).$id;
  }

  console.log(`${total} Claims geprüft, ${plan.length} abweichend, ${broken.length} ohne fromUid/toUid`);
  for (const p of plan) {
    console.log(`~ ${p.id} [${p.status}]${p.data.linkedAt ? ' + linkedAt' : ''}`);
    console.log(`    ist:  ${JSON.stringify(p.from)}`);
    console.log(`    soll: ${JSON.stringify(p.to)}`);
  }
  for (const b of broken) console.log(`! ${b.$id}: fromUid/toUid fehlt — nicht geändert`);

  if (DRY) {
    if (plan.length) console.log(`\nAusführen: node harden-claims.js --confirm=${projectId}`);
    return;
  }

  const dir = join(dirname(fileURLToPath(import.meta.url)), 'backups');
  mkdirSync(dir, { recursive: true });
  const file = join(dir, `claims-acl-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  writeFileSync(file, JSON.stringify({ projectId, createdAt: new Date().toISOString(),
    entries: plan.map((p) => ({ id: p.id, permissions: p.from })) }, null, 2));
  console.log(`\nBackup: ${file}`);
  let ok = 0;
  for (const p of plan) {
    try {
      await db.updateDocument(DB_ID, COL, p.id, p.data, p.to);
      ok++;
    } catch (e) {
      console.error(`✗ ${p.id}: ${e.message}`);
    }
  }
  console.log(`✓ ${ok}/${plan.length} ACLs umgestellt`);
}

main().catch((e) => { console.error(e); process.exit(1); });
