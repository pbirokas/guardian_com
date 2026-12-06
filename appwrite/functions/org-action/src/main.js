/**
 * org-action — alle schreibenden Org-Operationen der App (Phase 2 der
 * Collection-Härtung, docs/security/collection-acl-hardening.md §9).
 *
 * Warum eine Function: Appwrite kennt keine Feld-Rechte. Solange
 * `organizations` auf Collection-Ebene `update("users")` hatte, konnte jedes
 * Konto Name, Keywords, `memberUids` und `adminUid` JEDER Org ändern; über
 * `announcements` (CUD für alle) Ankündigungen in fremden Orgs anlegen und
 * Push an alle Mitglieder auslösen; über `audit_log` Einträge fälschen.
 *
 * Aktionen (body.action):
 *  - updateSettings { orgId, name?, tag?, messageRetentionDays?, chessEnabled? } → Admin
 *  - setKeywords    { orgId, keywords: string[] }                   → Admin
 *  - archive / unarchive { orgId }                                  → Admin
 *  - createAnnouncement { orgId, title, content, expiresAt? }       → Admin/Mod
 *  - editAnnouncement   { annId, title, content, expiresAt?, clearExpiry? } → Admin/Mod
 *  - createEvent  { orgId, title, eventDate, content?, eventEndDate?, location?, rsvpPublic? } → Admin/Mod
 *  - editEvent    { annId, title, eventDate, content?, eventEndDate?, location?, rsvpPublic? } → Admin/Mod
 *  - deleteAnnouncement { annId }                                   → Admin/Mod
 *
 * Rollen wie in der App (organization_detail_screen.dart): Einstellungen,
 * Keywords und Archivieren nur Admin; Pinnwand und Audit-Log Admin + Moderatoren.
 *
 * Sicherheit: Aufrufer aus x-appwrite-user-id, Rolle LIVE aus dem eigenen
 * Member-Doc (`active`), Autor-/Akteursname aus dem Member-Doc, nie vom Client.
 * Audit-Einträge schreibt die Function selbst (`read team(sup_<orgId>)`);
 * Mitglieder-Aktionen protokolliert admin-member-action (`audit: true`).
 */

const { Client, Databases, ID, Permission, Role } = require('node-appwrite');

const DB_ID = 'guardian';
const COL_ORGS = 'organizations';
const COL_MEMBERS = 'members';
const COL_ANN = 'announcements';
const COL_AUDIT = 'audit_log';

const ORG_TAGS = new Set(['familie', 'freunde', 'schule', 'vereine', 'sonstiges']);
const RETENTION_MIN = 30;
const RETENTION_MAX = 365;
const MAX_KEYWORDS = 200;
const MAX_KEYWORD_LEN = 100;
const MAX_TITLE = 200;
const MAX_CONTENT = 10000;
const MAX_LOCATION = 300;
class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

module.exports = async ({ req, res, log, error }) => {
  const callerId = req.headers['x-appwrite-user-id'];
  if (!callerId) return res.json({ error: 'Unauthenticated' }, 401);

  let body = req.body ?? {};
  if (typeof body === 'string') {
    try { body = JSON.parse(body); } catch (_) { body = {}; }
  }

  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);
  const db = new Databases(client);

  const handler = ACTIONS[body.action];
  if (!handler) return res.json({ error: `Unknown action: ${body.action}` }, 400);

  try {
    const result = await handler({ db, callerId, body, log, error });
    return res.json({ ok: true, ...result });
  } catch (e) {
    if (e instanceof HttpError) return res.json({ error: e.message }, e.status);
    error(`org-action ${body.action} failed: ${e?.message}`);
    return res.json({ error: 'Internal server error' }, 500);
  }
};

// ── Aktionen ────────────────────────────────────────────────────────────────

const ACTIONS = {
  async updateSettings({ db, callerId, body, error }) {
    const orgId = requireStr(body.orgId, 'orgId');
    const caller = await requireAdmin(db, orgId, callerId);
    const updates = {};
    if (body.name !== undefined && body.name !== null) updates.name = cleanText(body.name, 'name', 100);
    if (body.tag !== undefined && body.tag !== null) {
      if (!ORG_TAGS.has(body.tag)) throw new HttpError(400, 'Invalid tag');
      updates.tag = body.tag;
    }
    if (body.messageRetentionDays !== undefined && body.messageRetentionDays !== null) {
      const d = Number(body.messageRetentionDays);
      if (!Number.isInteger(d)) throw new HttpError(400, 'Invalid messageRetentionDays');
      updates.messageRetentionDays = Math.min(RETENTION_MAX, Math.max(RETENTION_MIN, d));
    }
    if (body.chessEnabled !== undefined && body.chessEnabled !== null) {
      if (typeof body.chessEnabled !== 'boolean') throw new HttpError(400, 'Invalid chessEnabled');
      updates.chessEnabled = body.chessEnabled;
    }
    if (Object.keys(updates).length === 0) return {};
    await db.updateDocument(DB_ID, COL_ORGS, orgId, updates);
    await writeAudit(db, orgId, caller, 'settingsChanged', updates, error);
    return {};
  },

  async setKeywords({ db, callerId, body }) {
    const orgId = requireStr(body.orgId, 'orgId');
    await requireAdmin(db, orgId, callerId);
    if (!Array.isArray(body.keywords)) throw new HttpError(400, 'keywords must be an array');
    const keywords = [...new Set(body.keywords
      .filter((k) => typeof k === 'string')
      .map((k) => k.trim().toLowerCase())
      .filter((k) => k.length > 0 && k.length <= MAX_KEYWORD_LEN))];
    if (keywords.length > MAX_KEYWORDS) throw new HttpError(400, 'Too many keywords');
    await db.updateDocument(DB_ID, COL_ORGS, orgId, { keywords });
    return {};
  },

  async archive({ db, callerId, body }) {
    const orgId = requireStr(body.orgId, 'orgId');
    await requireAdmin(db, orgId, callerId);
    await db.updateDocument(DB_ID, COL_ORGS, orgId, { isArchived: true });
    return {};
  },

  async unarchive({ db, callerId, body }) {
    const orgId = requireStr(body.orgId, 'orgId');
    await requireAdmin(db, orgId, callerId);
    await db.updateDocument(DB_ID, COL_ORGS, orgId, { isArchived: false });
    return {};
  },

  async createAnnouncement({ db, callerId, body }) {
    const orgId = requireStr(body.orgId, 'orgId');
    const caller = await requireSupervisor(db, orgId, callerId);
    const data = {
      ...baseAnnouncement(orgId, caller),
      title: cleanText(body.title, 'title', MAX_TITLE),
      content: cleanContent(body.content, true),
      type: 'announcement',
    };
    const expiresAt = optDate(body.expiresAt, 'expiresAt');
    if (expiresAt) data.expiresAt = expiresAt;
    const doc = await db.createDocument(DB_ID, COL_ANN, ID.unique(), data, announcementPerms(orgId));
    return { announcementId: doc.$id };
  },

  async createEvent({ db, callerId, body }) {
    const orgId = requireStr(body.orgId, 'orgId');
    const caller = await requireSupervisor(db, orgId, callerId);
    const data = {
      ...baseAnnouncement(orgId, caller),
      ...eventFields(body),
      type: 'event',
    };
    const doc = await db.createDocument(DB_ID, COL_ANN, ID.unique(), data, announcementPerms(orgId));
    return { announcementId: doc.$id };
  },

  async editAnnouncement({ db, callerId, body }) {
    const ann = await loadAnnouncement(db, body.annId);
    await requireSupervisor(db, ann.orgId, callerId);
    const updates = {
      title: cleanText(body.title, 'title', MAX_TITLE),
      content: cleanContent(body.content, true),
      updatedAt: new Date().toISOString(),
    };
    const expiresAt = optDate(body.expiresAt, 'expiresAt');
    if (expiresAt) updates.expiresAt = expiresAt;
    else if (body.clearExpiry === true) updates.expiresAt = null;
    await db.updateDocument(DB_ID, COL_ANN, ann.$id, updates);
    return {};
  },

  async editEvent({ db, callerId, body }) {
    const ann = await loadAnnouncement(db, body.annId);
    await requireSupervisor(db, ann.orgId, callerId);
    await db.updateDocument(DB_ID, COL_ANN, ann.$id, {
      ...eventFields(body),
      updatedAt: new Date().toISOString(),
    });
    return {};
  },

  async deleteAnnouncement({ db, callerId, body }) {
    const ann = await loadAnnouncement(db, body.annId, true);
    if (!ann) return { alreadyGone: true };
    await requireSupervisor(db, ann.orgId, callerId);
    await db.deleteDocument(DB_ID, COL_ANN, ann.$id);
    return {};
  },

};

// ── Helfer ──────────────────────────────────────────────────────────────────

function requireStr(v, name) {
  if (typeof v !== 'string' || v.length === 0 || v.length > 64) {
    throw new HttpError(400, `Missing ${name}`);
  }
  return v;
}

function cleanText(raw, name, max) {
  if (typeof raw !== 'string') throw new HttpError(400, `Invalid ${name}`);
  const t = raw.trim();
  if (t.length === 0) throw new HttpError(400, `${name} required`);
  if (t.length > max) throw new HttpError(400, `${name} too long`);
  return t;
}

function cleanContent(raw, allowEmpty) {
  if (raw === undefined || raw === null) raw = '';
  if (typeof raw !== 'string') throw new HttpError(400, 'Invalid content');
  if (raw.length > MAX_CONTENT) throw new HttpError(400, 'content too long');
  if (!allowEmpty && raw.trim().length === 0) throw new HttpError(400, 'content required');
  return raw;
}

function optDate(raw, name) {
  if (raw === undefined || raw === null || raw === '') return null;
  const d = new Date(raw);
  if (typeof raw !== 'string' || Number.isNaN(d.getTime())) throw new HttpError(400, `Invalid ${name}`);
  return d.toISOString();
}

function eventFields(body) {
  const eventDate = optDate(body.eventDate, 'eventDate');
  if (!eventDate) throw new HttpError(400, 'eventDate required');
  const eventEndDate = optDate(body.eventEndDate, 'eventEndDate');
  if (eventEndDate && eventEndDate < eventDate) throw new HttpError(400, 'eventEndDate before eventDate');
  let location = null;
  if (typeof body.location === 'string' && body.location.trim().length > 0) {
    location = body.location.trim();
    if (location.length > MAX_LOCATION) throw new HttpError(400, 'location too long');
  }
  return {
    title: cleanText(body.title, 'title', MAX_TITLE),
    content: cleanContent(body.content, true),
    eventDate,
    eventEndDate,
    location,
    rsvpPublic: body.rsvpPublic === true,
  };
}

function baseAnnouncement(orgId, caller) {
  return {
    orgId,
    authorUid: caller.uid,
    authorName: (caller.displayName ?? '').slice(0, 100),
    createdAt: new Date().toISOString(),
    reactionsJson: '{}',
    rsvpJson: '{}',
  };
}

// Lesen: alle aktiven Org-Mitglieder (Team org_<orgId>, gepflegt von
// sync-supervisor-team). Schreiben nur über diese Function.
function announcementPerms(orgId) {
  return [Permission.read(Role.team(`org_${orgId}`))];
}

async function writeAudit(db, orgId, caller, action, details, error) {
  let detailsJson = '{}';
  try { detailsJson = JSON.stringify(details ?? {}); } catch (_) { /* leer */ }
  if (detailsJson.length > 4096) detailsJson = '{}';
  try {
    await db.createDocument(DB_ID, COL_AUDIT, ID.unique(), {
      orgId,
      actorUid: caller.uid,
      actorName: (caller.displayName ?? '').slice(0, 100) || caller.uid,
      action,
      detailsJson,
      timestamp: new Date().toISOString(),
    }, [Permission.read(Role.team(`sup_${orgId}`))]);
  } catch (e) {
    // Protokoll darf die eigentliche Aktion nicht scheitern lassen.
    error(`audit ${action} for ${orgId} failed: ${e?.message}`);
  }
}

async function loadAnnouncement(db, annId, allowMissing = false) {
  requireStr(annId, 'annId');
  try {
    return await db.getDocument(DB_ID, COL_ANN, annId);
  } catch (e) {
    if (allowMissing && e?.code === 404) return null;
    throw new HttpError(404, 'Announcement not found');
  }
}

async function activeMember(db, orgId, uid) {
  let m;
  try {
    m = await db.getDocument(DB_ID, COL_MEMBERS, `${orgId}_${uid}`);
  } catch (_) {
    throw new HttpError(403, 'Not an active member of this organization');
  }
  if (m.orgId !== orgId || m.uid !== uid || (m.status ?? 'active') !== 'active') {
    throw new HttpError(403, 'Not an active member of this organization');
  }
  return m;
}

async function requireSupervisor(db, orgId, uid) {
  const m = await activeMember(db, orgId, uid);
  if (m.role !== 'admin' && m.role !== 'moderator') throw new HttpError(403, 'Forbidden');
  return m;
}

async function requireAdmin(db, orgId, uid) {
  const m = await activeMember(db, orgId, uid);
  if (m.role !== 'admin') throw new HttpError(403, 'Forbidden');
  return m;
}
