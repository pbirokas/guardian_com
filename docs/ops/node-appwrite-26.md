# node-appwrite 14.2 → 26.1 (Functions + Wartungsskripte)

**Stand 2026-12-03, Branch `chore/node-appwrite-26`, noch nicht deployt.**

Ziel: das Server-SDK der Functions vor der TablesDB-Umstellung anheben, damit diese später ein reiner Code-Umbau ist. Die Databases-Aufrufe (`listDocuments`, `getDocument` …) bleiben in diesem Schritt unverändert. Sie sind seit Server 1.8 deprecated, funktionieren aber in 26.1 weiter.

## Gewählte Version: 26.1.0 (nicht 26.2)

| Version | HTTP-Client | Node 16 (`node-16.0`-Runtime) |
|---|---|---|
| 14.2.0 (bisher) | `node-fetch-native-with-agent` 1.7.2 | ja |
| 23.0 – **26.1.0** | `node-fetch-native-with-agent` 1.7.2 (derselbe wie 14.2) | ja |
| **26.2.0**, 27.x, 28.x | `undici` ^6 (`engines: node >= 18.17`) | **nein** |

Der Wechsel auf `undici` kam schon mit **26.2.0**, nicht erst mit 27.0. Deshalb ist `26.1.0` exakt gepinnt, in allen 30 `functions/*/package.json` und in `appwrite/package.json` (dort bisher `^14.0.0`). Ein `^26.1.0` würde beim Build 26.2 ziehen. Lockfiles: `appwrite/package-lock.json` und `functions/revoke-connection/package-lock.json` (das einzige Function-Lockfile).

Node-16-Tauglichkeit, statisch geprüft: Alle 106 JS-Dateien der Laufzeit-Abhängigkeiten (`node-appwrite` 26.1 dist, `node-fetch-native-with-agent`, `json-bigint`, `bignumber.js`) parsen als ES2022. Sie nutzen keine Node-18+-Globals (`fetch`, `File`, `Blob`, `FormData`, `structuredClone`, `Object.hasOwn` …). Echt auf Node 16 ausgeführt wurde es nicht. Das zeigt erst der Build auf dem Server (siehe Deploy-Plan, Welle 1).

## Befunde

### 1. Antwortformat 1.6.0 → 1.9.5

14.2 sendet `X-Appwrite-Response-Format: 1.6.0`, 26.1 sendet `1.9.5`. Die Antworten wurden live (nur lesend) mit beiden SDKs abgerufen und die Feldnamen und Typen verglichen (`node appwrite/check-sdk-responses.js [--sdk=<pfad>] [--json]`). Unterschiede:

| Antwort | 1.6.0 (SDK 14.2) | 1.9.5 (SDK 26.1) | Wird gelesen? |
|---|---|---|---|
| Document | `$sequence: number` | `$sequence: string` | nein |
| Membership | – | zusätzlich `userPhone` | nein |
| User | – | zusätzlich `impersonator`, `impersonatorUserId` | nein |
| Function | `deployment`, `specification` | `deploymentId`, `buildSpecification`, `runtimeSpecification`, `deploymentRetention`, `latestDeployment*` | nur `deploy-functions.js`, das beide Varianten liest |
| Execution | – | gleich (`functionId` ist weiterhin da, **kein** `resourceId`/`resourceType`) | `daily-error-report`: `$id`, `trigger`, `duration`, `errors`, `status`, `$createdAt`, `total` |

Unverändert und von den Functions genutzt: Listen mit `total` + `documents`/`memberships`/`executions`/`functions`, Document-Felder inklusive `$id` und `$permissions`, Memberships (`$id`, `userId`), User (`email`, `name`, `emailVerification`), Storage-File (`$id`, `$permissions`). Fehler kommen weiter als `AppwriteException` mit `code` (404/409) und `type`.

### 2. Positionsparameter

Alle Positionsaufrufe der **Functions** bauen in 26.1 denselben Request. Ein Signatur-Vergleich der d.ts von 14.2 und 26.1 über alle aufgerufenen Methoden ergab nur:

- `functions.listExecutions(id, queries, search)` → `(id, queries, total)`. `daily-error-report` übergibt nur zwei Argumente, ist also nicht betroffen.
- **`functions.createVariable(fnId, key, value)` → `(fnId, variableId, key, value, secret)`** in `appwrite/set-function-vars.js`. Mit 26.1 wäre `key` als `variableId` gesendet worden. Behoben: Objekt-Parameter mit `variableId: ID.unique()`. Der Zweig greift nur, wenn eine Variable fehlt; sonst läuft `updateVariable`, dessen Signatur gleich blieb. Server 1.9.10 mit `variableId` noch nicht live getestet: Beim ersten Anlegen einer Variable das Ergebnis prüfen.
- **`functions.create(…, specification)` (22 Positionen)** in `appwrite/deploy-functions.js`. Ab Position 18 hat sich die Liste verschoben (14.2: `template*`, `specification`; 26.1: `providerBranches`, `providerPaths`, `buildSpecification`, `runtimeSpecification`, `deploymentRetention`). Die Spezifikation wäre als `deploymentRetention` gesendet worden. Behoben: Objekt-Parameter. Build- und Runtime-Spezifikation sowie `deploymentRetention` kommen getrennt von der `--like`-Function. Betrifft nur das Anlegen fehlender Functions.

`databases.createDocument`/`updateDocument` hängen nur `transactionId` hinten an. `teams.createMembership(teamId, roles, undefined, uid)`, `storage.updateFile(bucket, id, undefined, perms)` und `functions.createExecution(id, body, true)` sind unverändert. Der Mock-Test prüft das gegen das echte SDK, siehe unten.

### 3. `json-bigint` (seit 23.0)

Ganzzahlen außerhalb von ±2^53 werden `BigInt`, alle anderen bleiben `number`. Live kommt das nur in **Attribut-Schemata** vor, z. B. `organizations.pendingReportsCount.max = 9223372036854775807n` (Integer-Attribut ohne Obergrenze). Kein Function- oder Skript-Code liest Attribute. Dokumentwerte bleiben klein: ms-Zeitstempel ≈ 1,7·10¹², `$sequence` ist jetzt ein String. Wichtig für später: `JSON.stringify` wirft bei `BigInt` einen `TypeError`. Wer je eine Attributliste loggt, speichert oder per `res.json` zurückgibt, muss das vorher umwandeln.

Randfall: `json-bigint` wirft beim Parsen, wenn ein Objekt-Schlüssel `constructor` oder `__proto__` heißt. Nutzer können solche Schlüssel nur in ihre eigenen `prefs` schreiben (`account.updatePrefs`). Dann scheitert `users.get(uid)` in `self-service` und `process-my-invitations` nur für diesen Nutzer selbst. Das ist kein Angriff auf andere, nur zur Kenntnis.

### 4. Endpoint-Rewrite bleibt

Die Functions setzen den Endpoint unverändert aus `APPWRITE_ENDPOINT` (von `set-function-vars.js` gesetzt), teils mit `.replace(/^http:\/\//, 'https://')`. Am Code wurde nichts geändert. Neu in 26.x: `setEndpoint` **wirft sofort**, wenn der Wert leer ist oder nicht mit `http(s)://` beginnt. 14.2 scheiterte erst beim ersten Request. Fehlt die Variable, bricht die Function also schon beim Anlegen des Clients ab. Am Ergebnis ändert das nichts, die Fehlermeldung ist nur eine andere.

## Tests

- `node appwrite/test-functions-mock.cjs`: grün. Neu ist der Abschnitt **SDK-Vertrag**: Das **echte** `node-appwrite` aus `appwrite/node_modules` läuft gegen einen lokalen Fake-HTTP-Server. Geprüft werden: dieselbe Version in allen `functions/*/package.json`, `X-Appwrite-Response-Format: 1.9.x`, Pfade und Bodies der Positionsaufrufe aus den Functions, `e.code` 404/409, `total`/`documents` sowie `number` vs. `bigint` und `JSON.stringify`-Fehler. Beim nächsten SDK-Sprung, etwa für TablesDB, zeigt dieser Abschnitt, was sich bewegt.
- `node appwrite/check-sdk-responses.js`: nur lesender Live-Abgleich, siehe Befund 1. Gibt nur Feldnamen und Typen aus, keine Werte.
- `node appwrite/deploy-functions.js --only=daily-error-report,revoke-connection` (Dry-Run) und `node appwrite/set-function-vars.js --dry-run` laufen mit 26.1.

## Deploy-Plan (nicht ausgeführt)

Immer mit `appwrite/deploy-functions.js`, nie mit `appwrite push functions`. Jede Function zuerst als Dry-Run, dann mit `--confirm=<projectId>`. Das Skript wartet auf den Build, aktiviert explizit und gibt die vorige Deployment-ID für den Rollback aus.

Nach **jeder** Function:

1. **Aktive `deploymentId` prüfen.** Console → Function → Deployments, oder `node appwrite/check-sdk-responses.js` / `functions.get`. Sie muss der neuen ID entsprechen (`activate` greift auf 1.9.x nicht zuverlässig).
2. **Build-Log prüfen.** `npm install` auf `node-16.0` muss `node-appwrite@26.1.0` ohne `EBADENGINE`/Syntaxfehler installieren.
3. **Eine echte Execution abwarten oder auslösen** und Status `completed` prüfen (Console → Executions).
4. **Rollback**, falls nötig: das vorige Deployment in der Console aktivieren.

Wellen, von wenig genutzt zu Hot Path:

1. **Kanarienvogel:** `daily-error-report`. Läuft täglich um 07:00, prüft `functions.list`/`listExecutions` mit den neuen Antwortformen und darf einmal ausfallen. Manuell ausführen und auf die Report-Mail bzw. das Log achten. Danach `cleanup-expired-polls`, `cleanup-expired-announcements`, `on-org-admin-transferred`, `revoke-connection`, `get-child-summary`.
2. **Seltene Events:** `on-claim-request`, `on-claim-confirmed`, `on-child-org-invite`, `on-new-invitation`, `on-parent-consent`, `process-my-invitations`, `on-new-report`, `on-new-announcement`, `on-poll-vote`, `on-new-conversation-request`, `delete-account` (nutzt `createExecution(…, async)`, mit `check` testen).
3. **Callables:** `org-action`, `admin-member-action`, `moderate-message`, `set-reaction`, `conversation-action`, `self-service`, `sync-media-acl`, `on-member-guardians-changed`, `cleanup-old-messages`.
4. **Hot Path / ACL-kritisch, einzeln mit Beobachtung:** `sync-supervisor-team`, `sync-conversation-permissions`, `on-new-message`, `mark-as-read`.

Erst die nächste Welle beginnen, wenn die vorige einen Tag ohne neue Fehler im `daily-error-report` gelaufen ist. `set-function-vars.js` muss für den Deploy nicht laufen; die Variablen bleiben bestehen.

## Optional: Runtime `node-16.0` → `node-22`

Node 16 ist seit 09/2023 EOL. Erst mit Node ≥ 18.17 gehen `node-appwrite` ≥ 26.2 (`undici`) und damit 27/28 sowie das spätere 2.x-SDK. Was es bräuchte:

1. **Server:** `node-22` in `_APP_FUNCTIONS_RUNTIMES` in `~/appwrite/.env` ergänzen (kommagetrennt, `node-16.0` vorerst drinlassen). Danach `docker compose up -d`, damit API und Executor die Liste neu lesen. Das Runtime-Image (openruntimes/node, Tag passend zur Executor-Version) wird beim ersten Build gezogen. Vorher prüfen, ob der Override in `docker-compose.override.yml` die Variable überschreibt.
2. **Pro Function die Runtime umstellen**, am sichersten in der **Console** (Settings → Runtime). `functions.update` hat PUT-Semantik: Weggelassene Felder (`execute`, `events`, `schedule`, `timeout`, Spezifikationen) fallen auf Defaults zurück, wie bei `appwrite push functions`. Im Skript also alle Felder aus `functions.get` mitgeben. Danach neues Deployment (Build mit neuer Runtime) und `deploymentId` prüfen.
3. **Repo:** `runtime` in `appwrite/appwrite.config.json` auf `node-22` setzen. Danach optional `node-appwrite` auf 28.x anheben (letzte Linie für Server 1.9.x; 29 zielt auf 2.x) und den SDK-Vertrag im Mock-Test erneut laufen lassen.
4. **Code:** Voraussichtlich nichts. Die Functions nutzen `https`, `crypto`, `google-auth-library` ^9 und `nodemailer` ^6, alles auf Node 22 lauffähig. Globales `fetch` wäre dann verfügbar, wird aber nicht gebraucht.
5. **Reihenfolge wie oben** in Wellen. Die Runtime-Umstellung und das SDK-Upgrade je Function nicht im selben Schritt machen, damit klar bleibt, was einen Fehler auslöst.

## Rollout-Protokoll

### Welle 1 — 2026-12-03 (live)

| Function | neues Deployment | Rollback auf | Test |
|---|---|---|---|
| `daily-error-report` | `6b113251e061879e193e` | `6a61cdb1b00353725b49` | async ausgeführt: `completed` 204 in 1,0 s, Bericht versandt |
| `cleanup-expired-polls` | `6b1132bcbf2c9ed481c1` | `6a2d732eee180136e9b7` | async ausgeführt: `completed` 204 in 0,8 s |
| `cleanup-expired-announcements` | `6b1132c7ea2014083523` | `6a61cdb01db89b2d6089` | async ausgeführt: `completed` 204 in 0,9 s |
| `on-org-admin-transferred` | `6b1132d30afedc49ca96` | `6b0ed00cb90e142170d1` | nur Build (Event-Function, kein Testaufruf) |
| `revoke-connection` | `6b1132de117659938465` | `6a61cdb3575eda28e896` | Aufruf ohne Nutzer: 401 in 0,7 s (Start ok, kein SDK-Aufruf) |
| `get-child-summary` | `6b1132e9257a8ae6ac94` | `6a61cdb39d75fbb0a6f7` | Aufruf ohne Nutzer: 401 in 0,8 s (Start ok, kein SDK-Aufruf) |

Alle Builds `ready` auf `node-16.0`, ohne `EBADENGINE`/`npm ERR`; aktive `deploymentId` jeweils kontrolliert.

**Auffälligkeit:** Der allererste Aufruf von `daily-error-report` nach dem Deploy (synchron, per API-Key) lief ohne eine einzige Log-Zeile in das 30-s-Limit für synchrone Executions (`failed`, 408). Der direkt folgende asynchrone Lauf derselben Deployment war nach 1,0 s fertig, die anderen fünf Functions starteten beim ersten Aufruf in < 1 s. Ursache unklar (einmaliger Hänger beim Start oder beim ersten `functions.list`). Beobachten: der geplante Lauf am 2026-12-04 um 07:00 und dessen Bericht. Tritt es erneut auf, vor Welle 2 klären.

**Beobachtung bis 2026-12-05:** Geplante Läufe von `daily-error-report` am 2026-12-04 (2,8 s) und 2026-12-05 (2,5 s) auf der neuen Deployment `completed`; der 30-s-Hänger trat nicht wieder auf. Bericht vom 2026-12-04: 2 Fehler, beide nicht vom neuen SDK: der oben beschriebene manuelle Aufruf und ein `self-service`-Timeout (14 s) am 2026-12-03 09:05 auf der alten Deployment. Bericht vom 2026-12-05: keine Fehler (keine Mail). Seit dem Deploy keine fehlgeschlagene Execution der Welle-1-Functions; `cleanup-expired-*` liefen je 3× per Zeitplan.

### Welle 2 — 2026-12-05 (live)

| Function | neues Deployment | Rollback auf | Test |
|---|---|---|---|
| `on-claim-request` | `6b14019a85334dde7d05` | `6b1046cc451db372bf39` | nur Build (Event) |
| `on-claim-confirmed` | `6b1401a5b1c4b4483b10` | `6b1046d756823d2f9d6c` | nur Build (Event) |
| `on-child-org-invite` | `6b1401b0adf343daacb9` | `6a61cdb287626d0ce507` | nur Build (Event) |
| `on-new-invitation` | `6b1401bbc246bb2c9daf` | `6b0ea8e8e4e81a08b1b8` | nur Build (Event) |
| `on-parent-consent` | `6b1401c6c8ce5178c418` | `6b1046e8481e9dd1342a` | nur Build (Event) |
| `process-my-invitations` | `6b1401d1e322cf3f1f6c` | `6b111d09e2b62f619973` | Aufruf ohne Nutzer: 401 in 0,7 s |
| `on-new-report` | `6b1401dcf1f954c75123` | `6b111d1ae501a3964080` | nur Build (Event) |
| `on-new-announcement` | `6b1401e81b6f2e490894` | `6b0ed001afb7e25f2ee0` | nur Build (Event) |
| `on-poll-vote` | `6b1401f32e5ee6bc69d2` | `6a61cdb0c44d36bee998` | nur Build (Event) |
| `on-new-conversation-request` | `6b1401fe41752a246f5a` | `6a61cdb09fed9f006913` | nur Build (Event) |
| `delete-account` | `6b1402095040c9c5e3eb` | `6b0ea8ffb2cf85920df7` | Aufruf ohne Nutzer: 401 in 1,4 s; Zeitplan-Lauf 12:30 UTC (`resumeStale` → `listDocuments` auf `users`): `completed` 200 in 0,1 s |

Alle Builds `ready` (6–8 s) auf `node-16.0`, ohne `EBADENGINE`/`npm ERR`/`SyntaxError`; aktive `deploymentId` jeweils kontrolliert. Die Event-Functions werden erst durch echte Ereignisse (Eltern-Anfragen, Einladungen, Meldungen, Pinnwand, Umfragen, Chat-Anfragen) geprüft — die Nutzung ist gering, deshalb vor Welle 3 die Executions dieser Functions ansehen, nicht nur den Bericht.

**Beobachtung bis 2026-12-06:** Bericht vom 2026-12-06 07:00: keine Fehler (keine Mail). Seit dem Deploy keine fehlgeschlagene Execution der Welle-2-Functions. Echt gelaufen: `delete-account` (Zeitplan, 120× `completed` 200) und `on-new-conversation-request` (1× 204). Die beiden 401 vom 2026-12-05 12:23 sind die Testaufrufe oben. Die übrigen Event-Functions der Welle 2 hatten noch kein Ereignis; sie nutzen dieselben SDK-Aufrufe wie die schon gelaufenen.

### Welle 3 — 2026-12-06 (live)

Vorab: `main` hat seit dem Branch-Abzweig (`6187b8c`) keine Function geändert (nur Flutter, PR #27/#30), der Deploy rollt also nichts zurück. Mock-Test `test-functions-mock.cjs` grün (inkl. SDK-Vertrag 26.1.0). Deploy ca. 11:10 UTC.

| Function | neues Deployment | Rollback auf | Test |
|---|---|---|---|
| `org-action` | `6b1542faf24b1bb404d1` | `6b0ed01fb2d28fda8e65` | Aufruf ohne Nutzer: 401 in 1,2 s |
| `admin-member-action` | `6b15430630cd4281c67a` | `6b111d150be94169a10d` | Aufruf ohne Nutzer: 401 in 0,7 s |
| `moderate-message` | `6b15431135e9a0f2984d` | `6af871748fd3fc1d65e8` | Aufruf ohne Nutzer: 401 in 1,2 s |
| `set-reaction` | `6b15431c35e8b5dc8c01` | `6af8718756a8b6b225c7` | Aufruf ohne Nutzer: 401 in 0,8 s |
| `conversation-action` | `6b15432735c82e4bb985` | `6b111d2bd35f8756415f` | Aufruf ohne Nutzer: 401 in 1,4 s |
| `self-service` | `6b1543326f6342a0da25` | `6b111d25eeeb0434778f` | Aufruf ohne Nutzer: 401 in 0,8 s |
| `sync-media-acl` | `6b15433d73757e660b60` | `6b103060bf0dcdc6ff1f` | nur Build (Event, 4 Trigger erhalten) |
| `on-member-guardians-changed` | `6b154348788dcf8cf808` | `6a61cdb1a8b337a25c93` | nur Build (Event, Trigger erhalten) |
| `cleanup-old-messages` | `6b154353855f4eabafcd` | `6b0ff4d1166c9ef3d90b` | nur Build; nicht manuell gestartet (löscht Daten), erster Lauf per Zeitplan `30 3 * * *` |

Alle Builds `ready` (6–7 s) auf `node-16.0`, ohne `EBADENGINE`/`npm ERR`/`SyntaxError`; aktive `deploymentId`, Zeitplan und Event-Trigger jeweils kontrolliert. Die 401-Tests prüfen nur den Start; die SDK-Aufrufe laufen erst bei echter Nutzung (App öffnen → `self-service/setFcmToken` + `sync-media-acl`, Reaktion, Chat-Aktion, Moderation).

**Beobachtung bis 2026-12-07:** Seit dem Welle-3-Deploy keine fehlgeschlagene Execution, über alle Functions. Echt auf den 26.1-Deployments gelaufen: `cleanup-old-messages` (Zeitplan), `sync-media-acl` (16×), `conversation-action`, `moderate-message`, `set-reaction`, `on-member-guardians-changed`.

### Zurückgesetzt durch Deploys aus `main` — 2026-12-06

PR #31 (Schach) und PR #32 (Release-Review 254) wurden am 2026-12-06 aus `main` deployt, also mit node-appwrite **14.2**. Das hat die 26.1-Deployments ersetzt (erkennbar im Build-Log: `added 2 packages` statt 4):

- 11:59 UTC: `org-action`
- 17:58 UTC: `admin-member-action`, `self-service`, `delete-account`, `on-claim-confirmed`, außerdem `on-new-message` und `sync-supervisor-team` (Welle 4, liefen ohnehin auf 14.2)
- neu auf 14.2: `chess-action`

Behoben durch Merge von `main` in diesen Branch (`3177593`, Konflikt nur im Mock-Test; `chess-action` ebenfalls auf 26.1.0). Danach ist der Function-Code identisch mit `main`; nur `package.json`/Lockfiles unterscheiden sich. **Ab jetzt nur noch aus diesem Branch (bzw. nach dem Merge aus `main`) deployen, sonst wiederholt sich das.**

### Nachdeploy — 2026-12-07 (live)

Deploy ca. 07:35 UTC aus `3177593`.

| Function | neues Deployment | Rollback auf (Stand `main`, 14.2) | Test |
|---|---|---|---|
| `on-claim-confirmed` | `6b1661f015d6c7074bbf` | `6b15a23bf065eb18e311` | nur Build (Event) |
| `delete-account` | `6b1661fb3dfd80b80351` | `6b15a26ecec0febff4a3` | Aufruf ohne Nutzer: 401 in 1,5 s |
| `org-action` | `6b16620646e210f8e947` | `6b154e2e383065532ba5` | Aufruf ohne Nutzer: 401 in 0,9 s |
| `admin-member-action` | `6b166211561031452934` | `6b15a268f02f15ec6f43` | Aufruf ohne Nutzer: 401 in 1,3 s |
| `self-service` | `6b16621c6850427d6bd5` | `6b15a2631da21fa97a95` | Aufruf ohne Nutzer: 401 in 1,3 s |

Alle Builds `ready` auf `node-16.0`, Logs ohne `EBADENGINE`/`npm ERR`/`SyntaxError`, aktive `deploymentId` jeweils kontrolliert. `org-action`, `admin-member-action` und `self-service` installieren wieder 4 Pakete (26.1).

**`chess-action`** (neu aus `main`, ca. 07:45 UTC): `6b1662b145c43b009176`, Rollback auf `6b15a42f11ab76d51869` (14.2). Build `ready`, Log sauber, aktiv kontrolliert, Variablen (`APPWRITE_*`, `FCM_*`) erhalten, Aufruf ohne Nutzer: 401 in 1,4 s. Die Paketzahl (27) unterscheidet hier nicht zwischen 14.2 und 26.1, weil `google-auth-library` `json-bigint` ohnehin mitbringt; die Version kommt aus dem mitgeschickten `package-lock.json` (26.1.0).

### Welle 4 — 2026-12-07 (live)

Einzeln deployt (ca. 07:50–08:10 UTC) aus `4083a8f`; vorab geprüft, dass `main` an diesen vier Functions keinen Code nach ihrem bisherigen Live-Stand geändert hat (nur das SDK ändert sich).

| Function | neues Deployment | Rollback auf | Test |
|---|---|---|---|
| `sync-supervisor-team` | `6b1663327221fa862179` | `6b15a252314253a36b59` | nur Build (Event, Trigger erhalten); noch kein Member-Ereignis |
| `sync-conversation-permissions` | `6b1665b59c4658b6e065` | `6b1046f3564056c40ebc` | echt: Chat-Update durch Testnachricht, `completed` 204 in 1,6 s |
| `on-new-message` | `6b166743cd372abfb1f9` | `6b15a2472a216887a22f` | echt: Testnachricht, 3× `FCM OK`, `completed` 204 in 2,2 s; Pushes auf zwei Konten angekommen |
| `mark-as-read` | `6b166800b1de930506b7` | `6b0ea8f9d4cbd368ba9d` | echt: Chat auf Empfängerkonto geöffnet, 3× `completed` 200, median 0,13 s (alter Deploy: median 0,12 s, max 1,2 s) |

Alle Builds `ready` auf `node-16.0`, Logs ohne `EBADENGINE`/`npm ERR`/`SyntaxError`, aktive `deploymentId` jeweils kontrolliert. `mark-as-read` erst nach dem echten Lauf von `on-new-message` und `sync-conversation-permissions` deployt.

**Damit laufen alle 31 Functions auf node-appwrite 26.1.0.**

**Admin-Test 2026-12-07 ~08:17 UTC** (Rollen und Admin-Übergabe in einer Org, alle auf 26.1-Deployments, keine fehlgeschlagene Execution): `admin-member-action/updateRole` 2× 200 (member → moderator, moderator → member), daraufhin `sync-supervisor-team` 2× 204: neuer Moderator ins `sup_`-Team und in die Conv-Teams, abgestufter aus `sup_` und den Teams entfernt, in denen er nicht Teilnehmer ist. Ist-Abgleich danach: `sup_`-Team = aktive Admins/Mods, alle 5 Conv-Teams der Org = Soll (Teilnehmer + Guardians + Aufsicht). Außerdem `org-action` 2× 200, `on-org-admin-transferred` 2× 204, `on-member-guardians-changed` 2× 204, `sync-media-acl` 6× 204, `delete-account` 200.

Offen: nur noch die 07:00-Berichte der nächsten Tage. Bis `main` diesen Branch enthält, Functions nur aus diesem Branch deployen.
