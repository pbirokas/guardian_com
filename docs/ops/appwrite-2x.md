# Appwrite-Server 1.9 → 2.x (Fahrplan Schritt 6)

**Stand 2026-12-11: Plan, noch nichts am Server geändert.**

Ausgangslage:

| Bereich | Stand |
|---|---|
| Server | Appwrite 1.9.10, MongoDB 8.2.5, Executor 0.25.4 |
| Hosting | Hetzner `guardian-appwrite-8gb-hel1-1` (8 GB), Cloud Firewall nur 22/80/443 |
| App | Flutter-SDK `appwrite` 26.1.0 (Antwortformat 1.9.6), TablesDB |
| Functions | `node-appwrite` 26.1.0 auf Runtime `node-16.0`, TablesDB |
| Wartungsskripte | `node-appwrite` 26.1.0, TablesDB |

Die Schritte 1 bis 5 sind erledigt. App, Functions und Skripte nutzen kein `Databases` mehr (Ausnahmen: `check-tablesdb-events.mjs` und der Mock).

## Zielversion

| Version | Datum | Bemerkung |
|---|---|---|
| 1.9.11 | 2026-12-02 | nur Executor 0.25.5 |
| 2.0.0 | 2026-09-07 | erste 2.x |
| 2.7.5 | 2026-12-02 | letzter Patch der 2.7-Reihe |
| **2.8.0** | 2026-12-08 | aktuell; Upgrade direkt **von 1.9.6 oder 2.7.5** dokumentiert |

**Empfehlung: 2.8.x**, Produktion aber erst, wenn 2.8 einen ersten Patch hat oder rund zwei Wochen ohne Hotfix läuft (also frühestens Anfang Januar). Den Staging-Test kann man vorher machen. Gründe:

- 2.8 ist der einzige Release, der den direkten Weg von 1.9 dokumentiert. Für 2.1 bis 2.7 heißt es „erst 2.0.0, dann …“, das wären mehrere Upgrades hintereinander.
- 2.8.0 ist drei Tage alt und das erste Release mit Rust-Teilen (Mails, Execution-Logs, Bildverarbeitung).
- **MongoDB 8.2 → 8.3:** Nach dem Upgrade hebt MongoDB seine Feature-Compatibility-Version selbst an. Zurück auf 1.9.10 geht es danach nur noch über das Backup (Snapshot).
- Ob „von 1.9.6“ auch für 1.9.10 gilt, ist nicht ausdrücklich dokumentiert. Das klärt der Staging-Test.

## Befunde: Was ändert sich für uns?

Ausgewertet: Release-Notes 2.0.0 bis 2.8.0, Changelogs von `sdk-for-flutter` 27 bis 29 und `sdk-for-node` 27 bis 33, die verlinkten PRs zu den Breaking Changes. Appwrite selbst sagt: „Existing projects keep working“, die APIs bleiben, ältere Antwortformate werden weiter bedient.

### Unkritisch, nur prüfen

| # | Änderung (Version) | Uns betrifft | Prüfung |
|---|---|---|---|
| 1 | **E-Mail-OTP: `tokenId` statt `userId`** (2.8) | `sendEmailOtp` ruft `createEmailToken(userId: ID.unique())` und gibt `token.userId` an `createSession(userId:)`. Der Server liefert jetzt die übergebene ID zurück und akzeptiert `userId` beim Einlösen weiter (deprecated). Alte Apps melden sich also weiter an. Unbekannte Konten bekommen 401 statt 404; die App fängt Fehler allgemein ab. | Staging: Anmeldung mit bestehendem **und** neuem Konto, mit aktueller und alter App |
| 2 | **Executions nur noch in ClickHouse** (2.2) | Ältere Executions sind nach dem Upgrade nicht mehr sichtbar. `daily-error-report` filtert per `listExecutions` auf `status` und `$createdAt`. | Staging: `daily-error-report` per Hand ausführen; ClickHouse-RAM beobachten |
| 3 | **Origin-Prüfung**: Realtime prüft Origin für jedes Projekt (2.4); App-IDs gelten nicht mehr als Web-Origin (2.8) | Android sendet `appwrite-android://…` und wird über das Schema akzeptiert. Die Web-App braucht eine **Web-Plattform `app.guardian-com.de`** im Projekt. | Plattformen im Projekt ansehen; steht dort noch `*`, durch echte Hosts ersetzen (Sicherheits-Hinweis 2.8) |
| 4 | **JWT an Projekt gebunden** (2.4) | Medien-JWT (`createJWT`) entsteht im selben Projekt. JWTs von vor dem Upgrade verfallen einmalig; die App erneuert sie. | Bilder/Sprachnachrichten direkt nach dem Upgrade |
| 5 | **Realtime-Grenzen** (2.7): höchstens 100 Kanäle pro Verbindung, 32 Verbindungen pro Nutzer und Worker | Die App hört auf rund 10 Collection-Kanäle plus je einen pro Org, eigenem Member-Doc, offenem Chat und offener Partie. Kritisch erst ab etwa 80 Orgs pro Nutzer. | — |
| 6 | **Realtime nutzt die Session-Regeln von HTTP** (2.6.2) | `RealtimeBroadcaster.reconnect()` nach Login/Abmelden/Resume | Staging: Nutzerwechsel, App aus Hintergrund holen |
| 7 | **Bulk-Schreiben aus Client-Sessions → 401** (2.7) | Die App nutzt keine Bulk-Methoden. | — |
| 8 | **Projekt nur aus Header/Query** (2.8) | `executeRaw` sendet `X-Appwrite-Project` selbst. | Callables auf Staging |
| 9 | **Runtime `node-16.0`** | Gibt es in 2.8 weiter (als deprecated markiert). Executor 0.25 → 1.3.10, Orchestrator 5.0. Builds überleben laut 2.0 das Upgrade. | Staging: jede Function mindestens einmal ausführen; schlägt eine fehl, neu deployen |
| 10 | **`node-appwrite` 26.1 gegen 2.x** | Sendet Antwortformat 1.9.5; der Server rechnet zurück (z. B. `Execution.functionId`). | `node appwrite/check-sdk-responses.js` gegen Staging |
| 11 | **`GET /v1/health/executions` entfernt** (2.0) | Uptime Kuma nutzt es nicht, `web-cache-headers.md` prüft `/v1/health/version`. | — |
| 12 | **Mails über Rust-Worker** (2.8) | OTP-Mails nutzen dieselben `_APP_SMTP_*`. | OTP-Mail auf Staging empfangen |
| 13 | **Sites auf dem Orchestrator** (2.0) | `deploy-web.js` lädt ein fertiges Build hoch und aktiviert es. | Staging: `deploy-web.js` einmal ausführen |
| 14 | **Event-Namen** | `databases.<db>.collections.<c>.documents…` in App-Kanälen und Function-Triggern | `node appwrite/check-tablesdb-events.mjs` (Pflicht laut `CLAUDE.md`) |
| 15 | **Neue Functions mit Logging aus** (2.8) | Bestehende behalten ihre Einstellung; wir legen keine an. | — |

### Server-Konfiguration (`~/appwrite/.env`, `docker-compose.override.yml`)

Vor dem Upgrade ansehen, nichts davon im Repo:

- `_APP_OPENSSL_KEY_V1` muss gesetzt und kein Platzhalter sein (ab 2.4 startet die Produktion sonst nicht). Nicht ändern: Sessions, JWTs und verschlüsselte Daten hängen daran.
- `_APP_JOBS_SECRET` erzeugt `upgrade` selbst (Pflicht ab 2.6.2/2.8).
- `_APP_TRUSTED_PROXIES`: Traefik läuft im selben Docker-Netz (private Adressen) → Standard passt. Steht ein öffentlicher Proxy davor (z. B. Cloudflare)? Wenn ja, dessen Bereiche eintragen, sonst teilen sich alle Nutzer ein Rate-Limit.
- `_APP_OPTIONS_FORCE_HTTPS` (Wert notieren; ab 2.8 strenger für `http://`-Origins).
- `_APP_CONSOLE_URL` (ab 2.3 die eine Quelle für Console-Links).
- Entfallen: `_APP_LOGGING_PROVIDER`, `_APP_LOGGING_CONFIG_REALTIME`, `_APP_EXECUTIONS_DUAL_WRITE`, `_APP_CONNECTIONS_DB_LOGS`, `_APP_MAINTENANCE_RETENTION_USAGE_HOURLY`, `_APP_CONSOLE_URL_SCHEME`, `_APP_ASSISTANT_OPENAI_API_KEY`. Ein `_APP_LOGGING_CONFIG` mit LogOwl-, Raygun- oder AppSignal-DSN bricht ab 2.1 den Start ab (nur noch Sentry).
- `_APP_FUNCTIONS_RUNTIMES` muss `node-16.0` enthalten (Upgrades behalten den Wert).
- Override-Datei: Der Installer behält sie seit 2.5. Traefik 3.6 → 3.8: Die `Cache-Control`-Labels für `app.guardian-com.de` nach dem Upgrade prüfen (`web-cache-headers.md`).
- Neue Container: ClickHouse, `appwrite-worker-mails`, `appwrite-worker-executions`; „combined topology“ hat weniger Container als 1.9. Der Embedding-Container ist in 2.x standardmäßig aus. RAM vorher und nachher messen (`docker stats --no-stream`).

## Ablauf

### Phase A: Vorbereitung (Produktion unverändert)

1. **Konfiguration ansehen:** die Werte oben per SSH lesen und im Protokoll notieren (ohne Geheimnisse).
2. **Plattformen** des Projekts in der Console ansehen: Web `app.guardian-com.de` vorhanden? Wildcard `*`?
3. **Endpoint umschaltbar machen:** `appwriteEndpoint` in `core/appwrite_client.dart` ist fest verdrahtet. Für Staging per `--dart-define=APPWRITE_ENDPOINT=…` überschreibbar machen (Standard bleibt Produktion). Kleiner App-PR.

### Phase B: Staging-Klon

1. **Klon:** Hetzner-Snapshot der Produktion (Container kurz gestoppt), daraus einen zweiten Server. Cloud Firewall: nur 80/443 und SSH von der eigenen IP.
2. **Eigener Hostname**, z. B. `appwrite-staging.guardian-com.de` (DNS-Eintrag, `_APP_DOMAIN`, `_APP_DOMAIN_TARGET`, Zertifikat), plus Web-Plattform für die Staging-Web-App.
3. **Entschärfen, bevor Functions laufen.** Der Klon enthält echte Nutzer, echte FCM-Tokens, das Gmail-App-Passwort und alle Zeitpläne. Ohne Entschärfen schickt der Klon echte Pushes und Mails (Einladungen, Fehlerbericht, Push an echte Geräte).
   - Zuerst ohne `appwrite-task-scheduler-functions` und ohne Functions-Worker starten.
   - Per Skript an allen Functions `FCM_SERVICE_ACCOUNT_B64`, `GMAIL_APP_PASSWORD` (und weitere Variablen mit Außenwirkung) durch Dummywerte ersetzen.
   - Erst dann alles starten.
4. **Upgrade** 1.9.10 → 2.8.x nach der Anleitung (Web-Installer mit `--publish 127.0.0.1:20080:20080`, SSH-Tunnel), danach `docker compose exec appwrite migrate`.
5. **Tests**, jeweils mit der **aktuellen** App (main) und der **ältesten noch zugelassenen Release-App** (Build = `minVersionCode` aus `app_config/android`):
   - Anmeldung per E-Mail-OTP (bestehendes und neues Konto), Abmelden, Konto wechseln
   - Org-Liste, Chat senden/empfangen in Echtzeit, App aus dem Hintergrund
   - Bild, Mehrfachbild, Sprachnachricht, Datei (Upload und Anzeige)
   - Callables (z. B. `conversation-action`, `self-service`, `get-child-summary`), Event-Functions (neue Nachricht → `on-new-message` läuft, Push geht ins Leere), Zeitpläne (`send-scheduled-messages`, `cleanup-*`)
   - `daily-error-report` per Hand, Ausgabe im Log
   - Schach-Zug, Einladung (Mail geht ins Leere)
   - Web-App: `deploy-web.js` gegen Staging, Laden im Browser, `Cache-Control`
   - `check-tablesdb-events.mjs`, `check-sdk-responses.js`, `test-functions-mock.cjs` (unverändert)
   - Restart-Policies, offene Ports (`ss -tlnp`, nur 80/443/22 nach außen), RAM
6. Staging-Server danach löschen (er hält echte Nutzerdaten).

### Phase C: Produktion

1. Wartungsfenster ankündigen (Pinnwand oder Mail an Admins).
2. Backup: `mongodump` (Befehl in den Lessons der früheren Upgrades) und Hetzner-Snapshot bei gestoppten Containern.
3. Upgrade + `migrate`, Restart-Policies, Override, Ports prüfen.
4. Rauchtest: Anmeldung, Chat, Bild, Push, eine Callable, `check-tablesdb-events.mjs`, Executions der Functions.
5. **Rollback:** Snapshot zurückspielen. Wegen MongoDB 8.3 kein Downgrade in place.
6. Am nächsten Morgen: Fehlerbericht.

### Phase D: SDKs (eigene PRs, erst wenn die Produktion stabil ist)

1. **App: Flutter-SDK `appwrite` 29** (Antwortformat 2.x).
   - `createSession(tokenId: token.$id, …)` statt `userId`.
   - `Execution` hat `resourceId`/`resourceType`: prüfen, ob `createExecution` wieder geht (dann `executeRaw` ablösen).
   - Ab 28.0 ist das Paket ein Flutter-Plugin mit nativem Android-Push-Code: Manifest und Berechtigungen prüfen.
   - `createPatchedRealtime` (SDK-Interna) und das Event-Typing erneut prüfen.
   - Ab 28.0 füllt das SDK fehlende Felder mit Standardwerten: Modelle mit `fromAppwrite` gegenlesen.
   - Ab 27.0 entfällt `Account.listLogs` (nicht genutzt).
2. **Functions: Runtime `node-16.0` → `node-22`, `node-appwrite` 33** (ab 26.2 `undici`, ab 31 Node ≥ 20). In Wellen wie Schritt 2, inklusive Spezifikation in `appwrite.config.json` und `deploy-functions.js`.
3. **Wartungsskripte:** `node-appwrite` 33 (lokal Node 20+).

## Offene Entscheidungen

- Zielversion und Zeitpunkt der Produktion (Empfehlung oben).
- Wer den Staging-Server anlegt (Hetzner-Zugang und DNS liegen beim Owner).

## Rollout-Protokoll

| Datum | Schritt | Ergebnis |
|---|---|---|
| 2026-12-11 | Plan erstellt | — |
