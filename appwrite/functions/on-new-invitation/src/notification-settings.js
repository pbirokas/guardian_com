// Globale Benachrichtigungs-Einstellungen eines Nutzers auswerten
// (`users.notificationSettingsJson`, geschrieben von self-service/setNotificationSettings).
//
// Vorlage — Kopien liegen in on-new-message, on-new-conversation-request,
// on-new-invitation, on-child-org-invite und on-parent-consent (jeweils
// src/notification-settings.js) und müssen gleich bleiben (geprüft in
// test-functions-mock.cjs).

const INTERVALS = ['always', 'hourly', 'daily', 'never'];

/** Einstellungen aus dem users-Doc; fehlend oder kaputt → {} (= Standardwerte). */
function notificationSettings(user) {
  try {
    const parsed = JSON.parse(user?.notificationSettingsJson || '{}');
    return parsed && typeof parsed === 'object' && !Array.isArray(parsed) ? parsed : {};
  } catch (_) {
    return {};
  }
}

/**
 * Wirksames Intervall für neue Nachrichten. Eine Einschränkung in der Org
 * (`members.messageAlertInterval`) geht vor. `always` heißt dort „keine eigene
 * Einschränkung“ → globale Einstellung: Jedes Member-Doc wird mit `always`
 * angelegt, die globale Einstellung käme sonst nie zum Zug.
 */
function messageInterval(member, user) {
  const own = member?.messageAlertInterval;
  if (INTERVALS.includes(own) && own !== 'always') return own;
  const settings = notificationSettings(user);
  if (INTERVALS.includes(settings.newMessagesInterval)) return settings.newMessagesInterval;
  // Sehr alte Apps: Schalter `newMessages` statt Intervall (wie NotificationSettings.fromMap).
  return settings.newMessages === false ? 'never' : 'always';
}

/**
 * Nur die uids, die den Schalter [key] (`chatRequests`, `memberInvites`) nicht
 * ausgeschaltet haben. Lässt sich ein users-Doc nicht lesen, bleibt die uid
 * drin — lieber ein Push zu viel als eine verpasste Eltern-Anfrage.
 */
async function withSettingOn(db, uids, key) {
  const keep = await Promise.all(uids.map(async (uid) => {
    try {
      return notificationSettings(await db.getRow('guardian', 'users', uid))[key] !== false;
    } catch (_) {
      return true;
    }
  }));
  return uids.filter((_, i) => keep[i]);
}

module.exports = { notificationSettings, messageInterval, withSettingOn };
