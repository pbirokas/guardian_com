// Mock-Test der Rechte-Logik von conversation-action, self-service, sync-*, admin-member-action.
// node-appwrite wird durch eine In-Memory-Fake-DB ersetzt — nichts geht an den Server.
// Nutzung (aus appwrite/): node test-functions-mock.cjs
const Module = require('module');
const path = require('path');
const assert = require('assert');
const FN = process.argv[2] ?? path.join(__dirname, 'functions');

const store = {}; // col -> id -> doc
const teamsStore = {};
const col = (c) => (store[c] ??= {});
let idc = 0;
const match = (doc, q) => {
  if (q.t === 'equal') { const v = doc[q.a]; return q.v.some((x) => (Array.isArray(v) ? v.includes(x) : v === x)); }
  if (q.t === 'contains') return (doc[q.a] ?? []).some((x) => q.v.includes(x));
  if (q.t === 'notEqual') return doc[q.a] !== q.v[0];
  if (q.t === 'lessThan') return doc[q.a] < q.v[0];
  if (q.t === 'lessThanEqual') return doc[q.a] <= q.v[0];
  return true;
};
class Databases {
  async getDocument(_d, c, id) { const d = col(c)[id]; if (!d) { const e = new Error('nf'); e.code = 404; throw e; } return JSON.parse(JSON.stringify(d)); }
  async listDocuments(_d, c, qs = []) { const f = qs.filter((q) => ['equal', 'contains', 'notEqual', 'lessThan', 'lessThanEqual'].includes(q.t)); const docs = Object.values(col(c)).filter((d) => f.every((q) => match(d, q))); return { total: docs.length, documents: JSON.parse(JSON.stringify(docs)) }; }
  async createDocument(_d, c, id, data, perms = []) { if (col(c)[id]) { const e = new Error('dup'); e.code = 409; throw e; } col(c)[id] = { $id: id, $createdAt: new Date().toISOString(), ...data, $permissions: perms }; return { ...col(c)[id] }; }
  async updateDocument(_d, c, id, data, perms) { const d = col(c)[id]; if (!d) { const e = new Error('nf'); e.code = 404; throw e; } Object.assign(d, data); if (perms) d.$permissions = perms; return { ...d }; }
  async deleteDocument(_d, c, id) { delete col(c)[id]; }
}
// TablesDB-Fake (Fahrplan Schritt 4, docs/ops/functions-tablesdb.md): gleicher Speicher,
// gleiche Positionsparameter. Ruft Databases.prototype zur Laufzeit auf, damit Tests, die
// dort eine Methode ersetzen (z. B. getDocument), auch umgestellte Functions treffen.
class TablesDB {
  async getRow(...a) { return Databases.prototype.getDocument.apply(this, a); }
  async listRows(...a) { const { total, documents } = await Databases.prototype.listDocuments.apply(this, a); return { total, rows: documents }; }
  async createRow(...a) { return Databases.prototype.createDocument.apply(this, a); }
  async updateRow(...a) { return Databases.prototype.updateDocument.apply(this, a); }
  async deleteRow(...a) { return Databases.prototype.deleteDocument.apply(this, a); }
}
class Teams {
  async get(id) { if (!teamsStore[id]) { const e = new Error('nf'); e.code = 404; throw e; } return {}; }
  async create(id) { teamsStore[id] = new Set(); }
  async delete(id) { delete teamsStore[id]; }
  async listMemberships(id) { if (!teamsStore[id]) { const e = new Error('nf'); e.code = 404; throw e; } return { memberships: [...teamsStore[id]].map((u) => ({ userId: u, $id: `${id}:${u}` })) }; }
  async createMembership(id, _r, _e, uid) { if (!teamsStore[id]) { const e = new Error('nf'); e.code = 404; throw e; } if (teamsStore[id].has(uid)) { const e = new Error('dup'); e.code = 409; throw e; } teamsStore[id].add(uid); }
  async deleteMembership(id, mid) { teamsStore[id].delete(mid.split(':')[1]); }
}
const deletedAuth = [];
class Users { async get(id) { return { email: `${id}@X.de`, name: `Name ${id}`, emailVerification: true }; } async delete(id) { deletedAuth.push(id); } }
class Client { setEndpoint() { return this; } setProject() { return this; } setKey() { return this; } }
const Query = { equal: (a, v) => ({ t: 'equal', a, v: [].concat(v) }), contains: (a, v) => ({ t: 'contains', a, v: [].concat(v) }), notEqual: (a, v) => ({ t: 'notEqual', a, v: [].concat(v) }), lessThan: (a, v) => ({ t: 'lessThan', a, v: [v] }), lessThanEqual: (a, v) => ({ t: 'lessThanEqual', a, v: [v] }), limit: () => ({ t: 'limit' }), cursorAfter: () => ({ t: 'c' }), orderDesc: () => ({ t: 'o' }), orderAsc: () => ({ t: 'o' }) };
const Role = { user: (u) => `user:${u}`, team: (t) => `team:${t}`, users: () => 'users' };
const Permission = { read: (r) => `read("${r}")`, update: (r) => `update("${r}")`, delete: (r) => `delete("${r}")` };
const ID = { unique: () => `id${++idc}` };
const files = {}; // fileId -> { $permissions }
class Storage { async getFile(_b, id) { if (!files[id]) { const e = new Error('nf'); e.code = 404; throw e; } return { $id: id, ...files[id] }; } async deleteFile(_b, id) { delete files[id]; } async updateFile(_b, id, _name, perms) { if (!files[id]) { const e = new Error("nf"); e.code = 404; throw e; } if (perms) files[id].$permissions = perms; return { $id: id, ...files[id] }; } }
const executions = [];
const pushes = [];
class Functions { async createExecution(id, body, async) { executions.push({ id, body: JSON.parse(body), async }); return {}; } }
const fake = { Functions, Storage, Client, Databases, TablesDB, Teams, Users, Query, Role, Permission, ID };
const origLoad = Module._load;
Module._load = function (req, ...rest) { if (req === 'node-appwrite') return fake; if (req === 'nodemailer') return {}; if (req === './fcm') return { sendToUsers: async (_db, uids, title, body, data, _log, _error, { tag } = {}) => { pushes.push({ uids, title, body, data, tag }); return new Set(uids); } }; return origLoad.call(this, req, ...rest); };

const load = (n) => require(path.join(FN, n, 'src', 'main.js'));
const call = async (fn, caller, body, event) => {
  let out;
  const res = { json: (b, s = 200) => (out = { s, b }), empty: () => (out = { s: 204 }) };
  await fn({ req: { headers: { 'x-appwrite-user-id': caller, 'x-appwrite-event': event }, body }, res, log: () => {}, error: () => {} });
  return out;
};

(async () => {
  // Org: A admin, M mod, P parent(member), C child (guardian P), F member
  store.organizations = { o1: { $id: 'o1', adminUid: 'A', memberUids: ['A', 'M', 'P', 'F'] } };
  const mem = (uid, role, extra = {}) => ({ $id: `o1_${uid}`, orgId: 'o1', uid, role, status: 'active', guardianUids: [], ...extra });
  store.members = { o1_A: mem('A', 'admin'), o1_M: mem('M', 'moderator'), o1_P: mem('P', 'member'), o1_C: mem('C', 'child', { guardianUids: ['P'] }), o1_F: mem('F', 'member') };
  store.users = { C: { $id: 'C', isChild: true, displayName: 'C' }, F: { $id: 'F', displayName: 'F' } };
  const ca = load('conversation-action');

  // Kind fragt F an → pending, guardianUids server-berechnet
  let r = await call(ca, 'C', { action: 'request', orgId: 'o1', targetUid: 'F' });
  assert.equal(r.s, 200, JSON.stringify(r)); const conv = r.b.conversation;
  assert.equal(conv.status, 'pending'); assert.deepEqual(conv.guardianUids, ['P']);
  assert.deepEqual(conv.$permissions, ['read("team:' + conv.$id + '")', 'read("user:C")']);
  // Kind darf nicht selbst genehmigen
  r = await call(ca, 'C', { action: 'approve', convId: conv.$id }); assert.equal(r.s, 403);
  // F (Teilnehmer, kein Guardian) auch nicht
  r = await call(ca, 'F', { action: 'approve', convId: conv.$id }); assert.equal(r.s, 403);
  // Guardian P darf
  r = await call(ca, 'P', { action: 'approve', convId: conv.$id }); assert.equal(r.s, 200);
  assert.equal(store.conversations[conv.$id].status, 'approved');
  // Kind darf nicht archivieren/Mitglieder ändern/Direkt anlegen/Gruppe
  assert.equal((await call(ca, 'C', { action: 'archive', convId: conv.$id })).s, 403);
  assert.equal((await call(ca, 'C', { action: 'createDirect', orgId: 'o1', targetUid: 'F' })).s, 403);
  assert.equal((await call(ca, 'F', { action: 'createGroup', orgId: 'o1', name: 'g', memberUids: ['F', 'C'] })).s, 403);
  // Guardian startet Direktchat mit eigenem Kind → approved
  r = await call(ca, 'P', { action: 'createDirect', orgId: 'o1', targetUid: 'C' }); assert.equal(r.b.conversation.status, 'approved');
  // Mod: Gruppe, Mitglied hinzufügen, entfernen, pin
  r = await call(ca, 'M', { action: 'createGroup', orgId: 'o1', name: ' G ', memberUids: ['M', 'F'] });
  const g = r.b.conversation; assert.equal(g.name, 'G'); assert.deepEqual(g.guardianUids, []);
  r = await call(ca, 'M', { action: 'addMembers', convId: g.$id, uids: ['C', 'nobody'] }); assert.equal(r.s, 400);
  r = await call(ca, 'M', { action: 'addMembers', convId: g.$id, uids: ['C'] }); assert.equal(r.s, 200);
  assert.deepEqual(store.conversations[g.$id].guardianUids, ['P']);
  r = await call(ca, 'M', { action: 'removeMember', convId: g.$id, uid: 'C' });
  assert.deepEqual(store.conversations[g.$id].guardianUids, []);
  store.chat_messages = { m1: { $id: 'm1', convId: g.$id, text: 'x'.repeat(200) } };
  r = await call(ca, 'M', { action: 'pin', convId: g.$id, msgId: 'm1' }); assert.equal(r.s, 200);
  assert.equal(store.conversations[g.$id].pinnedMessageText.length, 121);
  r = await call(ca, 'F', { action: 'pin', convId: g.$id, msgId: 'm1' }); assert.equal(r.s, 403);
  // personalName nur Direktchat-Teilnehmer
  assert.equal((await call(ca, 'M', { action: 'setPersonalName', convId: conv.$id, name: 'x' })).s, 403);
  assert.equal((await call(ca, 'F', { action: 'setPersonalName', convId: conv.$id, name: 'Kumpel' })).s, 200);
  assert.equal(store.conversations[conv.$id].personalNamesJson, '{"F":"Kumpel"}');
  // Duplikat-Anfrage
  assert.equal((await call(ca, 'F', { action: 'request', orgId: 'o1', targetUid: 'C' })).b.error, 'conversation_exists');
  // Fremder (kein Member) nichts
  assert.equal((await call(ca, 'X', { action: 'request', orgId: 'o1', targetUid: 'F' })).s, 403);
  console.log('conversation-action OK');

  // self-service
  const ss = load('self-service');
  r = await call(ss, 'N', { action: 'ensureUserDoc' }); assert.equal(r.b.user.email, 'n@x.de'); assert.deepEqual(r.b.user.$permissions, ['read("user:N")']);
  r = await call(ss, 'F', { action: 'updateProfile', displayName: ' Fritz ', role: 'admin', isChild: false });
  assert.equal(store.users.F.displayName, 'Fritz'); assert.equal(store.members.o1_F.displayName, 'Fritz'); assert.equal(store.members.o1_F.role, 'member');
  assert.equal((await call(ss, 'F', { action: 'updateProfile', displayName: 'a', photoUrl: 'http://evil/x.png' })).s, 400);
  assert.equal((await call(ss, 'F', { action: 'setMessageInterval', orgId: 'o1', interval: 'never' })).s, 200);
  assert.equal(store.members.o1_F.notificationsEnabled, false);
  assert.equal((await call(ss, 'F', { action: 'setChildAlertInterval', orgId: 'o2', interval: 'daily' })).s, 404);
  assert.equal((await call(ss, 'C', { action: 'createOrganization', name: 'x', tag: 'familie' })).s, 403);
  r = await call(ss, 'F', { action: 'createOrganization', name: 'Neu', tag: 'freunde' }); assert.equal(r.s, 200);
  const no = r.b.organization.$id; assert.equal(store.members[`${no}_F`].role, 'admin'); assert.deepEqual(store.members[`${no}_F`].$permissions, [`read("team:org_${no}")`, 'read("user:F")']);
  // Claims: Parent kann nicht selbst bestätigen
  store.users.P ??= { $id: 'P', displayName: 'P' };
  store.users.N2 = { $id: 'N2', displayName: 'N2' };
  store.claim_requests = {
    k1: { $id: 'k1', fromUid: 'P', toUid: 'N2', status: 'pending' },
    k0: { $id: 'k0', fromUid: 'P', toUid: 'F', status: 'pending' },
    kc: { $id: 'kc', fromUid: 'C', toUid: 'N2', status: 'pending' },
  };
  assert.equal((await call(ss, 'P', { action: 'respondClaim', requestId: 'k1', response: 'confirmed' })).s, 403);
  // F ist Admin der eben gegründeten Org → darf nicht per Klick zum Kind werden
  assert.equal((await call(ss, 'F', { action: 'respondClaim', requestId: 'k0', response: 'confirmed' })).b.error, 'has_supervisor_role');
  // Anfrage eines Kind-Kontos kann nicht bestätigt werden
  assert.equal((await call(ss, 'N2', { action: 'respondClaim', requestId: 'kc', response: 'confirmed' })).b.error, 'requester_is_child');
  assert.equal((await call(ss, 'N2', { action: 'respondClaim', requestId: 'k1', response: 'confirmed' })).s, 200);
  assert.equal((await call(ss, 'N2', { action: 'respondClaim', requestId: 'k1', response: 'rejected' })).s, 409);
  // Kind-Konto kann keine Eltern-Anfrage senden
  assert.equal((await call(ss, 'C', { action: 'sendClaim', email: 'f@x.de' })).b.error, 'child_cannot_claim');
  console.log('self-service OK');

  // sync-conversation-permissions: Alt-App legt selbstgenehmigten Chat an
  const scp = load('sync-conversation-permissions');
  store.conversations.legacy = { $id: 'legacy', orgId: 'o1', participantUids: ['C', 'F'], status: 'approved', guardianUids: [], requestedBy: 'F', $permissions: ['read("user:C")', 'update("user:C")'] };
  await call(scp, 'C', { ...store.conversations.legacy }, 'databases.guardian.collections.conversations.documents.legacy.create');
  const L = store.conversations.legacy;
  assert.equal(L.status, 'pending'); assert.deepEqual(L.guardianUids, ['P']); assert.equal(L.requestedBy, 'C');
  // pending → Teilnehmer nur Leserecht aufs Doc, nicht im Team (H4)
  assert.deepEqual(L.$permissions, ['read("team:legacy")', 'read("user:C")', 'read("user:F")']);
  assert.ok(teamsStore.legacy.has('P') && teamsStore.legacy.has('A') && teamsStore.legacy.has('M'));
  assert.ok(!teamsStore.legacy.has('C') && !teamsStore.legacy.has('F'));
  // Alt-ACL-Update entfernt Guardian → wird zurückgesetzt
  L.guardianUids = []; await call(scp, 'C', { ...L }, 'x.update'); assert.deepEqual(store.conversations.legacy.guardianUids, ['P']);
  // Kind legt Gruppe an → gelöscht
  store.conversations.lg = { $id: 'lg', orgId: 'o1', isGroup: true, participantUids: ['C', 'F'], status: 'approved', $permissions: ['update("user:C")'] };
  await call(scp, 'C', { ...store.conversations.lg }, 'x.create'); assert.equal(store.conversations.lg, undefined);
  // H4: Anfrage über conversation-action → Sync → Teilnehmer nicht im Team;
  // nach Genehmigung sind sie drin und die Extra-Leserechte weg.
  r = await call(ca, 'F', { action: 'request', orgId: 'o1', targetUid: 'P' });
  const h4 = r.b.conversation.$id;
  await call(scp, 'F', { ...store.conversations[h4] }, `x.${h4}.create`);
  assert.deepEqual([...teamsStore[h4]].sort(), ['A', 'M']);
  assert.deepEqual(store.conversations[h4].$permissions, [`read("team:${h4}")`, 'read("user:F")', 'read("user:P")']);
  assert.equal((await call(ca, 'M', { action: 'approve', convId: h4 })).s, 200);
  await call(scp, 'M', { ...store.conversations[h4] }, `x.${h4}.update`);
  assert.deepEqual([...teamsStore[h4]].sort(), ['A', 'F', 'M', 'P']);
  assert.deepEqual(store.conversations[h4].$permissions, [`read("team:${h4}")`]);
  // archiviert: Verlauf bleibt lesbar → Teilnehmer bleiben im Team
  await call(ca, 'M', { action: 'archive', convId: h4 });
  await call(scp, 'M', { ...store.conversations[h4] }, `x.${h4}.update`);
  assert.ok(teamsStore[h4].has('F') && teamsStore[h4].has('P'));
  console.log('sync-conversation-permissions OK');

  // sync-supervisor-team Guard
  const sst = load('sync-supervisor-team');
  store.members.o1_X = { $id: 'o1_X', orgId: 'o1', uid: 'X', role: 'admin', $permissions: ['read("users")', 'update("user:X")', 'delete("user:X")'] };
  await call(sst, 'X', { ...store.members.o1_X }, 'x.create'); assert.equal(store.members.o1_X, undefined);
  store.organizations.o9 = { $id: 'o9', adminUid: 'Z' };
  store.members.o9_Z = { $id: 'o9_Z', orgId: 'o9', uid: 'Z', role: 'admin', $permissions: ['read("users")', 'update("user:Z")', 'delete("user:Z")'] };
  await call(sst, 'Z', { ...store.members.o9_Z }, 'x.create'); assert.deepEqual(store.members.o9_Z.$permissions, ['read("team:org_o9")', 'read("user:Z")']);
  console.log('sync-supervisor-team guard OK');
  // H4: Supervisor-Wechsel darf Teilnehmer nicht in ausstehende Chats holen
  store.conversations.pq = { $id: 'pq', orgId: 'o1', participantUids: ['C', 'F'], guardianUids: ['P'], status: 'pending', $permissions: [] };
  teamsStore.pq = new Set(['A', 'M', 'P']);
  store.conversations.ap = { $id: 'ap', orgId: 'o1', participantUids: ['C', 'F'], guardianUids: ['P'], status: 'approved', $permissions: [] };
  teamsStore.ap = new Set(['A', 'M', 'P', 'C', 'F']);
  store.members.o1_F.role = 'moderator';
  await call(sst, 'A', { ...store.members.o1_F }, 'x.update');
  assert.deepEqual([...teamsStore.pq].sort(), ['A', 'F', 'M', 'P']); // F als Mod, C nicht
  assert.ok(teamsStore.ap.has('C'));
  store.members.o1_F.role = 'member';
  await call(sst, 'A', { ...store.members.o1_F }, 'x.update');
  assert.deepEqual([...teamsStore.pq].sort(), ['A', 'M', 'P']);
  assert.ok(teamsStore.ap.has('F') && teamsStore.ap.has('C'));
  console.log('sync-supervisor-team H4 OK');

  // admin-member-action: addMember gibt es nicht mehr (Review 338: Kind ohne Elternzustimmung);
  // inviteByEmail: Mod kann keinen Mod anlegen, Client-Felder werden ignoriert
  const ama = load('admin-member-action');
  store.users.Q = { $id: 'Q', displayName: 'Q', email: 'q@x.de' };
  assert.equal((await call(ama, 'A', { action: 'addMember', orgId: 'o1', targetUid: 'Q', payload: { memberData: { role: 'member' } } })).s, 400);
  assert.equal(store.members.o1_Q, undefined);
  assert.equal((await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'q@x.de', role: 'moderator' } })).s, 403);
  r = await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'q@x.de', role: 'member', status: 'active', guardianUids: ['X'], uid: 'evil' } });
  assert.equal(r.s, 200, JSON.stringify(r)); assert.equal(store.members.o1_Q.uid, 'Q'); assert.deepEqual(store.members.o1_Q.$permissions, ['read("team:org_o1")', 'read("user:Q")']);
  assert.equal((await call(ama, 'M', { action: 'updateRole', orgId: 'o1', targetUid: 'A', payload: { newRole: 'member' } })).s, 403);
  assert.equal((await call(ama, 'M', { action: 'updateGuardians', orgId: 'o1', targetUid: 'C', payload: { guardianUids: ['stranger'] } })).s, 400);
  // inviteByEmail (Phase 3): Lookup serverseitig
  store.users.R = { $id: 'R', displayName: 'Rita', email: 'r@x.de' };
  store.users.K = { $id: 'K', displayName: 'Kim', email: 'k@x.de', isChild: true, verifiedParentUids: ['P'] };
  assert.equal((await call(ama, 'F', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'r@x.de' } })).s, 403);
  assert.equal((await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'r@x.de', role: 'moderator' } })).s, 403);
  assert.equal((await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'kein-mail' } })).s, 400);
  r = await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: ' R@X.de ', role: 'member' } });
  assert.equal(r.s, 200); assert.equal(r.b.result, 'added'); assert.equal(r.b.targetName, 'Rita');
  assert.equal(r.b.email, undefined); assert.equal(store.members.o1_R.role, 'member');
  assert.equal((await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'r@x.de' } })).s, 409);
  r = await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'neu@x.de' } });
  assert.equal(r.b.result, 'invited'); const inv = Object.values(store.invitations)[0];
  assert.equal(inv.email, 'neu@x.de'); assert.equal(inv.invitedByUid, 'M'); assert.ok(inv.$permissions.includes('update("user:M")'));
  assert.equal((await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'neu@x.de' } })).s, 409);
  assert.equal((await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'k@x.de', role: 'member' } })).b.error, 'child_account_role_locked');
  assert.equal((await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'k@x.de', role: 'child', guardianUids: ['stranger'] } })).s, 400);
  r = await call(ama, 'M', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'k@x.de', role: 'child', guardianUids: ['P'] } });
  assert.equal(r.b.result, 'consentRequested'); const cons = Object.values(store.org_invite_consents)[0];
  assert.deepEqual(cons.parentUids, ['P']); assert.ok(cons.$permissions.includes('update("user:P")'));
  assert.equal(store.members.o1_K, undefined);
  console.log('admin-member-action OK');

  // inviteByUid (Adressbuch, E-Mail verborgen): nur sichtbare Kontakte, E-Mail bleibt serverseitig
  store.organizations.o5 = { $id: 'o5', memberUids: ['M', 'UH', 'UK', 'UP'] };
  const mem5 = (uid, role, extra = {}) => ({ $id: `o5_${uid}`, orgId: 'o5', uid, role, status: 'active', guardianUids: [], ...extra });
  Object.assign(store.members, {
    o5_M: mem5('M', 'member'), o5_UH: mem5('UH', 'member', { email: '', hideEmail: true }),
    o5_UK: mem5('UK', 'child', { email: '' }), o5_UP: mem5('UP', 'member', { status: 'pending' }),
    o5_UX: mem5('UX', 'member'),
  });
  Object.assign(store.users, {
    UH: { $id: 'UH', displayName: 'Hanna', email: 'hanna@x.de', hideEmail: true },
    UK: { $id: 'UK', displayName: 'Kai', email: 'kai@x.de', isChild: true, verifiedParentUids: ['UV'] },
    UV: { $id: 'UV', displayName: 'Vera', email: 'vera@x.de', verifiedChildUids: ['UK'] },
    UP: { $id: 'UP', displayName: 'Pending', email: 'pend@x.de' },
    US: { $id: 'US', displayName: 'Fremd', email: 'fremd@x.de' },
    UX: { $id: 'UX', displayName: 'Xaver', email: 'x@x.de' },
    UA: { $id: 'UA', displayName: 'Ada', email: 'ada@x.de', isChild: true, verifiedParentUids: ['A'] },
    UB: { $id: 'UB', displayName: 'Ben', email: 'ben@x.de', isChild: true, verifiedParentUids: [] },
  });
  store.users.A = { $id: 'A', displayName: 'Anna', verifiedChildUids: ['UA', 'UB'] };
  const byUid = (caller, targetUid, payload = {}) => call(ama, caller, { action: 'inviteByUid', orgId: 'o1', targetUid, payload });
  // Rechte wie inviteByEmail: nur Admin/Mod, Mod vergibt keine Mod-Rolle
  assert.equal((await byUid('F', 'UH')).s, 403);
  assert.equal((await byUid('M', 'UH', { role: 'moderator' })).s, 403);
  assert.equal((await byUid('M', '')).s, 400);
  // Erwachsene mit hideEmail aus gemeinsamer Org → direkt Mitglied, E-Mail bleibt leer
  r = await byUid('M', 'UH', { role: 'member' });
  assert.equal(r.s, 200, JSON.stringify(r)); assert.equal(r.b.result, 'added'); assert.equal(r.b.email, undefined);
  assert.equal(store.members.o1_UH.email, ''); assert.equal(store.members.o1_UH.status, 'active');
  assert.ok(Object.values(store.audit_log ?? {}).some((a) => a.action === 'memberConfirmed' && JSON.parse(a.detailsJson).targetUid === 'UH'));
  assert.equal((await byUid('M', 'UH')).b.error, 'already_member');
  // Kind-Konto: Rolle bleibt gesperrt, Guardians geprüft, Zustimmung der Eltern
  assert.equal((await byUid('M', 'UK', { role: 'member' })).b.error, 'child_account_role_locked');
  assert.equal((await byUid('M', 'UK', { role: 'child', guardianUids: ['stranger'] })).s, 400);
  r = await byUid('M', 'UK', { role: 'child', guardianUids: ['P'] });
  assert.equal(r.b.result, 'consentRequested');
  const consK = Object.values(store.org_invite_consents).find((c) => c.childUid === 'UK');
  assert.deepEqual(consK.parentUids, ['UV']); assert.equal(consK.invitedByUid, 'M'); assert.ok(consK.sig);
  assert.deepEqual(consK.$permissions, ['read("user:M")', 'delete("user:M")', 'read("user:UV")', 'update("user:UV")']);
  assert.equal(store.members.o1_UK, undefined);
  assert.equal((await byUid('M', 'UK', { role: 'child', guardianUids: ['P'] })).b.error, 'consent_pending');
  // Kein Kontakt: fremdes Konto, unbekannte uid, Ziel nur ausstehend, Aufrufer dort nicht aktiv, sich selbst
  for (const t of ['US', 'gibtsnicht', 'UP', 'M']) {
    r = await byUid('M', t); assert.equal(r.s, 403, t); assert.equal(r.b.error, 'not_a_contact', t);
  }
  store.members.o5_M.status = 'inactive';
  assert.equal((await byUid('M', 'UX')).b.error, 'not_a_contact');
  store.members.o5_M.status = 'active';
  r = await byUid('M', 'UX'); assert.equal(r.b.result, 'added');
  // Verifizierte Verwandtschaft (gegenseitig) ohne gemeinsame Org; einseitig zählt nicht
  r = await byUid('A', 'UA', { role: 'child', guardianUids: ['P'] });
  assert.equal(r.b.result, 'consentRequested', JSON.stringify(r));
  assert.equal((await byUid('A', 'UB', { role: 'child', guardianUids: ['P'] })).b.error, 'not_a_contact');
  // Review 338: Erwachsene als Kind einladen nur durch den Admin und nie bei eigenen Kindern/Aufsicht
  store.members.o5_UY = mem5('UY', 'member'); store.users.UY = { $id: 'UY', displayName: 'Yuri', email: 'y@x.de' };
  r = await byUid('M', 'UY', { role: 'child', guardianUids: ['M'] });
  assert.equal(r.s, 403, JSON.stringify(r)); assert.equal(store.members.o1_UY, undefined);
  store.users.UV.verifiedChildUids = ['UK'];
  r = await call(ama, 'A', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'vera@x.de', role: 'child', guardianUids: ['P'] } });
  assert.equal(r.b.error, 'child_role_blocked'); assert.equal(r.b.reason, 'has_children'); assert.equal(store.members.o1_UV, undefined);
  store.members.o9_US = { $id: 'o9_US', orgId: 'o9', uid: 'US', role: 'moderator', status: 'active' };
  r = await call(ama, 'A', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'fremd@x.de', role: 'child', guardianUids: ['P'] } });
  assert.equal(r.b.reason, 'is_supervisor'); delete store.members.o9_US;
  r = await call(ama, 'A', { action: 'inviteByEmail', orgId: 'o1', payload: { email: 'fremd@x.de', role: 'child', guardianUids: ['P'] } });
  assert.equal(r.b.result, 'added', JSON.stringify(r)); assert.equal(store.members.o1_US.status, 'pending');
  delete store.members.o1_US; delete store.users.UY;
  // Aufräumen, damit spätere Abschnitte den alten Stand sehen
  for (const id of Object.keys(store.members)) if (id.startsWith('o5_') || /^o1_U/.test(id)) delete store.members[id];
  for (const u of ['UH', 'UK', 'UV', 'UP', 'US', 'UX', 'UA', 'UB']) delete store.users[u];
  delete store.users.A; delete store.organizations.o5;
  store.organizations.o1.memberUids = store.organizations.o1.memberUids.filter((u) => !u.startsWith('U'));
  console.log('admin-member-action inviteByUid OK');

  // self-service sendClaim / listRelatives (Phase 3)
  store.users.P = { $id: 'P', displayName: 'Paula', email: 'p@x.de', verifiedChildUids: ['C', 'S'], fcmToken: 'tok' };
  store.users.C = { $id: 'C', isChild: true, displayName: 'C', email: 'c@x.de', verifiedParentUids: ['P', 'P2'], fcmToken: 'secret', membershipsJson: '[]' };
  store.users.P2 = { $id: 'P2', displayName: 'Pit', email: 'p2@x.de', verifiedChildUids: ['C'] };
  store.users.S = { $id: 'S', displayName: 'Spoof', email: 's@x.de', verifiedParentUids: [] }; // einseitig → unsichtbar
  r = await call(ss, 'P', { action: 'listRelatives' });
  assert.equal(r.s, 200); assert.deepEqual(r.b.children.map((c) => c.uid), ['C']);
  assert.equal(r.b.children[0].fcmToken, undefined); assert.equal(r.b.children[0].membershipsJson, undefined);
  assert.deepEqual(r.b.children[0].coParents, [{ uid: 'P2', displayName: 'Pit' }]);
  assert.equal(r.b.children[0].deletionStatus, null);
  r = await call(ss, 'C', { action: 'listRelatives' }); assert.deepEqual(r.b.parents.map((p) => p.uid).sort(), ['P', 'P2']);
  store.claim_requests = {};
  assert.equal((await call(ss, 'P', { action: 'sendClaim', email: 'nobody@x.de' })).b.error, 'user_not_found');
  assert.equal((await call(ss, 'P', { action: 'sendClaim', email: 'P@x.de' })).b.error, 'cannot_claim_self');
  r = await call(ss, 'P', { action: 'sendClaim', email: 'R@x.de ' }); assert.equal(r.s, 200);
  const cl = store.claim_requests[r.b.requestId];
  assert.equal(cl.toUid, 'R'); assert.equal(cl.fromName, 'Paula'); assert.equal(cl.status, 'pending');
  // Release-Review 224 (K-A): niemand hat update — Status nur über respondClaim
  assert.ok(!cl.$permissions.some((p) => p.startsWith('update(')) && cl.$permissions.includes('read("user:R")'));
  assert.equal(Object.keys(r.b).includes('toUid'), false);
  assert.equal((await call(ss, 'P', { action: 'sendClaim', email: 'r@x.de' })).b.error, 'already_exists');
  console.log('self-service Phase 3 OK');

  // ── delete-account ──────────────────────────────────────────────────────
  for (const k of Object.keys(store)) delete store[k];
  for (const k of Object.keys(teamsStore)) delete teamsStore[k];
  const da = load('delete-account');
  const DEL = 'Gelöschter Nutzer';
  const own = (u) => ['read("team:x")', `read("user:${u}")`, `update("user:${u}")`, `delete("user:${u}")`];
  const fileUrl = (id) => `https://h/v1/storage/buckets/b/files/${id}/view?project=p`;
  const m2 = (org, uid, role, extra = {}) => ({ $id: `${org}_${uid}`, orgId: org, uid, role, status: 'active', guardianUids: [], ...extra });
  store.users = {
    D: { $id: 'D', displayName: 'Dora', email: 'd@x.de', photoUrl: fileUrl('av1'), verifiedChildUids: [], verifiedParentUids: [] },
    C2: { $id: 'C2', isChild: true, verifiedParentUids: ['P'] },
    P: { $id: 'P', verifiedChildUids: ['C2'] },
    F: { $id: 'F', displayName: 'F' },
  };
  store.organizations = {
    o1: { $id: 'o1', name: 'Verein', adminUid: 'A', memberUids: ['A', 'B', 'D'] },
    o2: { $id: 'o2', name: 'Zwei', adminUid: 'D', memberUids: ['D', 'B'] },
    s1: { $id: 's1', name: 'Solo', adminUid: 'D', memberUids: ['D'] },
  };
  store.members = {
    o1_A: m2('o1', 'A', 'admin'), o1_B: m2('o1', 'B', 'member'), o1_D: m2('o1', 'D', 'member'),
    o1_K2: m2('o1', 'K2', 'child', { guardianUids: ['D'] }),
    o2_D: m2('o2', 'D', 'admin'), o2_B: m2('o2', 'B', 'member'),
    s1_D: m2('s1', 'D', 'admin'), s1_Z: m2('s1', 'Z', 'child', { status: 'pending' }),
  };

  // Sperren
  assert.deepEqual((await call(da, 'C2', { action: 'check' })).b.blockers, [{ code: 'childHasParents' }]);
  assert.deepEqual((await call(da, 'P', { action: 'check' })).b.blockers, [{ code: 'parentHasChildren' }]);
  r = await call(da, 'D', { action: 'check' });
  assert.deepEqual(r.b.blockers, [{ code: 'orgAdmin', orgId: 'o2', orgName: 'Zwei' }]); // s1: nur ausstehendes Kind
  r = await call(da, 'D', { action: 'start' }); assert.equal(r.s, 409); assert.equal(r.b.error, 'blocked');
  assert.equal(store.users.D.deletionStatus, undefined); assert.equal(executions.length, 0);
  // Interner Lauf ohne beantragte Löschung tut nichts; mit Nutzer-Header gibt es 'run' nicht
  await call(da, undefined, { action: 'run', uid: 'F' }); assert.ok(store.users.F);
  assert.equal((await call(da, 'F', { action: 'run', uid: 'D' })).s, 400);
  assert.equal((await call(da, undefined, { action: 'check' })).s, 401);
  // Admin übertragen → frei
  Object.assign(store.organizations.o2, { adminUid: 'B' }); store.members.o2_D.role = 'member'; store.members.o2_B.role = 'admin';
  assert.deepEqual((await call(da, 'D', { action: 'check' })).b.blockers, []);

  // Daten
  files.av1 = { $permissions: ['read("any")', 'delete("user:D")'] };
  files.f1 = { $permissions: ['read("any")', 'delete("user:D")'] };
  files.f2 = { $permissions: ['read("any")', 'delete("user:B")'] };
  files.g1img = { $permissions: ['read("any")', 'delete("user:D")'] };
  files.foreign = { $permissions: ['read("any")', 'delete("user:A")'] };
  store.conversations = {
    dm1: { $id: 'dm1', orgId: 'o1', isGroup: false, participantUids: ['D', 'B'] },
    g1: { $id: 'g1', orgId: 'o1', isGroup: true, participantUids: ['A', 'B', 'D', 'K2'], guardianUids: ['D'], pinnedMessageId: 'gD1', pinnedMessageText: 'hallo', lastMessage: 'tschüss' },
    sc1: { $id: 'sc1', orgId: 's1', isGroup: false, participantUids: ['D'] },
  };
  store.chat_messages = {
    mD1: { $id: 'mD1', convId: 'dm1', senderUid: 'D', text: 'geheim', imageUrl: fileUrl('f1'), sentAt: '2026-11-01T10:00:00Z', $permissions: own('D') },
    mB1: { $id: 'mB1', convId: 'dm1', senderUid: 'B', text: 'antwort', fileUrl: fileUrl('f2'), sentAt: '2026-11-01T10:01:00Z', $permissions: own('B') },
    gD1: { $id: 'gD1', convId: 'g1', senderUid: 'D', senderName: 'Dora', text: 'hallo', imageUrl: fileUrl('g1img'), imageUrls: [fileUrl('g1img'), fileUrl('foreign')], reactionsJson: '{"B":"👍"}', sentAt: '2026-11-02T10:00:00Z', $permissions: own('D') },
    gB1: { $id: 'gB1', convId: 'g1', senderUid: 'B', senderName: 'B', text: 'ok', replyToId: 'gD1', replyToText: 'hallo', replyToSenderName: 'Dora', reactionsJson: '{"D":"❤️","A":"👍"}', sentAt: '2026-11-02T10:01:00Z', $permissions: own('B') },
    gD2: { $id: 'gD2', convId: 'g1', senderUid: 'D', senderName: 'Dora', text: 'tschüss', sentAt: '2026-11-02T10:02:00Z', $permissions: own('D') },
    sys: { $id: 'sys', convId: 'g1', senderUid: 'D', senderName: 'Dora', type: 'system', systemActorName: 'Dora', systemTargetName: 'B', sentAt: '2026-11-02T09:00:00Z' },
    old: { $id: 'old', convId: 'gOld', senderUid: 'D', senderName: 'Dora', text: 'früher', sentAt: '2026-01-01T00:00:00Z', $permissions: own('D') },
    sm: { $id: 'sm', convId: 'sc1', senderUid: 'D', text: 'solo', sentAt: '2026-11-03T00:00:00Z' },
  };
  store.polls = {
    pD: { $id: 'pD', convId: 'g1', createdBy: 'D', votesJson: '{}' },
    pB: { $id: 'pB', convId: 'g1', createdBy: 'B', votesJson: '{"x":["D","A"],"y":["B"]}' },
  };
  store.read_receipts = { rr: { $id: 'rr', convId: 'g1', uid: 'D' }, rrB: { $id: 'rrB', convId: 'g1', uid: 'B' } };
  store.scheduled_messages = { s1m: { $id: 's1m', convId: 'g1', senderUid: 'D' }, sB: { $id: 'sB', convId: 'g1', senderUid: 'B' } };
  store.claim_requests = { cl1: { $id: 'cl1', fromUid: 'D', toUid: 'Y' }, cl2: { $id: 'cl2', fromUid: 'Y', toUid: 'D' } };
  store.invitations = {
    inv1: { $id: 'inv1', email: 'd@x.de', orgId: 'o1' },
    inv2: { $id: 'inv2', email: 'n@x.de', orgId: 'o1', invitedByUid: 'D', inviterName: 'Dora' },
  };
  store.org_invite_consents = {
    cs1: { $id: 'cs1', orgId: 'o9', childUid: 'X', parentUids: ['D'], status: 'pending' },
    cs2: { $id: 'cs2', orgId: 'o9', childUid: 'X2', parentUids: ['D', 'Q'], status: 'pending' },
    cs3: { $id: 'cs3', orgId: 'o1', childUid: 'X3', parentUids: ['Q'], invitedByUid: 'D', invitedByName: 'Dora' },
  };
  store.audit_log = { a1: { $id: 'a1', orgId: 'o1', actorUid: 'D', actorName: 'Dora' }, a2: { $id: 'a2', orgId: 'o1', actorUid: 'A', actorName: 'Anna' } };
  store.reports = {
    rp1: { $id: 'rp1', orgId: 'o1', msgId: 'gD1', messageSenderName: 'Dora', messageText: 'hallo' },
    rp2: { $id: 'rp2', orgId: 'o1', msgId: 'mD1', messageSenderName: 'Dora', messageText: 'geheim' },
    rp3: { $id: 'rp3', orgId: 'o1', msgId: 'gB1', messageSenderName: 'B', messageText: 'ok', reportedByUid: 'D' },
    rp4: { $id: 'rp4', orgId: 'o1', msgId: 'expired', messageSenderName: 'Dora', messageText: 'alt' },
    rp5: { $id: 'rp5', orgId: 'o1', msgId: 'expired2', messageSenderName: 'Bert', messageText: 'alt' },
  };
  store.announcements = { an1: { $id: 'an1', orgId: 'o1', authorUid: 'D', authorName: 'Dora', reactionsJson: '{"D":"🎉"}', rsvpJson: '{"D":"yes","A":"no"}' } };

  r = await call(da, 'D', { action: 'start' }); assert.equal(r.s, 200, JSON.stringify(r));
  assert.equal(store.users.D.deletionStatus, 'deleting');
  assert.deepEqual(executions.pop(), { id: 'delete-account', body: { action: 'run', uid: 'D' }, async: true });
  await call(da, undefined, { action: 'run', uid: 'D' });

  assert.deepEqual(deletedAuth, ['D']);
  assert.equal(store.users.D, undefined);
  assert.equal(store.members.o1_D, undefined); assert.equal(store.members.o2_D, undefined);
  assert.deepEqual(store.organizations.o1.memberUids, ['A', 'B']); assert.deepEqual(store.organizations.o2.memberUids, ['B']);
  assert.equal(store.organizations.s1, undefined); assert.equal(store.members.s1_Z, undefined);
  assert.equal(store.conversations.sc1, undefined); assert.equal(store.chat_messages.sm, undefined);
  assert.deepEqual(store.members.o1_K2.guardianUids, []);
  // 1:1-Chat komplett weg, inkl. Medien beider Seiten
  assert.equal(store.conversations.dm1, undefined); assert.equal(store.chat_messages.mD1, undefined); assert.equal(store.chat_messages.mB1, undefined);
  assert.equal(files.f1, undefined); assert.equal(files.f2, undefined);
  // Gruppe: Platzhalter, Zitate/Reaktionen/Stimmen/Pin/Vorschau bereinigt, ausgetreten
  const G = store.conversations.g1;
  assert.deepEqual(G.participantUids, ['A', 'B', 'K2']); assert.deepEqual(G.guardianUids, []);
  assert.equal(G.pinnedMessageId, null); assert.equal(G.lastMessage, '');
  const gD1 = store.chat_messages.gD1;
  assert.equal(gD1.text, ''); assert.equal(gD1.senderName, DEL); assert.equal(gD1.imageUrl, null); assert.deepEqual(gD1.imageUrls, []);
  assert.ok(gD1.deletedAt); assert.equal(gD1.reactionsJson, '{}');
  assert.equal(files.g1img, undefined); assert.ok(files.foreign, 'fremde Datei bleibt');
  assert.equal(store.chat_messages.gB1.replyToText, ''); assert.equal(store.chat_messages.gB1.replyToSenderName, DEL);
  assert.equal(store.chat_messages.gB1.reactionsJson, '{"A":"👍"}'); assert.equal(store.chat_messages.gB1.text, 'ok');
  assert.equal(store.chat_messages.sys.systemActorName, DEL); assert.equal(store.chat_messages.sys.systemTargetName, 'B');
  assert.equal(store.chat_messages.sys.systemSig?.length, 64, 'anonymisierter Hinweis neu signiert (Review 338)');
  assert.equal(store.chat_messages.old.text, ''); assert.equal(store.chat_messages.old.senderName, DEL);
  assert.equal(store.polls.pD, undefined); assert.equal(store.polls.pB.votesJson, '{"x":["A"],"y":["B"]}');
  // Rest
  assert.deepEqual(Object.keys(store.read_receipts), ['rrB']); assert.deepEqual(Object.keys(store.scheduled_messages), ['sB']);
  assert.deepEqual(Object.keys(store.claim_requests), []);
  assert.equal(store.invitations.inv1, undefined); assert.equal(store.invitations.inv2.inviterName, DEL);
  assert.equal(store.org_invite_consents.cs1, undefined); assert.deepEqual(store.org_invite_consents.cs2.parentUids, ['Q']);
  assert.equal(store.org_invite_consents.cs3.invitedByName, DEL);
  assert.equal(store.audit_log.a1.actorName, DEL); assert.equal(store.audit_log.a2.actorName, 'Anna');
  assert.deepEqual([store.reports.rp1.messageSenderName, store.reports.rp1.messageText], [DEL, '']);
  assert.deepEqual([store.reports.rp2.messageSenderName, store.reports.rp2.messageText], [DEL, '']);
  assert.equal(store.reports.rp3.messageText, 'ok');
  assert.equal(store.reports.rp4.messageText, ''); assert.equal(store.reports.rp5.messageText, 'alt');
  assert.equal(store.announcements.an1.authorName, DEL); assert.equal(store.announcements.an1.reactionsJson, '{}');
  assert.equal(store.announcements.an1.rsvpJson, '{"A":"no"}');
  assert.equal(files.av1, undefined);
  // Wiederholter Lauf (z. B. Schedule) ist harmlos
  await call(da, undefined, { action: 'run', uid: 'D' }); assert.deepEqual(deletedAuth, ['D']);

  // Sperre greift zwischen start und Lauf → nichts gelöscht, Status 'blocked'
  store.users.E = { $id: 'E', displayName: 'E', email: 'e@x.de' };
  store.organizations.e1 = { $id: 'e1', name: 'E-Org', adminUid: 'E', memberUids: ['E'] };
  store.members.e1_E = m2('e1', 'E', 'admin');
  assert.equal((await call(da, 'E', { action: 'start' })).s, 200);
  store.members.e1_W = m2('e1', 'W', 'member');
  await call(da, undefined, { action: 'run', uid: 'E' });
  assert.equal(store.users.E.deletionStatus, 'blocked'); assert.ok(store.organizations.e1); assert.ok(store.members.e1_E);
  // Schedule setzt nur hängengebliebene Läufe fort
  store.users.H = { $id: 'H', displayName: 'H', deletionStatus: 'deleting', deletionRunAt: new Date().toISOString() };
  store.users.I = { $id: 'I', displayName: 'I', deletionStatus: 'deleting', deletionRunAt: '2026-01-01T00:00:00Z' };
  const sched = async () => { let o; await da({ req: { headers: { 'x-appwrite-trigger': 'schedule' }, body: '' }, res: { json: (b, s = 200) => (o = { s, b }) }, log: () => {}, error: () => {} }); return o; };
  assert.equal((await sched()).s, 200);
  assert.ok(store.users.H); assert.equal(store.users.I, undefined);
  console.log('delete-account OK');

  // ── delete-account/startForChild: Elternteil löscht Kindkonto ─────────────
  process.env.FCM_SERVICE_ACCOUNT_B64 = 'x'; process.env.FCM_PROJECT_ID = 'p';
  Object.assign(store.users, {
    K: { $id: 'K', isChild: true, displayName: 'Kai', email: 'k@x.de', verifiedParentUids: ['P1', 'P2', 'P3'] },
    P1: { $id: 'P1', displayName: 'Pia', verifiedChildUids: ['K'] },
    P2: { $id: 'P2', displayName: 'Paul', verifiedChildUids: ['K', 'K9'] },
    P3: { $id: 'P3', displayName: 'Peer', verifiedChildUids: [] },      // einseitig (Kind listet ihn)
    X: { $id: 'X', displayName: 'Xaver', verifiedChildUids: ['K'] },    // einseitig (Kind listet ihn nicht)
  });
  store.members.o1_K = m2('o1', 'K', 'child', { guardianUids: ['P1'] });
  store.conversations.dmK = { $id: 'dmK', orgId: 'o1', isGroup: false, participantUids: ['K', 'P1'] };
  store.chat_messages.mK = { $id: 'mK', convId: 'dmK', senderUid: 'K', text: 'hi', sentAt: '2026-11-20T00:00:00Z', $permissions: own('K') };
  // Nur gegenseitig verifizierte Eltern; Kind selbst bleibt gesperrt
  assert.equal((await call(da, 'X', { action: 'startForChild', childUid: 'K' })).s, 403);
  assert.equal((await call(da, 'P3', { action: 'startForChild', childUid: 'K' })).s, 403);
  assert.equal((await call(da, 'P1', { action: 'startForChild', childUid: 'nobody' })).s, 403);
  assert.equal((await call(da, 'P1', { action: 'startForChild' })).s, 400);
  assert.equal((await call(da, 'P1', { action: 'startForChild', childUid: 'P1' })).s, 400);
  assert.equal(store.users.K.deletionStatus, undefined);
  assert.deepEqual((await call(da, 'K', { action: 'check' })).b.blockers, [{ code: 'childHasParents' }]);
  assert.equal((await call(da, 'K', { action: 'start' })).s, 409);
  // Ein Elternteil reicht; nur gegenseitig verknüpfte Co-Eltern bekommen Push
  const execBefore = executions.length;
  r = await call(da, 'P1', { action: 'startForChild', childUid: 'K' }); assert.equal(r.s, 200, JSON.stringify(r));
  assert.equal(store.users.K.deletionStatus, 'deleting'); assert.equal(store.users.K.deletionRequestedBy, 'P1');
  assert.deepEqual(executions.slice(execBefore), [{ id: 'delete-account', body: { action: 'run', uid: 'K' }, async: true }]);
  assert.equal(pushes.length, 1); assert.deepEqual(pushes[0].uids, ['P2']);
  assert.equal(pushes[0].data.childUid, 'K'); assert.ok(pushes[0].body.includes('Pia') && pushes[0].body.includes('Kai'));
  // Erneuter Aufruf während der Löschung: kein zweiter Push
  assert.equal((await call(da, 'P1', { action: 'startForChild', childUid: 'K' })).s, 200); assert.equal(pushes.length, 1);
  await call(da, undefined, { action: 'run', uid: 'K' });
  assert.ok(deletedAuth.includes('K')); assert.equal(store.users.K, undefined);
  assert.deepEqual(store.users.P1.verifiedChildUids, []); assert.deepEqual(store.users.P2.verifiedChildUids, ['K9']);
  assert.deepEqual(store.users.X.verifiedChildUids, ['K'], 'einseitige Liste fremder Konten bleibt unberührt');
  assert.equal(store.members.o1_K, undefined); assert.equal(store.conversations.dmK, undefined); assert.equal(store.chat_messages.mK, undefined);
  // Verknüpfung zwischen Start und Lauf aufgehoben → Sperre greift wieder
  Object.assign(store.users, {
    K2: { $id: 'K2', isChild: true, displayName: 'K2', verifiedParentUids: ['P4', 'P5'] },
    P4: { $id: 'P4', displayName: 'P4', verifiedChildUids: ['K2'] },
    P5: { $id: 'P5', displayName: 'P5', verifiedChildUids: ['K2'] },
  });
  assert.equal((await call(da, 'P4', { action: 'startForChild', childUid: 'K2' })).s, 200);
  store.users.K2.verifiedParentUids = ['P5']; store.users.P4.verifiedChildUids = [];
  await call(da, undefined, { action: 'run', uid: 'K2' });
  assert.equal(store.users.K2.deletionStatus, 'blocked'); assert.ok(!deletedAuth.includes('K2'));
  // Selbst-'start' setzt deletionRequestedBy zurück (kein geerbter Eltern-Bypass)
  store.users.K2 = { $id: 'K2', isChild: true, displayName: 'K2', verifiedParentUids: [], deletionRequestedBy: 'P5' };
  assert.equal((await call(da, 'K2', { action: 'start' })).s, 200); assert.equal(store.users.K2.deletionRequestedBy, null);
  console.log('delete-account startForChild OK');

  // ── Release-Review 182: Einladungen, Eltern-Zustimmung, adminUid ─────────
  const created = {};
  const unverified = new Set();
  Users.prototype.get = async (id) => ({ $id: id, email: `${id}@x.de`, emailVerification: !unverified.has(id), $createdAt: created[id] ?? '2026-01-01T00:00:00.000Z' });
  store.organizations.o9 = { $id: 'o9', adminUid: 'A9', memberUids: ['A9', 'M9', 'G9'] };
  const mem9 = (uid, role, extra = {}) => ({ $id: `o9_${uid}`, orgId: 'o9', uid, role, status: 'active', guardianUids: [], ...extra });
  Object.assign(store.members, { o9_A9: mem9('A9', 'admin'), o9_M9: mem9('M9', 'moderator'), o9_G9: mem9('G9', 'member') });
  store.invitations = {};
  const pmi = load('process-my-invitations');
  const invite = (id, owner, data) => {
    store.invitations[id] = { $id: id, orgId: 'o9', status: 'pending', $createdAt: '2026-06-01T00:00:00.000Z', guardianUids: [], ...data,
      $permissions: [`read("user:${owner}")`, `update("user:${owner}")`, `delete("user:${owner}")`] };
  };
  // K1: selbst angelegte Einladung mit fremdem invitedByUid → invalid, kein Mitglied
  invite('i1', 'X1', { email: 'x1@x.de', role: 'admin', invitedByUid: 'A9' });
  await call(pmi, 'X1', {});
  assert.equal(store.invitations.i1.status, 'invalid'); assert.equal(store.members.o9_X1, undefined);
  // H1: Moderator schreibt seine Einladung auf admin/moderator um → invalid
  invite('i2', 'M9', { email: 'x2@x.de', role: 'admin', invitedByUid: 'M9' });
  await call(pmi, 'X2', {}); assert.equal(store.invitations.i2.status, 'invalid');
  invite('i3', 'M9', { email: 'x3@x.de', role: 'moderator', invitedByUid: 'M9' });
  await call(pmi, 'X3', {}); assert.equal(store.invitations.i3.status, 'invalid');
  // legitim: Admin lädt Moderator ein, Moderator lädt Mitglied ein
  invite('i4', 'A9', { email: 'x4@x.de', role: 'moderator', invitedByUid: 'A9' });
  await call(pmi, 'X4', {}); assert.equal(store.members.o9_X4.role, 'moderator');
  invite('i5', 'M9', { email: 'x5@x.de', role: 'member', invitedByUid: 'M9' });
  await call(pmi, 'X5', {}); assert.equal(store.members.o9_X5.role, 'member');
  // H-4 (Review 224): unbestätigte E-Mail (z. B. per API umgestellt) löst keine Einladung ein
  invite('i5u', 'A9', { email: 'x5u@x.de', role: 'moderator', invitedByUid: 'A9' });
  unverified.add('X5U');
  Users.prototype.get = ((orig) => async (id) => ({ ...(await orig(id)), email: id === 'X5U' ? 'x5u@x.de' : `${id}@x.de` }))(Users.prototype.get);
  await call(pmi, 'X5U', {});
  assert.equal(store.invitations.i5u.status, 'pending'); assert.equal(store.members.o9_X5U, undefined);
  unverified.delete('X5U');
  await call(pmi, 'X5U', {}); assert.equal(store.members.o9_X5U.role, 'moderator');
  // Kind-Einladung an ein schon bestehendes Erwachsenen-Konto → invalid, kein isChild
  store.users.X6 = { $id: 'X6', displayName: 'X6' };
  invite('i6', 'M9', { email: 'x6@x.de', role: 'child', invitedByUid: 'M9', guardianUids: ['G9'] });
  await call(pmi, 'X6', {}); assert.equal(store.invitations.i6.status, 'invalid'); assert.notEqual(store.users.X6.isChild, true);
  // Kind-Einladung, Konto nach der Einladung angelegt → Kind (pending), Guardians geprüft
  created.X7 = '2026-07-01T00:00:00.000Z'; store.users.X7 = { $id: 'X7', displayName: 'X7' };
  invite('i7', 'M9', { email: 'x7@x.de', role: 'child', invitedByUid: 'M9', guardianUids: ['G9', 'nobody'] });
  // ACL wie von inviteByEmail: Einladender rwd + Guardian read
  store.invitations.i7.$permissions.push('read("user:G9")');
  await call(pmi, 'X7', {});
  assert.equal(store.members.o9_X7.role, 'child'); assert.deepEqual(store.members.o9_X7.guardianUids, ['G9']);
  assert.equal(store.users.X7.isChild, true);
  // fremder Leser in der ACL (kein Guardian) → invalid
  invite('i9', 'M9', { email: 'x9@x.de', role: 'member', invitedByUid: 'M9' });
  store.invitations.i9.$permissions.push('read("user:X1")');
  await call(pmi, 'X9', {}); assert.equal(store.invitations.i9.status, 'invalid');
  // Kind-Konto als Mitglied eingeladen → invalid
  store.users.X8 = { $id: 'X8', isChild: true };
  invite('i8', 'M9', { email: 'x8@x.de', role: 'member', invitedByUid: 'M9' });
  await call(pmi, 'X8', {}); assert.equal(store.invitations.i8.status, 'invalid');

  // K2: Eltern-Zustimmung
  const opc = load('on-parent-consent');
  store.users.K9 = { $id: 'K9', isChild: true, displayName: 'K9', verifiedParentUids: ['P9'] };
  store.org_invite_consents = {};
  const consent = (id, perms, data) => ({ $id: id, childUid: 'K9', orgId: 'o9', invitedByUid: 'M9', proposedGuardianUids: ['G9'],
    parentUids: ['P9'], status: 'approved', $permissions: perms, ...data });
  // gefälscht (Client-ACL nur des Angreifers) → kein Mitglied
  await call(opc, null, consent('c1', ['read("user:X1")', 'update("user:X1")'], { invitedByUid: 'X1', parentUids: ['X1'], approvedBy: 'X1' }));
  assert.equal(store.members.o9_K9, undefined);
  // Server-ACL, aber vom Einladenden selbst genehmigt (approvedBy kein Elternteil) → nichts
  const serverAcl = ['read("user:M9")', 'delete("user:M9")', 'read("user:P9")', 'update("user:P9")'];
  await call(opc, null, consent('c2', serverAcl, { approvedBy: 'M9' }));
  assert.equal(store.members.o9_K9, undefined);
  // alte ACL mit update für den Einladenden → abgelehnt
  await call(opc, null, consent('c3', [...serverAcl, 'update("user:M9")'], { approvedBy: 'P9' }));
  assert.equal(store.members.o9_K9, undefined);
  // Release-Review 224 (K-B): Signatur über die unveränderlichen Felder
  const signConsent = (c) => require('node:crypto')
    .createHmac('sha256', process.env.CONSENT_SIGNING_KEY || process.env.APPWRITE_API_KEY || '')
    .update(JSON.stringify([c.childUid, c.orgId, c.invitedByUid, [...(c.proposedGuardianUids ?? [])].sort(),
      [...(c.parentUids ?? [])].sort(), c.expiresAt ? new Date(c.expiresAt).toISOString() : null]))
    .digest('hex');
  const signed = (id, perms, data) => { const c = consent(id, perms, data); c.sig = signConsent(c); return c; };
  // ohne Signatur → abgelehnt
  await call(opc, null, consent('c4a', serverAcl, { approvedBy: 'P9' }));
  assert.equal(store.members.o9_K9, undefined);
  // gültig signiert, dann von Eltern auf andere Org/Guardians umgeschrieben → abgelehnt
  const forged = signed('c4b', serverAcl, { approvedBy: 'P9' });
  forged.proposedGuardianUids = ['P9'];
  await call(opc, null, forged);
  assert.equal(store.members.o9_K9, undefined);
  // Einladender nicht mit read+delete in der ACL gebunden → abgelehnt
  await call(opc, null, signed('c4c', ['read("user:P9")', 'update("user:P9")'], { approvedBy: 'P9' }));
  assert.equal(store.members.o9_K9, undefined);
  // echtes Elternteil stimmt zu → Kind-Mitglied ohne E-Mail, nur lesbar
  store.org_invite_consents.c4 = signed('c4', serverAcl, { approvedBy: 'P9' });
  await call(opc, null, store.org_invite_consents.c4);
  // danach niemand mehr mit update (keine erneute Freigabe möglich)
  assert.ok(!store.org_invite_consents.c4.$permissions.some((p) => p.startsWith('update(')));
  assert.equal(store.members.o9_K9.role, 'child'); assert.equal(store.members.o9_K9.email, '');
  assert.deepEqual(store.members.o9_K9.guardianUids, ['G9']); assert.deepEqual(store.members.o9_K9.$permissions, ['read("team:org_o9")', 'read("user:K9")', 'read("user:G9")']);
  // inviteByEmail vergibt dem Einladenden kein update mehr auf Zustimmungen
  const ama9 = load('admin-member-action');
  store.users.K10 = { $id: 'K10', displayName: 'K10', email: 'k10@x.de', isChild: true, verifiedParentUids: ['P9'] };
  const before = new Set(Object.keys(store.org_invite_consents));
  r = await call(ama9, 'M9', { action: 'inviteByEmail', orgId: 'o9', payload: { email: 'k10@x.de', role: 'child', guardianUids: ['G9'] } });
  assert.equal(r.b.result, 'consentRequested');
  const c10 = Object.values(store.org_invite_consents).find((c) => !before.has(c.$id));
  assert.ok(!c10.$permissions.includes('update("user:M9")')); assert.ok(c10.$permissions.includes('update("user:P9")'));
  assert.equal(c10.sig, signConsent(c10));

  // K3: adminUid zählt nicht — Mitglied mit gefälschtem adminUid darf nicht löschen
  store.organizations.o9.adminUid = 'G9';
  assert.equal((await call(ama9, 'G9', { action: 'deleteOrg', orgId: 'o9' })).s, 403);
  assert.ok(store.organizations.o9);
  // H2: Guardians nur für Kinder
  assert.equal((await call(ama9, 'M9', { action: 'updateGuardians', orgId: 'o9', targetUid: 'X5', payload: { guardianUids: ['G9'] } })).b.error, 'guardians_only_for_children');
  // transferAdmin nie an ein Kind
  assert.equal((await call(ama9, 'A9', { action: 'transferAdmin', orgId: 'o9', targetUid: 'K9' })).s, 400);
  console.log('release-review-182 fixes OK');

  // ── Paket 2: on-new-report prüft gegen Live-Daten ─────────────────────────
  const onr = load('on-new-report');
  store.conversations ??= {};
  store.conversations.cv9 = { $id: 'cv9', orgId: 'o9', participantUids: ['X5', 'G9'], guardianUids: [] };
  store.chat_messages = { m9: { $id: 'm9', convId: 'cv9', senderUid: 'X5', text: 'echter Text' } };
  store.reports = {};
  const report = (id, owner, data) => {
    store.reports[id] = { $id: id, status: 'pending', $permissions: [`read("user:${owner}")`], ...data };
    return store.reports[id];
  };
  pushes.length = 0;
  // fremder Melder (nicht im Chat, keine Aufsicht) mit gefälschtem Text → gelöscht, kein Push
  await call(onr, null, report('rp1', 'X1', { reportedByUid: 'X1', msgId: 'm9', convId: 'cv9', orgId: 'o9', orgAdminUid: 'X1', messageText: 'FAKE' }), 'databases.guardian.collections.reports.documents.rp1.create');
  assert.equal(store.reports.rp1, undefined); assert.equal(pushes.length, 0);
  // orgId passt nicht zur Nachricht → gelöscht
  await call(onr, null, report('rp2', 'G9', { reportedByUid: 'G9', msgId: 'm9', convId: 'cv9', orgId: 'o1' }), 'databases.guardian.collections.reports.documents.rp2.create');
  assert.equal(store.reports.rp2, undefined);
  // echter Teilnehmer → Felder aus der echten Nachricht, Push an Aufsicht ohne Text
  await call(onr, null, report('rp3', 'G9', { reportedByUid: 'G9', msgId: 'm9', convId: 'cv9', orgId: 'o9', orgAdminUid: 'X1', messageText: 'FAKE' }), 'databases.guardian.collections.reports.documents.rp3.create');
  assert.equal(store.reports.rp3.messageText, 'echter Text');
  const pr = pushes.find((p) => p.title.includes('gemeldet'));
  assert.ok(pr && !pr.body.includes('echter Text') && !pr.uids.includes('X1') && pr.uids.includes('A9'));
  console.log('on-new-report OK');

  // ── setFcmToken: ein Token gehört nur einem Konto ─────────────────────────
  const ss2 = load('self-service');
  store.users.T1 = { $id: 'T1', fcmToken: 'tok-A' };
  store.users.T2 = { $id: 'T2', fcmToken: null };
  assert.equal((await call(ss2, 'T2', { action: 'setFcmToken', token: 'tok-A' })).s, 200);
  assert.equal(store.users.T2.fcmToken, 'tok-A'); assert.equal(store.users.T1.fcmToken, null);
  assert.equal((await call(ss2, 'T2', { action: 'setFcmToken', token: null })).s, 200);
  assert.equal(store.users.T2.fcmToken, null);
  console.log('setFcmToken OK');

  // ── Phase 2: Org-Daten ────────────────────────────────────────────────────
  store.organizations.p2 = { $id: 'p2', adminUid: 'PA', memberUids: ['PA', 'PM', 'PU', 'PK'], keywords: [], $permissions: ['read("users")'] };
  const pmem = (uid, role, extra = {}) => ({ $id: `p2_${uid}`, orgId: 'p2', uid, role, status: 'active', guardianUids: [], displayName: `Name ${uid}`, $permissions: ['read("users")'], ...extra });
  Object.assign(store.members, { p2_PA: pmem('PA', 'admin'), p2_PM: pmem('PM', 'moderator'), p2_PU: pmem('PU', 'member'), p2_PK: pmem('PK', 'child', { guardianUids: ['PU'] }) });
  store.announcements = {};
  store.audit_log = {};
  const oa = load('org-action');

  // Einstellungen: nur Admin; Werte normalisiert; Audit vom Server
  assert.equal((await call(oa, 'PU', { action: 'updateSettings', orgId: 'p2', name: 'x' })).s, 403);
  assert.equal((await call(oa, 'PM', { action: 'updateSettings', orgId: 'p2', name: 'x' })).s, 403);
  assert.equal((await call(oa, 'X', { action: 'updateSettings', orgId: 'p2', name: 'x' })).s, 403);
  assert.equal((await call(oa, 'PA', { action: 'updateSettings', orgId: 'p2', tag: 'evil' })).s, 400);
  r = await call(oa, 'PA', { action: 'updateSettings', orgId: 'p2', name: ' Neu ', messageRetentionDays: 1000, adminUid: 'PU', memberUids: [] });
  assert.equal(r.s, 200);
  assert.equal(store.organizations.p2.name, 'Neu'); assert.equal(store.organizations.p2.messageRetentionDays, 365);
  assert.equal(store.organizations.p2.adminUid, 'PA'); assert.equal(store.organizations.p2.memberUids.length, 4);
  const au = Object.values(store.audit_log).find((a) => a.action === 'settingsChanged');
  assert.ok(au && au.actorUid === 'PA' && au.actorName === 'Name PA');
  assert.deepEqual(au.$permissions, ['read("team:sup_p2")']);
  // Keywords
  assert.equal((await call(oa, 'PM', { action: 'setKeywords', orgId: 'p2', keywords: ['a'] })).s, 403);
  await call(oa, 'PA', { action: 'setKeywords', orgId: 'p2', keywords: ['  Böse ', 'böse', '', 5] });
  assert.deepEqual(store.organizations.p2.keywords, ['böse']);
  // Archiv
  assert.equal((await call(oa, 'PM', { action: 'archive', orgId: 'p2' })).s, 403);
  await call(oa, 'PA', { action: 'archive', orgId: 'p2' }); assert.equal(store.organizations.p2.isArchived, true);
  await call(oa, 'PA', { action: 'unarchive', orgId: 'p2' }); assert.equal(store.organizations.p2.isArchived, false);
  // Pinnwand: Admin/Mod; Autor + Name + Rechte vom Server
  assert.equal((await call(oa, 'PU', { action: 'createAnnouncement', orgId: 'p2', title: 't', content: 'c' })).s, 403);
  assert.equal((await call(oa, 'PK', { action: 'createAnnouncement', orgId: 'p2', title: 't', content: 'c' })).s, 403);
  r = await call(oa, 'PM', { action: 'createAnnouncement', orgId: 'p2', title: ' Hallo ', content: 'Text', authorUid: 'PA', authorName: 'Fake' });
  assert.equal(r.s, 200);
  const ann = store.announcements[r.b.announcementId];
  assert.equal(ann.authorUid, 'PM'); assert.equal(ann.authorName, 'Name PM'); assert.equal(ann.title, 'Hallo');
  assert.deepEqual(ann.$permissions, ['read("team:org_p2")']);
  assert.equal((await call(oa, 'PU', { action: 'editAnnouncement', annId: ann.$id, title: 'x', content: '' })).s, 403);
  await call(oa, 'PA', { action: 'editAnnouncement', annId: ann.$id, title: 'Neu', content: 'c', expiresAt: '2030-01-01T00:00:00Z' });
  assert.equal(store.announcements[ann.$id].title, 'Neu');
  await call(oa, 'PA', { action: 'editAnnouncement', annId: ann.$id, title: 'Neu', content: 'c', clearExpiry: true });
  assert.equal(store.announcements[ann.$id].expiresAt, null);
  assert.equal((await call(oa, 'PM', { action: 'createEvent', orgId: 'p2', title: 'E' })).s, 400);
  assert.equal((await call(oa, 'PM', { action: 'createEvent', orgId: 'p2', title: 'E', eventDate: '2030-01-02T10:00:00Z', eventEndDate: '2030-01-01T10:00:00Z' })).s, 400);
  r = await call(oa, 'PM', { action: 'createEvent', orgId: 'p2', title: 'E', eventDate: '2030-01-02T10:00:00Z', location: ' Halle ', rsvpPublic: true });
  const ev = store.announcements[r.b.announcementId];
  assert.equal(ev.type, 'event'); assert.equal(ev.location, 'Halle'); assert.equal(ev.rsvpPublic, true);
  assert.equal((await call(oa, 'PU', { action: 'deleteAnnouncement', annId: ev.$id })).s, 403);
  assert.equal((await call(oa, 'PA', { action: 'deleteAnnouncement', annId: ev.$id })).s, 200);
  assert.equal(store.announcements[ev.$id], undefined);
  assert.equal((await call(oa, 'PA', { action: 'deleteAnnouncement', annId: ev.$id })).b.alreadyGone, true);
  console.log('org-action OK');

  // sync-supervisor-team: Org-Team + Member-/Org-ACL
  delete teamsStore.org_p2;
  await call(sst, 'PA', { ...store.members.p2_PK }, 'databases.guardian.collections.members.documents.p2_PK.create');
  assert.ok(teamsStore.org_p2.has('PK'));
  assert.deepEqual(store.members.p2_PK.$permissions, ['read("team:org_p2")', 'read("user:PK")', 'read("user:PU")']);
  assert.deepEqual(store.organizations.p2.$permissions, ['read("team:org_p2")']);
  // ausstehendes Mitglied: nicht im Team, liest aber das eigene Doc
  store.members.p2_PP = pmem('PP', 'child', { status: 'pending', guardianUids: ['PU'] });
  await call(sst, 'PA', { ...store.members.p2_PP }, 'x.update');
  assert.ok(!teamsStore.org_p2.has('PP'));
  assert.deepEqual(store.members.p2_PP.$permissions, ['read("team:org_p2")', 'read("user:PP")', 'read("user:PU")']);
  // aktiviert → im Team; gelöscht → raus; beim Löschen kein neues Team
  store.members.p2_PP.status = 'active';
  await call(sst, 'PA', { ...store.members.p2_PP }, 'x.update');
  assert.ok(teamsStore.org_p2.has('PP'));
  await call(sst, 'PA', { ...store.members.p2_PP }, 'x.delete');
  assert.ok(!teamsStore.org_p2.has('PP'));
  delete teamsStore.org_gone;
  await call(sst, 'PA', { $id: 'gone_Z', orgId: 'gone', uid: 'Z', role: 'member' }, 'x.delete');
  assert.equal(teamsStore.org_gone, undefined);
  // Gründer-Doc einer alten App bekommt die neuen Rechte (nicht mehr read("users"))
  store.organizations.p3 = { $id: 'p3', adminUid: 'FZ' };
  store.members.p3_FZ = { $id: 'p3_FZ', orgId: 'p3', uid: 'FZ', role: 'admin', $permissions: ['read("users")', 'update("user:FZ")', 'delete("user:FZ")'] };
  await call(sst, 'FZ', { ...store.members.p3_FZ }, 'x.create');
  assert.deepEqual(store.members.p3_FZ.$permissions, ['read("team:org_p3")', 'read("user:FZ")']);
  assert.ok(teamsStore.org_p3.has('FZ'));
  // Org wird gelöscht: kein Abgleich, kein neues Team (Rennen mit deleteOrg)
  store.organizations.p4 = { $id: 'p4', adminUid: 'QA', deletionStatus: 'deleting' };
  delete teamsStore.org_p4; delete teamsStore.sup_p4;
  r = await call(sst, 'QA', { $id: 'p4_QA', orgId: 'p4', uid: 'QA', role: 'admin', status: 'active' }, 'x.delete');
  assert.equal(r.s, 204); assert.equal(teamsStore.org_p4, undefined); assert.equal(teamsStore.sup_p4, undefined);
  console.log('sync-supervisor-team Phase 2 OK');

  // Anlegen: self-service createOrganization, admin-member-action addMember + Audit
  store.users.PN = { $id: 'PN', displayName: 'PN', email: 'pn@x' };
  r = await call(ss, 'PN', { action: 'createOrganization', name: 'Eigene', tag: 'familie' });
  const nid = r.b.organization.$id;
  assert.deepEqual(store.organizations[nid].$permissions, [`read("team:org_${nid}")`]);
  assert.ok(teamsStore[`org_${nid}`].has('PN'));
  assert.deepEqual(store.members[`${nid}_PN`].$permissions, [`read("team:org_${nid}")`, 'read("user:PN")']);
  store.users.PQ = { $id: 'PQ', displayName: 'PQ', email: 'pq@x.de' };
  const amaP = load('admin-member-action');
  r = await call(amaP, 'PA', { action: 'inviteByEmail', orgId: 'p2', payload: { email: 'pq@x.de', role: 'member' } });
  assert.equal(r.s, 200, JSON.stringify(r));
  assert.deepEqual(store.members.p2_PQ.$permissions, ['read("team:org_p2")', 'read("user:PQ")']);
  assert.ok(teamsStore.org_p2.has('PQ'));
  const auditBefore = Object.keys(store.audit_log).length;
  await call(amaP, 'PA', { action: 'removeMember', orgId: 'p2', targetUid: 'PQ' });
  // Review 224: Audit IMMER, auch ohne `audit: true` (direkter API-Aufruf)
  assert.equal(Object.keys(store.audit_log).length, auditBefore + 1);
  for (const k of Object.keys(store.audit_log)) if (store.audit_log[k].action === 'memberRemoved') delete store.audit_log[k];
  store.members.p2_PQ = pmem('PQ', 'member');
  await call(amaP, 'PA', { action: 'removeMember', orgId: 'p2', targetUid: 'PQ', audit: true });
  const rm = Object.values(store.audit_log).find((a) => a.action === 'memberRemoved');
  assert.ok(rm && rm.actorUid === 'PA' && JSON.parse(rm.detailsJson).targetName === 'Name PQ');
  console.log('Phase 2 Anlegen/Audit OK');

  // on-new-announcement: Autor muss aktive Aufsicht sein; ältere ACL wird verengt
  const ona = load('on-new-announcement');
  pushes.length = 0;
  store.announcements.af = { $id: 'af', orgId: 'p2', title: 'Spam', content: 'x', authorUid: 'PU', $permissions: ['read("users")'] };
  await call(ona, null, { ...store.announcements.af }, 'x.create');
  assert.equal(store.announcements.af, undefined); assert.equal(pushes.length, 0);
  store.announcements.ok = { $id: 'ok', orgId: 'p2', title: 'Info', content: 'x', authorUid: 'PM', authorName: 'Fake', $permissions: ['read("users")'] };
  await call(ona, null, { ...store.announcements.ok }, 'x.create');
  assert.deepEqual(store.announcements.ok.$permissions, ['read("team:org_p2")']);
  assert.equal(store.announcements.ok.authorName, 'Name PM');
  console.log('on-new-announcement OK');
  // ── Media-Bucket-Härtung (docs/security/media-bucket-hardening.md) ──
  const B = '6a02e524000954c9f1de';
  const furl = (id, b = B) => `https://appwrite.x/v1/storage/buckets/${b}/files/${id}/view?project=p`;
  process.env.APPWRITE_ENDPOINT = 'https://appwrite.x/v1'; // Host-Prüfung der Bild-URLs (Review 224)
  const macl = require(path.join(FN, 'sync-media-acl', 'src', 'media-acl.js'));
  assert.equal(macl.fileIdFromUrl(furl('f1')), 'f1');
  assert.equal(macl.fileIdFromUrl(furl('f1', 'otherBucket')), null);
  assert.equal(macl.fileIdFromUrl('https://media.tenor.com/x.gif'), null);
  assert.deepEqual(
    macl.withReads(['read("any")', 'delete("user:U")'], ['user:U', 'team:c1']).sort(),
    ['delete("user:U")', 'read("team:c1")', 'read("user:U")']);
  assert.deepEqual(
    macl.profilePhotoReadRoles('K', { verifiedParentUids: ['V'] }, [
      { uid: 'K', orgId: 'm1', status: 'active', guardianUids: ['V', 'G'] },
      { uid: 'K', orgId: 'm2', status: 'pending', guardianUids: ['X'] },
      { uid: 'K', orgId: 'm3', status: 'removed' },
    ]).sort(),
    ['team:org_m1', 'user:G', 'user:K', 'user:V']);

  // sync-media-acl: Profilbild bekommt Org-Teams + Guardians + Verwandte
  const sma = load('sync-media-acl');
  store.users.MK = { $id: 'MK', displayName: 'MK', photoUrl: furl('pk'), verifiedParentUids: ['MV'] };
  store.members.m1_MK = { $id: 'm1_MK', orgId: 'm1', uid: 'MK', role: 'child', status: 'active', guardianUids: ['MV'], photoUrl: furl('pk') };
  files.pk = { $permissions: ['read("user:MK")', 'delete("user:MK")'] };
  await call(sma, null, { ...store.users.MK }, 'databases.guardian.collections.users.documents.MK.update');
  assert.deepEqual([...files.pk.$permissions].sort(),
    ['delete("user:MK")', 'read("team:org_m1")', 'read("user:MK")', 'read("user:MV")']);
  // Austritt (Member-Event) → Org-Team fällt weg, ein altes read(any) ebenso
  files.pk.$permissions.push('read("any")');
  store.members.m1_MK.status = 'removed';
  await call(sma, null, { ...store.members.m1_MK }, 'databases.guardian.collections.members.documents.m1_MK.update');
  assert.deepEqual([...files.pk.$permissions].sort(), ['delete("user:MK")', 'read("user:MK")', 'read("user:MV")']);
  // fremde Datei als photoUrl (Altbestand) → nie öffnen
  store.users.MX = { $id: 'MX', photoUrl: furl('chatImgOfOther') };
  store.members.m1_MX = { $id: 'm1_MX', orgId: 'm1', uid: 'MX', role: 'member', status: 'active' };
  files.chatImgOfOther = { $permissions: ['read("team:cX")', 'delete("user:OTHER")'] };
  await call(sma, null, { ...store.users.MX }, 'databases.guardian.collections.users.documents.MX.update');
  assert.deepEqual(files.chatImgOfOther.$permissions, ['read("team:cX")', 'delete("user:OTHER")']);
  // gelöschtes Konto / fehlende Datei → kein Fehler
  r = await call(sma, null, { $id: 'GONE', photoUrl: furl('nope') }, 'databases.guardian.collections.users.documents.GONE.update');
  assert.equal(r.s, 204);
  console.log('sync-media-acl OK');

  // self-service/updateProfile: nur eigene Datei als Profilbild
  const ssM = load('self-service');
  r = await call(ssM, 'MX', { action: 'updateProfile', displayName: 'MX', photoUrl: furl('chatImgOfOther2') });
  assert.equal(r.s, 400, JSON.stringify(r)); // existiert nicht
  files.chatImgOfOther2 = { $permissions: ['read("team:cX")', 'delete("user:OTHER")'] };
  r = await call(ssM, 'MX', { action: 'updateProfile', displayName: 'MX', photoUrl: furl('chatImgOfOther2') });
  assert.equal(r.s, 403);
  r = await call(ssM, 'MX', { action: 'updateProfile', displayName: 'MX', photoUrl: furl('x', 'otherBucket') });
  assert.equal(r.s, 400);
  // Review 224: eigene Datei, aber fremder Host / http → abgelehnt
  files.myHostPhoto = { $permissions: ['read("user:MX")', 'delete("user:MX")'] };
  for (const bad of [
    `https://evil.example/v1/storage/buckets/${B}/files/myHostPhoto/view?project=p`,
    `http://appwrite.x/v1/storage/buckets/${B}/files/myHostPhoto/view?project=p`,
    `https://appwrite.x@evil.example/v1/storage/buckets/${B}/files/myHostPhoto/view`,
  ]) {
    r = await call(ssM, 'MX', { action: 'updateProfile', displayName: 'MX', photoUrl: bad });
    assert.equal(r.s, 400, bad);
  }
  // unveränderte Alt-URL (nur Name ändern) bleibt erlaubt
  r = await call(ssM, 'MX', { action: 'updateProfile', displayName: 'MX neu', photoUrl: furl('chatImgOfOther') });
  assert.equal(r.s, 200, JSON.stringify(r));
  files.myPhoto = { $permissions: ['read("user:MX")', 'delete("user:MX")'] };
  r = await call(ssM, 'MX', { action: 'updateProfile', displayName: 'MX', photoUrl: furl('myPhoto') });
  assert.equal(r.s, 200, JSON.stringify(r));
  assert.equal(store.users.MX.photoUrl, furl('myPhoto'));
  console.log('self-service updateProfile Media OK');

  // conversation-action/updateGroupInfo: eigenes Bild → team(convId); fremdes → 403
  const caM = load('conversation-action');
  store.conversations.gm1 = { $id: 'gm1', orgId: 'o1', isGroup: true, status: 'approved', participantUids: ['A', 'F'] };
  files.grpOwn = { $permissions: ['read("any")', 'delete("user:A")'] };
  r = await call(caM, 'A', { action: 'updateGroupInfo', convId: 'gm1', imageUrl: furl('grpOwn') });
  assert.equal(r.s, 200, JSON.stringify(r));
  assert.deepEqual([...files.grpOwn.$permissions].sort(), ['delete("user:A")', 'read("team:gm1")', 'read("user:A")']);
  assert.equal(store.conversations.gm1.imageUrl, furl('grpOwn'));
  files.grpForeign = { $permissions: ['read("team:other")', 'delete("user:F")'] };
  r = await call(caM, 'A', { action: 'updateGroupInfo', convId: 'gm1', imageUrl: furl('grpForeign') });
  assert.equal(r.s, 403);
  assert.deepEqual(files.grpForeign.$permissions, ['read("team:other")', 'delete("user:F")']);
  r = await call(caM, 'A', { action: 'updateGroupInfo', convId: 'gm1',
    imageUrl: `https://evil.example/v1/storage/buckets/${B}/files/grpOwn/view?project=p` });
  assert.equal(r.s, 400); // Review 224: fremder Host
  assert.equal(store.conversations.gm1.imageUrl, furl('grpOwn'));
  console.log('conversation-action updateGroupInfo Media OK');

  // on-new-message: Anhänge alter Apps (read any) → team(convId); fremde Datei bleibt
  const onm = load('on-new-message');
  files.oldApp = { $permissions: ['read("any")', 'delete("user:F")'] };
  files.stolen = { $permissions: ['read("team:secret")', 'delete("user:A")'] };
  const msgPerms = ['read("team:gm1")', 'read("user:F")', 'update("user:F")', 'delete("user:F")'];
  await call(onm, null, { $id: 'mm1', convId: 'gm1', senderUid: 'F', senderName: 'F', text: '',
    imageUrl: furl('oldApp'), imageUrls: [furl('oldApp'), furl('stolen')], $permissions: msgPerms,
    $createdAt: new Date().toISOString() }, 'x.create');
  assert.deepEqual([...files.oldApp.$permissions].sort(), ['delete("user:F")', 'read("team:gm1")', 'read("user:F")']);
  assert.deepEqual(files.stolen.$permissions, ['read("team:secret")', 'delete("user:A")']);
  console.log('on-new-message Media OK');


  // cleanup-old-messages: Aufbewahrungsfrist löscht Nachrichten MIT Anhängen,
  // aber nur Dateien, die der Autor (laut Nachrichten-ACL) selbst hochgeladen hat
  const com = load('cleanup-old-messages');
  const url = (id) => `https://a.x/v1/storage/buckets/6a02e524000954c9f1de/files/${id}/view?project=p`;
  const ownFile = (u) => ({ $permissions: [`read("team:rc")`, `read("user:${u}")`, `delete("user:${u}")`] });
  const old = new Date(Date.now() - 40 * 86400000).toISOString();
  const recent = new Date(Date.now() - 5 * 86400000).toISOString();
  const authorAcl = (u) => ['read("team:rc")', `read("user:${u}")`, `update("user:${u}")`, `delete("user:${u}")`];
  for (const k of Object.keys(store.organizations)) delete store.organizations[k];
  store.organizations.r1 = { $id: 'r1', messageRetentionDays: 30 };
  store.organizations.r2 = { $id: 'r2' }; // Default 90 Tage
  Object.assign(files, { fA: ownFile('RU'), fB: ownFile('RU'), fV: ownFile('RU'), fF: ownFile('RU'), fX: ownFile('RO'), fN: ownFile('RU'), fK: ownFile('RU'), fR: ownFile('RU') });
  store.chat_messages = {
    // Mehrfachbild (imageUrl = erstes Bild, doppelt) + Voice + Datei, alles eigenes
    mo: { $id: 'mo', orgId: 'r1', convId: 'rc', sentAt: old, imageUrl: url('fA'), imageUrls: [url('fA'), url('fB')], audioUrl: url('fV'), fileUrl: url('fF'), $permissions: authorAcl('RU') },
    // fremde Datei (RO) in eigener Nachricht + fehlende Datei (404) + keine Storage-URL
    mx: { $id: 'mx', orgId: 'r1', convId: 'rc', sentAt: old, imageUrl: url('fX'), fileUrl: url('gone'), audioUrl: 'https://media.tenor.com/x.gif', $permissions: authorAcl('RU') },
    // Nachricht ohne Autor in der ACL (Alt-Migration): Datei bleibt
    mn: { $id: 'mn', orgId: 'r1', convId: 'rc', sentAt: old, imageUrl: url('fN'), $permissions: ['read("team:rc")'] },
    // innerhalb der Frist: bleibt samt Datei
    mk: { $id: 'mk', orgId: 'r1', convId: 'rc', sentAt: recent, imageUrl: url('fK'), $permissions: authorAcl('RU') },
    // andere Org mit 90 Tagen: 40 Tage alt bleibt
    mr: { $id: 'mr', orgId: 'r2', convId: 'rc2', sentAt: old, imageUrl: url('fR'), $permissions: authorAcl('RU') },
  };
  store.polls = { po: { $id: 'po', orgId: 'r1', createdAt: old }, pk: { $id: 'pk', orgId: 'r1', createdAt: recent } };
  r = await call(com, null, {});
  assert.equal(r.s, 204);
  assert.deepEqual(Object.keys(store.chat_messages).sort(), ['mk', 'mr']);
  assert.deepEqual(Object.keys(store.polls), ['pk']);
  for (const id of ['fA', 'fB', 'fV', 'fF']) assert.equal(files[id], undefined, `${id} gelöscht`);
  for (const id of ['fX', 'fN', 'fK', 'fR']) assert.ok(files[id], `${id} bleibt`);
  // Funktion direkt: Zähler
  const st = { deleted: 0, skipped: 0 };
  await com.deleteMessageFiles(new (fake.Storage)(), { $id: 'z', imageUrl: url('fX'), $permissions: authorAcl('RU') }, st, () => {});
  assert.deepEqual(st, { deleted: 0, skipped: 1 });
  console.log('cleanup-old-messages OK');

  // send-scheduled-messages: Autor aus der Entwurfs-ACL, nur genehmigte Chats und
  // Mitglieder des Conv-Teams (Teilnehmer, Guardians, Aufsicht), Karenzzeit für alte Apps, deterministische ID gegen Doppelversand
  {
    const ssm = load('send-scheduled-messages');
    const ago = (s) => new Date(Date.now() - s * 1000).toISOString();
    const draftAcl = (u) => [`read("user:${u}")`, `update("user:${u}")`, `delete("user:${u}")`];
    const draft = (id, extra) => ({ $id: id, convId: 'sc', text: 'Hallo später', senderUid: 'SA', senderName: 'gefälscht', scheduledFor: ago(180), createdAt: ago(600), $permissions: draftAcl('SA'), ...extra });
    store.conversations.sc = { $id: 'sc', orgId: 'so', status: 'approved', participantUids: ['SA', 'SB', 'SK'], guardianUids: [] };
    store.conversations.sp = { $id: 'sp', orgId: 'so', status: 'pending', participantUids: ['SA', 'SB'], guardianUids: [] };
    store.members.so_SA = { $id: 'so_SA', orgId: 'so', uid: 'SA', role: 'member', status: 'active', displayName: 'Anna' };
    store.members.so_SB = { $id: 'so_SB', orgId: 'so', uid: 'SB', role: 'member', status: 'active', displayName: 'Ben' };
    store.members.so_SK = { $id: 'so_SK', orgId: 'so', uid: 'SK', role: 'member', status: 'removed', displayName: 'Ex' };
    store.users.SM = { $id: 'SM', displayName: 'Moni' }; // Aufsicht ohne Member-Doc-Namen → users-Doc
    teamsStore.sc = new Set(['SA', 'SB', 'SM']); // SK entfernt → nicht mehr im Team
    teamsStore.sp = new Set(['SM']); // pending: Teilnehmer nicht im Team
    store.chat_messages = {};
    store.scheduled_messages = {
      ok: draft('ok'),
      // senderUid gefälscht → Autor kommt aus der ACL (SA), Feld wird ignoriert
      forged: draft('forged', { senderUid: 'SB', text: 'zweite' }),
      fresh: draft('fresh', { scheduledFor: ago(30) }), // Karenzzeit: alte App sendet evtl. noch
      future: draft('future', { scheduledFor: ago(-3600) }),
      pending: draft('pending', { convId: 'sp' }),
      gone: draft('gone', { convId: 'nope' }),
      outsider: draft('outsider', { $permissions: draftAcl('SX') }), // kein Teilnehmer
      removed: draft('removed', { $permissions: draftAcl('SK') }), // Teilnehmer, aber nicht mehr im Team
      supervisor: draft('supervisor', { $permissions: draftAcl('SM'), text: 'Hinweis der Aufsicht' }), // kein Teilnehmer, aber im Team
      supPending: draft('supPending', { convId: 'sp', $permissions: draftAcl('SM') }), // im Team, Chat nicht genehmigt
      noacl: draft('noacl', { $permissions: [] }),
      twoacl: draft('twoacl', { $permissions: [...draftAcl('SA'), 'read("user:SB")'] }),
      empty: draft('empty', { text: '   ' }),
      ancient: draft('ancient', { scheduledFor: ago(8 * 86400) }),
      // Vorlauf abgebrochen nach dem Anlegen: Nachricht existiert schon → nur Entwurf löschen
      retry: draft('retry'),
    };
    const ssmId = ssm._test.messageIdFor;
    store.chat_messages[ssmId('retry')] = { $id: ssmId('retry'), convId: 'sc', text: 'Hallo später', $permissions: ['read("team:sc")', 'read("user:SA")', 'update("user:SA")', 'delete("user:SA")'] };
    r = await call(ssm, null, {});
    assert.equal(r.s, 204);
    assert.deepEqual(Object.keys(store.scheduled_messages).sort(), ['fresh', 'future']);
    const m = store.chat_messages[ssmId('ok')];
    assert.ok(m, 'Nachricht angelegt');
    assert.deepEqual(m.$permissions, ['read("team:sc")', 'read("user:SA")', 'update("user:SA")', 'delete("user:SA")']);
    assert.equal(m.senderUid, 'SA'); assert.equal(m.senderName, 'Anna'); assert.equal(m.orgId, 'so');
    assert.equal(m.type, 'user'); assert.equal(m.isArchived, false); assert.equal(m.reactionsJson, '{}');
    assert.equal(m.text, 'Hallo später');
    assert.equal(store.chat_messages[ssmId('forged')].senderUid, 'SA');
    assert.equal(store.chat_messages[ssmId('supervisor')].senderName, 'Moni');
    for (const id of ['pending', 'supPending', 'gone', 'outsider', 'removed', 'noacl', 'twoacl', 'empty', 'ancient']) {
      assert.equal(store.chat_messages[ssmId(id)], undefined, `${id} nicht gesendet`);
    }
    assert.equal(Object.keys(store.chat_messages).length, 4); // ok, forged, supervisor, retry (vorhanden)
    // Zweiter Lauf: nichts doppelt
    r = await call(ssm, null, {});
    assert.equal(Object.keys(store.chat_messages).length, 4);
    // Karenzzeit abschaltbar (nach minVersionCode-Anhebung)
    process.env.SCHEDULED_SEND_GRACE_SECONDS = '0';
    r = await call(ssm, null, {});
    delete process.env.SCHEDULED_SEND_GRACE_SECONDS;
    assert.deepEqual(Object.keys(store.scheduled_messages), ['future']);
    assert.ok(store.chat_messages[ssmId('fresh')]);
    // Zwischen Liste und Versand auf später verschoben → bleibt liegen
    store.scheduled_messages.moved = draft('moved');
    const origGet = Databases.prototype.getDocument;
    Databases.prototype.getDocument = async function (d, c, id) {
      const doc = await origGet.call(this, d, c, id);
      if (c === 'scheduled_messages' && id === 'moved') doc.scheduledFor = ago(-600);
      return doc;
    };
    r = await call(ssm, null, {});
    Databases.prototype.getDocument = origGet;
    assert.ok(store.scheduled_messages.moved); assert.equal(store.chat_messages[ssmId('moved')], undefined);
    delete store.scheduled_messages.moved;
    // ID-Kollision mit einer fremden Nachricht: nicht als gesendet werten, Entwurf weg
    store.scheduled_messages.clash = draft('clash');
    store.chat_messages[ssmId('clash')] = { $id: ssmId('clash'), convId: 'other', $permissions: ['delete("user:SB")'] };
    r = await call(ssm, null, {});
    assert.equal(store.scheduled_messages.clash, undefined);
    assert.equal(store.chat_messages[ssmId('clash')].convId, 'other');
    // Lange Entwurfs-IDs → gültige, deterministische Nachrichten-ID (≤ 36 Zeichen)
    const longId = ssmId('a'.repeat(36));
    assert.ok(/^[a-zA-Z0-9_]{1,36}$/.test(longId) && longId === ssmId('a'.repeat(36)));
    assert.equal(ssmId('abc'), 'sched_abc');
    // Die Nachricht besteht die Absender-Prüfung von on-new-message (Vorschau gesetzt)
    await call(load('on-new-message'), null, store.chat_messages[ssmId('ok')]);
    assert.equal(store.conversations.sc.lastMessage, 'Hallo später');
    console.log('send-scheduled-messages OK');
  }

  // cleanup-orphaned-media.js: Referenzen aus beliebigen Feldern, Mindestalter, --before, --max
  const orph = await import(require('url').pathToFileURL(path.join(__dirname, 'cleanup-orphaned-media.js')).href);
  const refs = new Set();
  for (const d of [
    { $id: 'm', imageUrl: url('i1'), imageUrls: [url('i1'), url('i2')], audioUrl: url('a1'), fileUrl: url('d1').replace('/view', '/download'), text: 'x' },
    { $id: 'c', imageUrl: url('g1') },
    { $id: 'u', photoUrl: url('p1'), fcmToken: 'tok' },
    { $id: 'k', someFutureField: { nested: [url('n1')] } },
    { $id: 't', imageUrl: 'https://media.tenor.com/abc/view.gif' },
  ]) for (const id of orph.extractFileIds(d)) refs.add(id);
  assert.deepEqual([...refs].sort(), ['a1', 'd1', 'g1', 'i1', 'i2', 'n1', 'p1']);
  const nowMs = Date.parse('2026-12-02T12:00:00Z');
  const f = (id, created) => ({ $id: id, $createdAt: created, $permissions: ['delete("user:U")'] });
  const bucket = [
    f('i1', '2026-05-10T00:00:00Z'), f('p1', '2026-05-10T00:00:00Z'),
    f('o1', '2026-05-10T00:00:00Z'), f('o2', '2026-06-20T00:00:00Z'), f('o3', '2026-09-01T00:00:00Z'),
    f('young', '2026-12-02T01:00:00Z'), f('fresh', '2026-12-02T11:40:00Z'), f('nodate', undefined),
  ];
  let plan = orph.planOrphans(bucket, refs, { now: nowMs });
  assert.deepEqual(plan.orphans.map((x) => x.$id), ['o1', 'o2', 'o3']);
  assert.equal(plan.stats.referenced, 2); assert.equal(plan.stats.tooYoung, 3);
  plan = orph.planOrphans(bucket, refs, { now: nowMs, minAgeHours: 0 }); // Minimum 1 h greift
  assert.ok(!plan.orphans.some((x) => x.$id === 'fresh') && plan.orphans.some((x) => x.$id === 'young'));
  plan = orph.planOrphans(bucket, refs, { now: nowMs, before: '2026-07-01' });
  assert.deepEqual(plan.orphans.map((x) => x.$id), ['o1', 'o2']); assert.equal(plan.stats.afterBefore, 1);
  plan = orph.planOrphans(bucket, refs, { now: nowMs, max: 1 });
  assert.deepEqual(plan.orphans.map((x) => x.$id), ['o1']); assert.equal(plan.stats.overMax, 2);
  assert.deepEqual(orph.uploadersOf(f('x', '')), ['U']);
  console.log('cleanup-orphaned-media OK');

  // ── Release-Review 224 ────────────────────────────────────────────────────
  // K-A: Claim mit update-Rolle (Ziel hätte toUid umschreiben können) → ignoriert
  const occ = load('on-claim-confirmed');
  store.users.RA = { $id: 'RA', displayName: 'Angreifer' };
  store.users.RV = { $id: 'RV', displayName: 'Opfer' };
  store.users.RB = { $id: 'RB', displayName: 'Zweitkonto' };
  await call(occ, null, { $id: 'kx1', fromUid: 'RA', toUid: 'RV', status: 'confirmed',
    $permissions: ['read("user:RA")', 'delete("user:RA")', 'read("user:RB")', 'update("user:RB")'] });
  assert.notEqual(store.users.RV.isChild, true);
  // Server-ACL, aber Ziel ist irgendwo aktiv Admin → ignoriert
  store.members.oZ_RV = { $id: 'oZ_RV', orgId: 'oZ', uid: 'RV', role: 'admin', status: 'active' };
  await call(occ, null, { $id: 'kx2', fromUid: 'RA', toUid: 'RV', status: 'confirmed',
    $permissions: ['read("user:RA")', 'delete("user:RA")', 'read("user:RV")'] });
  assert.notEqual(store.users.RV.isChild, true);
  // Anfragender ist Kind → ignoriert
  store.users.RC = { $id: 'RC', isChild: true };
  store.users.RW = { $id: 'RW', displayName: 'W' };
  await call(occ, null, { $id: 'kx3', fromUid: 'RC', toUid: 'RW', status: 'confirmed',
    $permissions: ['read("user:RC")', 'delete("user:RC")', 'read("user:RW")'] });
  assert.notEqual(store.users.RW.isChild, true);
  // Gültiger Claim verknüpft und setzt linkedAt; ein späteres update-Event
  // (z. B. ACL-Migration) stellt eine inzwischen aufgehobene Verknüpfung nicht wieder her.
  store.users.RP = { $id: 'RP', displayName: 'Elternteil' };
  store.users.RK = { $id: 'RK', displayName: 'Kind' };
  store.claim_requests = store.claim_requests ?? {};
  const kx4 = { $id: 'kx4', fromUid: 'RP', toUid: 'RK', status: 'confirmed',
    $permissions: ['read("user:RP")', 'delete("user:RP")', 'read("user:RK")'] };
  store.claim_requests.kx4 = { ...kx4 };
  await call(occ, null, kx4);
  assert.deepEqual(store.users.RK.verifiedParentUids, ['RP']);
  assert.ok(store.claim_requests.kx4.linkedAt, 'linkedAt gesetzt');
  store.users.RK.verifiedParentUids = []; store.users.RK.isChild = false; // Verknüpfung aufgehoben
  await call(occ, null, { ...store.claim_requests.kx4 });
  assert.deepEqual(store.users.RK.verifiedParentUids, []);
  assert.notEqual(store.users.RK.isChild, true);
  console.log('on-claim-confirmed K-A OK');

  // H-1: Entfernter Guardian/Teilnehmer verliert Chat-Team und Guardian-Eintrag
  const amaH = load('admin-member-action');
  store.organizations.oH = { $id: 'oH', adminUid: 'HA', memberUids: ['HA', 'HE', 'HK'] };
  const memH = (uid, role, extra = {}) => ({ $id: `oH_${uid}`, orgId: 'oH', uid, role, status: 'active', guardianUids: [], ...extra });
  Object.assign(store.members, { oH_HA: memH('HA', 'admin'), oH_HE: memH('HE', 'member'), oH_HK: memH('HK', 'child', { guardianUids: ['HE'] }) });
  store.conversations.cvH = { $id: 'cvH', orgId: 'oH', participantUids: ['HE', 'HK'], guardianUids: ['HE'], status: 'approved' };
  teamsStore.cvH = new Set(['HE', 'HK', 'HA']);
  r = await call(amaH, 'HA', { action: 'removeMember', orgId: 'oH', targetUid: 'HE' });
  assert.equal(r.s, 200, JSON.stringify(r));
  assert.ok(!teamsStore.cvH.has('HE')); assert.ok(teamsStore.cvH.has('HK'));
  assert.deepEqual(store.members.oH_HK.guardianUids, []);
  // ein späterer Sync nimmt den Entfernten nicht wieder auf
  const scpH = load('sync-conversation-permissions');
  await call(scpH, null, store.conversations.cvH, 'databases.guardian.collections.conversations.documents.cvH.update');
  assert.ok(!teamsStore.cvH.has('HE'));
  console.log('removeMember H-1 OK');

  // ── Release-Review 224, Paket 2 ────────────────────────────────────────────
  const ama2 = load('admin-member-action');
  store.organizations.oR = { $id: 'oR', adminUid: 'RAd', memberUids: ['RAd', 'RMo', 'RAu', 'RKi', 'RGu'] };
  const memR = (uid, role, extra = {}) => ({ $id: `oR_${uid}`, orgId: 'oR', uid, role, status: 'active', guardianUids: [], email: `${uid}@x`, ...extra });
  Object.assign(store.members, {
    oR_RAd: memR('RAd', 'admin'), oR_RMo: memR('RMo', 'moderator'), oR_RAu: memR('RAu', 'member'),
    oR_RKi: memR('RKi', 'child', { guardianUids: ['RGu'], email: '' }), oR_RGu: memR('RGu', 'member'),
  });
  store.users.RAu = { $id: 'RAu', email: 'RAu@x' };
  store.users.RKi = { $id: 'RKi', isChild: false };
  // Moderator macht Erwachsenen zum Kind → verboten; Admin darf, E-Mail fliegt raus
  r = await call(ama2, 'RMo', { action: 'updateRole', orgId: 'oR', targetUid: 'RAu', payload: { newRole: 'child' } });
  assert.equal(r.s, 403);
  assert.equal(store.members.oR_RAu.role, 'member');
  r = await call(ama2, 'RAd', { action: 'updateRole', orgId: 'oR', targetUid: 'RAu', payload: { newRole: 'child' } });
  assert.equal(r.s, 200, JSON.stringify(r));
  assert.equal(store.members.oR_RAu.email, '');
  // Nie Kind: eigene Kinder, Guardian eines Kindes der Org, Admin/Mod anderswo
  store.members.oR_RP1 = memR('RP1', 'member'); store.users.RP1 = { $id: 'RP1', verifiedChildUids: ['x'] };
  store.members.oR_RP2 = memR('RP2', 'member'); store.users.RP2 = { $id: 'RP2' };
  store.members.oOther_RP2 = { $id: 'oOther_RP2', orgId: 'oOther', uid: 'RP2', role: 'moderator', status: 'active' };
  for (const [uid, reason] of [['RP1', 'has_children'], ['RP2', 'is_supervisor'], ['RGu', 'is_guardian']]) {
    r = await call(ama2, 'RAd', { action: 'updateRole', orgId: 'oR', targetUid: uid, payload: { newRole: 'child' } });
    assert.equal(r.s, 400, uid); assert.equal(r.b.reason, reason, uid);
    assert.notEqual(store.members[`oR_${uid}`].role, 'child');
  }
  // Kind → Mitglied: Guardians werden entfernt
  r = await call(ama2, 'RMo', { action: 'updateRole', orgId: 'oR', targetUid: 'RKi', payload: { newRole: 'member' } });
  assert.equal(r.s, 200, JSON.stringify(r));
  assert.deepEqual(store.members.oR_RKi.guardianUids, []);
  console.log('updateRole Review 224 OK');

  // approveChild: nur Admin/Mod (Guardian nur ablehnen); nur ausstehende Kinder
  store.members.oR_RK2 = memR('RK2', 'child', { status: 'pending', guardianUids: ['RGu'], email: '' });
  r = await call(ama2, 'RGu', { action: 'approveChild', orgId: 'oR', targetUid: 'RK2' });
  assert.equal(r.s, 403);
  r = await call(ama2, 'RMo', { action: 'approveChild', orgId: 'oR', targetUid: 'RK2' });
  assert.equal(r.s, 200, JSON.stringify(r));
  assert.equal(store.members.oR_RK2.status, 'active');
  r = await call(ama2, 'RMo', { action: 'approveChild', orgId: 'oR', targetUid: 'RK2' });
  assert.equal(r.s, 400); // nicht mehr ausstehend
  console.log('approveChild Review 224 OK');

  // on-new-report: ACL = team(sup_<orgId>) + Melder
  assert.deepEqual([...store.reports.rp3.$permissions].sort(),
    ['read("team:sup_o9")', 'read("user:G9")', 'update("team:sup_o9")']);
  console.log('on-new-report sup-Team OK');

  // self-service/setHideEmail: E-Mail verschwindet aus allen eigenen Member-Docs und kommt zurück
  const ssH = load('self-service');
  store.users.RGu = { $id: 'RGu', email: 'RGu@x', displayName: 'G' };
  store.members.oZ_RGu = { $id: 'oZ_RGu', orgId: 'oZ', uid: 'RGu', role: 'member', status: 'active', email: 'RGu@x' };
  r = await call(ssH, 'RGu', { action: 'setHideEmail', hideEmail: true });
  assert.equal(r.s, 200, JSON.stringify(r));
  assert.equal(store.members.oR_RGu.email, ''); assert.equal(store.members.oZ_RGu.email, '');
  assert.equal(store.members.oR_RGu.hideEmail, true);
  r = await call(ssH, 'RGu', { action: 'setHideEmail', hideEmail: false });
  assert.equal(store.members.oR_RGu.email, 'RGu@x'); assert.equal(store.members.oR_RGu.hideEmail, false);
  console.log('setHideEmail Review 224 OK');

  // ── chess-action (Schach) ────────────────────────────────────────────────
  let chessJsAvailable = true;
  try { require.resolve('chess.js', { paths: [path.join(FN, 'chess-action')] }); } catch (_) { chessJsAvailable = false; }
  if (!chessJsAvailable) {
    console.log('chess-action ÜBERSPRUNGEN (cd functions/chess-action && npm install)');
  } else {
    const chess = load('chess-action');
    const oa = load('org-action');
    const memC = (uid, role, extra = {}) => ({ $id: `oc_${uid}`, orgId: 'oc', uid, role, status: 'active', displayName: `N-${uid}`, guardianUids: [], ...extra });
    store.organizations.oc = { $id: 'oc', adminUid: 'CAd', memberUids: ['CAd', 'CA', 'CB'] };
    Object.assign(store.members, { oc_CAd: memC('CAd', 'admin'), oc_CA: memC('CA', 'member'), oc_CB: memC('CB', 'child', { guardianUids: ['CAd'] }) });
    Object.assign(store.users, { CA: { $id: 'CA' }, CB: { $id: 'CB' } });
    Object.assign(store.conversations, {
      cc1: { $id: 'cc1', orgId: 'oc', participantUids: ['CA', 'CB'], status: 'approved', isGroup: false },
      ccp: { $id: 'ccp', orgId: 'oc', participantUids: ['CA', 'CAd'], status: 'pending', isGroup: false },
      ccg: { $id: 'ccg', orgId: 'oc', participantUids: ['CA', 'CB', 'CAd'], status: 'approved', isGroup: true },
    });
    store.chess_games = {};
    // Schach aus → keine Herausforderung
    assert.equal((await call(chess, 'CA', { action: 'challenge', convId: 'cc1' })).b.error, 'chess_disabled');
    // Nur der Admin schaltet Schach ein
    assert.equal((await call(oa, 'CA', { action: 'updateSettings', orgId: 'oc', chessEnabled: true })).s, 403);
    assert.equal((await call(oa, 'CAd', { action: 'updateSettings', orgId: 'oc', chessEnabled: 'ja' })).s, 400);
    assert.equal((await call(oa, 'CAd', { action: 'updateSettings', orgId: 'oc', chessEnabled: true })).s, 200);
    assert.equal(store.organizations.oc.chessEnabled, true);
    // Nur genehmigte 1:1-Chats, nur Teilnehmer
    assert.equal((await call(chess, 'CA', { action: 'challenge', convId: 'ccp' })).b.error, 'conversation_not_approved');
    assert.equal((await call(chess, 'CA', { action: 'challenge', convId: 'ccg' })).b.error, 'conversation_not_approved');
    assert.equal((await call(chess, 'CAd', { action: 'challenge', convId: 'cc1' })).s, 403);
    pushes.length = 0;
    r = await call(chess, 'CA', { action: 'challenge', convId: 'cc1', color: 'white' });
    assert.equal(r.s, 200, JSON.stringify(r));
    const g1 = r.b.game.$id;
    assert.equal(store.chess_games[g1].whiteUid, 'CA'); assert.equal(store.chess_games[g1].status, 'challenged');
    assert.deepEqual(store.chess_games[g1].$permissions, ['read("user:CA")', 'read("user:CB")']);
    const sys = Object.values(store.chat_messages).find((m) => m.chessGameId === g1);
    assert.equal(sys.systemEvent, 'chessChallenge'); assert.deepEqual(sys.$permissions, ['read("team:cc1")']);
    assert.equal(sys.systemSig?.length, 64, 'Schach-Hinweis signiert (Review 338)');
    assert.deepEqual(pushes[0].uids, ['CB']); assert.equal(pushes[0].data.type, 'chess');
    // Fremde sehen die Partie nicht einmal (404), Herausforderer kann nicht selbst annehmen
    assert.equal((await call(chess, 'CAd', { action: 'accept', gameId: g1 })).s, 404);
    assert.equal((await call(chess, 'CA', { action: 'accept', gameId: g1 })).s, 403);
    assert.equal((await call(chess, 'CA', { action: 'move', gameId: g1, from: 'e2', to: 'e4', expectedMoveCount: 0 })).b.error, 'not_active');
    assert.equal((await call(chess, 'CB', { action: 'accept', gameId: g1 })).s, 200);
    assert.equal(store.chess_games[g1].status, 'active');
    // Zugrecht, veralteter Stand, illegaler Zug
    const mv = (u, from, to, n, extra = {}) => call(chess, u, { action: 'move', gameId: g1, from, to, expectedMoveCount: n, ...extra });
    assert.equal((await mv('CB', 'e7', 'e5', 0)).b.error, 'not_your_turn');
    assert.equal((await mv('CA', 'e2', 'e4', 3)).b.error, 'stale');
    assert.equal((await mv('CA', 'e2', 'e5', 0)).b.error, 'illegal_move');
    assert.equal((await mv('CA', 'z9', 'e5', 0)).s, 400);
    // Narrenmatt: 1. f3 e5 2. g4 Dh4#
    assert.equal((await mv('CA', 'f2', 'f3', 0)).s, 200);
    assert.equal((await mv('CB', 'e7', 'e5', 1)).s, 200);
    assert.equal((await mv('CA', 'g2', 'g4', 2)).s, 200);
    r = await mv('CB', 'd8', 'h4', 3);
    assert.equal(r.s, 200, JSON.stringify(r));
    const fin = store.chess_games[g1];
    assert.equal(fin.status, 'finished'); assert.equal(fin.endReason, 'checkmate'); assert.equal(fin.winnerUid, 'CB');
    assert.deepEqual(JSON.parse(fin.movesJson), ['f3', 'e5', 'g4', 'Qh4#']);
    const res = Object.values(store.chat_messages).find((m) => m.chessGameId === g1 && m.systemEvent === 'chessResult');
    assert.equal(res.systemActorName, 'N-CB'); assert.equal(res.systemDetail, 'checkmate');
    assert.equal((await mv('CA', 'e2', 'e4', 4)).b.error, 'not_active');
    console.log('chess-action Herausforderung/Züge/Matt OK');

    // Remis per Angebot, Aufgeben, Ablehnen/Zurückziehen
    // Herausforderungs-Limit pro Tag (Review 254) für die folgenden Tests umgehen.
    const ageGames = () => { for (const g of Object.values(store.chess_games)) g.$createdAt = new Date(Date.now() - 2 * 86400000).toISOString(); };
    const newGame = async () => { ageGames(); const x = await call(chess, 'CA', { action: 'challenge', convId: 'cc1', color: 'black' }); await call(chess, 'CB', { action: 'accept', gameId: x.b.game.$id }); return x.b.game.$id; };
    const g2 = await newGame();
    assert.equal(store.chess_games[g2].whiteUid, 'CB'); assert.equal(store.chess_games[g2].turnUid, 'CB');
    assert.equal((await call(chess, 'CA', { action: 'respondDraw', gameId: g2, accept: true })).b.error, 'no_draw_offer');
    assert.equal((await call(chess, 'CA', { action: 'offerDraw', gameId: g2 })).s, 200);
    assert.equal((await call(chess, 'CA', { action: 'respondDraw', gameId: g2, accept: true })).b.error, 'no_draw_offer');
    assert.equal((await call(chess, 'CB', { action: 'respondDraw', gameId: g2, accept: true })).s, 200);
    assert.equal(store.chess_games[g2].endReason, 'agreement'); assert.equal(store.chess_games[g2].winnerUid, null);
    const g3 = await newGame();
    assert.equal((await call(chess, 'CA', { action: 'resign', gameId: g3 })).s, 200);
    assert.equal(store.chess_games[g3].winnerUid, 'CB');
    ageGames();
    const g4 = (await call(chess, 'CA', { action: 'challenge', convId: 'cc1' })).b.game.$id;
    assert.equal((await call(chess, 'CB', { action: 'cancel', gameId: g4 })).s, 403);
    assert.equal((await call(chess, 'CB', { action: 'decline', gameId: g4 })).s, 200);
    assert.equal(store.chess_games[g4].status, 'declined');
    // Abgelaufene Herausforderung
    ageGames();
    const g5 = (await call(chess, 'CA', { action: 'challenge', convId: 'cc1' })).b.game.$id;
    store.chess_games[g5].createdAt = new Date(Date.now() - 8 * 86400000).toISOString();
    assert.equal((await call(chess, 'CB', { action: 'accept', gameId: g5 })).s, 410);
    // Eingefroren: Chat archiviert → kein Zug, Aufgeben geht
    const g6 = await newGame();
    store.conversations.cc1.status = 'archived';
    assert.equal((await call(chess, 'CB', { action: 'move', gameId: g6, from: 'e2', to: 'e4', expectedMoveCount: 0 })).b.error, 'not_playable');
    assert.equal((await call(chess, 'CB', { action: 'resign', gameId: g6 })).s, 200);
    store.conversations.cc1.status = 'approved';
    // Schach ausgeschaltet → eingefroren
    const g7 = await newGame();
    store.organizations.oc.chessEnabled = false;
    assert.equal((await call(chess, 'CB', { action: 'move', gameId: g7, from: 'e2', to: 'e4', expectedMoveCount: 0 })).b.error, 'chess_disabled');
    store.organizations.oc.chessEnabled = true;
    // Push-Intervall: never → nichts, hourly → nur der erste Zug
    store.users.CA.notificationSettingsJson = JSON.stringify({ chessMovesInterval: 'hourly' });
    store.chess_games[g7].alertStateJson = '{}'; // Annahme-Push zählt sonst schon als „diese Stunde“
    pushes.length = 0;
    await call(chess, 'CB', { action: 'move', gameId: g7, from: 'e2', to: 'e4', expectedMoveCount: 0 });
    await call(chess, 'CA', { action: 'move', gameId: g7, from: 'e7', to: 'e5', expectedMoveCount: 1 });
    await call(chess, 'CB', { action: 'move', gameId: g7, from: 'g1', to: 'f3', expectedMoveCount: 2 });
    assert.equal(pushes.filter((p) => p.uids.includes('CA')).length, 1);
    store.users.CB.notificationSettingsJson = JSON.stringify({ chessMovesInterval: 'never' });
    pushes.length = 0;
    await call(chess, 'CA', { action: 'move', gameId: g7, from: 'b8', to: 'c6', expectedMoveCount: 3 });
    assert.equal(pushes.length, 0);
    console.log('chess-action Remis/Aufgabe/Verfall/Einfrieren/Push OK');

    // Review 254: Herausfordern/Zurückziehen-Schleife begrenzt, abgelaufene zählen nicht
    ageGames();
    for (let i = 0; i < 5; i++) {
      const x = await call(chess, 'CA', { action: 'challenge', convId: 'cc1' });
      assert.equal(x.s, 200, JSON.stringify(x));
      assert.equal((await call(chess, 'CA', { action: 'cancel', gameId: x.b.game.$id })).s, 200);
    }
    assert.equal((await call(chess, 'CA', { action: 'challenge', convId: 'cc1' })).b.error, 'too_many_challenges');
    // Review 338: Limit je Spieler, nicht je Chat — ein zweiter Chat hilft nicht
    store.members.oc_CC = memC('CC', 'member'); store.users.CC = { $id: 'CC' };
    store.conversations.cc2 = { $id: 'cc2', orgId: 'oc', participantUids: ['CA', 'CC'], status: 'approved', isGroup: false };
    assert.equal((await call(chess, 'CA', { action: 'challenge', convId: 'cc2' })).b.error, 'too_many_challenges');
    assert.equal((await call(chess, 'CC', { action: 'challenge', convId: 'cc2' })).s, 200, 'Gegner hat eigenes Limit');
    for (const [id, g] of Object.entries(store.chess_games)) if (g.convId === 'cc2') delete store.chess_games[id];
    delete store.conversations.cc2; delete store.members.oc_CC; delete store.users.CC;
    ageGames();
    for (const g of Object.values(store.chess_games)) if (g.status === 'active') g.status = 'finished';
    for (let i = 0; i < 20; i++) {
      store.chess_games[`old${i}`] = { $id: `old${i}`, convId: 'cc1', orgId: 'oc', status: 'challenged', challengerUid: 'CB',
        whiteUid: 'CA', blackUid: 'CB', createdAt: new Date(Date.now() - 9 * 86400000).toISOString(),
        $createdAt: new Date(Date.now() - 9 * 86400000).toISOString() };
    }
    assert.equal((await call(chess, 'CA', { action: 'challenge', convId: 'cc1' })).s, 200);
    // Entfernter Spieler: kein Aufgeben/Zurückziehen mehr
    const g8 = await newGame();
    const caMember = Object.values(store.members).find((m) => m.uid === 'CA' && m.orgId === 'oc');
    caMember.status = 'removed';
    assert.equal((await call(chess, 'CA', { action: 'resign', gameId: g8 })).s, 403);
    caMember.status = 'active';
    console.log('chess-action Limit/Entfernte Review 254 OK');

    // self-service/setChessPrefs: Whitelist
    const ssC = load('self-service');
    assert.equal((await call(ssC, 'CA', { action: 'setChessPrefs', prefs: { boardTheme: 'green', showCoordinates: true, evil: 'x' } })).s, 200);
    assert.deepEqual(JSON.parse(store.users.CA.chessPrefsJson), { boardTheme: 'green', showCoordinates: true });
    assert.equal((await call(ssC, 'CA', { action: 'setChessPrefs', prefs: { boardTheme: '<script>' } })).s, 400);
    assert.equal((await call(ssC, 'CA', { action: 'setChessPrefs', prefs: { showLegalMoves: 'yes' } })).s, 400);
    console.log('setChessPrefs OK');
  }

  // ── Release-Review 254 ────────────────────────────────────────────────────
  {
    // Standardname ohne E-Mail
    const ss254 = load('self-service');
    const origGet = Users.prototype.get;
    Users.prototype.get = async (id) => ({ email: `${id}@x.de`, name: '', emailVerification: true });
    let r = await call(ss254, 'NN1', { action: 'ensureUserDoc' });
    assert.equal(r.b.user.displayName, 'nn1'); // E-Mail wird kleingeschrieben
    Users.prototype.get = origGet;
    // Benachrichtigungen: alte Apps löschen unbekannte Schlüssel nicht
    store.users.NN1.notificationSettingsJson = JSON.stringify({ chessMovesInterval: 'never', a: true });
    assert.equal((await call(ss254, 'NN1', { action: 'setNotificationSettings', settings: { a: false } })).s, 200);
    assert.deepEqual(JSON.parse(store.users.NN1.notificationSettingsJson), { chessMovesInterval: 'never', a: false });

    // on-claim-confirmed: Kind-E-Mail aus allen Member-Docs, auch Orgs außerhalb membershipsJson
    const occ254 = load('on-claim-confirmed');
    store.users.EP = { $id: 'EP', displayName: 'Eltern' };
    store.users.EK = { $id: 'EK', displayName: 'Kind', membershipsJson: JSON.stringify([{ orgId: 'e1', role: 'member' }]) };
    store.members.e1_EK = { $id: 'e1_EK', orgId: 'e1', uid: 'EK', role: 'member', status: 'active', email: 'k@x.de' };
    store.members.e2_EK = { $id: 'e2_EK', orgId: 'e2', uid: 'EK', role: 'member', status: 'active', email: 'k@x.de' };
    store.claim_requests.ek1 = { $id: 'ek1', fromUid: 'EP', toUid: 'EK', status: 'confirmed',
      $permissions: ['read("user:EP")', 'delete("user:EP")', 'read("user:EK")'] };
    await call(occ254, null, { ...store.claim_requests.ek1 });
    for (const id of ['e1_EK', 'e2_EK']) {
      assert.equal(store.members[id].role, 'child'); assert.equal(store.members[id].email, '');
    }

    // on-new-message: Systemnachrichten vom Client prüfen
    process.env.APPWRITE_API_KEY ??= 'mock-api-key'; // Schlüssel der Signaturen (system-sig.js)
    const onm254 = load('on-new-message');
    store.conversations.sg1 = { $id: 'sg1', orgId: 'o9', isGroup: true, status: 'approved', participantUids: ['A', 'F'] };
    store.members.o9_A = { $id: 'o9_A', orgId: 'o9', uid: 'A', role: 'admin', status: 'active', displayName: 'Anna' };
    store.members.o9_F = { $id: 'o9_F', orgId: 'o9', uid: 'F', role: 'member', status: 'active', displayName: 'Fritz' };
    const cperms = ['read("team:sg1")', 'read("user:A")', 'update("user:A")', 'delete("user:A")'];
    const sysMsg = (id, extra) => ({ $id: id, convId: 'sg1', type: 'system', senderUid: 'system', text: '',
      systemEvent: 'memberAdded', systemActorName: 'Anna', systemTargetName: 'Fritz', $permissions: cperms, ...extra });
    for (const [id, extra] of [['sm1', {}], ['sm2', { systemEvent: 'chessResult' }], ['sm3', { systemTargetName: 'Treffen am Bahnhof?' }],
      ['sm4', { text: 'hallo' }], ['sm5', { type: 'text' }], ['sm6', { systemActorName: 'Fritz' }], ['sm7', { $permissions: ['read("team:sg1")'], systemEvent: 'chessResult' }]]) {
      store.chat_messages[id] = sysMsg(id, extra);
      await call(onm254, null, { ...store.chat_messages[id] }, 'x.create');
    }
    assert.ok(store.chat_messages.sm1, 'gültiger Gruppen-Hinweis bleibt');
    for (const id of ['sm2', 'sm3', 'sm4', 'sm5', 'sm6']) assert.ok(!store.chat_messages[id], `${id} gelöscht`);
    // Review 338: ohne user:-Eintrag nur mit Server-Signatur (Client kann sich selbst weglassen)
    assert.ok(!store.chat_messages.sm7, 'unsignierter „Server-Hinweis“ gelöscht');
    const { systemMessageSignature } = require(path.join(FN, 'on-new-message', 'src', 'system-sig.js'));
    assert.equal(store.chat_messages.sm1.systemSig, systemMessageSignature('sm1', store.chat_messages.sm1), 'geprüfter Hinweis signiert');
    const srv = sysMsg('sm8', { $permissions: ['read("team:sg1")'], systemEvent: 'chessResult', systemActorName: 'Fritz', chessGameId: 'g1' });
    srv.systemSig = systemMessageSignature('sm8', srv);
    store.chat_messages.sm8 = srv;
    await call(onm254, null, { ...srv }, 'x.create');
    assert.ok(store.chat_messages.sm8, 'signierter Server-Hinweis bleibt');
    // Nachträglich umgeschrieben (Autor hat update-Recht) → gelöscht
    Object.assign(store.chat_messages.sm1, { systemTargetName: 'Treffen am Bahnhof?' });
    await call(onm254, null, { ...store.chat_messages.sm1 }, 'x.update');
    assert.ok(!store.chat_messages.sm1, 'umgeschriebener Gruppen-Hinweis gelöscht');
    // Normale Nachricht nachträglich zur Systemnachricht gemacht → gelöscht
    store.chat_messages.sm9 = sysMsg('sm9', { type: 'system', systemEvent: 'chessResult' });
    await call(onm254, null, { ...store.chat_messages.sm9 }, 'x.update');
    assert.ok(!store.chat_messages.sm9);
    // Server-Änderung an altem, unsigniertem Server-Hinweis (Reaktion) → bleibt
    store.chat_messages.sm10 = sysMsg('sm10', { $permissions: ['read("team:sg1")'], systemEvent: 'chessResult', reactionsJson: '{"A":"👍"}' });
    await call(onm254, null, { ...store.chat_messages.sm10 }, 'x.update');
    assert.ok(store.chat_messages.sm10);
    // Gültiger, signierter Hinweis mit Reaktion → bleibt; Updates normaler Nachrichten → keine Pushes
    const pushesBefore = pushes.length;
    store.chat_messages.sm11 = { $id: 'sm11', convId: 'sg1', senderUid: 'A', senderName: 'Anna', text: 'hi', type: 'user', $permissions: cperms };
    await call(onm254, null, { ...store.chat_messages.sm11 }, 'x.update');
    assert.equal(pushes.length, pushesBefore, 'Bearbeiten löst keine Pushes aus');
    await call(onm254, null, { ...store.chat_messages.sm8, reactionsJson: '{"A":"👍"}' }, 'x.update');
    assert.ok(store.chat_messages.sm8);

    // Review 338: Keyword-Alarm auch nach dem Bearbeiten — einmal je Text
    store.organizations.o9 = { $id: 'o9', keywords: ['bombe'] };
    const fperms = ['read("team:sg1")', 'read("user:F")', 'update("user:F")', 'delete("user:F")'];
    const kwPushes = () => pushes.filter((p) => p.data?.keyword === 'bombe');
    store.chat_messages.kw1 = { $id: 'kw1', convId: 'sg1', senderUid: 'F', senderName: 'Fritz', text: 'hallo', type: 'user', $permissions: fperms };
    await call(onm254, null, { ...store.chat_messages.kw1 }, 'x.create');
    assert.equal(kwPushes().length, 0);
    store.chat_messages.kw1.text = 'eine Bombe'; store.chat_messages.kw1.editedAt = new Date().toISOString();
    await call(onm254, null, { ...store.chat_messages.kw1 }, 'x.update');
    assert.equal(kwPushes().length, 1, 'bearbeitete Nachricht mit Keyword alarmiert');
    assert.equal(kwPushes()[0].tag, 'keyword_kw1', 'Alarm wird nicht vom nächsten Chat-Push ersetzt');
    assert.ok(kwPushes()[0].uids.includes('A') && !kwPushes()[0].uids.includes('F'), 'Aufsicht ohne Absender');
    assert.equal(store.chat_messages.kw1.keywordSig?.length, 64);
    // Reaktion bzw. Signatur-Update → kein zweiter Alarm
    await call(onm254, null, { ...store.chat_messages.kw1, reactionsJson: '{"A":"👍"}' }, 'x.update');
    assert.equal(kwPushes().length, 1, 'kein zweiter Alarm für denselben Text');
    // Client setzt eine falsche keywordSig → trotzdem Alarm
    store.chat_messages.kw1.text = 'noch eine Bombe'; store.chat_messages.kw1.keywordSig = 'x'.repeat(64);
    await call(onm254, null, { ...store.chat_messages.kw1 }, 'x.update');
    assert.equal(kwPushes().length, 2);
    // Neu angelegt mit Keyword: Alarm + Signatur, danach Reaktion ohne Alarm
    store.chat_messages.kw2 = { $id: 'kw2', convId: 'sg1', senderUid: 'F', senderName: 'Fritz', text: 'Bombe!', type: 'user', $permissions: fperms };
    await call(onm254, null, { ...store.chat_messages.kw2 }, 'x.create');
    assert.equal(kwPushes().length, 3);
    await call(onm254, null, { ...store.chat_messages.kw2, reactionsJson: '{"A":"👍"}' }, 'x.update');
    assert.equal(kwPushes().length, 3);
    // Fremde ACL (Absender nicht Autor) → keine Prüfung
    store.chat_messages.kw3 = { $id: 'kw3', convId: 'sg1', senderUid: 'A', text: 'Bombe', type: 'user', editedAt: 'x', $permissions: fperms };
    await call(onm254, null, { ...store.chat_messages.kw3 }, 'x.update');
    assert.equal(kwPushes().length, 3);
    // Alte, nie bearbeitete Nachricht mit Keyword: Reaktion alarmiert nicht
    store.chat_messages.kw4 = { $id: 'kw4', convId: 'sg1', senderUid: 'F', text: 'Bombe', type: 'user', reactionsJson: '{"A":"👍"}', $permissions: fperms };
    await call(onm254, null, { ...store.chat_messages.kw3 }, 'x.update');
    assert.equal(kwPushes().length, 3);
    console.log('on-new-message Keyword nach Bearbeiten (Review 338) OK');

    // sync-supervisor-team: Wiederbeitritt → zurück in bestehende Chat-Teams
    const sst254 = load('sync-supervisor-team');
    store.organizations.rj = { $id: 'rj', memberUids: [] };
    store.conversations.rj1 = { $id: 'rj1', orgId: 'rj', status: 'approved', participantUids: ['RJ', 'RX'], guardianUids: [] };
    store.conversations.rj2 = { $id: 'rj2', orgId: 'rj', status: 'pending', participantUids: ['RJ', 'RY'], guardianUids: [] };
    store.conversations.rj3 = { $id: 'rj3', orgId: 'rj', status: 'pending', participantUids: ['RZ', 'RW'], guardianUids: ['RJ'] };
    teamsStore.rj1 = new Set(['RX']); teamsStore.rj2 = new Set(['RY']); teamsStore.rj3 = new Set([]);
    store.members.rj_RJ = { $id: 'rj_RJ', orgId: 'rj', uid: 'RJ', role: 'member', status: 'active', guardianUids: [] };
    await call(sst254, null, { ...store.members.rj_RJ }, 'databases.guardian.collections.members.documents.rj_RJ.create');
    assert.ok(teamsStore.rj1.has('RJ'), 'genehmigter Chat');
    assert.ok(!teamsStore.rj2.has('RJ'), 'ausstehender Chat: Teilnehmer nicht ins Team');
    assert.ok(teamsStore.rj3.has('RJ'), 'Guardian auch bei ausstehendem Chat');
    // Review 338: Kinder starten als pending und werden per Update aktiv → approveChild nimmt sie zurück
    teamsStore.rj1.delete('RJ'); teamsStore.rj3.delete('RJ'); teamsStore.org_rj ??= new Set();
    store.members.rj_RA = { $id: 'rj_RA', orgId: 'rj', uid: 'RA', role: 'admin', status: 'active' };
    store.members.rj_RJ = { ...store.members.rj_RJ, role: 'child', status: 'pending', guardianUids: ['RA'] };
    await call(sst254, null, { ...store.members.rj_RJ }, 'databases.guardian.collections.members.documents.rj_RJ.update');
    assert.ok(!teamsStore.rj1.has('RJ'), 'pending: noch nicht im Chat-Team');
    r = await call(load('admin-member-action'), 'RA', { action: 'approveChild', orgId: 'rj', targetUid: 'RJ' });
    assert.equal(r.s, 200, JSON.stringify(r));
    assert.ok(teamsStore.rj1.has('RJ'), 'nach approveChild zurück im genehmigten Chat');
    assert.ok(!teamsStore.rj2.has('RJ'), 'ausstehender Chat weiter ohne Teilnehmer');
    assert.ok(teamsStore.rj3.has('RJ'), 'Guardian-Chat zurück');
    console.log('Release-Review 254 (Name, Einstellungen, Claim-E-Mail, Systemnachrichten, Wiederbeitritt) OK');
  }

  // Globale Benachrichtigungs-Schalter (notificationSettingsJson) wirken serverseitig
  {
    const fs = require('fs');
    // Kopien aus _shared (fcm, web-push, notification-settings, system-sig) müssen gleich sein
    const read = (...p) => fs.readFileSync(path.join(FN, ...p), 'utf8').replace(/\r\n/g, '\n');
    const functionIds = fs.readdirSync(FN).filter((fn) => fn !== '_shared' && fs.existsSync(path.join(FN, fn, 'src')));
    for (const file of fs.readdirSync(path.join(FN, '_shared'))) {
      const users = functionIds.filter((fn) => fs.existsSync(path.join(FN, fn, 'src', file)));
      assert.ok(users.length > 0, `_shared/${file} wird nicht benutzt`);
      for (const fn of users) assert.ok(read(fn, 'src', file) === read('_shared', file), `${fn}/src/${file} weicht von _shared ab`);
    }
    // fcm.js lädt web-push.js; beide Pakete müssen in der package.json stehen
    for (const fn of functionIds.filter((f) => fs.existsSync(path.join(FN, f, 'src', 'fcm.js')))) {
      assert.ok(fs.existsSync(path.join(FN, fn, 'src', 'web-push.js')), `${fn}: web-push.js fehlt`);
      // 4.x zieht Pakete für Node ≥ 20 nach, die Functions laufen auf Node 16
      assert.equal(JSON.parse(read(fn, 'package.json')).dependencies['web-push'], '3.6.7', `${fn}: web-push-Version`);
    }

    const settings = (uid, s) => { store.users[uid] = { $id: uid, displayName: uid, email: `${uid}@x.de`, fcmToken: `t-${uid}`, notificationSettingsJson: typeof s === 'string' ? s : s && JSON.stringify(s) }; };
    const notified = () => pushes.flatMap((p) => p.uids).sort();

    // Neue Nachrichten: [global, Org-Intervall, erwartet]
    const cases = {
      nsDefault: [undefined, 'always', true],
      nsBroken: ['{kaputt', 'always', true],
      nsNever: [{ newMessagesInterval: 'never' }, 'always', false], // der gemeldete Fehler
      nsLegacyOff: [{ newMessages: false }, 'always', false],
      nsOrgNever: [{ newMessagesInterval: 'always' }, 'never', false],
      nsHourly: [{ newMessagesInterval: 'hourly' }, 'always', true],
      nsOrgWins: [{ newMessagesInterval: 'never' }, 'hourly', true],
    };
    const uids = Object.keys(cases);
    store.organizations.ns = { $id: 'ns', name: 'NS' };
    for (const [uid, [global, own]] of Object.entries(cases)) {
      settings(uid, global);
      store.members[`ns_${uid}`] = { $id: `ns_${uid}`, orgId: 'ns', uid, role: 'member', status: 'active', messageAlertInterval: own };
    }
    settings('nsSender');
    store.members.ns_nsSender = { $id: 'ns_nsSender', orgId: 'ns', uid: 'nsSender', role: 'member', status: 'active' };
    store.conversations.nsc = { $id: 'nsc', orgId: 'ns', status: 'approved', isGroup: true, name: 'G', participantUids: ['nsSender', ...uids] };
    const send = async (id) => {
      pushes.length = 0;
      store.chat_messages[id] = { $id: id, convId: 'nsc', senderUid: 'nsSender', text: 'hi', type: 'user',
        $permissions: ['read("team:nsc")', 'read("user:nsSender")', 'update("user:nsSender")', 'delete("user:nsSender")'] };
      await call(load('on-new-message'), null, { ...store.chat_messages[id] }, 'x.create');
    };
    await send('nsm1');
    assert.deepEqual(notified(), uids.filter((u) => cases[u][2]).sort());
    // Zweite Nachricht: stündlich (global wie Org) ist in der Abkühlzeit
    await send('nsm2');
    assert.deepEqual(notified(), ['nsBroken', 'nsDefault']);

    // Chat-Anfragen: Angefragter, Aufsicht und Guardian je nach Schalter
    settings('nsOff', { chatRequests: false, memberInvites: false });
    settings('nsOn', { chatRequests: true, memberInvites: true });
    const request = async (extra) => {
      pushes.length = 0;
      await call(load('on-new-conversation-request'), null, { $id: 'nsr', orgId: 'ns', status: 'pending', requestedBy: 'nsSender', ...extra });
    };
    await request({ participantUids: ['nsSender', 'nsOff'], canApproveUids: ['nsOn'], guardianUids: ['nsDefault', 'nsUnbekannt'] });
    assert.deepEqual(notified(), ['nsDefault', 'nsOn', 'nsUnbekannt'], 'unlesbares users-Doc zählt als an');
    await request({ participantUids: ['nsSender', 'nsOff'], canApproveUids: [], guardianUids: [] });
    assert.deepEqual(notified(), []);

    // Einladungen: Eltern-Zustimmung, Guardian-Hinweis, Ergebnis an den Einladenden
    pushes.length = 0;
    await call(load('on-child-org-invite'), null, { $id: 'nsi', parentUids: ['nsOff', 'nsOn'], childName: 'K', orgName: 'NS' });
    assert.deepEqual(notified(), ['nsOn']);
    pushes.length = 0;
    await call(load('on-new-invitation'), null, { $id: 'nsj', email: 'nsOn@x.de', role: 'child', orgName: 'NS', guardianUids: ['nsOff', 'nsOn'] });
    assert.deepEqual(notified(), ['nsOn']);
    for (const [inviter, want] of [['nsOff', []], ['nsOn', ['nsOn']]]) {
      pushes.length = 0;
      const c = { $id: `nsv_${inviter}`, childUid: 'K9', orgId: 'ns', invitedByUid: inviter, parentUids: ['P9'], proposedGuardianUids: ['P9'], status: 'vetoed',
        $permissions: [`read("user:${inviter}")`, `delete("user:${inviter}")`, 'read("user:P9")', 'update("user:P9")'] };
      c.sig = require('node:crypto').createHmac('sha256', process.env.CONSENT_SIGNING_KEY || process.env.APPWRITE_API_KEY || '')
        .update(JSON.stringify([c.childUid, c.orgId, c.invitedByUid, c.proposedGuardianUids, c.parentUids, null])).digest('hex');
      store.org_invite_consents[c.$id] = c;
      await call(load('on-parent-consent'), null, { ...c });
      assert.deepEqual(notified(), want, `Veto an ${inviter}`);
    }
    console.log('Globale Benachrichtigungs-Schalter OK');
  }

  await webPushTests();

  tablesDbGuard();
  await sdkContract();
})().catch((e) => { console.error('FAIL', e); process.exit(1); });

// Functions, die schon auf TablesDB umgestellt sind (Fahrplan Schritt 4,
// docs/ops/functions-tablesdb.md). Mit jeder Welle ergänzen. Der Wächter schlägt fehl,
// wenn eine davon wieder die alte Databases-Schnittstelle nutzt (z. B. durch einen Merge).
const TABLESDB_FUNCTIONS = [
  // Welle 1
  'cleanup-expired-announcements', 'cleanup-expired-polls', 'cleanup-old-messages', 'send-scheduled-messages', 'get-child-summary',
  // Welle 2
  'on-child-org-invite', 'on-new-invitation', 'on-poll-vote', 'on-org-admin-transferred', 'on-claim-request',
  'on-new-conversation-request', 'on-new-announcement', 'on-new-report', 'on-claim-confirmed', 'on-parent-consent',
  // Welle 3
  'set-reaction', 'revoke-connection', 'moderate-message', 'mark-as-read', 'org-action', 'process-my-invitations',
  'conversation-action', 'chess-action', 'self-service',
  // Welle 4
  'on-new-message', 'sync-conversation-permissions', 'sync-supervisor-team', 'sync-media-acl', 'on-member-guardians-changed',
  // Welle 5
  'admin-member-action', 'delete-account',
];

// Web Push (docs/features/web-push.md): An-/Abmelden, Versand, Kontolöschung.
// `web-push`, `google-auth-library` und die FCM-Verbindung sind ersetzt.
async function webPushTests() {
  const crypto = require('crypto');
  const https = require('https');
  const { EventEmitter } = require('events');
  const ss = load('self-service');
  const browser = (endpoint) => {
    const ecdh = crypto.createECDH('prime256v1'); ecdh.generateKeys();
    return { endpoint, keys: { p256dh: ecdh.getPublicKey().toString('base64url'), auth: crypto.randomBytes(16).toString('base64url') } };
  };
  const rows = () => Object.values(store.push_subscriptions ?? {});
  const add = (uid, subscription, vapidKey = 'pub') => call(ss, uid, { action: 'addWebPush', subscription, vapidKey });
  const APPLE = 'https://web.push.apple.com/';
  store.push_subscriptions = {};

  // Schlüssel fehlt auf dem Server bzw. passt nicht → ablehnen
  delete process.env.VAPID_PUBLIC_KEY; delete process.env.VAPID_PRIVATE_KEY;
  assert.equal((await add('W1', browser(`${APPLE}a`), undefined)).s, 409);
  process.env.VAPID_PUBLIC_KEY = 'pub';
  assert.equal((await add('W1', browser(`${APPLE}a`), 'alt')).s, 409);

  // Nur echte Push-Dienste, gültige Schlüssel
  for (const endpoint of ['http://web.push.apple.com/a', 'https://evil.example/a', 'https://web.push.apple.com.evil.example/a',
    'https://evilpush.apple.com/a', 'https://localhost/a', 'https://169.254.169.254/latest', 'https://fcm.googleapis.com:8443/a',
    'https://user:pw@fcm.googleapis.com/a', 'https://notify.windows.com.evil.example/', `${APPLE}${'x'.repeat(1100)}`, 'kein url', '', null, 5, {}]) {
    assert.equal((await add('W1', browser(endpoint))).s, 400, String(endpoint));
  }
  const ok = browser(`${APPLE}a`);
  for (const keys of [undefined, {}, { ...ok.keys, auth: 'AAAA' }, { ...ok.keys, p256dh: ok.keys.auth }, { ...ok.keys, p256dh: Buffer.alloc(65, 4).toString('base64url') }]) {
    assert.equal((await add('W1', { endpoint: ok.endpoint, keys })).s, 400);
  }
  for (const s of [undefined, null, 'x', 5]) assert.equal((await add('W1', s)).s, 400);
  assert.equal(rows().length, 0);

  // Anmelden, wiederholt anmelden, Browser wechselt das Konto
  for (const e of [`${APPLE}a`, 'https://fcm.googleapis.com/fcm/send/x', 'https://updates.push.services.mozilla.com/wpush/v2/x', 'https://wns2-db5p.notify.windows.com/w/?token=x']) {
    assert.equal((await add('W1', browser(e))).s, 200, e);
  }
  assert.equal((await add('W1', ok)).s, 200);
  assert.equal(rows().length, 4, 'gleicher Browser → keine zweite Zeile');
  assert.ok(rows().every((r) => r.$permissions.length === 0 && r.$id.length === 36));
  assert.equal((await add('W2', ok)).s, 200);
  assert.deepEqual(rows().filter((r) => r.endpoint === ok.endpoint).map((r) => r.uid), ['W2']);
  // Abmelden: nur eigene, unbekannte sind kein Fehler
  assert.equal((await call(ss, 'W1', { action: 'removeWebPush', endpoint: ok.endpoint })).s, 200);
  assert.equal(rows().length, 4, 'fremdes Abo bleibt');
  assert.equal((await call(ss, 'W2', { action: 'removeWebPush', endpoint: ok.endpoint })).s, 200);
  assert.equal((await call(ss, 'W2', { action: 'removeWebPush', endpoint: ok.endpoint })).s, 200);
  assert.equal((await call(ss, 'W2', { action: 'removeWebPush' })).s, 400);

  // „Auf allen Geräten abmelden“: alle eigenen Einträge, keine fremden
  for (const [uid, n] of [['W5', 1], ['W5', 2], ['W6', 3]]) {
    assert.equal((await add(uid, browser(`${APPLE}all-${n}`))).s, 200);
  }
  const pushUids = () => rows().map((r) => r.uid);
  assert.equal(pushUids().filter((u) => u === 'W5').length, 2);
  assert.equal((await call(ss, 'W5', { action: 'removeWebPush', all: true })).s, 200);
  assert.equal(pushUids().filter((u) => u === 'W5').length, 0);
  assert.equal(pushUids().filter((u) => u === 'W6').length, 1, 'fremde Geräte bleiben angemeldet');
  assert.equal((await call(ss, 'W6', { action: 'removeWebPush', all: true })).s, 200);
  assert.equal(rows().length, 3);
  // Höchstens 10 Geräte: das am längsten unbenutzte fällt weg
  for (let i = 0; i < 10; i++) {
    await add('W3', browser(`${APPLE}w3-${i}`));
    rows().find((r) => r.endpoint.endsWith(`w3-${i}`)).lastSeenAt = new Date(2026, 0, i === 4 ? 1 : i + 2).toISOString();
  }
  await add('W3', browser(`${APPLE}w3-neu`));
  const w3 = rows().filter((r) => r.uid === 'W3').map((r) => r.endpoint);
  assert.equal(w3.length, 10); assert.ok(!w3.includes(`${APPLE}w3-4`) && w3.includes(`${APPLE}w3-neu`));

  // ── Versand über das echte sendToUsers ──
  const sent = []; const fcmSent = []; const errors = [];
  let answer = () => ({ statusCode: 201 });
  const prevLoad = Module._load;
  Module._load = function (req, ...rest) {
    if (req === 'web-push') return { sendNotification: async (s, payload, options) => {
      sent.push({ s, payload: JSON.parse(payload), options });
      const r = answer(s); if (r.statusCode >= 300) throw Object.assign(new Error('x'), r); return r; } };
    if (req === 'google-auth-library') return { GoogleAuth: class { async getAccessToken() { return 'at'; } } };
    return prevLoad.call(this, req, ...rest);
  };
  const realRequest = https.request;
  https.request = (_o, cb) => {
    const rq = new EventEmitter();
    rq.write = (p) => fcmSent.push(JSON.parse(p).message);
    rq.end = () => { const rs = new EventEmitter(); rs.statusCode = 200; cb(rs); rs.emit('data', '{}'); rs.emit('end'); };
    return rq;
  };
  try {
    process.env.FCM_SERVICE_ACCOUNT_B64 = Buffer.from('{}').toString('base64'); process.env.FCM_PROJECT_ID = 'p';
    const { sendToUsers } = require(path.join(FN, 'on-new-message', 'src', 'fcm.js'));
    const { targetPath, buildPayload } = require(path.join(FN, 'on-new-message', 'src', 'web-push.js'));
    const db = new TablesDB();
    const push = async (uids, data = {}, opts) => { sent.length = 0; fcmSent.length = 0; errors.length = 0; return sendToUsers(db, uids, 'T', 'B', data, () => {}, (m) => errors.push(m), opts); };
    store.push_subscriptions = {};
    store.users.V1 = { $id: 'V1', fcmToken: 'tok1' }; store.users.V2 = { $id: 'V2' }; store.users.V3 = { $id: 'V3' };
    await add('V1', browser(`${APPLE}v1`)); await add('V2', browser(`${APPLE}v2a`)); await add('V2', browser(`${APPLE}v2b`));

    // Ohne privaten Schlüssel: nur Android, kein Fehler
    assert.deepEqual([...await push(['V1', 'V2'])], ['V1']);
    assert.equal(sent.length, 0); assert.equal(fcmSent.length, 1); assert.deepEqual(errors, []);
    process.env.VAPID_PRIVATE_KEY = 'priv';

    // Alle Geräte aller Nutzer, ohne Gerät nicht „erreicht“
    let reached = await push(['V1', 'V2', 'V3'], { convId: 'c1', chatTitle: 'x' }, { tag: 'c1' });
    assert.deepEqual([...reached].sort(), ['V1', 'V2']);
    assert.equal(sent.length, 3); assert.equal(fcmSent.length, 1);
    assert.deepEqual(fcmSent[0].android.notification, { channel_id: 'guardian_messages', tag: 'c1' });
    const { payload, options, s } = sent[0];
    assert.equal(payload.web_push, 8030);
    assert.equal(payload.notification.navigate, 'https://app.guardian-com.de/?open=%2Fchat%2Fc1');
    assert.equal(payload.notification.tag, 'c1'); assert.equal(payload.notification.data.path, '/chat/c1');
    assert.ok(s.keys.p256dh && s.keys.auth); assert.match(options.topic, /^[A-Za-z0-9_-]{32}$/);
    assert.equal(options.vapidDetails.subject, 'https://app.guardian-com.de'); assert.ok(options.timeout > 0);
    // Ohne Tag: Android-Nutzlast wie bisher, kein Topic
    await push(['V1']);
    assert.deepEqual(fcmSent[0].android.notification, { channel_id: 'guardian_messages' });
    assert.ok(!('topic' in sent[0].options) && !('tag' in sent[0].payload.notification));

    // Abgelaufen (404/410) → Zeile weg; andere Fehler → Zeile bleibt, Endpunkt nie im Log
    answer = (x) => ({ statusCode: x.endpoint.endsWith('v2a') ? 410 : x.endpoint.endsWith('v2b') ? 500 : 201 });
    reached = await push(['V1', 'V2']);
    assert.deepEqual([...reached], ['V1']);
    assert.deepEqual(rows().map((r) => r.endpoint).sort(), [`${APPLE}v1`, `${APPLE}v2b`]);
    assert.equal(errors.length, 1); assert.ok(!errors[0].includes('apple.com'));
    // Datenbankfehler (z. B. Tabelle fehlt noch) stört Android nicht
    const broken = Object.create(db); broken.listRows = async () => { throw new Error('table_not_found'); };
    fcmSent.length = 0;
    assert.deepEqual([...await sendToUsers(broken, ['V1'], 'T', 'B', {}, () => {}, () => {})], ['V1']);
    assert.equal(fcmSent.length, 1);
    assert.equal((await sendToUsers(db, [], 'T', 'B', {})).size, 0);

    // Ziele beim Tippen
    for (const [data, want] of [[{ type: 'new_announcement', orgId: 'o' }, '/org/o'], [{ type: 'chess', gameId: 'g', convId: 'c' }, '/chess/g'],
      [{ type: 'claim_request' }, '/relationships'], [{ type: 'org_invite_consent' }, '/relationships'], [{ convId: 'c' }, '/chat/c'],
      [{ convId: '' }, '/organizations'], [undefined, '/organizations'], [{ convId: '../x?y' }, '/chat/..%2Fx%3Fy']]) assert.equal(targetPath(data), want);
    // Push-Dienste nehmen höchstens 4096 Byte an
    assert.ok(Buffer.byteLength(buildPayload('👶'.repeat(500), '👶'.repeat(2000), { convId: 'c'.repeat(36) }, 'c'.repeat(36))) < 3000);
  } finally {
    Module._load = prevLoad; https.request = realRequest;
    for (const k of ['VAPID_PUBLIC_KEY', 'VAPID_PRIVATE_KEY', 'FCM_SERVICE_ACCOUNT_B64', 'FCM_PROJECT_ID']) delete process.env[k];
  }

  // on-new-message: Nutzer ohne fcmToken (reine Web-Nutzer) sind Empfänger
  store.users.V2.displayName = 'V2'; store.users.V3.displayName = 'V3';
  for (const u of ['V2', 'V3']) store.members[`ns_${u}`] = { $id: `ns_${u}`, orgId: 'ns', uid: u, role: 'member', status: 'active', messageAlertInterval: 'hourly' };
  store.conversations.wpc = { $id: 'wpc', orgId: 'ns', status: 'approved', participantUids: ['nsSender', 'V2'] };
  pushes.length = 0;
  await call(load('on-new-message'), null, { $id: 'wpm', convId: 'wpc', senderUid: 'nsSender', text: 'hi', type: 'user',
    $permissions: ['read("team:wpc")', 'update("user:nsSender")'] }, 'x.create');
  assert.deepEqual(pushes[0]?.uids, ['V2']);
  assert.equal(pushes[0].tag, 'wpc', 'Pushes eines Chats ersetzen sich');
  assert.ok(JSON.parse(store.members.ns_V2.lastMessageAlertAtJson).wpc, 'Abkühlzeit gemerkt');

  // Kontolöschung entfernt die Abos des Nutzers, nicht die anderer
  store.push_subscriptions = { p1: { $id: 'p1', uid: 'WD' }, p2: { $id: 'p2', uid: 'V1' } };
  store.users.WD = { $id: 'WD', displayName: 'WD', email: 'wd@x.de', deletionStatus: 'deleting' };
  await call(load('delete-account'), undefined, { action: 'run', uid: 'WD' });
  assert.equal(store.users.WD, undefined); assert.deepEqual(Object.keys(store.push_subscriptions), ['p2']);
  console.log('Web Push (Anmelden, Versand, Kontolöschung) OK');
}

function tablesDbGuard() {
  const fs = require('fs');
  // Kommentare entfernen: Trigger-Beschreibungen und Erklärungen dürfen Databases erwähnen.
  const code = (fn) => fs.readdirSync(path.join(FN, fn, 'src')).filter((f) => f.endsWith('.js'))
    .map((f) => fs.readFileSync(path.join(FN, fn, 'src', f), 'utf8')).join('\n')
    .replace(/\/\*[\s\S]*?\*\//g, '').replace(/(^|[^:'"`])\/\/.*$/gm, '$1');
  const LEGACY = [
    /\bDatabases\b/, // new sdk.Databases(…) oder { Databases } = require(…)
    /\.(?:list|get|create|update|delete|upsert)Documents?\s*\(/,
    /\.(?:increment|decrement)DocumentAttribute\s*\(/,
    /(?<!collections\.[\w*${}-]+)(?<!\.\.)\.documents\b/, // Listenergebnis; erlaubt: Ereignisnamen …collections.<c>.documents… und Spread ...documents
    // `documents` als Schlüssel: const { documents: x } = …, const { documents } = …,
    // Ersatzwert ({ documents: [] }). Erlaubt bleibt `documents` als Variablenname ({ rows: documents }).
    /[{,]\s*documents\s*[:,}]/,
  ];
  const all = fs.readdirSync(FN).filter((fn) => fs.existsSync(path.join(FN, fn, 'src', 'main.js')));
  for (const fn of TABLESDB_FUNCTIONS) {
    assert.ok(all.includes(fn), `TABLESDB_FUNCTIONS: unbekannte Function ${fn}`);
    const src = code(fn);
    for (const re of LEGACY) {
      const hit = src.match(re);
      assert.ok(!hit, hit && `${fn} ist als TablesDB markiert, nutzt aber noch ${hit[0]}`);
    }
  }
  // Auch Functions außerhalb der Liste (neue, oder ohne Datenbank wie daily-error-report)
  // dürfen die alte Schnittstelle nicht nutzen (Release-Review 338).
  const legacy = all.filter((fn) => !TABLESDB_FUNCTIONS.includes(fn) && LEGACY.some((re) => re.test(code(fn))));
  assert.deepEqual(legacy, [], `Functions mit Databases statt TablesDB: ${legacy.join(', ')}`);
  console.log(`TablesDB: ${TABLESDB_FUNCTIONS.length} Functions umgestellt, ${all.length - TABLESDB_FUNCTIONS.length} ohne Datenbank, 0 mit Databases`);
}

// SDK-Vertrag: Das ECHTE node-appwrite (appwrite/node_modules, gleiche Version wie in
// functions/*/package.json) gegen einen lokalen Fake-HTTP-Server. Prüft, dass die
// Positionsaufrufe der Functions die erwarteten Requests bauen, welches Antwortformat
// das SDK anfordert, wie Fehlercodes ankommen und wie große Zahlen geparst werden
// (json-bigint seit 23.0). Nichts geht an den echten Server.
async function sdkContract() {
  const http = require('http');
  const sdkDir = path.join(__dirname, 'node_modules', 'node-appwrite');
  const sdkVersion = require(path.join(sdkDir, 'package.json')).version;
  for (const fn of require('fs').readdirSync(FN)) {
    const pj = path.join(FN, fn, 'package.json');
    if (!require('fs').existsSync(pj)) continue;
    assert.equal(require(pj).dependencies['node-appwrite'], sdkVersion, `${fn}: node-appwrite-Version`);
  }
  const sdk = require(sdkDir); // Pfad statt 'node-appwrite' → am Fake-Hook vorbei
  const reqs = [];
  const BIG = '9223372036854775807';
  const server = http.createServer((req, res) => {
    let body = '';
    req.on('data', (c) => (body += c));
    req.on('end', () => {
      const u = new URL(req.url, 'http://x');
      reqs.push({ method: req.method, path: u.pathname, query: u.searchParams, headers: req.headers, body: body ? JSON.parse(body) : null });
      const send = (status, text) => { res.writeHead(status, { 'content-type': 'application/json' }); res.end(text); };
      if (u.pathname.endsWith('/documents/missing')) return send(404, '{"message":"Document not found","code":404,"type":"document_not_found"}');
      if (u.pathname.endsWith('/rows/missing')) return send(404, '{"message":"Row not found","code":404,"type":"row_not_found"}');
      if (u.pathname.endsWith('/rows') && req.method === 'POST' && JSON.parse(body).rowId === 'dup') return send(409, '{"message":"exists","code":409,"type":"row_already_exists"}');
      if (u.pathname.endsWith('/rows') && req.method === 'GET') return send(200, '{"total":2,"rows":[{"$id":"a","$sequence":"1","$tableId":"members","n":1733000000000},{"$id":"b","$sequence":"2","$tableId":"members","n":3}]}');
      if (u.pathname.endsWith('/memberships') && req.method === 'POST' && JSON.parse(body).userId === 'dup') return send(409, '{"message":"exists","code":409,"type":"team_invite_already_exists"}');
      if (u.pathname.includes('/attributes')) return send(200, `{"total":1,"attributes":[{"key":"n","type":"integer","min":-${BIG},"max":${BIG},"default":null}]}`);
      if (u.pathname.endsWith('/documents') && req.method === 'GET') return send(200, '{"total":2,"documents":[{"$id":"a","$sequence":"1","n":1733000000000},{"$id":"b","$sequence":"2","n":3}]}');
      send(200, '{"$id":"ok"}');
    });
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  try {
    const client = new sdk.Client().setEndpoint(`http://127.0.0.1:${server.address().port}/v1`).setProject('p').setKey('k');
    const db = new sdk.Databases(client);
    const teams = new sdk.Teams(client);
    const storage = new sdk.Storage(client);
    const functions = new sdk.Functions(client);
    const users = new sdk.Users(client);
    const last = () => reqs[reqs.length - 1];
    const queries = (q) => [...q.entries()].filter(([k]) => k.startsWith('queries[')).map(([, v]) => JSON.parse(v));

    // listDocuments: Antwortform + Zahlen
    const list = await db.listDocuments('guardian', 'members', [sdk.Query.equal('orgId', 'o1'), sdk.Query.limit(5)]);
    assert.equal(list.total, 2); assert.equal(list.documents.length, 2);
    assert.equal(typeof list.documents[0].n, 'number', 'ms-Zeitstempel bleibt number');
    let r = last();
    assert.equal(r.method, 'GET'); assert.equal(r.path, '/v1/databases/guardian/collections/members/documents');
    assert.deepEqual(queries(r.query).map((q) => q.method), ['equal', 'limit']);
    assert.equal(r.headers['x-appwrite-project'], 'p'); assert.equal(r.headers['x-appwrite-key'], 'k');
    assert.match(r.headers['x-appwrite-response-format'], /^1\.9\./, 'Antwortformat 1.9.x');

    await db.getDocument('guardian', 'members', 'o1_A');
    assert.equal(last().path, '/v1/databases/guardian/collections/members/documents/o1_A');
    await db.createDocument('guardian', 'audit_log', 'id1', { a: 1 }, ['read("team:sup_o1")']);
    r = last(); assert.equal(r.method, 'POST');
    assert.deepEqual(r.body, { documentId: 'id1', data: { a: 1 }, permissions: ['read("team:sup_o1")'] });
    await db.updateDocument('guardian', 'members', 'o1_A', { role: 'member' });
    r = last(); assert.equal(r.method, 'PATCH'); assert.deepEqual(r.body, { data: { role: 'member' } });
    await db.updateDocument('guardian', 'members', 'o1_A', { role: 'member' }, ['read("user:A")']);
    assert.deepEqual(last().body, { data: { role: 'member' }, permissions: ['read("user:A")'] });
    await db.deleteDocument('guardian', 'members', 'o1_A');
    assert.equal(last().method, 'DELETE');

    // TablesDB (Schritt 4): gleiche Positionsparameter wie die Document-Methoden,
    // Liste unter `rows`, Fehler weiter über e.code (type wird row_not_found).
    const tdb = new sdk.TablesDB(client);
    const rows = await tdb.listRows('guardian', 'members', [sdk.Query.equal('orgId', 'o1'), sdk.Query.limit(5)]);
    assert.equal(rows.total, 2); assert.equal(rows.rows.length, 2); assert.equal(rows.documents, undefined);
    assert.equal(typeof rows.rows[0].n, 'number', 'ms-Zeitstempel bleibt number');
    r = last();
    assert.equal(r.method, 'GET'); assert.equal(r.path, '/v1/tablesdb/guardian/tables/members/rows');
    assert.deepEqual(queries(r.query).map((q) => q.method), ['equal', 'limit']);
    assert.equal(r.headers['x-appwrite-key'], 'k');
    await tdb.getRow('guardian', 'members', 'o1_A');
    r = last(); assert.equal(r.method, 'GET'); assert.equal(r.path, '/v1/tablesdb/guardian/tables/members/rows/o1_A');
    await tdb.createRow('guardian', 'audit_log', 'id1', { a: 1 }, ['read("team:sup_o1")']);
    r = last(); assert.equal(r.method, 'POST'); assert.equal(r.path, '/v1/tablesdb/guardian/tables/audit_log/rows');
    assert.deepEqual(r.body, { rowId: 'id1', data: { a: 1 }, permissions: ['read("team:sup_o1")'] });
    await tdb.createRow('guardian', 'audit_log', 'id2', { a: 1 });
    assert.deepEqual(last().body, { rowId: 'id2', data: { a: 1 } });
    await tdb.updateRow('guardian', 'members', 'o1_A', { role: 'member' });
    r = last(); assert.equal(r.method, 'PATCH'); assert.equal(r.path, '/v1/tablesdb/guardian/tables/members/rows/o1_A');
    assert.deepEqual(r.body, { data: { role: 'member' } });
    await tdb.updateRow('guardian', 'members', 'o1_A', { role: 'member' }, ['read("user:A")']);
    assert.deepEqual(last().body, { data: { role: 'member' }, permissions: ['read("user:A")'] });
    await tdb.deleteRow('guardian', 'members', 'o1_A');
    r = last(); assert.equal(r.method, 'DELETE'); assert.equal(r.path, '/v1/tablesdb/guardian/tables/members/rows/o1_A');
    await assert.rejects(tdb.getRow('guardian', 'members', 'missing'), (e) => e.code === 404 && e.type === 'row_not_found');
    await assert.rejects(tdb.createRow('guardian', 'members', 'dup', {}), (e) => e.code === 409);

    // Fehler: e.code wie bisher (404/409-Zweige in den Functions)
    await assert.rejects(db.getDocument('guardian', 'members', 'missing'), (e) => e.code === 404 && e.type === 'document_not_found');
    await assert.rejects(teams.createMembership('t1', ['member'], undefined, 'dup'), (e) => e.code === 409);

    // Teams: createMembership(teamId, roles, undefined, uid) → userId, keine E-Mail
    await teams.createMembership('t1', ['member'], undefined, 'U1');
    r = last(); assert.equal(r.path, '/v1/teams/t1/memberships'); assert.deepEqual(r.body, { roles: ['member'], userId: 'U1' });
    await teams.listMemberships('t1', [sdk.Query.equal('userId', 'U1'), sdk.Query.limit(25)]);
    r = last(); assert.equal(r.path, '/v1/teams/t1/memberships'); assert.equal(queries(r.query).length, 2);
    await teams.create('org_o1', 'Org o1');
    assert.deepEqual(last().body, { teamId: 'org_o1', name: 'Org o1' });
    await teams.deleteMembership('t1', 'm1'); assert.equal(last().path, '/v1/teams/t1/memberships/m1');

    // Storage: updateFile(bucket, id, undefined, perms) → nur permissions
    await storage.updateFile('media', 'f1', undefined, ['read("team:c1")']);
    r = last(); assert.equal(r.method, 'PUT'); assert.equal(r.path, '/v1/storage/buckets/media/files/f1');
    assert.deepEqual(r.body, { permissions: ['read("team:c1")'] });

    // Functions: createExecution(id, body, true) → async; listExecutions(id, queries)
    await functions.createExecution('delete-account', '{"action":"run"}', true);
    r = last(); assert.equal(r.path, '/v1/functions/delete-account/executions');
    assert.deepEqual(r.body, { body: '{"action":"run"}', async: true });
    await functions.listExecutions('fn1', [sdk.Query.equal('status', 'failed')]);
    assert.equal(last().path, '/v1/functions/fn1/executions');

    await users.get('U1'); assert.equal(last().path, '/v1/users/U1');

    // json-bigint: nur Werte außerhalb von MAX_SAFE_INTEGER werden BigInt (z. B. Attribut-Grenzen)
    const attrs = await db.listAttributes('guardian', 'members');
    assert.equal(typeof attrs.attributes[0].max, 'bigint');
    assert.throws(() => JSON.stringify(attrs), TypeError, 'JSON.stringify scheitert an BigInt');
    assert.equal(typeof attrs.total, 'number');
  } finally {
    server.close();
  }
  console.log(`SDK-Vertrag node-appwrite ${sdkVersion} OK`);
}
