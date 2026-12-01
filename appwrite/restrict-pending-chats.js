/**
 * Migration Release-Review 182, H4: Teilnehmer nicht genehmigter Chats aus dem
 * Conv-Team nehmen.
 *
 * Bisher war jeder Teilnehmer einer Chat-Anfrage (`status: pending`) sofort im
 * Team `team(convId)` und konnte damit per API vor der Genehmigung Nachrichten
 * schreiben und lesen. Soll (deckungsgleich mit sync-conversation-permissions /
 * sync-supervisor-team):
 *   - Team      = Guardians + Aufsicht (Admin/Moderatoren laut Member-Docs)
 *   - Conv-ACL  = read team(convId) + read user(<jeder Teilnehmer>)
 * Mit der Genehmigung nimmt sync-conversation-permissions die Teilnehmer auf.
 *
 * Betrifft nur `pending` und `rejected`. Idempotent. Standardmäßig Dry-Run.
 *
 * Nutzung (aus appwrite/, .env wie setup.js):
 *   node restrict-pending-chats.js
 *   node restrict-pending-chats.js --confirm=<projectId>
 *
 * Voraussetzung: neue Version von sync-conversation-permissions und
 * sync-supervisor-team ist deployt (sonst setzen die das beim nächsten Event
 * wieder zurück).
 */

import { config } from 'dotenv';
import { Client, Databases, Teams, Permission, Role, Query } from 'node-appwrite';

config();

const DB_ID = 'guardian';
const COL_CONVERSATIONS = 'conversations';
const COL_MEMBERS = 'members';
const COL_MESSAGES = 'chat_messages';

const projectId = process.env.APPWRITE_PROJECT_ID;
const confirmArg = process.argv.find((a) => a.startsWith('--confirm='));
const CONFIRMED = confirmArg && confirmArg.split('=')[1] === projectId;
const DRY = !CONFIRMED;

if (confirmArg && !CONFIRMED) {
  console.error(`✗ --confirm stimmt nicht mit APPWRITE_PROJECT_ID (${projectId}) überein. Abbruch.`);
  process.exit(1);
}

const client = new Client()
  .setEndpoint(process.env.APPWRITE_ENDPOINT)
  .setProject(projectId)
  .setKey(process.env.APPWRITE_API_KEY);
const db = new Databases(client);
const teams = new Teams(client);

const supervisorCache = new Map();
async function orgSupervisors(orgId) {
  if (!supervisorCache.has(orgId)) {
    const r = await db.listDocuments(DB_ID, COL_MEMBERS, [
      Query.equal('orgId', orgId),
      Query.equal('role', ['admin', 'moderator']),
      Query.limit(200),
    ]);
    supervisorCache.set(orgId, r.documents.map((d) => d.uid).filter(Boolean));
  }
  return supervisorCache.get(orgId);
}

async function listAllMemberships(teamId) {
  const all = [];
  let cursor = null;
  for (;;) {
    const q = [Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const page = await teams.listMemberships(teamId, q);
    all.push(...page.memberships);
    if (page.memberships.length < 100) break;
    cursor = page.memberships.at(-1).$id;
  }
  return all;
}

function samePerms(a, b) {
  if ((a?.length ?? 0) !== b.length) return false;
  const sa = [...a].sort();
  const sb = [...b].sort();
  return sa.every((v, i) => v === sb[i]);
}

async function main() {
  console.log('=== restrict-pending-chats ===');
  console.log(`Projekt: ${projectId}`);
  console.log(`Modus:   ${DRY ? 'DRY RUN (keine Änderungen)' : 'LIVE'}\n`);

  let total = 0;
  let changed = 0;
  let cursor = null;
  do {
    const q = [Query.equal('status', ['pending', 'rejected']), Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const page = await db.listDocuments(DB_ID, COL_CONVERSATIONS, q);
    for (const conv of page.documents) {
      total++;
      const participants = [...new Set(conv.participantUids ?? [])].filter(Boolean);
      const supervisors = await orgSupervisors(conv.orgId);
      const desired = new Set([...(conv.guardianUids ?? []), ...supervisors].filter(Boolean));
      const desiredPerms = [
        Permission.read(Role.team(conv.$id)),
        ...participants.map((u) => Permission.read(Role.user(u))),
      ];

      let memberships = [];
      try {
        memberships = await listAllMemberships(conv.$id);
      } catch (e) {
        if (e.code !== 404) throw e;
        console.error(`  ✗ ${conv.$id}: Team fehlt — übersprungen`);
        continue;
      }
      const remove = memberships.filter((m) => m.userId && !desired.has(m.userId));
      const have = new Set(memberships.map((m) => m.userId));
      const add = [...desired].filter((u) => !have.has(u));
      const permsOk = samePerms(conv.$permissions, desiredPerms);
      if (remove.length === 0 && add.length === 0 && permsOk) continue;

      changed++;
      const msgs = await db.listDocuments(DB_ID, COL_MESSAGES, [Query.equal('convId', conv.$id), Query.limit(1)]);
      console.log(`  ~ ${conv.$id} (${conv.status}, ${conv.isGroup ? 'Gruppe' : 'direkt'}, ` +
        `${msgs.total} Nachricht(en), angelegt ${conv.createdAt ?? conv.$createdAt})`);
      if (remove.length) console.log(`      Team −: ${remove.map((m) => m.userId).join(', ')}`);
      if (add.length) console.log(`      Team +: ${add.join(', ')}`);
      if (!permsOk) console.log(`      ACL: ${(conv.$permissions ?? []).join(' ')}  →  ${desiredPerms.join(' ')}`);
      if (DRY) continue;

      for (const u of add) {
        try {
          await teams.createMembership(conv.$id, ['member'], undefined, u);
        } catch (e) {
          if (e.code !== 409 && e.code !== 404) console.error(`      ✗ add ${u}: ${e.message}`);
        }
      }
      for (const m of remove) {
        try {
          await teams.deleteMembership(conv.$id, m.$id);
        } catch (e) {
          console.error(`      ✗ remove ${m.userId}: ${e.message}`);
        }
      }
      if (!permsOk) {
        try {
          await db.updateDocument(DB_ID, COL_CONVERSATIONS, conv.$id, {}, desiredPerms);
        } catch (e) {
          console.error(`      ✗ ACL: ${e.message}`);
        }
      }
    }
    cursor = page.documents.length === 100 ? page.documents.at(-1).$id : null;
  } while (cursor);

  console.log(`\nNicht genehmigte Chats: ${total}  geändert: ${changed}`);
  if (DRY) console.log(`Dry-Run. Ausführen mit --confirm=${projectId}`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
