/**
 * Prüft, ob Databases- und TablesDB-Schreibzugriffe dieselben Events und
 * Realtime-Channels erzeugen.
 *
 * Hintergrund: Die App schreibt seit der TablesDB-Umstellung über
 * `/tablesdb/...`, die Function-Trigger in `appwrite.config.json` und die
 * Realtime-Channels der App lauten aber noch auf
 * `databases.<db>.collections.<c>.documents...`. Das funktioniert nur, solange
 * der Server bei jedem Schreibzugriff **beide** Event-Familien erzeugt und auf
 * **allen** Channel-Familien zustellt (Server 1.9.10: ja, geprüft 2026-12-05).
 * Nach jedem Server-Upgrade (insbesondere 2.x) erneut ausführen.
 *
 * Ablauf: legt eine eigene, temporäre Datenbank `evtest_<zeit>` an (nicht
 * `guardian`), abonniert alle Channel-Varianten über Realtime, schreibt über
 * beide APIs und löscht die Datenbank am Ende wieder (auch bei Fehlern).
 *
 * Voraussetzungen: node-appwrite ≥ 18 (TablesDB), Node ≥ 22 (globales
 * WebSocket), `.env` mit APPWRITE_ENDPOINT / APPWRITE_PROJECT_ID /
 * APPWRITE_API_KEY (Scopes databases.*, collections.*, attributes.*,
 * documents.* bzw. tables.*, rows.*).
 *
 * Ausführen:  node check-tablesdb-events.mjs
 * Exit-Code 0 = alle Erwartungen erfüllt, 1 = Abweichung (Details im Output).
 */

import { config } from 'dotenv';
import * as sdk from 'node-appwrite';

config();

const { Client, Databases, TablesDB, Permission, Role, ID } = sdk;
if (!TablesDB) {
  console.error('node-appwrite ohne TablesDB — mindestens Version 18 installieren.');
  process.exit(1);
}
if (typeof WebSocket === 'undefined') {
  console.error('Kein globales WebSocket — Node ≥ 22 verwenden.');
  process.exit(1);
}

const endpoint = process.env.APPWRITE_ENDPOINT.replace(/^http:\/\//, 'https://');
const project = process.env.APPWRITE_PROJECT_ID;
const client = new Client().setEndpoint(endpoint).setProject(project).setKey(process.env.APPWRITE_API_KEY);
const db = new Databases(client);
const tdb = new TablesDB(client);

const DB = `evtest_${Date.now().toString(36)}`;
const COL = 'items';
const perms = [Permission.read(Role.any())];
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Channel-Varianten, die zugestellt werden müssen. Die ersten beiden nutzt die
// App heute, die übrigen sind die TablesDB-Namen.
const subs = {
  legacy_docs: [`databases.${DB}.collections.${COL}.documents`],
  legacy_doc_generic: ['documents'],
  tables_db_rows: [`databases.${DB}.tables.${COL}.rows`],
  tablesdb_rows: [`tablesdb.${DB}.tables.${COL}.rows`],
  rows_generic: ['rows'],
};

// Schritt → Aktion im Event-Namen.
const STEPS = [
  ['legacy createDocument', 'create'],
  ['TablesDB createRow', 'create'],
  ['TablesDB updateRow', 'update'],
  ['TablesDB deleteRow', 'delete'],
  ['legacy deleteDocument', 'delete'],
];

const received = [];
let step = 'setup';

async function main() {
  console.log(`Test-Datenbank: ${DB}`);
  await db.create(DB, 'Event-Test (temporär)');
  await db.createCollection(DB, COL, 'items', [], true);
  await db.createStringAttribute(DB, COL, 'name', 50, false);
  for (let i = 0; i < 30; i++) {
    const a = await db.getAttribute(DB, COL, 'name');
    if (a.status === 'available') break;
    await sleep(1000);
  }

  const wsUrl = endpoint.replace(/^https/, 'wss') + `/realtime?project=${encodeURIComponent(project)}`;
  const ws = new WebSocket(wsUrl);
  const subIdToName = {};
  await new Promise((resolve, reject) => {
    const t = setTimeout(() => reject(new Error('Realtime: kein connected nach 15 s')), 15000);
    ws.onmessage = (ev) => {
      const msg = JSON.parse(ev.data);
      if (msg.type === 'connected') {
        const rows = Object.entries(subs).map(([name, channels]) => {
          const id = `sub_${name}`;
          subIdToName[id] = name;
          return { subscriptionId: id, channels, queries: [] };
        });
        ws.send(JSON.stringify({ type: 'subscribe', data: rows }));
        clearTimeout(t);
        setTimeout(resolve, 1500);
      } else if (msg.type === 'event') {
        received.push({
          step,
          subscriptions: (msg.data.subscriptions || []).map((s) => subIdToName[s] || s),
          channels: msg.data.channels,
          events: msg.data.events,
        });
      } else if (msg.type === 'error') {
        console.log('Realtime-Fehler:', JSON.stringify(msg.data));
      }
    };
    ws.onerror = (e) => reject(new Error('WebSocket-Fehler: ' + (e.message || e.type)));
  });

  step = STEPS[0][0];
  const a = await db.createDocument(DB, COL, ID.unique(), { name: 'a' }, perms);
  await sleep(2500);
  step = STEPS[1][0];
  const b = await tdb.createRow({ databaseId: DB, tableId: COL, rowId: ID.unique(), data: { name: 'b' }, permissions: perms });
  await sleep(2500);
  step = STEPS[2][0];
  await tdb.updateRow({ databaseId: DB, tableId: COL, rowId: b.$id, data: { name: 'b2' } });
  await sleep(2500);
  step = STEPS[3][0];
  await tdb.deleteRow({ databaseId: DB, tableId: COL, rowId: b.$id });
  await sleep(2500);
  step = STEPS[4][0];
  await db.deleteDocument(DB, COL, a.$id);
  await sleep(2500);
  ws.close();

  let ok = true;
  for (const [s, action] of STEPS) {
    const msgs = received.filter((r) => r.step === s);
    const gotSubs = new Set(msgs.flatMap((m) => m.subscriptions));
    const events = new Set(msgs.flatMap((m) => m.events));
    // Diese Form steht in den Triggern von appwrite.config.json
    // (z. B. databases.guardian.collections.chat_messages.documents.*.create).
    const legacyTrigger = `databases.${DB}.collections.${COL}.documents.*.${action}`;
    const tablesTrigger = `databases.${DB}.tables.${COL}.rows.*.${action}`;
    const missingSubs = Object.keys(subs).filter((n) => !gotSubs.has(n));
    const missingEvents = [legacyTrigger, tablesTrigger].filter((e) => !events.has(e));

    const pass = msgs.length > 0 && !missingSubs.length && !missingEvents.length;
    ok &&= pass;
    console.log(`\n${pass ? 'OK  ' : 'FEHL'} ${s}: ${msgs.length} Realtime-Nachricht(en)`);
    if (missingSubs.length) console.log('  nicht zugestellt auf:', missingSubs.join(', '));
    if (missingEvents.length) console.log('  Events fehlen:', missingEvents.join(', '));
    if (!pass || process.argv.includes('--verbose')) {
      console.log('  Channels:', [...new Set(msgs.flatMap((m) => m.channels))].join(', '));
      console.log('  Events:\n    ' + [...events].map((e) => e.replace(/[0-9a-f]{20}/g, '<id>')).join('\n    '));
    }
  }
  console.log(ok
    ? '\nErgebnis: beide APIs erzeugen beide Event-Familien auf allen Channels.'
    : '\nErgebnis: ABWEICHUNG — Trigger/Channels vor dem nächsten App-Release prüfen.');
  if (!ok) process.exitCode = 1;
}

try {
  await main();
} catch (e) {
  console.error('FEHLER:', e.message);
  process.exitCode = 1;
} finally {
  try {
    await db.delete(DB);
    console.log(`\nTest-Datenbank ${DB} gelöscht.`);
  } catch (e) {
    console.error(`Aufräumen fehlgeschlagen (${DB} manuell löschen):`, e.message);
  }
}
