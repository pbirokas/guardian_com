# Functions auf TablesDB (Fahrplan Schritt 4)

**Stand 2026-12-07: Welle 0 gemergt (PR #35), Welle 1 gemergt (PR #36), Welle 2 gemergt (PR #38), Welle 3 gemergt (PR #40), Welle 4 gemergt (PR #44), Welle 5 gemergt (PR #45), Welle 6 (Wartungsskripte) gemergt (PR #47). Schritt 4 abgeschlossen.** Branch `feat/functions-tablesdb`.

Ziel: Alle Functions und Wartungsskripte lesen und schreiben über `TablesDB` (`listRows`, `getRow` …) statt über `Databases` (`listDocuments`, `getDocument` …). Die alte Schnittstelle ist seit Server 1.8 veraltet. Server 2.x ist der nächste Schritt (Fahrplan Schritt 6), und davor soll nichts mehr an ihr hängen. Die App ist seit PR #29 umgestellt.

## Ausgangslage

- **SDK:** Alle Functions laufen mit `node-appwrite` 26.1.0 (PR #28). Darin gibt es `TablesDB` schon, ein SDK-Wechsel ist also nicht nötig.
- **Umfang:** 323 Datenbank-Aufrufe in 31 der 32 Functions (inklusive der `fcm.js`-Kopien), außerdem 26 Wartungsskripte in `appwrite/`. Ohne Datenbank kommt nur `daily-error-report` aus.

  | Methode | Aufrufe |
  |---|---|
  | `updateDocument` | 118 |
  | `getDocument` | 111 |
  | `listDocuments` | 53 |
  | `deleteDocument` | 23 |
  | `createDocument` | 18 |

  Bulk-Methoden (`createDocuments`, `upsertDocuments` …) und `increment…` werden nicht genutzt.
- **Ereignisse:** Server 1.9.10 löst für Schreibzugriffe über TablesDB dieselben Ereignisse aus wie über Databases, also beide Namensformen (`…collections.<c>.documents…` und `…tables.<c>.rows…`). Geprüft hat das `appwrite/check-tablesdb-events.mjs`. Die Function-Trigger in `appwrite.config.json` und die Realtime-Kanäle der App bleiben deshalb unverändert. Schreibt z. B. `conversation-action` künftig über TablesDB, startet `sync-conversation-permissions` wie bisher.
- **Nutzdaten der Ereignisse:** Bei einem Trigger bekommt eine Function das Dokument im bisherigen Format. Keine Function liest `$collectionId` oder `$databaseId`, die Namensänderung zu `$tableId` betrifft also nichts.
- **Fehler:** Die Functions prüfen Fehler nur über `code` (404, 409, 429), nie über `type` (`document_not_found` würde zu `row_not_found`). Das bleibt unverändert gültig.

## Umbau

Der Umbau ist rein mechanisch. Die Positionsparameter der Row-Methoden haben in node-appwrite 26.1 genau dieselbe Reihenfolge wie die Document-Methoden (geprüft an der d.ts):

| Vorher | Nachher |
|---|---|
| `new sdk.Databases(client)` | `new sdk.TablesDB(client)` |
| `listDocuments(db, col, queries)` | `listRows(db, col, queries)` |
| `getDocument(db, col, id)` | `getRow(db, col, id)` |
| `createDocument(db, col, id, data, perms)` | `createRow(db, col, id, data, perms)` |
| `updateDocument(db, col, id, data, perms)` | `updateRow(db, col, id, data, perms)` |
| `deleteDocument(db, col, id)` | `deleteRow(db, col, id)` |
| `result.documents` | `result.rows` |
| `const { documents: x } = …` | `const { rows: x } = …` |
| `const { documents } = …` | `const { rows: documents } = …` |
| `.catch(() => ({ documents: [] }))` | `.catch(() => ({ rows: [] }))` |

`total` und alle Felder einer Zeile (`$id`, `$permissions`, Attribute) bleiben gleich. `Query` ist für beide Schnittstellen dasselbe.

**Positions- statt Objekt-Parameter:** Das SDK markiert Positionsaufrufe als veraltet, und zwar bei `Databases` genauso wie bei `TablesDB`. Trotzdem werden sie hier beibehalten: Bei 323 Aufrufen bleibt der Diff so eine Umbenennung, die sich Zeile für Zeile prüfen lässt. Entfernt eine künftige SDK-Version die Positionsform, wird das in einem eigenen Schritt umgestellt.

**`fcm.js`:** `functions/_shared/fcm.js` ist die Vorlage für die Push-Hilfe. Kopien davon liegen in 12 Functions (`chess-action`, `delete-account`, `on-child-org-invite`, `on-claim-confirmed`, `on-claim-request`, `on-new-announcement`, `on-new-conversation-request`, `on-new-invitation`, `on-new-message` (mit eigenem `tag`), `on-new-report`, `on-parent-consent`, `on-poll-vote`). Die Kopie bekommt das Datenbank-Objekt aus `main.js` und ruft darauf `getDocument`/`updateDocument` auf. **Sie wird deshalb in derselben Welle wie ihre Function umgestellt**, sonst ruft sie `getDocument` auf einem `TablesDB`-Objekt auf. Die Vorlage `_shared/fcm.js` wird erst in Welle 5 umgestellt, mit der letzten Kopie. Bis dahin weichen die umgestellten Kopien bewusst von ihr ab. Der Mock-Test ersetzt `./fcm` durch einen Stub und prüft die Kopien nicht. Bei Functions mit `fcm.js` gehört zur Live-Prüfung deshalb ein echter Push.

**Destrukturierung:** `admin-member-action`, `delete-account`, `self-service` und `on-claim-confirmed` lesen Listen auch als `const { documents } = await db.listDocuments(…)`. Diese Form erfasst eine reine Suche nach `.documents` nicht. Die Umstellung behält dabei den Variablennamen bei (`{ rows: documents }`). Der Wächter erkennt `documents` als Schlüssel (`{ documents: … }`, `{ documents }`) zusätzlich zu `.documents`.

**Nicht ändern:** Trigger-Ereignisse in `appwrite.config.json`, Ereignis-Abfragen im Code (`x-appwrite-event`, z. B. `event.endsWith('.delete')`, `event.includes('.collections.users.')`), Collection-/Tabellen-IDs.

## Wellen

Wie bei node-appwrite 26.1 (`docs/ops/node-appwrite-26.md`), aber mit einer Änderung: **Jede Welle bekommt einen eigenen PR, der direkt nach der Live-Prüfung gemergt wird.** Damit stimmt `main` immer mit dem Server überein, und ein Deploy aus `main` setzt keine Function auf den alten Stand zurück. Das war bei PR #28 am 2026-12-06 passiert.

| Welle | Functions | Aufrufe | Warum in dieser Gruppe |
|---|---|---|---|
| 0 | Mock-Test und Prüfwerkzeug (kein Deploy) | – | Grundlage für alle Wellen |
| 1 | `cleanup-expired-announcements`, `cleanup-expired-polls`, `cleanup-old-messages`, `send-scheduled-messages`, `get-child-summary` | 22 | Zeitpläne laufen von selbst und sind an den Ausführungen leicht zu prüfen. `get-child-summary` liest nur |
| 2 | `on-child-org-invite`, `on-new-invitation`, `on-poll-vote`, `on-org-admin-transferred`, `on-claim-request`, `on-new-conversation-request`, `on-new-announcement`, `on-new-report`, `on-claim-confirmed`, `on-parent-consent` | 66 | Seltene Event-Functions, jede einzeln testbar |
| 3 | `set-reaction`, `revoke-connection`, `moderate-message`, `mark-as-read`, `org-action`, `process-my-invitations`, `conversation-action`, `chess-action`, `self-service` | 112 | Callables aus der App, Ergebnis sofort in der App sichtbar |
| 4 | `on-new-message`, `sync-conversation-permissions`, `sync-supervisor-team`, `sync-media-acl`, `on-member-guardians-changed` | 36 | Kern: Push und Rechte. Ein Fehler hier trifft alle Nutzer, deshalb erst, wenn Welle 1–3 stabil laufen |
| 5 | `admin-member-action`, `delete-account` | 87 | Die zwei größten Functions, mit Lösch- und Rechtepfaden |
| 6 | Wartungsskripte in `appwrite/` (kein Function-Deploy) | – | Laufen nur bei Bedarf. `setup.js` stellt dabei von Attributen auf Spalten um (`createStringAttribute` → `createStringColumn` usw.) |

### Welle 0: Vorbereitung

- **Mock-Test** `appwrite/test-functions-mock.cjs`: Das Fake-SDK bekommt eine Klasse `TablesDB` mit `listRows`/`getRow`/`createRow`/`updateRow`/`deleteRow` auf demselben Speicher wie `Databases`. Listen liefern dort `{ total, rows }`. So laufen umgestellte und nicht umgestellte Functions im selben Test.
- **SDK-Vertrag:** Der Abschnitt mit dem echten SDK im Mock-Test prüft zusätzlich die TablesDB-Requests (Pfad `/tablesdb/{db}/tables/{t}/rows…`, Methode, Body) und die Antwortform (`rows`, `total`).
- **Wächter:** Liste `TABLESDB_FUNCTIONS` im Mock-Test, mit jeder Welle ergänzen. Der Test schlägt fehl, wenn eine der gelisteten Functions in irgendeiner Datei unter `src/` (also auch `fcm.js`) wieder `Databases`, `…Document(`/`…Documents(` oder `.documents` enthält. Kommentare und Ereignisnamen (`…collections.<c>.documents…`) zählen nicht. So setzt ein späterer Merge eine Function nicht still zurück. Außerdem gibt der Test aus, wie viele Functions noch die alte Schnittstelle nutzen.
- `deploy-functions.js` bleibt unverändert.

### Ablauf je Welle

1. Umbau auf einem Branch von `main` (inklusive `src/fcm.js`, falls vorhanden). Die Functions in `TABLESDB_FUNCTIONS` eintragen, danach `node appwrite/test-functions-mock.cjs`.
2. Dry-Run: `node appwrite/deploy-functions.js --only=<ids>`. Danach Deploy mit `--confirm=<projectId>`. Die bisherigen `deploymentId`s werden als Rollback notiert.
3. Kontrollieren, dass die neue Deployment-ID aktiv ist (bekanntes Problem auf 1.9.x: `activate` greift beim Upload nicht immer).
4. Echte Prüfung: Die Aktion in der App bzw. den Auslöser ausführen. Dann die Ausführungen auf Status 200/204 und auf Logs ohne Fehler prüfen. Bei Zeitplänen den nächsten Lauf abwarten.
5. Rollout-Protokoll unten ergänzen, PR mergen.
6. Am nächsten Morgen den `daily-error-report` prüfen, erst danach die nächste Welle.

**Rollback:** die notierte alte Deployment-ID der Function wieder aktivieren. Die Daten sind dabei kein Problem, denn beide Schnittstellen arbeiten auf denselben Tabellen.

## Was dieser Schritt nicht erledigt

- **Trigger und Realtime-Kanäle auf `tables…rows`:** Das ist erst nötig, wenn ein Server-Upgrade die alten Ereignisnamen nicht mehr auslöst. Nach jedem Upgrade zeigt `node appwrite/check-tablesdb-events.mjs`, ob das der Fall ist. Gehört zu Schritt 6.
- **Objekt-Parameter:** siehe oben.

## Rollout-Protokoll

| Welle | Datum | PR | Deployments (neu / Rollback) | Prüfung |
|---|---|---|---|---|
| 0 | 2026-12-07 | #35 | – | Mock-Test grün: Fake-`TablesDB`, SDK-Vertrag `listRows`/`getRow`/`createRow`/`updateRow`/`deleteRow` (Pfade, Bodys, 404/409), Wächter meldet 0 umgestellt, 31 alt |
| 1 | 2026-12-07 ~15:36 UTC | #36 | `cleanup-expired-announcements` 6b16d249c8c44d072adc / 6b1132c7ea2014083523, `cleanup-expired-polls` 6b16d25504478849dab6 / 6b1132bcbf2c9ed481c1, `cleanup-old-messages` 6b16d2600b2a8d8c6090 / 6b154353855f4eabafcd, `send-scheduled-messages` 6b16d26b165426711548 / 6b16a81dd12762ddb1b4, `get-child-summary` 6b16d270ee38cc61915b / 6b1132e9257a8ae6ac94 | Alle aktiv + Build `ready`. Die drei Aufräum-Functions einmal manuell gestartet: 204, ohne Fehler (nichts fällig). `send-scheduled-messages` läuft minütlich mit 204. App-Test durch den User: geplante Nachricht um 15:59 gesendet (1 sent; der TablesDB-Schreibzugriff löste `on-new-message` auf dem alten Ereignisnamen aus, 3 Pushes), Kind-Übersicht für zwei Kinder 200 |
| 2 | 2026-12-08 ~11:20 UTC | #38 | `on-child-org-invite` 6b17e82a593102576068 / 6b1401b0adf343daacb9, `on-new-invitation` 6b17e8359274ce62e8c4 / 6b1401bbc246bb2c9daf, `on-poll-vote` 6b17e840aa23fe922da1 / 6b1401f32e5ee6bc69d2, `on-org-admin-transferred` 6b17e84bbdf77fb6ff3a / 6b1132d30afedc49ca96, `on-claim-request` 6b17e856e7abe3191e04 / 6b14019a85334dde7d05, `on-new-conversation-request` 6b17e862079777720517 / 6b1401fe41752a246f5a, `on-new-announcement` 6b17e86d1a2dd8c871c6 / 6b1401e81b6f2e490894, `on-new-report` 6b17e878303e5d0ab5e4 / 6b1401dcf1f954c75123, `on-claim-confirmed` 6b17e88349b1560869cf / 6b1661f015d6c7074bbf, `on-parent-consent` 6b17e88e5bdaa5470ba6 / 6b1401c6c8ce5178c418 | Alle aktiv + Build `ready`, Trigger unverändert. Fehlerbericht 2026-12-08 vorher ohne Fehler. App-Test durch den User (alle 204 auf den neuen Deployments): Ankündigung, Umfrage-Abstimmung (4×), Chat-Anfrage, Einladung per E-Mail, Kind-Einladung mit Eltern-Zustimmung (`on-child-org-invite`, `on-parent-consent` 2×), Meldung (ACL auf `sup_`-Team, `pendingReportsCount`, Push an 2). Nicht live getestet: `on-claim-request`, `on-claim-confirmed` (Mock-Test deckt `on-claim-confirmed` ab) |
| 3 | 2026-12-09 ~07:35 UTC | #40 | `set-reaction` 6b19048a664a93d2e71f / 6b15431c35e8b5dc8c01, `revoke-connection` 6b190495a03805672ae1 / 6b1132de117659938465, `moderate-message` 6b1904a0b2766bb47611 / 6b15431135e9a0f2984d, `mark-as-read` 6b1904abc339fa765842 / 6b166800b1de930506b7, `org-action` 6b1904b6d0a051bca092 / 6b16620646e210f8e947, `process-my-invitations` 6b1904c1eb9f8acaa728 / 6b1401d1e322cf3f1f6c, `conversation-action` 6b1904cd11927f539501 / 6b15432735c82e4bb985, `chess-action` 6b1904d829a32d3f694f / 6b1662b145c43b009176, `self-service` 6b1904e33cbbecc82a65 / 6b16621c6850427d6bd5 | Alle aktiv + Build `ready`. Mock-Test erstmals mit `chess-action` (`chess.js` lokal ohne Lockfile installiert). Fehlerbericht 2026-12-09 vorher: 3 Timeouts in `self-service` (alte Version, bekanntes Server-Hängen ohne Logs, kein Bezug zur Umstellung). App-Test durch den User (alle 200 auf den neuen Deployments): Chat öffnen + Reaktion, Chat verwalten, Moderation einer fremden Nachricht, Org-Einstellung/Pinnwand, Profil/Benachrichtigungen/Verwandte, Schachzug, E-Mail-Einladung eines Erwachsenen per Neuanmeldung eingelöst (`process-my-invitations`, role=member). Nicht live getestet: `revoke-connection` |
| 4 | 2026-12-10 ~07:15 UTC | #44 | `on-new-message` 6b1a5211ca83e1fcd386 / 6b166743cd372abfb1f9, `sync-conversation-permissions` 6b1a521d0dee62dc3515 / 6b1665b59c4658b6e065, `sync-supervisor-team` 6b1a5228223b7abecf95 / 6b1663327221fa862179, `sync-media-acl` 6b1a523332d6fd885fa7 / 6b15433d73757e660b60, `on-member-guardians-changed` 6b1a523e4761f8f286b9 / 6b154348788dcf8cf808 | Alle aktiv + Build `ready`. Fehlerbericht 2026-12-10 vorher: keine Fehler in 24 h. `media-acl.js` mit umgestellt (`harden-media.js`/`migrate-google-avatars.js` nutzen daraus nur DB-freie Hilfsfunktionen). App-Test durch den User (alle 204 auf den neuen Deployments, keine Fehler): Nachricht mit/ohne Bild inkl. Push und Intervall-Sperre, Chat anlegen + genehmigen, Moderator-Rolle vergeben und zurücknehmen (`sup_`-Team), Profilbild (Leserollen gesetzt), Guardian eines Kind-Mitglieds geändert (Guardians in die Chats übertragen) |
| 5 | 2026-12-11 ~10:50 UTC | #45 | `admin-member-action` 6b1bd55d0a0639113c98 / 6b17ed6ecd95034c5c5e, `delete-account` 6b1bd568337cfe608efe / 6b1661fb3dfd80b80351 | Beide aktiv + Build `ready`. Fehlerbericht 2026-12-11 vorher: keine Fehler in 24 h. `_shared/fcm.js` mit umgestellt, alle Kopien wieder gleich der Vorlage (außer `on-new-message` mit `tag`). Mock-Wächter: Spread `...documents` ist kein Fehlalarm mehr. Damit nutzen alle 31 Functions TablesDB. App-Test durch den User (alle 200 auf den neuen Deployments, keine Fehler): `inviteByEmail` + Adressbuch, `approveChild`, `updateRole` (member → moderator), Entfernen/Austreten (`detachFromOrg`), `deleteConversation`, Kontolöschung Kind durch Eltern (`startForChild` → `run`: Konto gelöscht) |
| 6 | 2026-12-11 | #47 | – | 23 Skripte umgestellt, `check-sdk-responses.js` um TablesDB ergänzt; bei `Databases` bleiben `check-tablesdb-events.mjs` und der Mock. Prüfung: 20 lesende Läufe (Dry-Run) alt (`main`) gegen neu verglichen. 17 identisch; `check-sdk-responses` zusätzlich mit TablesDB-Antworten; `add-missing-indexes` brach vorher am fehlenden `IndexType` ab und läuft jetzt; `migrate-to-chat-messages` scheitert alt wie neu an der längst entfernten Collection `messages` (Migration erledigt). `fix-permissions` liest `rowSecurity` korrekt (0 Änderungen). `setup.js` live ausgeführt (idempotent): brach zuerst beim ersten Index ab, weil TablesDB einen doppelten/ungültigen Index als `column_index_invalid` statt `index_invalid` meldet (behoben, beide Typen; Abbruch setzt jetzt Exit-Code 1). Zweiter Lauf vollständig: 16 Tabellen vorhanden, keine neuen Spalten/Indexe (202 Spalten, per `listTables` geprüft), Seed `app_config/android` unverändert, Bucket `media` unverändert. Nicht ausgeführt: `create-test-users.js`, `delete-stale-member.js` (ohne Dry-Run), `migrate-google-avatars.js` (lädt Bilder bei Google) — nur Syntax/Importe geprüft |
