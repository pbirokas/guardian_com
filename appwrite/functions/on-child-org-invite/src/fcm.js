/**
 * FCM v1 Helper für Appwrite Functions (node-16.0 / CommonJS)
 *
 * Benötigte Env-Vars:
 *   FCM_SERVICE_ACCOUNT_B64  Base64-kodiertes Firebase Service-Account-JSON
 *   FCM_PROJECT_ID           Firebase-Projekt-ID (z.B. guardian-app-b0f6c)
 *
 * Vorlage — Kopien liegen in jeder Function, die Pushes sendet, zusammen mit
 * web-push.js (Web-App), und müssen gleich bleiben (geprüft in
 * test-functions-mock.cjs).
 *
 * Verwendung:
 *   const { sendToUsers } = require('./fcm');
 *   await sendToUsers(db, ['uid1', 'uid2'], 'Titel', 'Text', { convId: '...' }, log, error);
 */

const https = require('https');
const { GoogleAuth } = require('google-auth-library');
const { sendWebPush } = require('./web-push');

let _auth = null;

function getAuth() {
  if (_auth) return _auth;
  const raw = Buffer.from(process.env.FCM_SERVICE_ACCOUNT_B64, 'base64').toString('utf8');
  const credentials = JSON.parse(raw);
  _auth = new GoogleAuth({
    credentials,
    scopes: ['https://www.googleapis.com/auth/firebase.messaging'],
  });
  return _auth;
}

async function fcmSend(token, title, notifBody, data, tag) {
  const accessToken = await getAuth().getAccessToken();
  const projectId = process.env.FCM_PROJECT_ID;

  const payload = JSON.stringify({
    message: {
      token,
      notification: { title, body: notifBody },
      data: Object.fromEntries(
        Object.entries(data || {}).map(([k, v]) => [k, String(v)])
      ),
      android: {
        priority: 'high',
        notification: { channel_id: 'guardian_messages', tag },
      },
    },
  });

  return new Promise((resolve, reject) => {
    const options = {
      hostname: 'fcm.googleapis.com',
      path: `/v1/projects/${projectId}/messages:send`,
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(payload),
      },
    };

    const req = https.request(options, (res) => {
      let responseData = '';
      res.on('data', (chunk) => { responseData += chunk; });
      res.on('end', () => {
        try {
          resolve({ statusCode: res.statusCode, body: JSON.parse(responseData) });
        } catch (e) {
          reject(new Error(`FCM parse error: ${responseData}`));
        }
      });
    });
    req.on('error', reject);
    req.write(payload);
    req.end();
  });
}

/**
 * Sendet einen Push an alle Geräte der Nutzer: Android über FCM
 * (`users.fcmToken`), Web-App über Web Push (`push_subscriptions`).
 * Abgelaufene Tokens/Abos werden entfernt.
 *
 * @param {TablesDB} db      Initialisiertes node-appwrite TablesDB-Objekt
 * @param {string[]}  uids    Liste von User-UIDs
 * @param {string}    title
 * @param {string}    body
 * @param {object}    data    Zusätzliche Payload-Felder (werden zu Strings konvertiert)
 * @param {Function}  log     Appwrite log-Funktion
 * @param {Function}  error   Appwrite error-Funktion
 * @param {object}    [options]
 * @param {string}    [options.tag]  Pushes mit gleichem Tag ersetzen sich auf dem Gerät
 * @returns {Promise<Set<string>>} uids, bei denen mindestens ein Gerät erreicht wurde
 */
async function sendToUsers(db, uids, title, body, data, log, error, { tag } = {}) {
  if (!uids || uids.length === 0) return new Set();
  const [fcm, web] = await Promise.all([
    sendFcm(db, uids, title, body, data, tag, log, error),
    sendWebPush(db, uids, title, body, data, { tag }, log, error),
  ]);
  return new Set([...fcm, ...web]);
}

async function sendFcm(db, uids, title, body, data, tag, log, error) {
  const reached = new Set();

  const DB_ID = 'guardian';
  const COL_USERS = 'users';

  for (const uid of uids) {
    let userData;
    try {
      userData = await db.getRow(DB_ID, COL_USERS, uid);
    } catch (_) {
      continue;
    }

    const token = userData?.fcmToken;
    if (!token) continue;

    try {
      const result = await fcmSend(token, title, body, data, tag);

      if (result.statusCode === 200) {
        reached.add(uid);
        log?.(`FCM OK uid=${uid}`);
      } else {
        const errCode = result.body?.error?.details?.[0]?.errorCode;
        if (errCode === 'UNREGISTERED' || result.statusCode === 404) {
          await db.updateRow(DB_ID, COL_USERS, uid, { fcmToken: null });
          log?.(`Stale FCM token removed for uid=${uid}`);
        } else {
          error?.(`FCM failed uid=${uid} code=${errCode}: ${JSON.stringify(result.body?.error)}`);
        }
      }
    } catch (err) {
      error?.(`FCM request error uid=${uid}: ${err.message}`);
    }
  }
  return reached;
}

module.exports = { sendToUsers };
