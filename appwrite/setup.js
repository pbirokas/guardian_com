/**
 * Appwrite Setup Script — Guardian App
 *
 * Erstellt alle Collections, Attribute und Indexes für die Guardian App.
 *
 * Voraussetzungen:
 *   npm install node-appwrite
 *
 * Konfiguration via Umgebungsvariablen (oder .env):
 *   APPWRITE_ENDPOINT   z.B. https://appwrite.deine-domain.de/v1
 *   APPWRITE_PROJECT_ID Projekt-ID aus der Appwrite-Konsole
 *   APPWRITE_API_KEY    Server-API-Key mit allen Scopes
 *
 * Ausführen:
 *   node setup.js
 *   node setup.js --dry-run   (zeigt nur was erstellt würde)
 */

import { config } from 'dotenv';
import { Client, TablesDB, Storage, ID, Permission, Role } from 'node-appwrite';

config();

const DRY_RUN = process.argv.includes('--dry-run');

const client = new Client()
  .setEndpoint(process.env.APPWRITE_ENDPOINT)
  .setProject(process.env.APPWRITE_PROJECT_ID)
  .setKey(process.env.APPWRITE_API_KEY);

const db = new TablesDB(client);
const storage = new Storage(client);

// ─── Datenbank ────────────────────────────────────────────────────────────────

export const DB_ID = 'guardian';

// ─── Collection-IDs ───────────────────────────────────────────────────────────
// Identisch mit Firestore-Collection-Namen für einfachere Migration.

export const COL = {
  USERS:              'users',
  ORGANIZATIONS:      'organizations',
  MEMBERS:            'members',           // + orgId-Feld (war Subcollection)
  CONVERSATIONS:      'conversations',     // + orgId-Feld
  MESSAGES:           'chat_messages',      // + convId + orgId-Felder
  POLLS:              'polls',             // + convId + orgId-Felder
  CLAIM_REQUESTS:     'claim_requests',
  SCHEDULED_MESSAGES: 'scheduled_messages',
  ANNOUNCEMENTS:      'announcements',     // + orgId-Feld
};

// ─── Hilfsfunktionen ──────────────────────────────────────────────────────────

async function createCollection(id, name, permissions = []) {
  if (DRY_RUN) { console.log(`[DRY] createCollection: ${id}`); return; }
  try {
    await db.createTable(DB_ID, id, name, permissions, true);
    console.log(`✓ Collection: ${id}`);
  } catch (e) {
    if (e.code === 409) console.log(`~ Collection exists: ${id}`);
    else throw e;
  }
}

async function str(col, key, size, required = false, defaultValue = null, array = false) {
  if (DRY_RUN) { console.log(`  [DRY] str ${col}.${key}`); return; }
  try {
    await db.createStringColumn(DB_ID, col, key, size, required, defaultValue, array);
  } catch (e) {
    if (e.code !== 409) throw e;
  }
}

async function bool(col, key, required = false, defaultValue = null, array = false) {
  if (DRY_RUN) { console.log(`  [DRY] bool ${col}.${key}`); return; }
  try {
    await db.createBooleanColumn(DB_ID, col, key, required, defaultValue, array);
  } catch (e) {
    if (e.code !== 409) throw e;
  }
}

async function int(col, key, required = false, defaultValue = null, min = null, max = null) {
  if (DRY_RUN) { console.log(`  [DRY] int ${col}.${key}`); return; }
  try {
    await db.createIntegerColumn(DB_ID, col, key, required, min, max, defaultValue);
  } catch (e) {
    if (e.code !== 409) throw e;
  }
}

async function dt(col, key, required = false, defaultValue = null) {
  if (DRY_RUN) { console.log(`  [DRY] datetime ${col}.${key}`); return; }
  try {
    await db.createDatetimeColumn(DB_ID, col, key, required, defaultValue);
  } catch (e) {
    if (e.code !== 409) throw e;
  }
}

async function idx(col, key, type, attributes, orders = []) {
  if (DRY_RUN) { console.log(`  [DRY] index ${col}.${key}`); return; }
  try {
    await db.createIndex(DB_ID, col, key, type, attributes, orders);
    console.log(`  ✓ Index: ${col}.${key}`);
  } catch (e) {
    // 400: Array-Feld nicht indexierbar oder gleicher Index unter anderem Namen (Databases: index_invalid, TablesDB: column_index_invalid)
    if (e.code === 409 || (e.code === 400 && ['index_invalid', 'column_index_invalid'].includes(e.type))) return;
    throw e;
  }
}

// ─── Schema-Definitionen ──────────────────────────────────────────────────────

async function setupUsers() {
  // Keine Collection-Rechte (Phase 3 der Collection-Härtung): Doc-ACL nur
  // read user(uid); fremde Profile liefern Functions (self-service/listRelatives,
  // admin-member-action/inviteByEmail), Anzeigenamen kommen aus Member-Docs.
  // Rechte bestehender Collections pflegt fix-permissions.js.
  await createCollection(COL.USERS, 'Users', []);
  // Felder
  await str(COL.USERS,  'email',              255, true);
  await str(COL.USERS,  'displayName',        100, true);
  await str(COL.USERS,  'photoUrl',           512);
  await bool(COL.USERS, 'isChild',                  false, false);
  await bool(COL.USERS, 'hideEmail',                false, false);
  await dt(COL.USERS,   'createdAt',          true);
  // Arrays
  await str(COL.USERS,  'verifiedParentUids', 36,  false, null, true);
  await str(COL.USERS,  'verifiedChildUids',  36,  false, null, true);
  // memberships: Array von OrgMembership-Objekten → als JSON-String gespeichert
  // (orgId, role, supervisorId — zu komplex für flat attributes)
  await str(COL.USERS,  'membershipsJson',         65535);
  await str(COL.USERS,  'notificationSettingsJson', 1024);
  await str(COL.USERS,  'fcmToken',                 512);
  // Kontolöschung (Function delete-account): 'deleting' während des Laufs,
  // 'blocked' wenn eine Sperre nachträglich griff. deletionRunAt = Start des
  // letzten Laufs (Schedule setzt erst nach 15 min ohne Lauf fort).
  await str(COL.USERS,  'deletionStatus',           20);
  await dt(COL.USERS,   'deletionRequestedAt');
  await dt(COL.USERS,   'deletionRunAt');
  // UID des Elternteils, der die Löschung des Kindkontos beantragt hat
  // (delete-account/startForChild); null bei Selbstlöschung.
  await str(COL.USERS,  'deletionRequestedBy',      36);
  // Schach-Design (Brettfarbe, Figurensatz, Anzeige-Schalter) — nur über
  // self-service/setChessPrefs (flaches JSON, Whitelist).
  await str(COL.USERS,  'chessPrefsJson',           1024);
  // Indexes
  await idx(COL.USERS, 'email_idx',      'key',      ['email']);
  await idx(COL.USERS, 'isChild_idx',    'key',      ['isChild']);
  // Nötig für delete-account (Schedule): listDocuments(deletionStatus = 'deleting')
  await idx(COL.USERS, 'deletionStatus_idx', 'key',  ['deletionStatus']);
  // self-service/setFcmToken entfernt einen Token bei anderen Konten (ein Gerät = ein Konto)
  await idx(COL.USERS, 'fcmToken_idx',   'key',      ['fcmToken']);
}

async function setupOrganizations() {
  await createCollection(COL.ORGANIZATIONS, 'Organizations');
  await str(COL.ORGANIZATIONS,  'name',                 100,  true);
  await str(COL.ORGANIZATIONS,  'adminUid',             36,   true);
  await str(COL.ORGANIZATIONS,  'tag',                  20,   true);   // enum: familie|freunde|schule|vereine|sonstiges
  await str(COL.ORGANIZATIONS,  'memberUids',           36,   false, null, true);
  await dt(COL.ORGANIZATIONS,   'createdAt',            true);
  await bool(COL.ORGANIZATIONS, 'isArchived',                 false, false);
  await int(COL.ORGANIZATIONS,  'messageRetentionDays', false, 90, 30, 365);
  await str(COL.ORGANIZATIONS,  'keywords',             100,  false, null, true);
  await int(COL.ORGANIZATIONS,  'pendingReportsCount',   false, 0, 0);
  // 'deleting' während einer laufenden Org-Löschung (admin-member-action:deleteOrg);
  // cleanup-orphaned-data.js räumt so abgebrochene Löschungen idempotent ab.
  await str(COL.ORGANIZATIONS,  'deletionStatus',       20,   false);
  // Schach für die Org freigeschaltet (org-action/updateSettings, nur Admin)
  await bool(COL.ORGANIZATIONS, 'chessEnabled',               false, false);
  // Indexes
  await idx(COL.ORGANIZATIONS, 'adminUid_idx',    'key',      ['adminUid']);
  await idx(COL.ORGANIZATIONS, 'isArchived_idx',  'key',      ['isArchived']);
  await idx(COL.ORGANIZATIONS, 'deletionStatus_idx', 'key',   ['deletionStatus']);
  // memberUids: Array-Attribut — Appwrite unterstützt keine Indexes darauf
}

async function setupMembers() {
  // War: organizations/{orgId}/members/{uid}
  // Jetzt: flat collection mit orgId-Feld; $id = "{orgId}_{uid}" empfohlen
  await createCollection(COL.MEMBERS, 'Members');
  await str(COL.MEMBERS,  'orgId',               36,   true);
  await str(COL.MEMBERS,  'uid',                 36,   true);   // User-UID
  await str(COL.MEMBERS,  'displayName',         100,  true);
  await str(COL.MEMBERS,  'email',               255,  true);
  await str(COL.MEMBERS,  'photoUrl',            512);
  await str(COL.MEMBERS,  'role',                20,   true);   // admin|moderator|member|child
  await str(COL.MEMBERS,  'status',              20,   false, 'active');
  await dt(COL.MEMBERS,   'joinedAt',            true);
  await str(COL.MEMBERS,  'guardianUids',        36,   false, null, true);
  await str(COL.MEMBERS,  'childAlertInterval',  20,   false, 'hourly');
  await str(COL.MEMBERS,  'messageAlertInterval', 20,  false, 'always');
  await bool(COL.MEMBERS, 'notificationsEnabled',       false, true);
  await bool(COL.MEMBERS, 'hideEmail',                  false, false);
  // lastChildAlertAt: Map<childUid, DateTime> → JSON
  await str(COL.MEMBERS,  'lastChildAlertAtJson',   4096);
  // lastMessageAlertAt: Map<convId, DateTime> → JSON (Cooldown für Nachrichten)
  await str(COL.MEMBERS,  'lastMessageAlertAtJson', 4096);
  // Indexes
  await idx(COL.MEMBERS, 'orgId_idx',        'key',      ['orgId']);
  await idx(COL.MEMBERS, 'uid_idx',          'key',      ['uid']);
  // admin-member-action räumt beim Entfernen/Verlassen Guardian-Einträge ab (Release-Review 224)
  await idx(COL.MEMBERS, 'orgId_uid_idx',    'unique',   ['orgId', 'uid']);
  await idx(COL.MEMBERS, 'orgId_role_idx',   'key',      ['orgId', 'role']);
  // Nötig für on-new-announcement: listDocuments(orgId, notificationsEnabled)
  await idx(COL.MEMBERS, 'orgId_notif_idx',  'key',      ['orgId', 'notificationsEnabled']);
  // guardianUids: Array-Attribut — kein Index möglich
}

async function setupConversations() {
  // War: organizations/{orgId}/conversations/{convId}
  await createCollection(COL.CONVERSATIONS, 'Conversations');
  await str(COL.CONVERSATIONS,  'orgId',               36,   true);
  await str(COL.CONVERSATIONS,  'orgAdminUid',         36,   false, '');
  await str(COL.CONVERSATIONS,  'participantUids',     36,   false, null, true);
  await str(COL.CONVERSATIONS,  'requestedBy',         36,   true);
  await str(COL.CONVERSATIONS,  'status',              20,   false, 'pending');  // pending|approved|rejected|archived
  await dt(COL.CONVERSATIONS,   'createdAt',           true);
  await str(COL.CONVERSATIONS,  'approvedBy',          36);
  await dt(COL.CONVERSATIONS,   'approvedAt');
  await str(COL.CONVERSATIONS,  'lastMessage',         500);
  await dt(COL.CONVERSATIONS,   'lastMessageAt');
  await str(COL.CONVERSATIONS,  'name',                100);
  await str(COL.CONVERSATIONS,  'imageUrl',            512);
  await bool(COL.CONVERSATIONS, 'isGroup',                   false, false);
  await str(COL.CONVERSATIONS,  'requestorGuardianUid', 36);
  await str(COL.CONVERSATIONS,  'canApproveUids',      36,   false, null, true);
  await str(COL.CONVERSATIONS,  'guardianUids',        36,   false, null, true);
  await str(COL.CONVERSATIONS,  'pinnedMessageId',     36);
  await str(COL.CONVERSATIONS,  'pinnedMessageText',   500);
  // Maps → JSON
  await str(COL.CONVERSATIONS,  'lastReadAtJson',      8192);   // Map<uid, DateTime>
  await str(COL.CONVERSATIONS,  'personalNamesJson',   4096);   // Map<uid, name>
  // typingUsers wird nicht persistent gespeichert (Echtzeit-only)
  // Indexes
  await idx(COL.CONVERSATIONS, 'orgId_idx',          'key',  ['orgId']);
  // participantUids, guardianUids, canApproveUids: Array-Attribute — kein Index möglich
  await idx(COL.CONVERSATIONS, 'status_idx',          'key', ['status']);
  await idx(COL.CONVERSATIONS, 'lastMessageAt_idx',   'key', ['lastMessageAt'], ['DESC']);
  await idx(COL.CONVERSATIONS, 'orgId_status_idx',    'key', ['orgId', 'status']);
  // Nötig für get-child-summary (filtert NUR auf participantUids) und
  // on-member-guardians-changed. Array-Attribut → key-Index auf dem Array.
  await idx(COL.CONVERSATIONS, 'participantUids_idx', 'key', ['participantUids']);
  // admin-member-action/detachFromOrg (entfernte Guardians aus Chat-Teams)
}

async function setupMessages() {
  // War: organizations/{orgId}/conversations/{convId}/messages/{msgId}
  await createCollection(COL.MESSAGES, 'Messages');
  await str(COL.MESSAGES,  'convId',              36,   true);
  await str(COL.MESSAGES,  'orgId',               36,   true);
  await str(COL.MESSAGES,  'senderUid',           36,   true);
  await str(COL.MESSAGES,  'senderName',          100,  false, '');
  await str(COL.MESSAGES,  'text',                4096, false, '');
  await dt(COL.MESSAGES,   'sentAt',              true);
  await str(COL.MESSAGES,  'imageUrl',            512);
  // Mehrfach-Bild-Nachricht: alle Bild-URLs (imageUrl = erstes Bild, für alte Clients)
  await str(COL.MESSAGES,  'imageUrls',           512,  false, null, true);
  await str(COL.MESSAGES,  'audioUrl',            512);
  await int(COL.MESSAGES,  'audioDurationMs');
  await str(COL.MESSAGES,  'pollId',              36);
  await str(COL.MESSAGES,  'fileUrl',             512);
  await str(COL.MESSAGES,  'fileName',            255);
  await int(COL.MESSAGES,  'fileSizeBytes');
  await dt(COL.MESSAGES,   'editedAt');
  await bool(COL.MESSAGES, 'isArchived',                false, false);
  await str(COL.MESSAGES,  'archivedByUid',       36);
  await str(COL.MESSAGES,  'archivedByName',      100);
  await str(COL.MESSAGES,  'replyToId',           36);
  await str(COL.MESSAGES,  'replyToSenderName',   100);
  await str(COL.MESSAGES,  'replyToText',         500);
  await str(COL.MESSAGES,  'type',                20,   false, 'user');   // user|system
  await str(COL.MESSAGES,  'systemEvent',         50);
  await str(COL.MESSAGES,  'systemActorName',     100);
  await str(COL.MESSAGES,  'systemTargetName',    100);
  // Schach-Hinweise (chess-action): Partie-ID + Detail (z. B. endReason)
  await str(COL.MESSAGES,  'chessGameId',         36);
  await str(COL.MESSAGES,  'systemDetail',        50);
  await str(COL.MESSAGES,  'systemSig',           64);   // HMAC, functions/_shared/system-sig.js (Review 338)
  await str(COL.MESSAGES,  'keywordSig',          64);   // HMAC, Keyword-Alarm auch nach Bearbeiten (on-new-message, Review 338)
  await bool(COL.MESSAGES, 'isGif',                     false, false);
  await dt(COL.MESSAGES,   'deletedAt');
  await str(COL.MESSAGES,  'deletedBy',          36);
  // reactions: Map<uid, emoji> → JSON
  await str(COL.MESSAGES,  'reactionsJson',       4096);
  // Indexes
  await idx(COL.MESSAGES, 'convId_idx',        'key',  ['convId']);
  await idx(COL.MESSAGES, 'convId_sentAt_idx', 'key',  ['convId', 'sentAt'], ['ASC']);
  await idx(COL.MESSAGES, 'senderUid_idx',     'key',  ['senderUid']);
  // Nötig für cleanup-old-messages: listDocuments(orgId, sentAt < cutoff).
  // convId_sentAt_idx deckt das NICHT ab (sentAt ist dort nur zweites Feld).
  await idx(COL.MESSAGES, 'orgId_sentAt_idx',  'key',  ['orgId', 'sentAt'], ['ASC', 'ASC']);
}

async function setupPolls() {
  // War: organizations/{orgId}/conversations/{convId}/polls/{pollId}
  await createCollection(COL.POLLS, 'Polls');
  await str(COL.POLLS,  'convId',         36,   true);
  await str(COL.POLLS,  'orgId',          36,   true);
  await str(COL.POLLS,  'question',       500,  true);
  await str(COL.POLLS,  'createdBy',      36,   true);
  await str(COL.POLLS,  'createdByName',  100,  false, '');
  await dt(COL.POLLS,   'createdAt',      true);
  await bool(COL.POLLS, 'multipleChoice',       false, false);
  await bool(COL.POLLS, 'isClosed',             false, false);
  await bool(COL.POLLS, 'isAnonymous',          false, false);
  await dt(COL.POLLS,   'expiresAt');
  // options: List<PollOption> → JSON  [{id, text}, ...]
  await str(COL.POLLS,  'optionsJson',    8192,  true);
  // votes: Map<optionId, List<uid>> → JSON
  await str(COL.POLLS,  'votesJson',      65535);
  await int(COL.POLLS,  'lastNotifiedVoterCount', false, 0);
  // Indexes
  await idx(COL.POLLS, 'convId_idx',   'key', ['convId']);
  await idx(COL.POLLS, 'isClosed_idx', 'key', ['isClosed']);
  await idx(COL.POLLS, 'expiresAt_idx', 'key', ['expiresAt']);
  // Nötig für cleanup-old-messages: listDocuments(orgId, createdAt < cutoff)
  await idx(COL.POLLS, 'orgId_createdAt_idx', 'key', ['orgId', 'createdAt'], ['ASC', 'ASC']);
  // Nötig für delete-account: eigene Umfragen per createdBy finden
  await idx(COL.POLLS, 'createdBy_idx', 'key', ['createdBy']);
}

async function setupClaimRequests() {
  await createCollection(COL.CLAIM_REQUESTS, 'ClaimRequests');
  await str(COL.CLAIM_REQUESTS,  'fromUid',   36,   true);
  await str(COL.CLAIM_REQUESTS,  'fromName',  100,  false, '');
  await str(COL.CLAIM_REQUESTS,  'fromEmail', 255,  false, '');
  await str(COL.CLAIM_REQUESTS,  'toUid',     36,   true);
  await str(COL.CLAIM_REQUESTS,  'toEmail',   255,  false, '');
  await str(COL.CLAIM_REQUESTS,  'status',    20,   false, 'pending');  // pending|confirmed|rejected|cancelled|expired
  await dt(COL.CLAIM_REQUESTS,   'createdAt', true);
  await dt(COL.CLAIM_REQUESTS,   'expiresAt', true);
  // on-claim-confirmed: einmal verarbeitet → nie erneut verknüpfen (Release-Review 224)
  await dt(COL.CLAIM_REQUESTS,   'linkedAt',  false);
  // Indexes
  await idx(COL.CLAIM_REQUESTS, 'fromUid_idx',     'key', ['fromUid']);
  await idx(COL.CLAIM_REQUESTS, 'toUid_idx',       'key', ['toUid']);
  await idx(COL.CLAIM_REQUESTS, 'status_idx',      'key', ['status']);
  await idx(COL.CLAIM_REQUESTS, 'expiresAt_idx',   'key', ['expiresAt']);
}

async function setupScheduledMessages() {
  await createCollection(COL.SCHEDULED_MESSAGES, 'ScheduledMessages');
  await str(COL.SCHEDULED_MESSAGES, 'convId',       36,   true);
  await str(COL.SCHEDULED_MESSAGES, 'text',         4096, true);
  await str(COL.SCHEDULED_MESSAGES, 'senderUid',    36,   true);
  await str(COL.SCHEDULED_MESSAGES, 'senderName',   100,  false, '');
  await dt(COL.SCHEDULED_MESSAGES,  'scheduledFor', true);
  await dt(COL.SCHEDULED_MESSAGES,  'createdAt',    true);
  // Indexes
  await idx(COL.SCHEDULED_MESSAGES, 'convId_idx',       'key', ['convId']);
  await idx(COL.SCHEDULED_MESSAGES, 'scheduledFor_idx', 'key', ['scheduledFor'], ['ASC']);
  await idx(COL.SCHEDULED_MESSAGES, 'senderUid_idx',    'key', ['senderUid']);
}

async function setupAnnouncements() {
  // War: organizations/{orgId}/announcements/{annId}
  await createCollection(COL.ANNOUNCEMENTS, 'Announcements');
  await str(COL.ANNOUNCEMENTS,  'orgId',       36,   true);
  await str(COL.ANNOUNCEMENTS,  'title',       200,  true);
  await str(COL.ANNOUNCEMENTS,  'content',     10000, true);
  await str(COL.ANNOUNCEMENTS,  'authorUid',   36,   true);
  await str(COL.ANNOUNCEMENTS,  'authorName',  100,  false, '');
  await dt(COL.ANNOUNCEMENTS,   'createdAt',   true);
  await dt(COL.ANNOUNCEMENTS,   'updatedAt');
  await dt(COL.ANNOUNCEMENTS,   'expiresAt');
  await str(COL.ANNOUNCEMENTS,  'type',        20,   false, 'announcement');  // announcement|event
  await dt(COL.ANNOUNCEMENTS,   'eventDate');
  await dt(COL.ANNOUNCEMENTS,   'eventEndDate');
  await str(COL.ANNOUNCEMENTS,  'location',    300);
  await bool(COL.ANNOUNCEMENTS, 'rsvpPublic',         false, false);
  // reactions: Map<uid, emoji> → JSON
  await str(COL.ANNOUNCEMENTS,  'reactionsJson', 4096);
  // rsvp: Map<uid, 'yes'|'no'|'maybe'> → JSON
  await str(COL.ANNOUNCEMENTS,  'rsvpJson',    8192);
  // Indexes
  await idx(COL.ANNOUNCEMENTS, 'orgId_idx',       'key', ['orgId']);
  await idx(COL.ANNOUNCEMENTS, 'type_idx',        'key', ['type']);
  await idx(COL.ANNOUNCEMENTS, 'createdAt_idx',   'key', ['createdAt'], ['DESC']);
  await idx(COL.ANNOUNCEMENTS, 'expiresAt_idx',   'key', ['expiresAt']);
  await idx(COL.ANNOUNCEMENTS, 'eventDate_idx',   'key', ['eventDate']);
  // Nötig für cleanup-expired-announcements: filtert auf eventEndDate
  // (lessThan + isNull). Ohne Index schlägt der Durchlauf fehl.
  await idx(COL.ANNOUNCEMENTS, 'eventEndDate_idx', 'key', ['eventEndDate']);
}

async function setupInvitations() {
  await createCollection('invitations', 'Invitations');
  await str('invitations', 'email',        255, true);
  await str('invitations', 'orgId',        36,  true);
  await str('invitations', 'orgName',      100, false, '');
  await str('invitations', 'role',         20,  false, 'member');
  await str('invitations', 'guardianUids', 36,  false, null, true);
  await str('invitations', 'inviterName',  100);
  // Einladende(r) — process-my-invitations prüft daran die Rolle (fehlte bis 2026-11-26)
  await str('invitations', 'invitedByUid', 36);
  await str('invitations', 'status',       20,  false, 'pending');
  await dt('invitations',  'createdAt',    true);
  await idx('invitations', 'email_status_idx', 'key', ['email', 'status']);
  await idx('invitations', 'orgId_idx',        'key', ['orgId']);
}

async function setupOrgInviteConsents() {
  await createCollection('org_invite_consents', 'OrgInviteConsents');
  await str('org_invite_consents', 'childUid',             36,  true);
  await str('org_invite_consents', 'childName',            100, false, '');
  await str('org_invite_consents', 'orgId',                36,  true);
  await str('org_invite_consents', 'orgName',              100, false, '');
  await str('org_invite_consents', 'invitedByUid',         36);
  await str('org_invite_consents', 'invitedByName',        100, false, '');
  await str('org_invite_consents', 'parentUids',           36,  false, null, true);
  await str('org_invite_consents', 'proposedGuardianUids', 36,  false, null, true);
  await str('org_invite_consents', 'approvedBy',           36);
  await str('org_invite_consents', 'vetoedBy',             36);
  await str('org_invite_consents', 'status',               20,  false, 'pending');
  await dt('org_invite_consents',  'createdAt',            true);
  await dt('org_invite_consents',  'expiresAt',            false);
  // HMAC über unveränderliche Felder (admin-member-action/inviteByEmail, geprüft in on-parent-consent)
  await str('org_invite_consents', 'sig',                  64);
  await idx('org_invite_consents', 'childUid_idx',   'key', ['childUid']);
  await idx('org_invite_consents', 'status_idx',     'key', ['status']);
  await idx('org_invite_consents', 'parentUids_idx', 'key', ['parentUids']);
  // Nötig für admin-member-action (Org-Löschung räumt Consents per orgId ab)
  await idx('org_invite_consents', 'orgId_idx',      'key', ['orgId']);
}

async function setupAuditLog() {
  await createCollection('audit_log', 'AuditLog');
  await str('audit_log', 'orgId',       36,   true);
  await str('audit_log', 'actorUid',    36,   true);
  await str('audit_log', 'actorName',   100,  true);
  await str('audit_log', 'action',      50,   true);
  await str('audit_log', 'detailsJson', 4096, false, '{}');
  await dt('audit_log',  'timestamp',   true);
  await idx('audit_log', 'orgId_idx',        'key', ['orgId']);
  await idx('audit_log', 'orgId_ts_idx',     'key', ['orgId', 'timestamp'], ['ASC', 'DESC']);
}

async function setupReadReceipts() {
  // Ersetzt lastReadAtJson auf Conversation-Dokumenten.
  // Jeder Nutzer hat ein eigenes Dokument pro Konversation → keine Write-Konflikte.
  await createCollection('read_receipts', 'ReadReceipts');
  await str('read_receipts', 'convId', 36,  true);
  await str('read_receipts', 'uid',    36,  true);
  await dt('read_receipts',  'readAt', true);
  // Composite-Index für den Lookup in mark-as-read: listDocuments(convId, uid)
  await idx('read_receipts', 'convId_uid_idx', 'key', ['convId', 'uid']);
  // Index für watchMyReadReceipts: listDocuments(uid)
  await idx('read_receipts', 'uid_idx', 'key', ['uid']);
}

async function setupReports() {
  await createCollection('reports', 'Reports');
  await str('reports', 'orgId',             36,   true);
  await str('reports', 'orgAdminUid',       36);
  await str('reports', 'convId',            36);
  await str('reports', 'msgId',             36);
  await str('reports', 'messageSenderName', 100,  false, '');
  await str('reports', 'messageText',       4096, false, '');
  await str('reports', 'reportedByUid',     36);
  await str('reports', 'status',            20,   false, 'pending');  // pending|reviewed
  await dt('reports',  'createdAt',         true);
  await idx('reports', 'orgId_idx',     'key', ['orgId']);
  await idx('reports', 'orgId_status_idx', 'key', ['orgId', 'status']); // on-new-report: Recount pending
  await idx('reports', 'createdAt_idx', 'key', ['createdAt'], ['DESC']);
}

async function setupChessGames() {
  // Fernschach zwischen zwei Teilnehmern eines genehmigten 1:1-Chats.
  // Keine Collection-Rechte: Doc-ACL `read user(white)` + `read user(black)`,
  // geschrieben wird nur von der Function chess-action.
  await createCollection('chess_games', 'ChessGames', []);
  await str('chess_games', 'orgId',          36,    true);
  await str('chess_games', 'convId',         36,    true);
  await str('chess_games', 'whiteUid',       36,    true);
  await str('chess_games', 'blackUid',       36,    true);
  await str('chess_games', 'whiteName',      100,   false, '');
  await str('chess_games', 'blackName',      100,   false, '');
  await str('chess_games', 'challengerUid',  36,    true);
  await str('chess_games', 'status',         20,    true);   // challenged|active|finished|declined|cancelled
  await str('chess_games', 'fen',            100,   true);
  await str('chess_games', 'movesJson',      65535, false, '[]'); // SAN-Liste
  await int('chess_games', 'moveCount',      false, 0, 0);
  await str('chess_games', 'turnUid',        36);
  await str('chess_games', 'lastMove',       8);              // z. B. e7e8q
  await str('chess_games', 'drawOfferedBy',  36);
  await str('chess_games', 'endReason',      20);             // checkmate|stalemate|insufficient|threefold|fiftyMoves|resign|agreement
  await str('chess_games', 'winnerUid',      36);
  await str('chess_games', 'alertStateJson', 1024,  false, '{}');
  await dt('chess_games',  'createdAt',      true);
  await dt('chess_games',  'lastMoveAt',     true);
  await dt('chess_games',  'endedAt');
  // App: eigene Partien je Org (orgId + whiteUid/blackUid), sortiert nach lastMoveAt
  await idx('chess_games', 'orgId_idx',       'key', ['orgId']);
  await idx('chess_games', 'convId_idx',      'key', ['convId']);
  await idx('chess_games', 'whiteUid_idx',    'key', ['whiteUid']);
  await idx('chess_games', 'blackUid_idx',    'key', ['blackUid']);
  await idx('chess_games', 'lastMoveAt_idx',  'key', ['lastMoveAt'], ['DESC']);
}

async function setupPushSubscriptions() {
  // Web Push: ein Doc je Browser (docs/features/web-push.md). Bewusst ohne
  // Collection- und Doc-Rechte — Endpunkt und Schlüssel erlauben, das Gerät zu
  // adressieren. Angelegt/gelöscht nur über self-service (add/removeWebPush),
  // gelesen von sendToUsers. Doc-ID = Hash des Endpunkts → ein Browser gehört
  // immer nur zu einem Konto.
  await createCollection('push_subscriptions', 'PushSubscriptions', []);
  await str('push_subscriptions', 'uid',      36,   true);
  await str('push_subscriptions', 'endpoint', 1024, true);
  await str('push_subscriptions', 'p256dh',   128,  true);
  await str('push_subscriptions', 'auth',     64,   true);
  await dt('push_subscriptions',  'lastSeenAt', true); // letzter App-Start in diesem Browser
  await idx('push_subscriptions', 'uid_idx', 'key', ['uid']);
}

async function setupAppConfig() {
  // Versions-Manifest für die In-App-Update-Prüfung. Öffentlich lesbar (Role.any),
  // damit die Prüfung schon vor dem Login/am Login-Screen greift. Enthält nur
  // Versionsnummern + Download-Links — kein sensibler Inhalt.
  await createCollection('app_config', 'AppConfig', [Permission.read(Role.any())]);
  await int('app_config',  'latestVersionCode',  true, null, 0);   // versionCode der neuesten Version
  await str('app_config',  'latestVersionName',  32);              // z.B. "1.6.0"
  await int('app_config',  'minVersionCode',     true, null, 0);   // < dieser Wert → Update erzwungen
  await str('app_config',  'playStoreUrl',       512);
  await str('app_config',  'githubReleasesUrl',  512);

  // Seed-Dokument 'android' (nur beim ersten Mal; vorhandene Werte NICHT überschreiben).
  if (!DRY_RUN) {
    try {
      await db.createRow(DB_ID, 'app_config', 'android', {
        latestVersionCode: 118,
        latestVersionName: '1.6.0',
        minVersionCode: 118,
        playStoreUrl: 'https://play.google.com/store/apps/details?id=com.guardianapp.guardian_app',
        githubReleasesUrl: 'https://github.com/pbirokas/guardian_com/releases',
      }, [Permission.read(Role.any())]);
      console.log('✓ Doc: app_config/android (Seed — bei jedem Release aktualisieren!)');
    } catch (e) {
      if (e.code === 409) console.log('~ Doc app_config/android existiert bereits (nicht überschrieben)');
      else throw e;
    }
  }
}

// ─── Storage ──────────────────────────────────────────────────────────────────

export const BUCKET_MEDIA = 'media';

async function setupMediaBucket() {
  if (DRY_RUN) { console.log('[DRY] setupMediaBucket'); return; }
  const permissions = [
    // Kein Bucket-read: Leserechte nur pro Datei (team(convId) / Org-Teams),
    // siehe docs/security/media-bucket-hardening.md. Bucket-Rechte gelten additiv.
    // All authenticated users can upload.
    Permission.create(Role.users()),
    // Deletion is controlled per-file via document security (uploader sets own delete permission).
  ];
  try {
    await storage.createBucket(BUCKET_MEDIA, 'Media', permissions, true);
    console.log('✓ Bucket: media');
  } catch (e) {
    if (e.code === 409) {
      await storage.updateBucket(BUCKET_MEDIA, 'Media', permissions, true);
      console.log('~ Bucket media: permissions updated');
    } else {
      throw e;
    }
  }
}

// ─── Hauptprogramm ────────────────────────────────────────────────────────────

async function main() {
  if (DRY_RUN) console.log('=== DRY RUN — keine Änderungen ===\n');

  // Datenbank anlegen
  if (!DRY_RUN) {
    try {
      await db.create(DB_ID, 'Guardian');
      console.log('✓ Datenbank: guardian');
    } catch (e) {
      if (e.code === 409) console.log('~ Datenbank existiert bereits: guardian');
      else throw e;
    }
  }

  // Collections anlegen (reihenfolge egal, keine FK-Constraints in Appwrite)
  await setupUsers();
  await setupOrganizations();
  await setupMembers();
  await setupConversations();
  await setupMessages();
  await setupPolls();
  await setupClaimRequests();
  await setupScheduledMessages();
  await setupAnnouncements();
  await setupInvitations();
  await setupOrgInviteConsents();
  await setupReports();
  await setupAuditLog();
  await setupReadReceipts();
  await setupChessGames();
  await setupPushSubscriptions();
  await setupAppConfig();
  await setupMediaBucket();

  console.log('\n✅ Setup abgeschlossen.');
  console.log('\nNächste Schritte:');
  console.log('  1. FCM-Provider in Appwrite Console unter Messaging konfigurieren');
  console.log('  2. Auth-Provider (Email/Password) in Appwrite Console aktivieren');
  console.log('  3. Migrations-Skript ausführen: node migrate.js');
}

main().catch((e) => { console.error(e); process.exitCode = 1; });
