/**
 * Migration Phase 2 der Collection-Härtung (Org-Daten), Stufe 1.
 * Siehe docs/security/collection-acl-hardening.md §9.
 *
 * Soll (deckungsgleich mit sync-supervisor-team, org-action, admin-member-action,
 * process-my-invitations, on-parent-consent, self-service):
 *   Teams
 *     org_<orgId>  = aktive Mitglieder der Org
 *     sup_<orgId>  = aktive Admins + Moderatoren
 *   Doc-ACLs
 *     organizations/{orgId}   read team(org_<orgId>)
 *     members/{orgId}_{uid}   read team(org_<orgId>) + read user(uid) + read user(<guardian>)
 *     announcements/*         read team(org_<orgId>)
 *     audit_log/*             read team(sup_<orgId>)
 *
 * Danach: node fix-permissions.js --phase2=read (Collection-read weg).
 *
 * Idempotent. Standardmäßig Dry-Run.
 *
 * Nutzung (aus appwrite/, .env wie setup.js):
 *   node restrict-org-data.js
 *   node restrict-org-data.js --only=teams,organizations,members,announcements,audit_log
 *   node restrict-org-data.js --confirm=<projectId>
 */

import { config } from 'dotenv';
import { Client, Databases, Teams, Permission, Role, Query } from 'node-appwrite';

config();

const DB_ID = 'guardian';
const PARTS = ['teams', 'organizations', 'members', 'announcements', 'audit_log'];

const projectId = process.env.APPWRITE_PROJECT_ID;
const confirmArg = process.argv.find((a) => a.startsWith('--confirm='));
const CONFIRMED = confirmArg && confirmArg.split('=')[1] === projectId;
const DRY = !CONFIRMED;
const onlyArg = process.argv.find((a) => a.startsWith('--only='));
const ONLY = onlyArg ? onlyArg.split('=')[1].split(',').map((s) => s.trim()).filter(Boolean) : PARTS;

if (confirmArg && !CONFIRMED) {
  console.error(`✗ --confirm stimmt nicht mit APPWRITE_PROJECT_ID (${projectId}) überein. Abbruch.`);
  process.exit(1);
}
const unknown = ONLY.filter((p) => !PARTS.includes(p));
if (unknown.length) {
  console.error(`✗ Unbekannte Teile: ${unknown.join(', ')} (erlaubt: ${PARTS.join(', ')})`);
  process.exit(1);
}

const client = new Client()
  .setEndpoint(process.env.APPWRITE_ENDPOINT)
  .setProject(projectId)
  .setKey(process.env.APPWRITE_API_KEY);
const db = new Databases(client);
const teams = new Teams(client);

const orgTeam = (orgId) => `org_${orgId}`;
const supTeam = (orgId) => `sup_${orgId}`;
const orgPerms = (orgId) => [Permission.read(Role.team(orgTeam(orgId)))];
const memberPerms = (m) => [
  Permission.read(Role.team(orgTeam(m.orgId))),
  Permission.read(Role.user(m.uid)),
  ...[...new Set(m.guardianUids ?? [])].filter((g) => g && g !== m.uid).map((g) => Permission.read(Role.user(g))),
];
const annPerms = (a) => [Permission.read(Role.team(orgTeam(a.orgId)))];
const auditPerms = (a) => [Permission.read(Role.team(supTeam(a.orgId)))];

function samePerms(a, b) {
  if ((a?.length ?? 0) !== b.length) return false;
  const sa = [...a].sort();
  const sb = [...b].sort();
  return sa.every((v, i) => v === sb[i]);
}

async function eachDocument(col, fn) {
  let cursor = null;
  do {
    const q = [Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const r = await db.listDocuments(DB_ID, col, q);
    for (const d of r.documents) await fn(d);
    cursor = r.documents.length === 100 ? r.documents.at(-1).$id : null;
  } while (cursor);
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

const findings = [];

async function reconcileTeam(teamId, desiredUids) {
  let exists = true;
  try {
    await teams.get(teamId);
  } catch (e) {
    if (e.code !== 404) throw e;
    exists = false;
  }
  const current = exists ? await listAllMemberships(teamId) : [];
  const have = new Map(current.map((m) => [m.userId, m.$id]));
  const want = new Set(desiredUids);
  const add = [...want].filter((u) => !have.has(u));
  const remove = [...have.keys()].filter((u) => !want.has(u));
  if (exists && add.length === 0 && remove.length === 0) return false;
  console.log(`  ~ ${teamId}: ${exists ? '' : 'anlegen, '}+[${add.join(',')}] −[${remove.join(',')}]`);
  if (DRY) return true;
  if (!exists) await teams.create(teamId, teamId.startsWith('org_') ? `Org ${teamId.slice(4)}` : `Supervisors ${teamId.slice(4)}`);
  for (const u of add) {
    try {
      await teams.createMembership(teamId, ['member'], undefined, u);
    } catch (e) {
      if (e.code !== 409) console.error(`    ✗ add ${u}: ${e.message}`);
    }
  }
  for (const u of remove) {
    try {
      await teams.deleteMembership(teamId, have.get(u));
    } catch (e) {
      console.error(`    ✗ remove ${u}: ${e.message}`);
    }
  }
  return true;
}

async function setPerms(col, doc, desired) {
  if (samePerms(doc.$permissions, desired)) return false;
  console.log(`  ~ ${col}/${doc.$id}: ${(doc.$permissions ?? []).join(' ') || '(keine)'}  →  ${desired.join(' ')}`);
  if (!DRY) {
    try {
      await db.updateDocument(DB_ID, col, doc.$id, {}, desired);
    } catch (e) {
      console.error(`    ✗ ${e.message}`);
    }
  }
  return true;
}

async function main() {
  console.log('=== restrict-org-data (Phase 2, Stufe 1) ===');
  console.log(`Projekt: ${projectId}`);
  console.log(`Modus:   ${DRY ? 'DRY RUN (keine Änderungen)' : 'LIVE'}`);
  console.log(`Teile:   ${ONLY.join(', ')}\n`);

  const orgs = new Map();
  await eachDocument('organizations', async (o) => orgs.set(o.$id, o));
  const members = [];
  await eachDocument('members', async (m) => members.push(m));
  const active = (m) => (m.status ?? 'active') === 'active';

  if (ONLY.includes('teams')) {
    console.log('Teil teams');
    let changed = 0;
    for (const orgId of orgs.keys()) {
      const ms = members.filter((m) => m.orgId === orgId && active(m));
      if (await reconcileTeam(orgTeam(orgId), ms.map((m) => m.uid))) changed++;
      const sups = ms.filter((m) => m.role === 'admin' || m.role === 'moderator');
      if (await reconcileTeam(supTeam(orgId), sups.map((m) => m.uid))) changed++;
      const memberUids = new Set(orgs.get(orgId).memberUids ?? []);
      const activeUids = new Set(ms.map((m) => m.uid));
      const diff = [...memberUids].filter((u) => !activeUids.has(u))
        .concat([...activeUids].filter((u) => !memberUids.has(u)));
      if (diff.length) findings.push(`organizations/${orgId}: memberUids ≠ aktive Member-Docs (${diff.join(',')})`);
    }
    console.log(`  Orgs: ${orgs.size}  Teams geändert: ${changed}\n`);
  }

  if (ONLY.includes('organizations')) {
    console.log('Teil organizations');
    let changed = 0;
    for (const o of orgs.values()) if (await setPerms('organizations', o, orgPerms(o.$id))) changed++;
    console.log(`  Orgs: ${orgs.size}  ACL geändert: ${changed}\n`);
  }

  if (ONLY.includes('members')) {
    console.log('Teil members');
    let changed = 0;
    for (const m of members) {
      if (!orgs.has(m.orgId)) findings.push(`members/${m.$id}: Org ${m.orgId} existiert nicht`);
      if (await setPerms('members', m, memberPerms(m))) changed++;
    }
    console.log(`  Member-Docs: ${members.length}  ACL geändert: ${changed}\n`);
  }

  for (const [part, col, perms] of [['announcements', 'announcements', annPerms], ['audit_log', 'audit_log', auditPerms]]) {
    if (!ONLY.includes(part)) continue;
    console.log(`Teil ${part}`);
    let total = 0;
    let changed = 0;
    await eachDocument(col, async (d) => {
      total++;
      if (!orgs.has(d.orgId)) findings.push(`${col}/${d.$id}: Org ${d.orgId} existiert nicht`);
      if (await setPerms(col, d, perms(d))) changed++;
    });
    console.log(`  Docs: ${total}  ACL geändert: ${changed}\n`);
  }

  console.log(`Auffälligkeiten (${findings.length}, nichts automatisch geändert):`);
  for (const f of findings) console.log(`  ! ${f}`);
  if (DRY) console.log(`\nDry-Run. Ausführen mit --confirm=${projectId}`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
