const { Client, Databases, Storage, Query } = require('node-appwrite');
const { syncProfilePhoto } = require('./media-acl');

/**
 * Pflegt die Leserechte von Profilbildern im Media-Bucket
 * (docs/security/media-bucket-hardening.md §3).
 *
 * Trigger:
 *  - databases.guardian.collections.users.documents.*.update
 *    (photoUrl geändert über self-service/updateProfile, verifizierte
 *    Eltern/Kinder geändert über on-claim-confirmed/revoke-connection …)
 *  - databases.guardian.collections.members.documents.*.(create|update|delete)
 *    (Beitritt/Aktivierung/Austritt, Guardians geändert)
 *
 * Rechnet die ACL des Profilbilds jedes Mal komplett neu (Org-Teams aktiver
 * Mitgliedschaften + Guardians + verifizierte Verwandte + der Nutzer selbst)
 * und schreibt nur bei Abweichung. Der Client lädt Profilbilder nur mit
 * `read/delete user(self)` hoch; alles Weitere setzt ausschließlich diese
 * Function — und nur für Dateien, die der Nutzer selbst hochgeladen hat.
 */
module.exports = async ({ req, res, log, error }) => {
  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const doc = req.body ?? {};
  const event = req.headers['x-appwrite-event'] || '';
  const isUserEvent = event.includes('.collections.users.');
  const uid = isUserEvent ? doc.$id : doc.uid;
  if (!uid) return res.empty();

  // users-Updates ohne Profilbild (fcmToken, Einstellungen …) früh beenden.
  // Member-Events nicht: die photoUrl-Kopie im Member-Doc kann fehlen, Quelle
  // ist immer das users-Doc.
  if (isUserEvent && !doc.photoUrl) return res.empty();

  try {
    const result = await syncProfilePhoto({
      db: new Databases(client),
      storage: new Storage(client),
      Query,
      uid,
      log,
    });
    if (result !== 'unchanged' && result !== 'no-photo') log(`sync-media-acl ${uid}: ${result}`);
  } catch (e) {
    error(`sync-media-acl ${uid}: ${e?.message}`);
  }
  return res.empty();
};
