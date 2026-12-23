const crypto = require('crypto');
const { Client, TablesDB, Storage, Query } = require('node-appwrite');
const { sendToUsers } = require('./fcm');
const { messageInterval } = require('./notification-settings');
const { systemMessageSignature, hasValidSystemSignature } = require('./system-sig');

const DB_ID = 'guardian';
const COL_USERS = 'users';
const COL_ORGANIZATIONS = 'organizations';
const COL_MEMBERS = 'members';
const COL_CONVERSATIONS = 'conversations';

function cooldownElapsed(interval, lastAlertIso) {
  if (interval === 'always') return true;
  if (!lastAlertIso) return true;
  const cooldownMs = interval === 'hourly' ? 60 * 60 * 1000 : 24 * 60 * 60 * 1000;
  return Date.now() - new Date(lastAlertIso).getTime() >= cooldownMs;
}

function buildNotifBody(message, senderName) {
  const imageCount = Array.isArray(message.imageUrls) ? message.imageUrls.length : 0;
  if (imageCount > 1) return `${senderName} hat ${imageCount} Bilder gesendet`;
  if (message.imageUrl) return `${senderName} hat ein Bild gesendet`;
  if (message.audioUrl) return `${senderName} hat eine Sprachnachricht gesendet`;
  if (message.fileUrl)  return `${senderName} hat eine Datei gesendet`;
  if (message.type === 'poll') return `${senderName} hat eine Umfrage gestartet`;
  return `${senderName} hat geschrieben`;
}

/** uid des Clients, der die Nachricht angelegt hat (`user:`-Eintrag der ACL), sonst null. */
function clientAuthor(message) {
  for (const p of message.$permissions ?? []) {
    const m = /^\w+\("user:([^")/]+)"\)$/.exec(p);
    if (m) return m[1];
  }
  return null;
}

// ── Keyword-Prüfung (auch nach dem Bearbeiten) ──────────────────────────────
// Der Autor darf seine Nachricht per ACL ändern. Damit ein nachträglich
// eingefügtes Keyword nicht am Alarm vorbeigeht, prüft diese Function auch
// Updates (Release-Review 338). `keywordSig` (HMAC über Zeilen-ID + Text)
// merkt sich, für welchen Text schon alarmiert wurde — sonst löste jede
// Reaktion auf eine Nachricht mit Keyword erneut einen Alarm aus. Der Client
// kann die Signatur nicht berechnen, also auch keinen Alarm unterdrücken.

function keywordSignature(rowId, text) {
  const key = process.env.SYSTEM_MESSAGE_SIGNING_KEY || process.env.APPWRITE_API_KEY || '';
  return crypto.createHmac('sha256', key)
    .update(JSON.stringify(['keyword', String(rowId), String(text ?? '')]))
    .digest('hex');
}

function matchKeyword(org, text) {
  const textLower = (text ?? '').toLowerCase();
  if (!textLower) return null;
  return (org?.keywords ?? [])
    .map((k) => k.toLowerCase().trim())
    .filter((k) => k.length > 0)
    .find((kw) => textLower.includes(kw)) ?? null;
}

/** Alarmiert aktive Admins/Mods (außer dem Absender) und merkt den Text. */
async function sendKeywordAlert(db, { message, convId, chatTitle, keyword, alertUids, edited }, log, error) {
  if (alertUids.length > 0) {
    await sendToUsers(
      db,
      alertUids,
      '⚠️ Keyword erkannt',
      edited
        ? `Keyword "${keyword}" wurde in ${chatTitle} in einer bearbeiteten Nachricht erkannt`
        : `Keyword "${keyword}" wurde in ${chatTitle} erkannt`,
      { convId, chatTitle, keyword },
      log,
      error,
      // Eigenes Tag je Nachricht, nicht die convId: sonst ersetzt der nächste
      // Push aus demselben Chat den Alarm auf dem Gerät.
      { tag: `keyword_${message.$id}` },
    );
  }
  await db.updateRow(DB_ID, 'chat_messages', message.$id, {
    keywordSig: keywordSignature(message.$id, message.text),
  }).catch((e) => error(`keywordSig ${message.$id} failed: ${e.message}`));
}

/** Update einer normalen Nachricht: nur die Keyword-Prüfung, keine Pushes. */
async function checkEditedMessage(db, message, log, error) {
  const { convId, senderUid } = message;
  if (!message.text || message.isDeleted || message.archivedByUid) return;
  // Nur bearbeitete Nachrichten (die App setzt `editedAt`): sonst alarmierte
  // nach dem Deploy jede Reaktion auf eine alte Nachricht mit Keyword, und
  // das Anonymisieren (delete-account) ebenso.
  if (!message.editedAt) return;
  if (message.keywordSig === keywordSignature(message.$id, message.text)) return;
  // Gleiche Absenderprüfung wie bei create
  const perms = message.$permissions ?? [];
  const author = perms.map((p) => p.match(/^update\("user:([^"/]+)"\)$/)?.[1]).find(Boolean);
  if (!perms.includes(`read("team:${convId}")`) || author !== senderUid) return;
  const conv = await db.getRow(DB_ID, COL_CONVERSATIONS, convId).catch(() => null);
  if (!conv?.orgId || conv.status !== 'approved') return;
  const org = await db.getRow(DB_ID, COL_ORGANIZATIONS, conv.orgId).catch(() => null);
  const keyword = matchKeyword(org, message.text);
  if (!keyword) return;
  const supervisors = await db.listRows(DB_ID, COL_MEMBERS, [
    Query.equal('orgId', conv.orgId),
    Query.equal('role', ['admin', 'moderator']),
    Query.limit(500),
  ]).catch(() => ({ rows: [] }));
  const alertUids = supervisors.rows
    .filter((m) => (m.status ?? 'active') === 'active' && m.uid !== senderUid)
    .map((m) => m.uid);
  const sender = supervisors.rows.find((m) => m.uid === senderUid)
    ?? await db.getRow(DB_ID, COL_MEMBERS, `${conv.orgId}_${senderUid}`).catch(() => null);
  const chatTitle = conv.name ?? sender?.displayName ?? 'Unbekannt';
  log(`Keyword "${keyword}" found in edited message ${message.$id} in conv ${convId}`);
  await sendKeywordAlert(db, { message, convId, chatTitle, keyword, alertUids, edited: true }, log, error);
}

const CLIENT_SYSTEM_EVENTS = new Set(['memberAdded', 'memberRemoved']);

/**
 * Prüft eine vom Client angelegte Systemnachricht. Erlaubt sind nur die
 * Gruppen-Hinweise der App: Ereignis aus der Whitelist, keine Inhalte/Medien,
 * Akteur = Autor, Ziel = Name eines Mitglieds der Org. Liefert den Grund für
 * die Ablehnung oder null.
 */
async function invalidClientSystemMessage(db, message, author) {
  if (message.type !== 'system' || message.senderUid !== 'system') return 'not a system message';
  if (!CLIENT_SYSTEM_EVENTS.has(message.systemEvent)) return `event ${message.systemEvent}`;
  if (message.text || message.imageUrl || message.audioUrl || message.fileUrl
      || message.pollId || message.chessGameId
      || (Array.isArray(message.imageUrls) && message.imageUrls.length)) {
    return 'content';
  }
  let conv;
  try {
    conv = await db.getRow(DB_ID, COL_CONVERSATIONS, message.convId);
  } catch (_) {
    return 'conversation not found';
  }
  const names = new Map(); // uid → displayName
  let cursor = null;
  for (let i = 0; i < 20; i++) {
    const page = await db.listRows(DB_ID, COL_MEMBERS, [
      Query.equal('orgId', conv.orgId),
      Query.limit(100),
      ...(cursor ? [Query.cursorAfter(cursor)] : []),
    ]);
    for (const m of page.rows) names.set(m.uid, m.displayName ?? '');
    if (page.rows.length < 100) break;
    cursor = page.rows[page.rows.length - 1].$id;
  }
  if (!names.has(author)) return 'author not a member';
  // Die App setzt den Namen aus dem eigenen users-Doc; meist = Member-Name.
  const actor = message.systemActorName ?? '';
  if (actor !== names.get(author)) {
    const user = await db.getRow(DB_ID, COL_USERS, author).catch(() => null);
    if (actor !== (user?.displayName ?? '')) return 'actor name';
  }
  if (![...names.values()].includes(message.systemTargetName ?? '')) return 'target name';
  return null;
}

// Vorschautext wie zuvor im Client (chat_service.dart).
function buildPreview(message) {
  const imageCount = Array.isArray(message.imageUrls) ? message.imageUrls.length : 0;
  if (message.type === 'poll') return String(message.text ?? '').substring(0, 200);
  if (imageCount > 1) return `[${imageCount} Bilder]`;
  if (message.imageUrl) return '[Bild]';
  if (message.audioUrl) return '🎤 Sprachnachricht';
  if (message.fileUrl) return `📎 ${message.fileName ?? 'Datei'}`;
  const text = String(message.text ?? '');
  return text.length > 200 ? `${text.substring(0, 200)}…` : text;
}

module.exports = async ({ req, res, log, error }) => {
  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const db = new TablesDB(client);

  const message = req.body;
  if (!message || !message.$id) {
    error('No document in payload');
    return res.empty();
  }

  const event = req.headers?.['x-appwrite-event'] || '';
  const isUpdate = event.endsWith('.update');

  // System-Nachrichten: keine Pushes/Alarme. Sie sind nur echt, wenn sie eine
  // gültige Signatur tragen (functions/_shared/system-sig.js): Server-Hinweise
  // (chess-action) signieren beim Anlegen, Gruppen-Hinweise der App
  // (`memberAdded`/`memberRemoved`, mit `user:`-Eintrag) signiert diese
  // Function nach der Prüfung. Alles andere wird gelöscht — sonst umgeht eine
  // als „system“ markierte Nachricht Keyword- und Guardian-Alarm oder fälscht
  // Hinweise wie Schach-Ergebnisse (Release-Review 254 und 338). Geprüft wird
  // auch bei Änderungen: der Autor darf seine Nachricht per ACL ändern und
  // könnte sie sonst nachträglich umschreiben.
  if (message.type === 'system' || message.senderUid === 'system') {
    if (hasValidSystemSignature(message)) return res.empty();
    const author = clientAuthor(message);
    let reason;
    if (!author) {
      // Ohne `user:`-Eintrag kann nur der Server die Zeile ändern (z. B.
      // Reaktionen auf alte, noch unsignierte Schach-Hinweise) → nur neu
      // angelegte, unsignierte sind Fälschungen.
      if (isUpdate) return res.empty();
      reason = 'unsigned system message';
    } else if (isUpdate && message.systemSig) {
      reason = 'changed after check';
    } else {
      // Neu angelegt oder vor der Signatur angelegt (alter Bestand): prüfen.
      reason = await invalidClientSystemMessage(db, message, author);
    }
    if (reason) {
      log(`Deleting system message ${message.$id} by ${author ?? '?'}: ${reason}`);
      await db.deleteRow(DB_ID, 'chat_messages', message.$id)
        .catch((e) => error(`Delete ${message.$id} failed: ${e.message}`));
    } else {
      await db.updateRow(DB_ID, 'chat_messages', message.$id, {
        systemSig: systemMessageSignature(message.$id, message),
      }).catch((e) => error(`Sign ${message.$id} failed: ${e.message}`));
    }
    return res.empty();
  }

  // Bearbeitete Nachrichten (Text, Reaktionen, Löschen): keine erneuten
  // Pushes, aber Keyword-Prüfung des neuen Texts.
  if (isUpdate) {
    await checkEditedMessage(db, message, log, error);
    return res.empty();
  }

  const { convId, senderUid } = message;

  // Conversation laden
  let conv;
  try {
    conv = await db.getRow(DB_ID, COL_CONVERSATIONS, convId);
  } catch (e) {
    error(`Conversation ${convId} error: code=${e.code} msg=${e.message}`);
    return res.empty();
  }
  // orgId immer aus der Conversation, nie aus der (client-geschriebenen)
  // Nachricht — sonst umgeht eine falsche orgId Guardian-Alarm und
  // Keyword-Prüfung (Release-Review 182).
  const orgId = conv.orgId;

  // Absender verifizieren: Nachrichten-ACL muss `read team(convId)` enthalten
  // (ein Client kann nur Rollen granten, die er hat → er war im Conv-Team) und
  // der Autor laut ACL muss `senderUid` sein. Sonst könnte jeder mit einer
  // fremden convId die Chatvorschau ändern oder Pushes auslösen.
  const msgPerms = message.$permissions ?? [];
  const author = msgPerms
    .map((p) => p.match(/^update\("user:([^"/]+)"\)$/)?.[1])
    .find(Boolean);
  if (!msgPerms.includes(`read("team:${convId}")`) || author !== senderUid) {
    error(`Message ${message.$id}: sender ${senderUid} not verified for conv ${convId} — ignored`);
    return res.empty();
  }

  // Media-Bucket-Härtung: Anhänge alter Apps (read(any)) auf team(convId)
  // umstellen. Neue Apps setzen das schon beim Upload → meist kein Schreibzugriff.
  await secureMessageMedia(new Storage(client), message, convId, author, log, error);

  // Nachrichten in nicht genehmigten (pending/abgelehnten/archivierten) Chats:
  // keine Vorschau, keine Pushes — die Genehmigung durch Guardian/Aufsicht
  // muss vor jedem Inhalt stehen (Release-Review 182, H4).
  if (conv.status !== 'approved') {
    log(`Message ${message.$id} in conv ${convId} with status ${conv.status} — no preview/push`);
    return res.empty();
  }

  // Chatvorschau setzen (früher Client-Update auf die Conversation; die ist
  // jetzt nur noch lesbar). Ältere Nachrichten überschreiben keine neueren.
  // sentAt ist ein Client-Feld → höchstens der Server-Zeitpunkt $createdAt,
  // sonst friert ein Datum in der Zukunft die Vorschau ein.
  const created = message.$createdAt ?? new Date().toISOString();
  const sentAt = message.sentAt && new Date(message.sentAt) <= new Date(created)
    ? message.sentAt
    : created;
  if (!conv.lastMessageAt || new Date(conv.lastMessageAt) <= new Date(sentAt)) {
    try {
      await db.updateRow(DB_ID, COL_CONVERSATIONS, convId, {
        lastMessage: buildPreview(message),
        lastMessageAt: sentAt,
      });
    } catch (e) {
      error(`Failed to update lastMessage of ${convId}: ${e.message}`);
    }
  }

  const participantUids = conv.participantUids ?? [];
  const recipientUids = participantUids.filter((uid) => uid !== senderUid);
  if (recipientUids.length === 0) return res.empty();

  // Parallel: Member-Docs + User-Docs (inkl. Absender für Namens-Lookup)
  const allUidsToFetch = [...new Set([...recipientUids, senderUid])];

  const [memberMap, userMap] = await Promise.all([
    // Members paginiert laden
    (async () => {
      const map = {};
      if (!orgId) return map;
      let lastId = null;
      while (true) {
        const queries = [Query.equal('orgId', orgId), Query.limit(500)];
        if (lastId) queries.push(Query.cursorAfter(lastId));
        const result = await db.listRows(DB_ID, COL_MEMBERS, queries);
        result.rows.forEach((doc) => { map[doc.uid] = doc; });
        if (result.rows.length < 500) break;
        lastId = result.rows[result.rows.length - 1].$id;
      }
      return map;
    })(),
    // User-Docs parallel laden
    (async () => {
      const snaps = await Promise.all(
        allUidsToFetch.map((uid) => db.getRow(DB_ID, COL_USERS, uid).catch(() => null))
      );
      const map = {};
      snaps.forEach((snap) => { if (snap) map[snap.$id] = snap; });
      return map;
    })(),
  ]);

  const senderName = userMap[senderUid]?.displayName ?? 'Unbekannt';
  const chatTitle = conv.name ?? senderName;
  const notifTitle = conv.name ? `${conv.name}: ${senderName}` : senderName;
  // Kein Nachrichteninhalt im FCM-Payload (Datenschutz)
  const notifBody = buildNotifBody(message, senderName);

  // ── Block 1: Standard-Nachrichten-Benachrichtigungen ─────────────────────────
  const uidsToNotify = [];
  const cooldownUpdateUids = [];

  for (const uid of recipientUids) {
    const memberData = memberMap[uid];
    const userData = userMap[uid];
    if (!userData) continue;
    if (memberData?.notificationsEnabled === false) continue;

    const interval = messageInterval(memberData, userData);
    if (interval === 'never') continue;

    if (interval !== 'always' && memberData) {
      const lastAlertMap = memberData.lastMessageAlertAtJson
        ? JSON.parse(memberData.lastMessageAlertAtJson)
        : {};
      if (!cooldownElapsed(interval, lastAlertMap[convId])) {
        log(`Skipping ${uid} (interval=${interval}, cooldown active)`);
        continue;
      }
    }

    uidsToNotify.push(uid);
    if (interval !== 'always' && orgId && memberData) cooldownUpdateUids.push(uid);
  }

  // Ob jemand überhaupt ein Gerät hat (App oder Web-App), weiß erst sendToUsers.
  let reached = new Set();
  if (uidsToNotify.length > 0) {
    reached = await sendToUsers(db, uidsToNotify, notifTitle, notifBody, { convId, chatTitle }, log, error, { tag: convId });
    log(`Block1: reached ${reached.size} of ${uidsToNotify.length} recipient(s)`);
  }

  // Cooldown-Timestamps persistieren — nur wo ein Push ankam: Ohne Gerät ist
  // nichts „verbraucht“, und es spart Schreibzugriffe.
  const cooldownReached = cooldownUpdateUids.filter((uid) => reached.has(uid));
  if (cooldownReached.length > 0) {
    await Promise.all(
      cooldownReached.map(async (uid) => {
        const memberId = `${orgId}_${uid}`;
        const memberData = memberMap[uid];
        const lastAlertMap = memberData?.lastMessageAlertAtJson
          ? JSON.parse(memberData.lastMessageAlertAtJson)
          : {};
        lastAlertMap[convId] = new Date().toISOString();
        try {
          await db.updateRow(DB_ID, COL_MEMBERS, memberId, {
            lastMessageAlertAtJson: JSON.stringify(lastAlertMap),
          });
        } catch (err) {
          error(`Failed to update lastMessageAlertAtJson for ${uid}: ${err.message}`);
        }
      })
    );
  }

  // ── Block 2: Guardian-Kind-Aktivitäts-Benachrichtigung ───────────────────────
  if (orgId) {
    const childUids = participantUids.filter((uid) => memberMap[uid]?.role === 'child');
    const guardianTasks = [];

    const nameOf = (uid) =>
      memberMap[uid]?.displayName ?? userMap[uid]?.displayName ?? 'Unbekannt';
    const isGroup = conv.isGroup === true || !!conv.name;

    for (const childUid of childUids) {
      const childData = memberMap[childUid];
      const guardianUidList = childData?.guardianUids ?? [];
      const childName = childData?.displayName ?? 'Kind';
      const childSent = senderUid === childUid;
      // Klar machen, dass es um einen überwachten Chat des Kindes geht — der
      // Guardian ist selbst kein Teilnehmer. Bei Direkt-Chats den Namen des
      // Gegenübers nennen statt eines „Chat-Titels" (der dort nur der Absender-
      // name wäre: „Kassandra … in Kassandra").
      let guardianBody;
      if (isGroup) {
        guardianBody = childSent
          ? `${childName} hat in der Gruppe „${conv.name}“ geschrieben`
          : `Neue Nachricht von ${senderName} in der Gruppe „${conv.name}“`;
      } else {
        const partnerUid = childSent
          ? participantUids.find((uid) => uid !== childUid)
          : senderUid;
        guardianBody = childSent
          ? `${childName} hat ${nameOf(partnerUid)} geschrieben`
          : `${senderName} hat ${childName} geschrieben`;
      }

      for (const guardianUid of guardianUidList) {
        if (guardianUid === senderUid) continue;
        const guardianData = memberMap[guardianUid];
        if (!guardianData) continue;

        const interval = guardianData.childAlertInterval ?? 'hourly';
        if (interval === 'never') continue;

        const lastAlertMap = guardianData.lastChildAlertAtJson
          ? JSON.parse(guardianData.lastChildAlertAtJson)
          : {};
        if (!cooldownElapsed(interval, lastAlertMap[childUid])) continue;

        guardianTasks.push((async () => {
          await sendToUsers(
            db,
            [guardianUid],
            `👁 Überwachter Chat: ${childName}`,
            guardianBody,
            { convId, chatTitle },
            log,
            error,
            { tag: convId },
          );
          const guardianMemberId = `${orgId}_${guardianUid}`;
          lastAlertMap[childUid] = new Date().toISOString();
          try {
            await db.updateRow(DB_ID, COL_MEMBERS, guardianMemberId, {
              lastChildAlertAtJson: JSON.stringify(lastAlertMap),
            });
          } catch (err) {
            error(`Failed to update lastChildAlertAtJson for ${guardianUid}: ${err.message}`);
          }
        })());
      }
    }

    await Promise.all(guardianTasks);
  }

  // ── Block 3: Keyword-Monitoring ───────────────────────────────────────────────
  if (!orgId) return res.empty();

  let org;
  try {
    org = await db.getRow(DB_ID, COL_ORGANIZATIONS, orgId);
  } catch (_) {
    return res.empty();
  }

  const matchedKeyword = matchKeyword(org, message.text);
  if (!matchedKeyword) return res.empty();

  log(`Keyword "${matchedKeyword}" found in conv ${convId}`);

  // Aufsicht nur aus den Member-Docs (aktive Admins + Moderatoren) — nie aus
  // org.adminUid, das ist bis Phase 2 client-beschreibbar.
  const alertUids = Object.entries(memberMap)
    .filter(([uid, data]) => (data.role === 'moderator' || data.role === 'admin')
      && (data.status ?? 'active') === 'active' && uid !== senderUid)
    .map(([uid]) => uid);

  // Auch ohne Empfänger keywordSig setzen: sonst alarmiert die erste
  // Reaktion (Update) nachträglich.
  await sendKeywordAlert(db, { message, convId, chatTitle, keyword: matchedKeyword, alertUids, edited: false }, log, error);

  log(`Block3: sent ${alertUids.length} keyword alert(s) for "${matchedKeyword}"`);
  return res.empty();
};

const BUCKET_MEDIA = '6a02e524000954c9f1de';

/**
 * Datei-ACLs der Anhänge einer Nachricht auf Soll bringen
 * (docs/security/media-bucket-hardening.md §3): lesen dürfen team(convId) und
 * der Uploader. Nur Dateien, die der verifizierte Autor selbst hochgeladen hat
 * (`delete("user:<autor>")`) — eine fremde File-ID in einer Nachricht öffnet
 * nie eine fremde Datei für diesen Chat. Weitere read-Rollen (z. B. ein
 * zweiter Chat, in dem der Autor dieselbe Datei gepostet hat) bleiben, nur
 * `any`/`users` fallen weg.
 */
async function secureMessageMedia(storage, message, convId, author, log, error) {
  const urls = [message.imageUrl, ...(message.imageUrls ?? []), message.audioUrl, message.fileUrl]
    .filter(Boolean);
  const ids = [...new Set(urls
    .map((u) => String(u).match(/\/storage\/buckets\/([^/?\s]+)\/files\/([^/?\s]+)\/view(?:\?|$)/))
    .filter((m) => m && m[1] === BUCKET_MEDIA)
    .map((m) => m[2]))];
  for (const id of ids) {
    try {
      const file = await storage.getFile(BUCKET_MEDIA, id);
      const perms = file.$permissions ?? [];
      if (!perms.includes(`delete("user:${author}")`)) {
        log(`Anhang ${id} in ${message.$id} stammt nicht vom Autor — ACL unverändert`);
        continue;
      }
      const wanted = [`read("team:${convId}")`, `read("user:${author}")`];
      const next = [...new Set([
        ...perms.filter((p) => p !== 'read("any")' && p !== 'read("users")'),
        ...wanted,
      ])];
      if (next.length === perms.length && next.every((p) => perms.includes(p))) continue;
      await storage.updateFile(BUCKET_MEDIA, id, undefined, next);
      log(`Anhang ${id}: ACL auf team(${convId}) gesetzt`);
    } catch (e) {
      if (e?.code !== 404) error(`secureMessageMedia ${id}: ${e?.message}`);
    }
  }
}
