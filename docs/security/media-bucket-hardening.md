# Media-Bucket härten (Bilder, Sprachnachrichten, Dateien, Profil- und Gruppenbilder)

Stand: 2026-12-02 · Branch `security/media-bucket` · **Nichts davon ist live.** Jeder Server-Schritt braucht das OK des Owners.

Letzter offener Punkt der ACL-Härtung (CLAUDE.md: „Offen (breiter Lesezugriff, separates Audit)“, siehe auch [`collection-acl-hardening.md`](collection-acl-hardening.md)).

## 1. Befund

| Ebene | Heute | Folge |
|---|---|---|
| Bucket `6a02e524000954c9f1de` | `read(any)`, `create(users)`, `fileSecurity: true` | Appwrite wertet Bucket- und Datei-Rechte **additiv** aus → jede Datei ist ohne Login per URL lesbar, egal was die Datei-ACL sagt. |
| Datei-ACL (alle Uploads) | `read(any)` + `delete user(uploader)` | selbst nach Entzug des Bucket-read weiterhin öffentlich. |
| URL | `…/storage/buckets/<bucket>/files/<fileId>/view?project=…` | Wer die URL einmal hatte, behält den Zugriff für immer: ausgetretene/entfernte Mitglieder, weitergeleitete Links, Logs, Browser-Verlauf, Screenshots von Links. |

Die File-ID (`ID.unique()`: Zeitstempel in µs + 7 Hex-Zufallszeichen) ist praktisch nicht zu erraten. Das Risiko ist nicht das Durchprobieren, sondern dass ein Link nach außen gelangt und dass Zugriff sich nicht entziehen lässt. Das passt nicht dazu, dass Nachrichten selbst seit Phase 1 nur `team(convId)` lesen darf.

### Wer lädt was hoch, wer zeigt es an

| Art | Upload (heute) | Referenz | Anzeige |
|---|---|---|---|
| Chat-Bild(er), GIF-Upload | `ChatService._uploadImage` | `chat_messages.imageUrl` / `imageUrls` | `CachedNetworkImage` (Bubble, Raster, Vollbild), Vollbild „Speichern“ per `http.get` |
| Sprachnachricht | `ChatService.sendVoiceMessage` | `chat_messages.audioUrl` | `audioplayers` `UrlSource` |
| Datei | `ChatService.sendFile` | `chat_messages.fileUrl` | `openExternalUrl` → **externer Browser** |
| Gruppenbild | `ChatService.uploadGroupImage` → `uploadMediaImage` | `conversations.imageUrl` (über `conversation-action/updateGroupInfo`) | `GroupAvatar` (`CachedNetworkImageProvider`) |
| Profilbild | `AuthService` → `uploadMediaImage` | `users.photoUrl` + Kopie in allen eigenen `members.photoUrl` (über `self-service/updateProfile`, `process-my-invitations`, `on-parent-consent`) | `UserAvatar` (`CachedNetworkImageProvider`) |

Serverseitig lesen nur API-Key-Functions (`delete-account`, `admin-member-action`, `cleanup-orphaned-data.js`). Sie prüfen beim Löschen `delete("user:<autor>")` in der Datei-ACL. Diese Einträge bleiben erhalten.

## 2. Optionen

| | Idee | Android/Windows | Web (PWA) | Caching | Alte Apps | Aufwand | Bewertung |
|---|---|---|---|---|---|---|---|
| **A** | Datei-ACL `read team(convId)` (Chat), Org-Teams (Profil); Bucket ohne `read`. App lädt Medien **authentifiziert**: eigener `http.Client` in einem `CacheManager` (`X-Appwrite-JWT` nativ, Session-Cookie per `withCredentials` im Web, JWT als Fallback) | ✅ `CachedNetworkImage(cacheManager:)`, Audio aus Cache-Datei (`DeviceFileSource`), Dateien herunterladen + `OpenFilex` | ✅ `ImageRenderMethodForWeb.HttpGet` + `BrowserClient(withCredentials)`; Audio `BytesSource` (Data-URI); Dateien als Browser-Download | unverändert URL-basiert (Cache-Key = URL, JWT-Wechsel macht den Cache nicht ungültig); bestehender Cache wird weiter genutzt | **brechen** nach Schritt 3: Medien laden nicht mehr. Deshalb vorher `minVersionCode` | mittel: 1 Medien-Modul, ~8 Aufrufstellen, 1 neue Function, 3 Functions erweitert, 1 Skript | **Empfohlen.** Zugriff folgt exakt der Nachrichten-ACL und ist entziehbar (Austritt = kein Zugriff mehr). |
| B | wie A, aber nativ das **Session-Cookie** aus dem SDK-Cookie-Jar mitsenden statt JWT | ✅ ohne JWT-Roundtrip | wie A | wie A | wie A | etwas weniger | Hängt an SDK-Interna (`cookieJar`, wie `createPatchedRealtime`). Bei SDK-Updates bricht das still. JWT ist öffentliche API. **Nur als Fallback.** |
| C | **Appwrite File-Tokens** (`tokens.createFileToken`, nur serverseitig): URL `…/view?token=<jwt>` | ✅ ohne Header | ✅ ohne Header | URL ändert sich bei jedem Token, das bricht den Cache | ✅ würden weiter funktionieren, wenn der Server die URLs in den Docs ersetzt | hoch: Token-Erzeugung pro Datei in Function, Umschreiben aller Nachrichten-Docs, Ablauf/Erneuerung | Token in der URL = Bearer-Link. Gleiches Leck-Profil wie heute, Entzug nur über Ablauf. **Verworfen.** Höchstens später für „Datei extern teilen“. |
| D | Medien über eine **Proxy-Function** ausliefern | ✅ | ✅ | schlecht (Function-Antworten) | ❌ | mittel | Jede Bildanzeige = Function-Execution. Genau das Worker-Hänger-Problem aus CLAUDE.md, außerdem Größenlimits. **Verworfen.** |
| E | Bucket/Dateien nur `read(users)` (jeder eingeloggte Account) | wie A | wie A | wie A | wie A | wie A ohne Server-ACL-Pflege | Sperrt anonyme Zugriffe, aber jeder registrierte Account (Registrierung per E-Mail-OTP ist offen) mit Link liest weiter. **Nur als Rollback-Zwischenstufe** (siehe §5). |

### Details zu A

- **Nativ (Android/Windows):** `MediaAuth` holt per `Account.createJWT(duration: 1800)` ein JWT, cached es 25 Minuten und dedupliziert parallele Anfragen. Der Medien-Client setzt `X-Appwrite-JWT` **nur für den Appwrite-Host** (nie für Tenor/Giphy/Klipy). Bei `401` (JWT abgelaufen) holt er ein frisches und versucht genau einmal erneut. Rate-Limit `/account/jwts` liegt bei 100/h pro Nutzer, wir brauchen ≈ 2/h.
- **Web:** Die Session ist ein first-party Cookie von `appwrite.guardian-com.de` (gleiche Hauptdomain). `BrowserClient()..withCredentials = true` sendet es mit, so wie es das SDK für alle API-Calls schon tut. CORS mit Credentials liefert Appwrite für die registrierte Web-Plattform. Antwortet der Server trotzdem `401`, folgt ein Retry mit `X-Appwrite-JWT` (der Header steht in Appwrites `Access-Control-Allow-Headers`). Externe GIF-Hosts laufen weiter über `<img>` (`HtmlImage`), ohne Credentials.
- **Ein Cache für alle Medien:** `CacheManager(Config('libCachedImageData', fileService: HttpFileService(httpClient: mediaClient)))`. Der Key ist derselbe wie beim bisherigen `DefaultCacheManager`, deshalb bleiben bereits geladene Bilder nach dem Update im Cache und es gibt keinen Re-Download. Der `DefaultCacheManager` wird danach nirgends mehr instanziiert, sonst würden zwei Instanzen auf dieselbe Cache-DB zugreifen.
- **Logout leert den Medien-Cache** (`emptyCache()`) und verwirft das JWT. Auf geteilten Geräten sieht der nächste Nutzer so keine fremden Bilder aus dem Cache.
- Appwrite antwortet auf fehlende Leserechte mit **404**, nicht 403. In der App erscheint das wie heute als `broken_image` bzw. als Initialen.

## 3. Ziel-ACLs

| Art | Datei-ACL (neu) | gesetzt von |
|---|---|---|
| Chat-Medien (Bild, GIF, Voice, Datei) | `read team(convId)`, `read user(uploader)`, `delete user(uploader)` | **Client** beim Upload (er ist Mitglied von `team(convId)` und darf die Rolle granten); Absicherung für alte Clients durch `on-new-message` |
| Gruppenbild | `read team(convId)`, `read user(uploader)`, `delete user(uploader)` | Client beim Upload; `conversation-action/updateGroupInfo` setzt es verbindlich (nur bei eigener Datei des Aufrufers) |
| Profilbild | `read user(uid)` + je **aktiver** Mitgliedschaft `read team(org_<orgId>)` + `read user(g)` für deren `guardianUids` + `read user(x)` für `verifiedParentUids`/`verifiedChildUids` aus dem eigenen users-Doc; `delete user(uid)` | Client lädt mit `read/delete user(self)` hoch. Den Rest pflegt **ausschließlich** die neue Function `sync-media-acl` (Events: users update, members create/update/delete) |
| verwaist (nirgends referenziert) | `read user(uploader)`, `delete user(uploader)` | Migrationsskript |
| Bucket | nur `create(users)`, `fileSecurity: true` | Migrationsskript `--step=bucket` |

**Sicherheitsregel (neu, gilt für jeden Server-Pfad, der Datei-ACLs setzt):** Eine Datei bekommt nur dann zusätzliche Leser, wenn ihr Uploader (`delete("user:X")` in der Datei-ACL) derjenige ist, der sie referenziert: Autor der Nachricht laut Nachrichten-ACL, Aufrufer von `updateGroupInfo`, Inhaber des Profils. Sonst könnte jemand die URL einer fremden Datei (z. B. ein Bild aus einem anderen Chat) als Profilbild setzen und der Server würde sie für eine ganze Org öffnen. `self-service/updateProfile` lehnt fremde Dateien deshalb mit 400 ab, `sync-media-acl`/`on-new-message`/Skript überspringen sie mit Warnung.

## 4. Änderungen

### App (`guardian_app/`)

- `core/media/media_access.dart` (+ `media_http_client_io.dart`/`_web.dart` per Conditional Import, kein `dart:io` im gemeinsamen Code): `MediaAuth` (JWT-Cache), `MediaHttpClient`, `mediaCacheManager`, `mediaImageProvider(url)`, `loadMediaFile`/`loadMediaBytes`, `resetMediaAccess({clearCache})`.
- `UserAvatar`, `GroupAvatar`, Chat-Bild/Raster/Vollbild/GIF: über `mediaImageProvider` bzw. `cacheManager:` + `imageRenderMethodForWeb`.
- `_VoicePlayer`: nativ `DeviceFileSource` aus dem Cache, im Web `BytesSource`; Fremd-URLs weiter `UrlSource`.
- `_FileBubble`: authentifiziert laden, nativ Temp-Datei + `OpenFilex`, im Web Browser-Download (`export_file_*`: neues `openBytesFile`). Ladeindikator und Fehler-Snackbar.
- Vollbild „Speichern“: Bytes über den Medien-Cache statt `http.get`.
- Uploads: `_mediaPerms(convId)` für Bild/Voice/Datei/Gruppenbild. Profilbild nur `read/delete user(self)`. `uploadMediaImage` bekommt die Rechte als Parameter.
- Login/Logout: `resetMediaAccess`.

### Server (`appwrite/`)

- **neu** `functions/sync-media-acl`: rechnet die Profilbild-ACL eines Nutzers neu. Trigger: `users.*.update` und `members.*.{create,update,delete}`. Früh-Ausstieg ohne `photoUrl`. Schreibt nur bei Abweichung (`getFile` + Vergleich). Tolerant gegenüber 404 (Kontolöschung).
- `self-service/updateProfile`: `photoUrl` muss im Media-Bucket liegen und vom Aufrufer hochgeladen sein.
- `conversation-action/updateGroupInfo`: gleiche Eigentümerprüfung und Datei-ACL `team(convId)` setzen.
- `on-new-message`: Medien der neuen Nachricht, die noch `read("any")`/`read("users")` tragen und vom Autor stammen, auf `team(convId)` umstellen (alte Clients).
- `fix-permissions.js --bootstrap` und `setup.js`: Bucket nicht mehr mit `read(any)`/`read(users)` anlegen bzw. zurücksetzen.
- **neu** `harden-media.js`: Migration und Rollback (§5).
- Kontolöschung: keine neue Datenart. Stale `read user(<gelöscht>)`-Einträge in Profilbild-ACLs sind wirkungslos. Profilbild und eigene Chat-Medien löscht `delete-account` wie bisher über `delete("user:…")`.

## 5. Rollout

| Stufe | Was | Wirkung | Rollback |
|---|---|---|---|
| 0 | Functions deployen: `sync-media-acl` (neu, Variablen per `set-function-vars.js`), `self-service`, `conversation-action`, `on-new-message` (`deploy-functions.js --only=…`, danach `deploymentId` prüfen) | Datei-ACLs werden für neue/geänderte Dateien schon richtig gesetzt. **Sichtbar ändert sich nichts**, weil der Bucket noch `read(any)` hat | vorige Deployment-IDs aktivieren |
| 1 | **App N**: Android-Release + Windows-Build + `npm run deploy-web` | Medien werden authentifiziert geladen und neue Uploads tragen Team-ACLs. Funktioniert auch gegen den noch offenen Bucket | normales App-Rollback |
| 2 | `app_config/android.minVersionCode = N`, sobald N verfügbar ist. Windows-Installationen manuell aktualisieren (keine Update-Prüfung) | alte Apps müssen updaten | Wert zurücksetzen |
| 3a | `node harden-media.js` (Dry-Run, Bericht) → `--step=files --confirm=<projectId>` | alle Datei-ACLs auf Soll, Backup `media-acl-backup-<ts>.json`. Weiter ohne sichtbare Wirkung (Bucket offen) | `--rollback=<backup.json> --confirm=…` |
| 3b | `--step=bucket --confirm=<projectId>` | **Scharf:** Bucket-`read(any)` entfernt. Tests M1–M14 | **sofort:** `--step=bucket --rollback --confirm=…` (Bucket wieder `read(any)`) oder als Zwischenstufe `--bucket-read=users` |
| 4 | nach ~1 Woche `harden-media.js` erneut im Dry-Run | soll 0 Abweichungen melden (fängt Uploads von Nachzüglern) | – |

## 6. Tests

Automatisch: `flutter test test/media_http_client_test.dart` (Auth nur für den Appwrite-Host, 401-Retry, JWT-Dedupe/Cache, Logout-Reset); `node appwrite/test-functions-mock.cjs` (Profil-ACL-Berechnung, Eigentümerprüfung in `updateProfile`/`updateGroupInfo`/`on-new-message`, `harden-media` Plan-Logik).

Manuell (Android, Windows, Web/iPhone). M1–M9 nach Stufe 1 (Bucket noch offen), alle nach 3b.

**Stand 2026-12-02:** M1–M9 vom Owner mit dem Branch-Build bestanden (Bucket noch offen). M8 im Web prüft nur das Cookie; die JWT-Erneuerung betrifft nur Android und Windows. **M10–M14 nach Stufe 3b live bestanden (19/19 Prüfungen)**, siehe §9.

| # | Test | Erwartung |
|---|---|---|
| M1 | Einzelbild, Mehrfachbild-Raster, Vollbild + Wischen senden/ansehen | lädt, auch nach App-Neustart aus dem Cache |
| M2 | Vollbild „Speichern“ | Datei korrekt gespeichert (Web: Download) |
| M3 | GIF-Upload und Tenor/Giphy-GIF | beide sichtbar; Tenor-Request ohne `X-Appwrite-JWT`/Cookie (Netzwerk-Tab) |
| M4 | Sprachnachricht abspielen, pausieren, erneut | spielt (Web: iPhone-Safari) |
| M5 | Datei (PDF) öffnen | nativ in Standard-App, Web als Download |
| M6 | Profilbild ändern | eigenes sofort; Org-Mitglied nach ≤ 5 s; Elternteil (nicht in Org) sieht Kind-Avatar |
| M7 | Gruppenbild ändern | alle Gruppenmitglieder sehen es |
| M8 | App > 30 min offen, dann neues Bild | lädt (JWT-Erneuerung) |
| M9 | Logout → anderer Nutzer auf demselben Gerät | keine Bilder aus dem Cache des Vorgängers |
| M10 | `curl -sI <view-URL>` ohne Login | 404 (vorher 200) |
| M11 | Org-Mitglied, das **nicht** im Chat ist, mit JWT auf Chat-Bild-URL | 404 |
| M12 | Aus Gruppe entfernt → altes Bild | 404 bzw. `broken_image` (Cache ausgenommen) |
| M13 | Guardian eines Kind-Chats | sieht Medien des Chats |
| M14 | Kontolöschung eines Nutzers mit Profilbild und Chat-Medien | Dateien gelöscht wie bisher (`delete-account`-Log) |

## 7. Offene Entscheidungen

Abgestimmt am 2026-12-02 mit dem Owner:

- Option A wird umgesetzt (JWT nativ, Cookie mit JWT-Fallback im Web).
- Profilbilder: Org-Teams + Guardians + verifizierte Verwandte, gepflegt durch `sync-media-acl`. Nicht `read(users)`.
- Umsetzung auf dem Branch `security/media-bucket`. Server-Schritte erst nach erneutem OK.

## 8. Umsetzungsstand (Branch `security/media-bucket`)

| Teil | Dateien | Getestet |
|---|---|---|
| Medien-Modul | `guardian_app/lib/core/media/` (`media_access.dart`, `media_http_client.dart`, `media_platform_{io,web}.dart`) | `flutter test test/media_http_client_test.dart` ✓ (10 Fälle), `flutter analyze` ohne neue Befunde |
| Anzeige | `user_avatar.dart`, `group_avatar.dart`, `chat_screen.dart` (Bild, Raster, Vollbild + Speichern, GIF, `_VoicePlayer`, `_FileBubble`), `export_file_{io,web}.dart` (`openBytesFile`) | manuell offen (M1–M9) |
| Uploads | `appwrite_client.dart` (`mediaFilePerms`, `profilePhotoUploadPerms`), `chat_service.dart`, `auth_service.dart` | manuell offen |
| Login/Logout | `main.dart` (`configureMediaAuth` bei Nutzerwechsel, `resetMediaAccess(clearCache: true)` beim Logout) | manuell offen (M9) |
| `sync-media-acl` (neu) | `appwrite/functions/sync-media-acl/` (+ `appwrite.config.json`, `set-function-vars.js`) | Mock ✓ |
| Eigentümerprüfung | `self-service/updateProfile`, `conversation-action/updateGroupInfo` | Mock ✓ |
| Legacy-Guard | `on-new-message` (`secureMessageMedia`) | Mock ✓ |
| Bucket-Defaults | `fix-permissions.js --bootstrap`, `setup.js`: kein Bucket-read mehr | – |
| Migration | `appwrite/harden-media.js` | `node --check` ✓. Die Plan-Logik ist nur über den Dry-Run gegen echte Daten prüfbar (nur lesend) |

### Dry-Run gegen Live (2026-12-02, nur lesend)

| | Anzahl |
|---|---|
| Dateien im Bucket | 2568, **alle** mit `read(any)`/`read(users)`; Bucket `read("any") create("users")`, `fileSecurity=true` |
| referenziert | 507 Chat-Anhänge (506 Nachrichten), 5 Gruppenbilder, 1 Profilbild, zusammen 377 MB |
| unreferenziert | **2055 (803 MB)**, Ziel „nur Uploader“ |
| ohne Uploader-ACL | 33 (Alt-Avatare vom 15.05. mit `read("users")`), davon 2 referenziert |
| fremde Referenzen | 0 |

Gegenprobe der Waisen: Eine Suche über alle Felder aller Collections (auch announcements, polls, reports, scheduled_messages, audit_log) findet Storage-URLs nur in `chat_messages.imageUrl/imageUrls/audioUrl/fileUrl`, `conversations.imageUrl`, `users.photoUrl` und `members.photoUrl`, ausschließlich im `/view`-Format des Media-Buckets. Das Skript übersieht also keine Referenz.

Die Waisen stammen zu 92 % aus Mai/Juni 2026 (1898 Stück, Migration und Testphase). Der Rest (157 Stück, Juli bis November) passt zu Nachrichten, die gelöscht wurden, ohne dass ihre Anhänge mitgingen. `cleanup-old-messages` löscht Anhänge noch nicht (TODO im Code).

**Bewertung:** Die Waisen auf „nur Uploader“ zu setzen bricht keine Anzeige. Sie zu löschen ist ein eigener Schritt (Datenschutz: Aufbewahrungsfrist) und gehört nicht zu dieser Härtung.

**Nachtrag 2026-12-02:** Die 2055 Waisen wurden inzwischen live gelöscht (`cleanup-orphaned-media.js`, PR #20, siehe `docs/security/media-retention.md`). `cleanup-old-messages` löscht Anhänge jetzt mit. Vor Stufe 3a den Dry-Run deshalb neu laufen lassen; zu erwarten sind etwa 513 Dateien und kaum noch Waisen.

Hinweise für den Rollout:

- **API-Key der Functions** (`APPWRITE_API_KEY`) braucht `files.read` + `files.write` (hatte er für `delete-account` schon). Das Skript braucht zusätzlich `buckets.read/write` und `teams.read`.
- **`fix-permissions.js --bootstrap` schließt jetzt auch den Bucket.** Vor Stufe 3b also nicht ausführen.
- Ein ersetztes Profilbild behält seine alte ACL (Org-Teams), bis `harden-media.js` es als unreferenziert auf „nur Uploader“ setzt (Stufe 4).
- Windows hat keine Update-Prüfung: Installationen vor 3b von Hand aktualisieren.
- Web vor dem Deploy einmal lokal bauen (`flutter build web --build-number …`) und M1–M5 im Browser prüfen (Netzwerk-Tab: Appwrite-Requests mit Cookie, Tenor ohne).

## 9. Live-Rollout und Abnahme (2026-12-02)

| Stufe | Stand |
|---|---|
| 0 | Functions live (`deploy-functions.js`, explizit aktiviert): `sync-media-acl` `6b103060bf0dcdc6ff1f` (neu), `self-service` `6b103066c4552657ed62` (vorher `6b0ecfeae89fd9f511e5`), `conversation-action` `6b10306cbdaafbe1d411` (vorher `6b0821cc37bb7b73ce4b`), `on-new-message` `6b103072a38d4e63ec51` (vorher `6b0821c132dd3ec23281`) |
| 1 + 2 | Build 224 (Android + Web) mit dem Medien-Modul ausgeliefert, `minVersionCode` 224 |
| 3a | alle Dateien auf Soll-ACL, Backup `appwrite/backups/media-acl-2026-12-02T14-52-05-659Z.json` (Rollback: `--rollback=<backup> --confirm=…`) |
| 3b | Bucket nur noch `create("users")`. Rollback: `node harden-media.js --step=bucket --rollback --confirm=<projectId>` |
| 4 | offen: in ~1 Woche `harden-media.js` erneut im Dry-Run (soll 0 Abweichungen melden) |

**M10–M14 mit Wegwerfkonten** (per API-Key angelegt, Domain `.invalid`, JWTs über `Users.createJWT`; Org mit Admin A, Gruppe A + Teilnehmer I + Kind K, Guardian G und Org-Mitglied O außerhalb des Chats, Fremder S). Die Medien wurden wie von der App hochgeladen (`mediaFilePerms`, Profilbild nur self + `updateProfile`):

| Test | Ergebnis |
|---|---|
| M10 | Chat-Bild und Profilbild ohne Login → 404 ✓ |
| M11 | Chat-Bild: A, I, K → 200; O (Org, nicht im Chat) und S → 404 ✓ |
| M12 | I nach `removeMember` → 404 auf fremdes Bild (sofort), eigenes Bild bleibt für I lesbar ✓ |
| M13 | Guardian G (nicht im Chat) → 200 ✓ |
| Profilbild K | K, O (Org-Team), G (Guardian) → 200; S → 404 (`sync-media-acl`) ✓ |
| M14 | `delete-account` für I: Konto, Profilbild und Chat-Bild von I gelöscht, Bild von A bleibt ✓ |

Danach aufgeräumt: `deleteOrg` und `delete-account` für alle sechs Konten. Geprüft, dass keine Konten, users-Docs, Org, Members, Conversation, Nachrichten, Teams (`<convId>`, `org_`, `sup_`) oder Testdateien übrig sind.
