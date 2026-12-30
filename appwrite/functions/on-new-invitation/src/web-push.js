/**
 * Web Push für die Web-App (Standard-Web-Push mit VAPID, ohne Firebase) —
 * docs/features/web-push.md.
 *
 * Vorlage — Kopien liegen neben jeder src/fcm.js und müssen gleich bleiben
 * (geprüft in test-functions-mock.cjs). Aufgerufen wird nur `sendToUsers` aus
 * fcm.js; das verteilt auf FCM (Android) und Web Push.
 *
 * Benötigte Env-Vars (ohne sie passiert hier nichts):
 *   VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY   aus generate-vapid-keys.js
 */

const crypto = require('crypto');

const DB_ID = 'guardian';
const COL_SUBSCRIPTIONS = 'push_subscriptions';
const WEB_APP_URL = 'https://app.guardian-com.de';
const PAGE = 100;            // Appwrite: höchstens 100 Werte je Query.equal
const PARALLEL = 20;
const TIMEOUT_MS = 5000;
const TTL_SECONDS = 24 * 60 * 60;

/** Seite, die ein Tippen auf die Benachrichtigung öffnet (Routen der App). */
function targetPath(data) {
  const d = data ?? {};
  const id = (v) => encodeURIComponent(String(v));
  if (d.type === 'new_announcement' && d.orgId) return `/org/${id(d.orgId)}`;
  if (d.type === 'chess' && d.gameId) return `/chess/${id(d.gameId)}`;
  if (['claim_request', 'claim_confirmed', 'org_invite_consent'].includes(d.type)) return '/relationships';
  if (d.convId) return `/chat/${id(d.convId)}`;
  return '/organizations';
}

const cut = (value, max) => {
  const chars = [...String(value ?? '')];
  return chars.length > max ? `${chars.slice(0, max - 1).join('')}…` : chars.join('');
};

/**
 * Nutzlast im Format „Declarative Web Push“ (8030): Safari zeigt sie notfalls
 * auch ohne Service Worker an, alle anderen Browser verarbeitet web/sw.js.
 */
function buildPayload(title, body, data, tag) {
  const path = targetPath(data);
  return JSON.stringify({
    web_push: 8030,
    notification: {
      title: cut(title, 120) || 'Guardian Com',
      body: cut(body, 300),
      lang: 'de',
      navigate: `${WEB_APP_URL}/?open=${encodeURIComponent(path)}`,
      ...(tag ? { tag } : {}),
      data: { path, type: String(data?.type ?? '') },
    },
  });
}

async function loadSubscriptions(db, uids) {
  const { Query } = require('node-appwrite');
  const unique = [...new Set(uids)];
  const out = [];
  for (let i = 0; i < unique.length; i += PAGE) {
    let cursor = null;
    while (true) {
      const queries = [Query.equal('uid', unique.slice(i, i + PAGE)), Query.limit(PAGE)];
      if (cursor) queries.push(Query.cursorAfter(cursor));
      const { rows } = await db.listRows(DB_ID, COL_SUBSCRIPTIONS, queries);
      out.push(...rows);
      if (rows.length < PAGE) break;
      cursor = rows[rows.length - 1].$id;
    }
  }
  return out;
}

/**
 * Sendet an alle angemeldeten Browser der Nutzer und löscht abgelaufene Abos.
 * Wirft nie — ein Fehler hier darf den Android-Push nicht stören.
 *
 * @returns {Promise<Set<string>>} uids, bei denen mindestens ein Browser erreicht wurde
 */
async function sendWebPush(db, uids, title, body, data, { tag } = {}, log, error) {
  const reached = new Set();
  const publicKey = process.env.VAPID_PUBLIC_KEY;
  const privateKey = process.env.VAPID_PRIVATE_KEY;
  if (!publicKey || !privateKey || !uids || uids.length === 0) return reached;

  try {
    const subscriptions = await loadSubscriptions(db, uids);
    if (subscriptions.length === 0) return reached;

    const webpush = require('web-push');
    const payload = buildPayload(title, body, data, tag);
    const options = {
      vapidDetails: { subject: WEB_APP_URL, publicKey, privateKey },
      TTL: TTL_SECONDS,
      urgency: 'high',
      timeout: TIMEOUT_MS,
      // Noch nicht zugestellte Pushes desselben Chats ersetzen (max. 32 Zeichen Base64url).
      ...(tag ? { topic: crypto.createHash('sha256').update(tag).digest('base64url').slice(0, 32) } : {}),
    };

    const sendOne = async (sub) => {
      try {
        await webpush.sendNotification(
          { endpoint: sub.endpoint, keys: { p256dh: sub.p256dh, auth: sub.auth } }, payload, options);
        reached.add(sub.uid);
        log?.(`WebPush OK uid=${sub.uid}`);
      } catch (e) {
        if (e?.statusCode === 404 || e?.statusCode === 410) {
          await db.deleteRow(DB_ID, COL_SUBSCRIPTIONS, sub.$id).catch(() => {});
          log?.(`Stale web push subscription removed for uid=${sub.uid}`);
        } else {
          // Nie den Endpunkt loggen: wer ihn kennt, kann das Gerät adressieren.
          error?.(`WebPush failed uid=${sub.uid} status=${e?.statusCode ?? '-'}: ${cut(e?.body || e?.code || e?.message, 200)}`);
        }
      }
    };
    for (let i = 0; i < subscriptions.length; i += PARALLEL) {
      await Promise.all(subscriptions.slice(i, i + PARALLEL).map(sendOne));
    }
  } catch (e) {
    error?.(`WebPush error: ${e?.message}`);
  }
  return reached;
}

module.exports = { sendWebPush, buildPayload, targetPath };
