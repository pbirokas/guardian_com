# Medien-Löschung: Aufbewahrungsfrist und Waisen

Stand: 2026-12-02 · Branch `fix/retention-media-cleanup`

**Live-Status:** Waisen-Bereinigung (Rollout 4–6) am 2026-12-02 durchgeführt: Probelauf 50 Dateien, dann 2005, 0 Fehler; Bucket danach 513 Dateien (359 MB), alle referenziert, Dry-Run meldet 0. Metadaten-Backups: `appwrite/backups/orphaned-media-2026-12-02T10-32-*.json` (Hauptcheckout, nicht im Git). Function `cleanup-old-messages` am 2026-12-02 deployt (Deployment `6b0ff4d1166c9ef3d90b`, Rollback = `6a61cdafc7317fc3440f` aktivieren), manuelle Ausführung ok (204, „0 message(s), 0 file(s) and 0 poll(s) deleted“ — aktuell nichts fällig). Datenschutzerklärung §7 ist damit zutreffend.

## 1. Problem

- `cleanup-old-messages` löschte bei Ablauf des Aufbewahrungszeitraums (`organizations.messageRetentionDays`, 30–365, Standard 90) nur die Nachrichten-Dokumente. Bilder, Sprachnachrichten und Dateien blieben im Media-Bucket `6a02e524000954c9f1de` liegen (TODO im Code). README und Org-Ansicht sagen Nutzern aber, dass Nachrichten **und Anhänge** nach der Frist gelöscht werden.
- Dry-Run der Media-Bucket-Härtung (2026-12-02): 2055 von 2568 Dateien sind nirgends referenziert (803 MB), 92 % aus Mai/Juni 2026 (Migration/Testphase), der Rest (Juli–November) passt zu Nachrichten, die die Frist ohne ihre Anhänge gelöscht hat.

## 2. Änderungen

### `cleanup-old-messages` (Function)

Vor dem Löschen jeder fälligen Nachricht löscht `deleteMessageFiles` deren Anhänge: File-IDs aus `imageUrl`, `imageUrls`, `audioUrl`, `fileUrl` (`/files/<id>/view`, dedupliziert — `imageUrl` ist bei Mehrfachbildern auch in `imageUrls`).

- **Eigentümerprüfung wie in `delete-account`/`admin-member-action`:** gelöscht wird nur, wenn die Datei-ACL `delete("user:<autor>")` trägt. Der Autor kommt aus der **Nachrichten-ACL** (`update/delete("user:X")`, die ein Client nur für sich selbst setzen kann), nicht aus `senderUid`. Sonst könnte jemand eine fremde File-ID (z. B. ein Profilbild) in eine eigene Nachricht schreiben und sie mit Ablauf der Frist vom Server löschen lassen. Fremde Dateien werden übersprungen und im Log gezählt; Nachrichten ohne Autor in der ACL (Alt-Migration) löschen keine Dateien.
- **Reihenfolge Dateien → Dokument:** Scheitert danach das Löschen des Dokuments, holt der nächste Lauf es nach (Datei schon weg = 404, still). Umgekehrt blieben Waisen ohne Referenz zurück.
- **Mehrfach-Referenzen werden bewusst nicht gesucht.** Die App lädt jeden Anhang, jedes Gruppen- und Profilbild als eigene Datei hoch; es gibt kein Weiterleiten und keine Wiederverwendung einer URL (geprüft: `chat_service.dart`, `sendImages`, Share-Target, Gruppen-/Profilbild). Dieselbe Datei in einer zweiten Nachricht oder als Profil-/Gruppenbild entsteht nur mit manipuliertem Client — und wegen der Eigentümerprüfung nur mit einer **eigenen** Datei; der Schaden (kaputtes Bild in der eigenen neueren Nachricht) bleibt beim Manipulierenden. Eine Prüfung bräuchte vier zusätzliche Indexe auf 512-Zeichen-URL-Feldern in `chat_messages` (Schreibkosten bei jeder Nachricht) und würde abgelaufene Inhalte über eine Kopie-Referenz am Leben halten. Der Live-Dry-Run fand 0 fremde und 0 mehrfache Referenzen.
- Laufzeit: pro Anhang `getFile` + `deleteFile`, sequenziell. Fällig sind aktuell 0 Nachrichten (Zählung 2026-12-02), danach nur der tägliche Zuwachs; Timeout 300 s reicht.
- Neue Rechte: keine. Der Function-Key hat `files.read`/`files.write` bereits (`delete-account`).

### `appwrite/cleanup-orphaned-media.js` (Skript, einmalig + bei Bedarf)

- Sammelt **zuerst** alle Referenzen, dann listet es den Bucket. Referenz = File-ID in einer Storage-URL (`/files/<id>/view|download|preview`) **in irgendeinem Feld** der Collections `chat_messages`, `conversations`, `users`, `members`, `scheduled_messages`, `announcements`, `polls`, `reports`, `organizations` — bewusst das ganze Dokument statt der vier bekannten Felder, damit ein künftiges URL-Feld nie zum Löschen eines genutzten Bildes führt.
- Behält Dateien jünger als `--min-age-hours` (Default 24, Minimum 1; Upload läuft, Nachricht noch nicht angelegt) und Dateien ohne lesbares Datum.
- Dry-Run default (Bericht nach Monat und MB; `--list` je Datei). Löschen nur mit `--confirm=<projectId>`; vorher Backup der **Metadaten** (ID, Name, Typ, Größe, Datum, ACL) nach `appwrite/backups/orphaned-media-<ts>.json`. **Die Dateien selbst sind danach weg** — es gibt kein Rollback.
- `--before=<ISO-Datum>` begrenzt auf ältere Uploads, `--max=<n>` auf n Dateien (Probelauf in Schritten).
- Abbruch, wenn keine einzige Referenz gefunden wird, aber Dateien im Bucket liegen (falsches Projekt, fehlende Rechte), und wenn eine Collection nicht lesbar ist.
- Rechte des Keys in `.env`: `databases.read`, `files.read`, `files.write`.

**Live-Dry-Run 2026-12-02 (nur lesend):** 513 referenzierte Dateien (507 Chat, 5 Gruppen-, 1 Profilbild), 2055 zu löschen (766 MiB = 803 MB), davon 31 ohne Uploader-ACL; nach Monat: 05: 1540, 06: 358, 07: 62, 08: 60, 09: 16, 10: 18, 11: 1. Deckt sich mit dem Befund der Media-Bucket-Härtung.

### Kontolöschung / neue Datenarten

Keine neue Datenart. `delete-account` löscht Anhänge eigener Nachrichten schon selbst (gleiche Eigentümerprüfung); die neue Löschung greift nur früher.

### Zusammenspiel mit `security/media-bucket`

Unabhängig mergebar. Die Härtung setzt unreferenzierte Dateien auf „nur Uploader“; läuft dieses Skript vorher, hat `harden-media.js --step=files` rund 2000 Dateien weniger zu bearbeiten. Die neuen Datei-ACLs behalten `delete("user:<uploader>")`, die Eigentümerprüfung funktioniert also vor und nach der Härtung. Konflikte beim Mergen höchstens in CHANGELOG/README/CLAUDE.md (Textzeilen).

## 3. Rollout (nur mit OK des Owners)

| # | Schritt | Rückweg |
|---|---|---|
| 1 | Branch reviewen, mergen | – |
| 2 | `node deploy-functions.js --only=cleanup-old-messages` (Dry-Run), dann mit `--confirm=…`; `deploymentId` der Function prüfen (Aktivierung) | vorherige Deployment-ID in der Console aktivieren |
| 3 | Function einmal manuell ausführen (Console → Execute), Log: `… message(s), N file(s) and … poll(s) deleted` | – |
| 4 | `node cleanup-orphaned-media.js` (Dry-Run), Zahlen mit §2 vergleichen | – |
| 5 | Probelauf: `node cleanup-orphaned-media.js --before=2026-06-01 --max=50 --confirm=<projectId>`, App kurz durchklicken (T5) | **keiner** für gelöschte Dateien |
| 6 | Rest: `node cleanup-orphaned-media.js --confirm=<projectId>`; danach Dry-Run → 0 zu löschen | **keiner** |
| 7 | `privacy_policy.html` (§7 Speicherdauer, Stand Dezember 2026) erst nach Schritt 2 veröffentlichen | – |

## 4. Tests

Automatisch: `node appwrite/test-functions-mock.cjs` → `cleanup-old-messages OK` (Mehrfachbild + Voice + Datei gelöscht; fremde Datei, Datei ohne Autor-ACL, Nachricht innerhalb der Frist und Org mit 90 Tagen bleiben; Poll-Frist; 404 still) und `cleanup-orphaned-media OK` (Referenzen aus beliebigen/verschachtelten Feldern, `/download`, Tenor-URL keine Referenz, Mindestalter inkl. Minimum 1 h, `--before`, `--max`). Gegenprobe: Mit dem alten Function-Code schlägt der Test fehl (`fA gelöscht`).

Manuell (Test-Org, Retention auf 30 Tage):

| # | Test | Erwartung |
|---|---|---|
| T1 | In einer Test-Org eine Nachricht mit 2 Bildern, eine Sprachnachricht und eine Datei senden; per Console `sentAt` der drei Nachrichten auf > 30 Tage zurücksetzen; Function ausführen | Nachrichten weg; die 4 Dateien im Bucket weg; Log zählt 4 Dateien |
| T2 | Wie T1, aber eine Nachricht, in deren `imageUrl` (Console) die File-ID eines **fremden** Profilbilds steht | Nachricht weg, Profilbild bleibt, Log „1 foreign file reference(s) skipped“ |
| T3 | Nachricht mit Bild innerhalb der Frist | bleibt samt Bild |
| T4 | Bild hochladen ohne Nachricht (z. B. App beim Senden killen), sofort Skript-Dry-Run | Datei unter „jünger als 24 h“, nicht in der Löschliste |
| T5 | Nach Schritt 5/6 des Rollouts: Chats mit Bildern/Voice/Dateien, Gruppenbilder, Profilbilder in Android, Windows, Web ansehen | alles lädt (Cache leeren bzw. Web neu laden) |
| T6 | Skript mit falschem `--confirm=` | Abbruch, nichts gelöscht |

## Alte Google-Avatare (2026-12-03)

Es gab 14 `users.photoUrl` und 11 `members.photoUrl` auf `lh3.googleusercontent.com`, Altbestand aus der Zeit mit Google-Login. Jede Anzeige lud das Bild von Google und schickte dabei die IP-Adresse der Betrachter dorthin.

`appwrite/migrate-google-avatars.js` übernimmt sie in den Media-Bucket (Dry-Run default, Backup, `--rollback`):
- **Laden:** Das Skript lädt jedes Bild einmal, möglichst in 256 px.
- **ACL:** wie ein selbst hochgeladenes Profilbild, also `delete user(uid)` plus Leser nach `profilePhotoReadRoles`.
- **Adressen:** Das Skript biegt `users.photoUrl` und alle Member-Docs mit derselben URL um.
- **Nicht abrufbare Bilder:** Sie werden nur gemeldet. Mit `--clear-missing` setzt das Skript ihre Adresse auf `null`.

**Live 2026-12-03:** 14/14 Avatare übernommen. Backup: `backups/google-avatars-2026-12-03T07-48-49-562Z.json`.
- Es gibt keine `users`- oder `members`-Einträge mit `lh3.googleusercontent.com` mehr.
- Alle Dateien gehören ihrem Nutzer (`delete user(uid)`), und die Adressen passen.
- Ohne Anmeldung liefert der Server 404.
- Die ausgelösten `sync-media-acl`- und `sync-supervisor-team`-Läufe waren fehlerfrei.
