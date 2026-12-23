/**
 * self-service — Änderungen eines Nutzers an seinen EIGENEN Daten.
 *
 * Warum eine Function: Appwrite kennt keine Feld-Rechte. Solange
 * `users/{uid}` und `members/{orgId}_{uid}` `update user(uid)` trugen, konnte
 * jeder per API `role: "admin"` in sein Member-Doc schreiben (→ Aufsicht über
 * alle Chats der Org, `admin-member-action`/`moderate-message`/
 * `sync-supervisor-team` vertrauen dem Feld) und ein Kind `guardianUids`,
 * `isChild` oder `verifiedParentUids` ändern. Jetzt sind diese Docs für
 * Clients nur noch lesbar; hier wird je Aktion eine feste Feld-Whitelist
 * geschrieben.
 *
 * Aktionen (body.action):
 *  - ensureUserDoc                         → eigenes users-Doc anlegen (falls fehlt) und zurückgeben
 *  - updateProfile     { displayName, photoUrl? }  → users + alle eigenen Member-Docs
 *  - setHideEmail      { hideEmail }               → users + alle eigenen Member-Docs
 *  - setNotificationSettings { settings }          → users.notificationSettingsJson
 *  - setFcmToken       { token }                   → users.fcmToken
 *  - addWebPush        { subscription, vapidKey }  → push_subscriptions: diesen Browser für Web Push anmelden
 *  - removeWebPush     { endpoint } | { all: true } → diesen Browser bzw. alle eigenen abmelden
 *  - setChessPrefs     { prefs }                   → users.chessPrefsJson (Brett/Figuren/Anzeige)
 *  - setChildAlertInterval { orgId, interval }     → eigenes Member-Doc
 *  - setMessageInterval    { orgId, interval }     → eigenes Member-Doc (+ notificationsEnabled)
 *  - createOrganization    { name, tag }           → Org + eigenes Admin-Member-Doc + membershipsJson
 *  - respondClaim      { requestId, response }     → Eltern-Kind-Anfrage: confirmed/rejected (Kind),
 *                                                    cancelled (Elternteil)
 *  - sendClaim         { email }                   → Eltern-Kind-Anfrage per E-Mail anlegen (Lookup serverseitig)
 *  - listRelatives                                 → verifizierte Eltern/Kinder (+ Mit-Eltern) als Profil-Auszug
 *
 * Phase 3 der Collection-Härtung: Clients lesen keine fremden users-Docs mehr
 * (E-Mail, isChild, fcmToken, membershipsJson …). Was die App von Verwandten
 * braucht, liefern sendClaim/listRelatives als Whitelist-Auszug.
 *
 * Sicherheit: Aufrufer über x-appwrite-user-id; geschrieben werden nur Docs
 * des Aufrufers (bzw. Claims, an denen er beteiligt ist).
 */

const crypto = require('node:crypto');
const { Client, TablesDB, Users, Teams, Storage, Query, ID, Permission, Role } = require('node-appwrite');

const DB_ID = 'guardian';
const COL_USERS = 'users';
const COL_MEMBERS = 'members';
const COL_ORGS = 'organizations';
const COL_CLAIMS = 'claim_requests';
const COL_PUSH = 'push_subscriptions';

// Web Push: Der Server ruft den Endpunkt später selbst auf → nur die bekannten
// Push-Dienste der Browser, sonst ließe er sich auf beliebige (auch interne)
// Adressen lenken.
const PUSH_HOSTS = [
  /^fcm\.googleapis\.com$/,                  // Chrome, Edge (Android), Samsung, Opera
  /^([a-z0-9-]+\.)*push\.apple\.com$/,       // Safari, iPhone/iPad
  /^updates\.push\.services\.mozilla\.com$/, // Firefox
  /^([a-z0-9-]+\.)+notify\.windows\.com$/,   // Edge (Windows)
];
const MAX_PUSH_DEVICES = 10;

const INTERVALS = new Set(['always', 'hourly', 'daily', 'never']);
const ORG_TAGS = new Set(['familie', 'freunde', 'schule', 'vereine', 'sonstiges']);
const PHOTO_URL_RE = /^https:\/\/[^\s"]+\/storage\/buckets\/[^/\s]+\/files\/[^/\s]+\/view(\?[^\s"]*)?$/;
const RETENTION_DEFAULT = 90;
const CLAIM_TTL_MS = 7 * 24 * 3600 * 1000;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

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
  const ctx = { db: new TablesDB(client), users: new Users(client), teams: new Teams(client), storage: new Storage(client), callerId, body, log, error };

  const handler = ACTIONS[body.action];
  if (!handler) return res.json({ error: `Unknown action: ${body.action}` }, 400);

  try {
    const result = await handler(ctx);
    return res.json({ ok: true, ...result });
  } catch (e) {
    if (e instanceof HttpError) return res.json({ error: e.message }, e.status);
    error(`self-service ${body.action} failed: ${e?.message}`);
    return res.json({ error: 'Internal server error' }, 500);
  }
};

// ── Aktionen ────────────────────────────────────────────────────────────────

const ACTIONS = {
  async ensureUserDoc({ db, users, callerId, log }) {
    try {
      return { user: await db.getRow(DB_ID, COL_USERS, callerId) };
    } catch (e) {
      if (e?.code !== 404) throw e;
    }
    const account = await users.get(callerId);
    const email = String(account.email ?? '').toLowerCase();
    // Nie die volle E-Mail als Namen (Member-Docs sind org-weit lesbar,
    // Namen stehen in Schach-Hinweisen und Pushes) — Release-Review 254.
    const displayName = (account.name || nameFromEmail(email) || 'Mitglied').substring(0, 100);
    try {
      const doc = await db.createRow(DB_ID, COL_USERS, callerId, {
        email,
        displayName,
        membershipsJson: '[]',
        createdAt: new Date().toISOString(),
        isChild: false,
        verifiedParentUids: [],
        verifiedChildUids: [],
        hideEmail: false,
      }, userDocPerms(callerId));
      log(`ensureUserDoc: created users/${callerId}`);
      return { user: doc };
    } catch (e) {
      // Paralleler Aufruf hat das Doc gerade angelegt.
      if (e?.code === 409) return { user: await db.getRow(DB_ID, COL_USERS, callerId) };
      throw e;
    }
  },

  async updateProfile({ db, storage, callerId, body }) {
    const displayName = cleanName(body.displayName);
    const updates = { displayName };
    if (body.photoUrl !== undefined && body.photoUrl !== null) {
      if (typeof body.photoUrl !== 'string' || body.photoUrl.length > 512 ||
          !PHOTO_URL_RE.test(body.photoUrl)) {
        throw new HttpError(400, 'Invalid photoUrl');
      }
      // Media-Bucket-Härtung: Die Leserechte des Profilbilds setzt danach
      // sync-media-acl (users.update-Event) für alle Org-Teams des Nutzers.
      // Deshalb nur eine selbst hochgeladene Datei zulassen — sonst ließe sich
      // ein fremdes Bild (z. B. aus einem Chat) für ganze Orgs öffnen.
      // Unverändert gespeicherte URL (Name ändern) wird nicht erneut geprüft.
      const current = await db.getRow(DB_ID, COL_USERS, callerId).catch(() => null);
      if (current?.photoUrl !== body.photoUrl) {
        await requireOwnMediaFile(storage, body.photoUrl, callerId);
      }
      updates.photoUrl = body.photoUrl;
    }
    await db.updateRow(DB_ID, COL_USERS, callerId, updates);
    await updateOwnMemberDocs(db, callerId, updates);
    return {};
  },

  async setHideEmail({ db, callerId, body }) {
    if (typeof body.hideEmail !== 'boolean') throw new HttpError(400, 'hideEmail must be boolean');
    const user = await db.updateRow(DB_ID, COL_USERS, callerId, { hideEmail: body.hideEmail });
    // Versteckt heißt: die E-Mail steht gar nicht im Member-Doc — das ist für
    // die ganze Org per API lesbar, ein reines Anzeige-Flag schützt nichts
    // (Release-Review 224). Kind-Konten/-Rollen speichern nie eine E-Mail.
    let cursor = null;
    while (true) {
      const q = [Query.equal('uid', callerId), Query.limit(100)];
      if (cursor) q.push(Query.cursorAfter(cursor));
      const { rows: documents } = await db.listRows(DB_ID, COL_MEMBERS, q);
      await Promise.allSettled(documents.map((m) => db.updateRow(DB_ID, COL_MEMBERS, m.$id, {
        hideEmail: body.hideEmail,
        email: memberEmail(user, m.role),
      })));
      if (documents.length < 100) break;
      cursor = documents[documents.length - 1].$id;
    }
    return {};
  },

  async setNotificationSettings({ db, callerId, body }) {
    const s = body.settings;
    if (!s || typeof s !== 'object' || Array.isArray(s)) throw new HttpError(400, 'settings object required');
    // Nur flache Werte (bool/string/number) — die App speichert dort Schalter/Intervalle.
    for (const v of Object.values(s)) {
      if (!['boolean', 'string', 'number'].includes(typeof v)) throw new HttpError(400, 'Invalid settings value');
    }
    // Mit dem Bestand zusammenführen: ältere Apps kennen neue Schlüssel (z. B.
    // `chessMovesInterval`) nicht und würden sie sonst beim Speichern löschen
    // (Release-Review 254).
    const user = await db.getRow(DB_ID, COL_USERS, callerId);
    let current = {};
    try {
      const parsed = JSON.parse(user.notificationSettingsJson || '{}');
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) current = parsed;
    } catch (_) { /* kaputter Bestand → neu */ }
    const json = JSON.stringify({ ...current, ...s });
    if (json.length > 1024) throw new HttpError(400, 'settings too large');
    await db.updateRow(DB_ID, COL_USERS, callerId, { notificationSettingsJson: json });
    return {};
  },

  async setChessPrefs({ db, callerId, body }) {
    const p = body.prefs;
    if (!p || typeof p !== 'object' || Array.isArray(p)) throw new HttpError(400, 'prefs object required');
    // Feste Whitelist; Namen der Designs prüft nur das Format, damit neue
    // Brett-/Figurensätze keine Function-Änderung brauchen.
    const clean = {};
    for (const key of ['boardTheme', 'pieceSet']) {
      if (p[key] === undefined) continue;
      if (typeof p[key] !== 'string' || !/^[a-z0-9]{1,20}$/.test(p[key])) throw new HttpError(400, `Invalid ${key}`);
      clean[key] = p[key];
    }
    for (const key of ['showCoordinates', 'showLegalMoves']) {
      if (p[key] === undefined) continue;
      if (typeof p[key] !== 'boolean') throw new HttpError(400, `Invalid ${key}`);
      clean[key] = p[key];
    }
    await db.updateRow(DB_ID, COL_USERS, callerId, { chessPrefsJson: JSON.stringify(clean) });
    return {};
  },

  async setFcmToken({ db, callerId, body }) {
    const token = body.token;
    if (token !== null && (typeof token !== 'string' || token.length === 0 || token.length > 512)) {
      throw new HttpError(400, 'Invalid token');
    }
    await db.updateRow(DB_ID, COL_USERS, callerId, { fcmToken: token });
    // Ein Gerät = ein Token = ein Konto: denselben Token bei anderen Konten
    // entfernen (Gerät ohne Abmelden weitergegeben, Altlasten von vor dem
    // Logout-Fix) — sonst bekommt das Gerät weiter fremde Pushes.
    if (token) {
      const { rows: documents } = await db.listRows(DB_ID, COL_USERS, [
        Query.equal('fcmToken', token),
        Query.limit(25),
      ]);
      await Promise.all(documents
        .filter((u) => u.$id !== callerId)
        .map((u) => db.updateRow(DB_ID, COL_USERS, u.$id, { fcmToken: null })));
    }
    return {};
  },

  // Bei jedem Start der Web-App mit eingeschalteten Benachrichtigungen erneut
  // aufgerufen: Der Browser kann das Abo austauschen, und `lastSeenAt` zeigt,
  // welche Geräte noch benutzt werden.
  async addWebPush({ db, callerId, body }) {
    // Abo mit anderem Schlüssel (Web-App und Server nicht auf gleichem Stand)
    // ließe sich nie zustellen → gleich ablehnen statt still nichts zu senden.
    if (!process.env.VAPID_PUBLIC_KEY || body.vapidKey !== process.env.VAPID_PUBLIC_KEY) {
      throw new HttpError(409, 'vapid_key_mismatch');
    }
    const row = { uid: callerId, ...cleanSubscription(body.subscription), lastSeenAt: new Date().toISOString() };
    const rowId = pushRowId(row.endpoint);
    // Gleicher Browser, anderes Konto (ohne Abmelden gewechselt): die Zeile
    // geht auf den neuen Nutzer über, der alte bekommt hier nichts mehr.
    try {
      await db.updateRow(DB_ID, COL_PUSH, rowId, row);
    } catch (e) {
      if (e?.code !== 404) throw e;
      try {
        await db.createRow(DB_ID, COL_PUSH, rowId, row, []);
      } catch (e2) {
        if (e2?.code !== 409) throw e2; // paralleler Aufruf war schneller
        await db.updateRow(DB_ID, COL_PUSH, rowId, row);
      }
    }
    const { rows } = await db.listRows(DB_ID, COL_PUSH, [Query.equal('uid', callerId), Query.limit(100)]);
    const surplus = rows
      .filter((r) => r.$id !== rowId)
      .sort((a, b) => new Date(b.lastSeenAt) - new Date(a.lastSeenAt))
      .slice(MAX_PUSH_DEVICES - 1);
    await Promise.all(surplus.map((r) => db.deleteRow(DB_ID, COL_PUSH, r.$id).catch(() => {})));
    return {};
  },

  async removeWebPush({ db, callerId, body }) {
    if (body.all === true) {
      // „Auf allen Geräten abmelden“. addWebPush hält höchstens MAX_PUSH_DEVICES
      // Einträge; die Schleife fängt parallele Anmeldungen mit ab.
      while (true) {
        const { rows } = await db.listRows(DB_ID, COL_PUSH, [Query.equal('uid', callerId), Query.limit(100)]);
        await Promise.all(rows.map((r) => db.deleteRow(DB_ID, COL_PUSH, r.$id).catch((e) => {
          if (e?.code !== 404) throw e;
        })));
        if (rows.length < 100) return {};
      }
    }
    if (typeof body.endpoint !== 'string' || !body.endpoint) throw new HttpError(400, 'endpoint required');
    const rowId = pushRowId(body.endpoint);
    try {
      const row = await db.getRow(DB_ID, COL_PUSH, rowId);
      // Gehört der Browser inzwischen einem anderen Konto, bleibt dessen Abo.
      if (row.uid === callerId) await db.deleteRow(DB_ID, COL_PUSH, rowId);
    } catch (e) {
      if (e?.code !== 404) throw e;
    }
    return {};
  },

  async setChildAlertInterval({ db, callerId, body }) {
    const interval = requireInterval(body.interval);
    const memberId = await ownMemberId(db, body.orgId, callerId);
    await db.updateRow(DB_ID, COL_MEMBERS, memberId, { childAlertInterval: interval });
    return {};
  },

  async setMessageInterval({ db, callerId, body }) {
    const interval = requireInterval(body.interval);
    const memberId = await ownMemberId(db, body.orgId, callerId);
    await db.updateRow(DB_ID, COL_MEMBERS, memberId, {
      messageAlertInterval: interval,
      notificationsEnabled: interval !== 'never',
    });
    return {};
  },

  async createOrganization({ db, teams, callerId, body, log, error }) {
    const name = cleanName(body.name);
    if (!ORG_TAGS.has(body.tag)) throw new HttpError(400, 'Invalid tag');

    const user = await db.getRow(DB_ID, COL_USERS, callerId);
    // Kind-Konten dürfen nie eine andere Rolle als `child` haben.
    if (user.isChild) throw new HttpError(403, 'child_account_role_locked');

    const orgId = ID.unique();
    const now = new Date().toISOString();
    const org = await db.createRow(DB_ID, COL_ORGS, orgId, {
      name,
      adminUid: callerId,
      tag: body.tag,
      memberUids: [callerId],
      createdAt: now,
      isArchived: false,
      keywords: [],
      messageRetentionDays: RETENTION_DEFAULT,
    }, [
      // Lesbar für die aktiven Mitglieder (Team org_<orgId>); schreiben nur
      // über org-action / admin-member-action (Phase 2).
      Permission.read(Role.team(`org_${orgId}`)),
    ]);
    // Gründer sofort ins Org-Team — sonst sieht er die eigene Org erst, wenn
    // sync-supervisor-team gelaufen ist.
    await addToOrgTeam(teams, orgId, callerId, error);

    await db.createRow(DB_ID, COL_MEMBERS, `${orgId}_${callerId}`, {
      orgId,
      uid: callerId,
      displayName: user.displayName,
      email: memberEmail(user, 'admin'),
      ...(user.photoUrl ? { photoUrl: user.photoUrl } : {}),
      role: 'admin',
      joinedAt: now,
      guardianUids: [],
      status: 'active',
      childAlertInterval: 'hourly',
      notificationsEnabled: true,
      messageAlertInterval: 'always',
      hideEmail: user.hideEmail ?? false,
      lastChildAlertAtJson: '{}',
    }, memberDocPerms(orgId, callerId));

    const memberships = parseJsonArray(user.membershipsJson);
    if (!memberships.some((m) => m.orgId === orgId)) memberships.push({ orgId, role: 'admin' });
    await db.updateRow(DB_ID, COL_USERS, callerId, { membershipsJson: JSON.stringify(memberships) });

    log(`createOrganization: ${orgId} by ${callerId}`);
    return { organization: org };
  },

  async respondClaim({ db, callerId, body, log }) {
    const { requestId, response } = body;
    if (typeof requestId !== 'string' || !requestId) throw new HttpError(400, 'requestId required');
    if (!['confirmed', 'rejected', 'cancelled'].includes(response)) {
      throw new HttpError(400, 'Invalid response');
    }
    let claim;
    try {
      claim = await db.getRow(DB_ID, COL_CLAIMS, requestId);
    } catch (_) {
      throw new HttpError(404, 'Claim not found');
    }
    // Bestätigen/Ablehnen nur das angefragte Kind, Zurückziehen nur der
    // Anfragende — sonst könnte sich ein Elternteil selbst bestätigen und
    // würde verifizierter Elternteil eines beliebigen Kontos.
    const allowed = response === 'cancelled' ? claim.fromUid === callerId : claim.toUid === callerId;
    if (!allowed) throw new HttpError(403, 'Forbidden');
    if (claim.status !== 'pending') throw new HttpError(409, `Claim is ${claim.status}`);
    if (response === 'confirmed' && claim.expiresAt && new Date(claim.expiresAt) < new Date()) {
      throw new HttpError(410, 'expired');
    }
    if (response === 'confirmed') {
      // Wer bestätigt, wird Kind-Konto: alle Org-Rollen werden zu `child`.
      // Ein Elternteil oder ein Admin/Moderator darf das nicht versehentlich
      // per Klick auslösen; ein Kind darf nicht Elternteil werden
      // (Release-Review 182).
      await assertCanBecomeChild(db, callerId);
      const from = await db.getRow(DB_ID, COL_USERS, claim.fromUid).catch(() => null);
      if (!from || from.isChild === true) throw new HttpError(409, 'requester_is_child');
    }
    // on-claim-confirmed reagiert auf das Update-Event.
    await db.updateRow(DB_ID, COL_CLAIMS, requestId, { status: response });
    log(`respondClaim: ${requestId} → ${response} by ${callerId}`);
    return {};
  },
  async sendClaim({ db, callerId, body, log }) {
    const email = String(body.email ?? '').toLowerCase().trim();
    if (!email || email.length > 254 || !EMAIL_RE.test(email)) throw new HttpError(400, 'invalid_email');

    const me = await db.getRow(DB_ID, COL_USERS, callerId);
    // Kinder können keine Eltern-Anfragen stellen (Release-Review 182).
    if (me.isChild === true) throw new HttpError(403, 'child_cannot_claim');
    const { rows: documents } = await db.listRows(DB_ID, COL_USERS, [
      Query.equal('email', email),
      Query.limit(1),
    ]);
    const target = documents[0];
    if (!target) throw new HttpError(404, 'user_not_found');
    if (target.$id === callerId) throw new HttpError(400, 'cannot_claim_self');
    if ((me.verifiedParentUids ?? []).includes(target.$id)) throw new HttpError(400, 'cannot_claim_self');

    const { rows: open } = await db.listRows(DB_ID, COL_CLAIMS, [
      Query.equal('fromUid', callerId),
      Query.equal('status', 'pending'),
      Query.limit(100),
    ]);
    if (open.some((c) => c.toUid === target.$id)) throw new HttpError(409, 'already_exists');

    const now = new Date();
    const claim = await db.createRow(DB_ID, COL_CLAIMS, ID.unique(), {
      fromUid: callerId,
      fromName: me.displayName ?? '',
      fromEmail: me.email ?? '',
      toUid: target.$id,
      toEmail: email,
      status: 'pending',
      createdAt: now.toISOString(),
      expiresAt: new Date(now.getTime() + CLAIM_TTL_MS).toISOString(),
    }, claimPerms(callerId, target.$id));
    log(`sendClaim: ${claim.$id} ${callerId} → ${target.$id}`);
    // Nur die Claim-ID zurück — keine Daten des Ziels.
    return { requestId: claim.$id };
  },

  async listRelatives({ db, callerId }) {
    const me = await db.getRow(DB_ID, COL_USERS, callerId);
    // Nur gegenseitig bestätigte Verknüpfungen: solange users-Docs noch
    // client-schreibbar sind (bis Stufe 4), könnte jemand fremde UIDs in die
    // eigenen verified*Uids schreiben und so Profile auslesen.
    const children = (await loadUsers(db, me.verifiedChildUids))
      .filter((c) => (c.verifiedParentUids ?? []).includes(callerId));
    const parents = (await loadUsers(db, me.verifiedParentUids))
      .filter((p) => (p.verifiedChildUids ?? []).includes(callerId));

    const coParentIds = children.flatMap((c) => (c.verifiedParentUids ?? []).filter((u) => u !== callerId));
    const coParents = new Map((await loadUsers(db, coParentIds)).map((u) => [u.$id, u]));

    return {
      children: children.map((c) => ({
        ...publicProfile(c),
        // 'deleting' während ein Elternteil das Konto löscht (delete-account/startForChild).
        deletionStatus: c.deletionStatus ?? null,
        coParents: (c.verifiedParentUids ?? [])
          .filter((u) => u !== callerId && (coParents.get(u)?.verifiedChildUids ?? []).includes(c.$id))
          .map((u) => ({ uid: u, displayName: coParents.get(u).displayName ?? '' })),
      })),
      parents: parents.map(publicProfile),
    };
  },
};

// ── Hilfsfunktionen ─────────────────────────────────────────────────────────

/** users-Doc: nur der Eigentümer liest; schreiben nur Server-Functions. */
function userDocPerms(uid) {
  return [Permission.read(Role.user(uid))];
}

/**
 * Member-Doc: org-weit lesbar wie bisher (Phase 2 der Collection-Härtung
 * engt das auf ein Org-Team ein); schreiben nur Server-Functions.
 */
// ── Phase 2: Org-Team + Member-Doc-Rechte (gleich in admin-member-action,
// process-my-invitations, on-parent-consent, self-service, sync-supervisor-team)
function memberDocPerms(orgId, uid, guardianUids = []) {
  return [
    Permission.read(Role.team(`org_${orgId}`)),
    Permission.read(Role.user(uid)),
    ...[...new Set(guardianUids)].filter((g) => g && g !== uid).map((g) => Permission.read(Role.user(g))),
  ];
}

async function addToOrgTeam(teams, orgId, uid, logError) {
  const teamId = `org_${orgId}`;
  try {
    try {
      await teams.get(teamId);
    } catch (e) {
      if (e.code !== 404) throw e;
      await teams.create(teamId, `Org ${orgId}`);
    }
    await teams.createMembership(teamId, ['member'], undefined, uid);
  } catch (e) {
    if (e.code === 409) return;
    // Nicht fatal: sync-supervisor-team gleicht beim members-Event ab.
    logError(`addToOrgTeam ${teamId}/${uid}: ${e?.message}`);
  }
}

/** Wie on-claim-request: Anfragender liest/zieht zurück, Ziel liest/antwortet. */
// Darf `uid` durch Bestätigen einer Eltern-Anfrage zum Kind-Konto werden?
// Nicht, wenn es selbst verifizierte Kinder hat oder in einer Org aktiv
// Admin/Moderator ist (die Rollen würden still zu `child`).
async function assertCanBecomeChild(db, uid) {
  const me = await db.getRow(DB_ID, COL_USERS, uid);
  if ((me.verifiedChildUids ?? []).length > 0) throw new HttpError(409, 'is_parent');
  const { rows: documents } = await db.listRows(DB_ID, COL_MEMBERS, [
    Query.equal('uid', uid),
    Query.equal('role', ['admin', 'moderator']),
    Query.limit(5),
  ]);
  if (documents.some((m) => (m.status ?? 'active') === 'active')) {
    throw new HttpError(409, 'has_supervisor_role');
  }
}

// Kein `update` für irgendwen: Status ändert nur respondClaim (API-Key).
// Ein `update` für das Ziel erlaubte, `toUid` auf ein beliebiges Opfer
// umzuschreiben und es per `status: confirmed` zum Kind-Konto zu machen
// (Release-Review 224, K-A).
function claimPerms(fromUid, toUid) {
  return [
    Permission.read(Role.user(fromUid)),
    Permission.delete(Role.user(fromUid)),
    Permission.read(Role.user(toUid)),
  ];
}

/** users-Docs zu UIDs laden (dedupliziert, max. 20, fehlende übersprungen). */
async function loadUsers(db, uids) {
  const ids = [...new Set((Array.isArray(uids) ? uids : [])
    .filter((u) => typeof u === 'string' && u.length > 0))].slice(0, 20);
  const docs = await Promise.all(ids.map((u) => db.getRow(DB_ID, COL_USERS, u).catch(() => null)));
  return docs.filter(Boolean);
}

/** Was Verwandte voneinander sehen dürfen — nie fcmToken/membershipsJson/Settings. */
function publicProfile(u) {
  return {
    uid: u.$id,
    displayName: u.displayName ?? '',
    email: u.email ?? '',
    photoUrl: u.photoUrl ?? null,
  };
}

/** Standard-Anzeigename aus der E-Mail: nur der Teil vor dem @. */
function nameFromEmail(email) {
  return String(email ?? '').split('@')[0].trim();
}

function cleanName(raw) {
  if (typeof raw !== 'string') throw new HttpError(400, 'Invalid name');
  const name = raw.trim();
  if (name.length === 0) throw new HttpError(400, 'Name required');
  if (name.length > 100) throw new HttpError(400, 'Name too long');
  return name;
}

function requireInterval(v) {
  if (!INTERVALS.has(v)) throw new HttpError(400, 'Invalid interval');
  return v;
}

async function ownMemberId(db, orgId, uid) {
  if (typeof orgId !== 'string' || !orgId) throw new HttpError(400, 'orgId required');
  const memberId = `${orgId}_${uid}`;
  try {
    const m = await db.getRow(DB_ID, COL_MEMBERS, memberId);
    if (m.uid !== uid) throw new Error('uid mismatch');
  } catch (_) {
    throw new HttpError(404, 'Not a member of this organization');
  }
  return memberId;
}

/**
 * Alle eigenen Member-Docs (Index `uid_idx`) — auch die von Kindern, deren
 * membershipsJson nicht jede Org enthält.
 */
/** E-Mail fürs Member-Doc: leer bei hideEmail, Kind-Konto oder Kind-Rolle. */
function memberEmail(user, role) {
  if (!user || user.hideEmail || user.isChild || role === 'child') return '';
  return user.email ?? '';
}

async function updateOwnMemberDocs(db, uid, updates) {
  let cursor = null;
  while (true) {
    const q = [Query.equal('uid', uid), Query.limit(100)];
    if (cursor) q.push(Query.cursorAfter(cursor));
    const { rows: documents } = await db.listRows(DB_ID, COL_MEMBERS, q);
    await Promise.allSettled(
      documents.map((m) => db.updateRow(DB_ID, COL_MEMBERS, m.$id, updates)),
    );
    if (documents.length < 100) break;
    cursor = documents[documents.length - 1].$id;
  }
}

function parseJsonArray(raw) {
  if (!raw) return [];
  try {
    const v = JSON.parse(raw);
    return Array.isArray(v) ? v : [];
  } catch (_) {
    return [];
  }
}

const BUCKET_MEDIA = '6a02e524000954c9f1de';


/**
 * File-ID aus einer Media-URL — nur, wenn die URL per https auf DIESEN
 * Appwrite-Server und den Media-Bucket zeigt (Release-Review 224): sonst
 * laden alle Org-Mitglieder das Bild von einem fremden Host (IP-Abfluss).
 */
function ownMediaFileId(url) {
  let u;
  let ep;
  try {
    u = new URL(String(url));
    ep = new URL(String(process.env.APPWRITE_ENDPOINT || '').replace(/^http:\/\//, 'https://'));
  } catch (_) {
    return null;
  }
  if (u.protocol !== 'https:' || u.host !== ep.host || u.username || u.password) return null;
  const m = u.pathname.match(/^(?:\/v1)?\/storage\/buckets\/([^/]+)\/files\/([^/]+)\/view$/);
  if (!m || m[1] !== BUCKET_MEDIA) return null;
  return m[2];
}

/** Datei muss im Media-Bucket liegen und vom Aufrufer hochgeladen sein. */
async function requireOwnMediaFile(storage, url, callerId) {
  const fileId = ownMediaFileId(url);
  if (!fileId) throw new HttpError(400, 'Invalid photoUrl');
  let file;
  try {
    file = await storage.getFile(BUCKET_MEDIA, fileId);
  } catch (e) {
    if (e?.code === 404) throw new HttpError(400, 'Invalid photoUrl');
    throw e;
  }
  if (!(file.$permissions ?? []).includes(`delete("user:${callerId}")`)) {
    throw new HttpError(403, 'Not your image');
  }
}

/** Doc-ID eines Browser-Abos: Hash des Endpunkts (Appwrite-IDs: max. 36 Zeichen). */
function pushRowId(endpoint) {
  return crypto.createHash('sha256').update(endpoint).digest('hex').slice(0, 36);
}

/** Prüft ein PushSubscription-Objekt des Browsers und liefert die Felder der Zeile. */
function cleanSubscription(sub) {
  const bad = (what) => new HttpError(400, `Invalid subscription: ${what}`);
  const { endpoint, keys } = sub && typeof sub === 'object' ? sub : {};
  let url;
  try { url = new URL(endpoint); } catch (_) { throw bad('endpoint'); }
  if (typeof endpoint !== 'string' || endpoint.length > 1024 || url.protocol !== 'https:' ||
      url.port || url.username || url.password || !PUSH_HOSTS.some((re) => re.test(url.hostname))) {
    throw bad('endpoint');
  }
  const { p256dh, auth } = keys && typeof keys === 'object' ? keys : {};
  for (const [name, value, bytes] of [['p256dh', p256dh, 65], ['auth', auth, 16]]) {
    if (typeof value !== 'string' || !/^[A-Za-z0-9_-]+$/.test(value) ||
        Buffer.from(value, 'base64url').length !== bytes) throw bad(name);
  }
  try {
    // Wirft, wenn p256dh kein Punkt auf der Kurve ist (sonst scheitert jeder Versand).
    const ecdh = crypto.createECDH('prime256v1');
    ecdh.generateKeys();
    ecdh.computeSecret(Buffer.from(p256dh, 'base64url'));
  } catch (_) {
    throw bad('p256dh');
  }
  return { endpoint, p256dh, auth };
}
