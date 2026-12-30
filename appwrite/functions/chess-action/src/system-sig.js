// Signatur für Systemnachrichten in chat_messages (Release-Review 338).
//
// Vorlage — Kopien liegen in chess-action, on-new-message und delete-account
// (jeweils src/system-sig.js) und müssen gleich bleiben.
//
// Warum: Clients dürfen Nachrichten anlegen (`create("users")`) und ihre
// eigenen ändern (`update user(self)`). Ohne Signatur konnte ein Client eine
// Nachricht als `type: 'system'` ohne eigenen `user:`-Eintrag anlegen oder
// eine geprüfte nachträglich umschreiben — und so Schach-Ergebnisse fälschen
// oder Inhalte am Keyword-/Guardian-Alarm vorbeischleusen. Server-Hinweise
// (chess-action) und von on-new-message geprüfte Gruppen-Hinweise tragen
// deshalb `systemSig`; on-new-message löscht Systemnachrichten, deren
// Signatur nicht zu den angezeigten Feldern passt.
const crypto = require('crypto');

const SIGNED_FIELDS = [
  'convId', 'type', 'senderUid', 'systemEvent', 'systemActorName',
  'systemTargetName', 'systemDetail', 'chessGameId', 'text',
];

function signingKey() {
  return process.env.SYSTEM_MESSAGE_SIGNING_KEY || process.env.APPWRITE_API_KEY || '';
}

/** HMAC über die Zeilen-ID und alle angezeigten Felder einer Systemnachricht. */
function systemMessageSignature(rowId, message) {
  const values = SIGNED_FIELDS.map((f) => String(message[f] ?? ''));
  return crypto.createHmac('sha256', signingKey())
    .update(JSON.stringify([String(rowId), ...values]))
    .digest('hex');
}

function hasValidSystemSignature(message) {
  const sig = message?.systemSig;
  if (typeof sig !== 'string' || sig.length !== 64 || !signingKey()) return false;
  const expected = systemMessageSignature(message.$id, message);
  return crypto.timingSafeEqual(Buffer.from(sig, 'utf8'), Buffer.from(expected, 'utf8'));
}

module.exports = { systemMessageSignature, hasValidSystemSignature };
