/**
 * Nur lesender Abgleich der Antwortformen, die die Functions vom SDK bekommen.
 *
 * Ruft je einen kleinen List-/Get-Aufruf für Documents, Attribute, TablesDB-Rows/Columns
 * (falls das SDK TablesDB kennt), Teams/Memberships,
 * Functions/Executions, Users und Storage-Files auf und gibt pro Antwort nur die
 * Feldnamen mit JS-Typ aus (keine Werte — Member-/User-Docs enthalten Personendaten).
 * Schreibt nichts.
 *
 * Nutzung (aus appwrite/, braucht APPWRITE_ENDPOINT/PROJECT_ID/API_KEY in .env):
 *   node check-sdk-responses.js                     # SDK aus node_modules
 *   node check-sdk-responses.js --sdk=<pfad>        # anderes node-appwrite (Paketordner),
 *                                                   # z. B. 14.2 zum Vergleich der Formate
 *   node check-sdk-responses.js --json > out.json   # maschinenlesbar (für diff)
 */
import { config } from 'dotenv';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
config({ path: join(__dirname, '.env') });

const arg = (name) => process.argv.find((a) => a.startsWith(`--${name}=`))?.split('=').slice(1).join('=');
const asJson = process.argv.includes('--json');
const require = createRequire(import.meta.url);
const sdkPath = arg('sdk') ? resolve(arg('sdk')) : 'node-appwrite';
const sdk = require(sdkPath);
const sdkVersion = require(join(arg('sdk') ? sdkPath : join(__dirname, 'node_modules', 'node-appwrite'), 'package.json')).version;
const { Client, Databases, Teams, Functions, Users, Storage, Query } = sdk;

const DB_ID = 'guardian';
const BUCKET_MEDIA = '6a02e524000954c9f1de';

const client = new Client()
  .setEndpoint(process.env.APPWRITE_ENDPOINT)
  .setProject(process.env.APPWRITE_PROJECT_ID)
  .setKey(process.env.APPWRITE_API_KEY);
const db = new Databases(client);
const teams = new Teams(client);
const functions = new Functions(client);
const users = new Users(client);
const storage = new Storage(client);

const typeOf = (v) => (v === null ? 'null' : Array.isArray(v) ? 'array' : typeof v);
// Feldname → Typ, sortiert. Bei Listen-Antworten zusätzlich der erste Eintrag.
const shape = (o) => Object.fromEntries(Object.keys(o ?? {}).sort().map((k) => [k, typeOf(o[k])]));

const out = { sdkVersion, results: {} };
const check = async (label, fn, itemsKey) => {
  try {
    const r = await fn();
    const entry = { shape: shape(r) };
    if (itemsKey) {
      entry.total = r.total;
      entry.itemCount = r[itemsKey]?.length;
      entry.item = shape(r[itemsKey]?.[0]);
    }
    out.results[label] = entry;
    return r;
  } catch (e) {
    out.results[label] = { error: `${e.code ?? ''} ${e.type ?? ''} ${e.message}`.trim() };
    return null;
  }
};

const members = await check('databases.listDocuments(members)',
  () => db.listDocuments(DB_ID, 'members', [Query.limit(1)]), 'documents');
const memberId = members?.documents?.[0]?.$id;
if (memberId) await check('databases.getDocument(members)', () => db.getDocument(DB_ID, 'members', memberId));
await check('databases.listDocuments(conversations, orderDesc)',
  () => db.listDocuments(DB_ID, 'conversations', [Query.orderDesc('$createdAt'), Query.limit(1)]), 'documents');

// Integer-Attribute: min/max = Int64-Grenzen → mit json-bigint (SDK ≥ 23) BigInt
const attrs = await check('databases.listAttributes(members)', () => db.listAttributes(DB_ID, 'members'), 'attributes');
if (attrs) {
  out.results['attributes: bigint-Felder'] = attrs.attributes.flatMap((a) =>
    Object.entries(a).filter(([, v]) => typeof v === 'bigint').map(([k]) => `${a.key}.${k}`));
}

// Seit 2026-12 nutzen alle Functions TablesDB (docs/ops/functions-tablesdb.md): dieselben Abfragen
// über die Zeilen-API. Nur bei SDKs mit TablesDB, damit --sdk=<ältere Version> weiter läuft.
if (sdk.TablesDB) {
  const tdb = new sdk.TablesDB(client);
  const rows = await check('tablesdb.listRows(members)',
    () => tdb.listRows(DB_ID, 'members', [Query.limit(1)]), 'rows');
  const rowId = rows?.rows?.[0]?.$id;
  if (rowId) await check('tablesdb.getRow(members)', () => tdb.getRow(DB_ID, 'members', rowId));
  await check('tablesdb.listRows(conversations, orderDesc)',
    () => tdb.listRows(DB_ID, 'conversations', [Query.orderDesc('$createdAt'), Query.limit(1)]), 'rows');
  const cols = await check('tablesdb.listColumns(members)', () => tdb.listColumns(DB_ID, 'members'), 'columns');
  if (cols) {
    out.results['columns: bigint-Felder'] = cols.columns.flatMap((a) =>
      Object.entries(a).filter(([, v]) => typeof v === 'bigint').map(([k]) => `${a.key}.${k}`));
  }
}

const teamList = await check('teams.list', () => teams.list([Query.limit(1)]), 'teams');
const teamId = teamList?.teams?.[0]?.$id;
if (teamId) {
  await check('teams.get', () => teams.get(teamId));
  await check('teams.listMemberships', () => teams.listMemberships(teamId, [Query.limit(1)]), 'memberships');
}

await check('functions.list', () => functions.list([Query.limit(1)]), 'functions');
await check('functions.listExecutions(daily-error-report)',
  () => functions.listExecutions('daily-error-report', [Query.limit(1)]), 'executions');

const userList = await check('users.list', () => users.list([Query.limit(1)]), 'users');
const userId = userList?.users?.[0]?.$id;
if (userId) await check('users.get', () => users.get(userId));

const files = await check('storage.listFiles(media)', () => storage.listFiles(BUCKET_MEDIA, [Query.limit(1)]), 'files');
const fileId = files?.files?.[0]?.$id;
if (fileId) await check('storage.getFile(media)', () => storage.getFile(BUCKET_MEDIA, fileId));

if (asJson) {
  console.log(JSON.stringify(out, null, 2));
} else {
  console.log(`node-appwrite ${sdkVersion}\n`);
  for (const [label, r] of Object.entries(out.results)) {
    console.log(`── ${label}`);
    console.log(JSON.stringify(r, null, 2).split('\n').map((l) => `   ${l}`).join('\n'));
  }
}
