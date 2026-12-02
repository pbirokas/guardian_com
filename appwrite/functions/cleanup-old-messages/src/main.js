const { Client, Databases, Storage, Query } = require('node-appwrite');

const DB_ID = 'guardian';
const BUCKET_MEDIA = '6a02e524000954c9f1de';
const COL_ORGANIZATIONS = 'organizations';
const COL_MESSAGES = 'chat_messages';
const COL_POLLS = 'polls';

const RETENTION_MIN = 30;
const RETENTION_MAX = 365;
const RETENTION_DEFAULT = 90;

module.exports = async ({ req, res, log, error }) => {
  const client = new Client()
    .setEndpoint(process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(process.env.APPWRITE_API_KEY);

  const db = new Databases(client);
  const storage = new Storage(client);
  const now = Date.now();
  let totalMessages = 0;
  const fileStats = { deleted: 0, skipped: 0 };
  let totalPolls = 0;

  // Alle Orgs laden (paginiert)
  let orgCursor = null;
  do {
    const orgQueries = [Query.limit(100)];
    if (orgCursor) orgQueries.push(Query.cursorAfter(orgCursor));
    const orgs = await db.listDocuments(DB_ID, COL_ORGANIZATIONS, orgQueries);

    for (const org of orgs.documents) {
      const retention = Math.min(
        Math.max(org.messageRetentionDays ?? RETENTION_DEFAULT, RETENTION_MIN),
        RETENTION_MAX
      );
      const cutoff = new Date(now - retention * 24 * 60 * 60 * 1000).toISOString();

      // Alte Nachrichten dieser Org löschen. KEIN cursorAfter: beim Löschen aller
      // Treffer würde der Cursor auf ein gerade gelöschtes Dokument zeigen
      // ("Document for the 'cursor' value not found"). Stattdessen wiederholt die
      // erste Seite holen, bis nichts mehr übrig ist.
      while (true) {
        const msgs = await db.listDocuments(DB_ID, COL_MESSAGES, [
          Query.equal('orgId', org.$id),
          Query.lessThan('sentAt', cutoff),
          Query.limit(100),
        ]);
        if (msgs.documents.length === 0) break;

        let deletedInPage = 0;
        for (const msg of msgs.documents) {
          try {
            // Anhänge zuerst: scheitert danach das Löschen des Dokuments, holt
            // der nächste Lauf es nach (Dateien sind dann schon weg = 404, ok).
            // Umgekehrt blieben die Dateien als Waisen ohne Referenz zurück.
            await deleteMessageFiles(storage, msg, fileStats, error);
            await db.deleteDocument(DB_ID, COL_MESSAGES, msg.$id);
            totalMessages++;
            deletedInPage++;
          } catch (err) {
            error(`Failed to delete message ${msg.$id}: ${err.message}`);
          }
        }

        // Guard: schlagen alle Löschungen einer Seite fehl, sonst Endlosschleife.
        if (deletedInPage === 0) {
          error(`cleanup: keine Nachricht in org ${org.$id} löschbar — Schleife abgebrochen`);
          break;
        }
      }

      // Alte Polls dieser Org löschen (gleiches Muster ohne Cursor wie oben).
      while (true) {
        const polls = await db.listDocuments(DB_ID, COL_POLLS, [
          Query.equal('orgId', org.$id),
          Query.lessThan('createdAt', cutoff),
          Query.limit(100),
        ]);
        if (polls.documents.length === 0) break;

        let deletedInPage = 0;
        for (const poll of polls.documents) {
          try {
            await db.deleteDocument(DB_ID, COL_POLLS, poll.$id);
            totalPolls++;
            deletedInPage++;
          } catch (err) {
            error(`Failed to delete poll ${poll.$id}: ${err.message}`);
          }
        }

        if (deletedInPage === 0) {
          error(`cleanup: keine Poll in org ${org.$id} löschbar — Schleife abgebrochen`);
          break;
        }
      }
    }

    orgCursor = orgs.documents.length === 100
      ? orgs.documents[orgs.documents.length - 1].$id
      : null;
  } while (orgCursor);

  log(`cleanupOldMessages: ${totalMessages} message(s), ${fileStats.deleted} file(s) and ${totalPolls} poll(s) deleted` +
    (fileStats.skipped ? `, ${fileStats.skipped} foreign file reference(s) skipped.` : '.'));
  return res.empty();
};

// Extrahiert die Appwrite-File-ID aus einer Storage-View-URL.
// Format: .../storage/buckets/<bucketId>/files/<fileId>/view?...
function extractStorageFileId(url) {
  const m = typeof url === 'string' && url.match(/\/files\/([^/?]+)\/view/);
  return m ? m[1] : null;
}

/**
 * Mediendateien einer Nachricht löschen (imageUrl, imageUrls, audioUrl, fileUrl)
 * — wie `deleteMessageFiles` in admin-member-action/delete-account nur Dateien,
 * die der Autor selbst hochgeladen hat: Autor aus der Nachrichten-ACL (ein
 * Client kann dort nur seine eigene `user:`-Rolle setzen), nicht aus dem frei
 * beschreibbaren `senderUid`; Upload erkennbar an `delete("user:<autor>")` in
 * der Datei-ACL. Sonst könnte jemand eine fremde File-ID in eine eigene
 * Nachricht schreiben und sie mit Ablauf der Frist löschen lassen.
 *
 * Mehrfach-Referenzen werden bewusst NICHT gesucht: Die App lädt jeden Anhang,
 * jedes Gruppen- und Profilbild als eigene Datei hoch (keine Weiterleiten-
 * Funktion, keine Wiederverwendung von URLs). Dieselbe Datei in einer zweiten
 * Nachricht/als Bild gibt es nur mit manipuliertem Client, und auch dann nur
 * mit einer eigenen Datei des Autors (Eigentümerprüfung oben) — der Schaden
 * bleibt beim Manipulierenden. Eine Prüfung bräuchte Indexe auf vier 512-Zeichen-
 * URL-Feldern in chat_messages (Schreibkosten für jede Nachricht) und würde eine
 * abgelaufene Datei über eine Kopie-Referenz am Leben halten.
 */
async function deleteMessageFiles(storage, msg, stats, error) {
  const authorPerms = (msg.$permissions ?? [])
    .map((p) => p.match(/^(?:update|delete)\("user:([^"/]+)/)?.[1])
    .filter(Boolean)
    .map((uid) => `delete("user:${uid}")`);
  const fileIds = [...new Set(
    [msg.imageUrl, ...(msg.imageUrls ?? []), msg.audioUrl, msg.fileUrl]
      .map(extractStorageFileId)
      .filter(Boolean),
  )];
  for (const id of fileIds) {
    try {
      const file = await storage.getFile(BUCKET_MEDIA, id);
      if (authorPerms.length === 0 || !(file.$permissions ?? []).some((p) => authorPerms.includes(p))) {
        stats.skipped++;
        continue;
      }
      await storage.deleteFile(BUCKET_MEDIA, id);
      stats.deleted++;
    } catch (e) {
      // 404: Datei schon weg (früherer Lauf, Autor gelöscht) — kein Fehler.
      if (e?.code !== 404) error(`cleanup: Datei ${id} von Nachricht ${msg.$id}: ${e?.message}`);
    }
  }
}

module.exports.deleteMessageFiles = deleteMessageFiles;
