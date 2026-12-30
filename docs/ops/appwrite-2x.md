# Appwrite-Server 1.9 → 2.x (Fahrplan Schritt 6)

**Stand 2026-12-30: Zielversion 2.8.2. Voraussetzungen im Repo und an den Functions geprüft (Abschnitt „Prüfung 2026-12-30“), am Server noch nichts geändert. Termin: Samstag, 2027-01-02, vormittags. Bis dahin keine App-Releases und keine Function-Deploys.**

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
| 2.8.0 | 2026-12-08 | Upgrade direkt **von 1.9.6 oder 2.7.5** dokumentiert |
| 2.8.1 | 2026-12-18 | Sicherheit: PHP 8.5.14, Executor 1.3.12; keine API- oder Schemaänderung |
| **2.8.2** | 2026-12-23 | **Ziel.** Sicherheit: Upsert (nur MariaDB), Cursor-Prüfung, Build-Logs; keine Schemaänderung |

**Entscheidung (2026-12-11): 2.8.x, Upgrade in rund zwei Wochen direkt auf der Produktion**, abgesichert durch einen Hetzner-Snapshot (kein zweiter Server, bei etwa 15 aktiven Nutzern vertretbar). Bis dahin hat 2.8 idealerweise einen ersten Patch. Gründe für 2.8:

- 2.8 ist der einzige Release, der den direkten Weg von 1.9 dokumentiert. Für 2.1 bis 2.7 heißt es „erst 2.0.0, dann …“, das wären mehrere Upgrades hintereinander.
- 2.8.0 ist drei Tage alt und das erste Release mit Rust-Teilen (Mails, Execution-Logs, Bildverarbeitung).
- **MongoDB 8.2 → 8.3:** Nach dem Upgrade hebt MongoDB seine Feature-Compatibility-Version selbst an. Zurück auf 1.9.10 geht es danach nur noch über das Backup (Snapshot).
- Von 1.9.10 geht es ebenfalls direkt: `migrate` wählt die Migration nach der **Ziel**version (2.8.2 → `V25`, dieselbe Klasse wie ab 1.9.6), die Ausgangsversion wird nicht geprüft. `upgrade` übernimmt MongoDB aus `_APP_DB_ADAPTER`. (Im Quellcode von 2.8.2 nachgesehen, nicht ausprobiert.)

## Befunde: Was ändert sich für uns?

Ausgewertet: Release-Notes 2.0.0 bis 2.8.0, Changelogs von `sdk-for-flutter` 27 bis 29 und `sdk-for-node` 27 bis 33, die verlinkten PRs zu den Breaking Changes. Appwrite selbst sagt: „Existing projects keep working“, die APIs bleiben, ältere Antwortformate werden weiter bedient.

### Unkritisch, nur prüfen

| # | Änderung (Version) | Uns betrifft | Prüfung |
|---|---|---|---|
| 1 | **E-Mail-OTP: `tokenId` statt `userId`** (2.8) | `sendEmailOtp` ruft `createEmailToken(userId: ID.unique())` und gibt `token.userId` an `createSession(userId:)`. Der Server liefert jetzt die übergebene ID zurück und akzeptiert `userId` beim Einlösen weiter (deprecated). Alte Apps melden sich also weiter an. Unbekannte Konten bekommen 401 statt 404; die App fängt Fehler allgemein ab. | Anmeldung mit bestehendem **und** neuem Konto, mit aktueller und alter App |
| 2 | **Executions nur noch in ClickHouse** (2.2) | Ältere Executions sind nach dem Upgrade nicht mehr sichtbar. `daily-error-report` filtert per `listExecutions` auf `status` und `$createdAt`. | `daily-error-report` per Hand ausführen; ClickHouse-RAM beobachten |
| 3 | **Origin-Prüfung**: Realtime prüft Origin für jedes Projekt (2.4); App-IDs gelten nicht mehr als Web-Origin (2.8) | Android sendet `appwrite-android://…` und wird über das Schema akzeptiert. Die Web-App braucht eine **Web-Plattform `app.guardian-com.de`** im Projekt. | Plattformen im Projekt ansehen; steht dort noch `*`, durch echte Hosts ersetzen (Sicherheits-Hinweis 2.8) |
| 4 | **JWT an Projekt gebunden** (2.4) | Medien-JWT (`createJWT`) entsteht im selben Projekt. JWTs von vor dem Upgrade verfallen einmalig; die App erneuert sie. | Bilder/Sprachnachrichten direkt nach dem Upgrade |
| 5 | **Realtime-Grenzen** (2.7): höchstens 100 Kanäle pro Verbindung, 32 Verbindungen pro Nutzer und Worker | Die App hört auf rund 10 Collection-Kanäle plus je einen pro Org, eigenem Member-Doc, offenem Chat und offener Partie. Kritisch erst ab etwa 80 Orgs pro Nutzer. | — |
| 6 | **Realtime nutzt die Session-Regeln von HTTP** (2.6.2) | `RealtimeBroadcaster.reconnect()` nach Login/Abmelden/Resume | Nutzerwechsel, App aus Hintergrund holen |
| 7 | **Bulk-Schreiben aus Client-Sessions → 401** (2.7) | Die App nutzt keine Bulk-Methoden. | — |
| 8 | **Projekt nur aus Header/Query** (2.8) | `executeRaw` sendet `X-Appwrite-Project` selbst. | Callables |
| 9 | **Runtime `node-16.0`** | Gibt es in 2.8 weiter (als deprecated markiert). Executor 0.25 → 1.3.10, Orchestrator 5.0. Builds überleben laut 2.0 das Upgrade. | jede Function mindestens einmal ausführen; schlägt eine fehl, neu deployen |
| 10 | **`node-appwrite` 26.1 gegen 2.x** | Sendet Antwortformat 1.9.5; der Server rechnet zurück (z. B. `Execution.functionId`). | `node appwrite/check-sdk-responses.js` |
| 11 | **`GET /v1/health/executions` entfernt** (2.0) | Uptime Kuma nutzt es nicht, `web-cache-headers.md` prüft `/v1/health/version`. | — |
| 12 | **Mails über Rust-Worker** (2.8) | OTP-Mails nutzen dieselben `_APP_SMTP_*`. | OTP-Mail empfangen |
| 13 | **Sites auf dem Orchestrator** (2.0) | `deploy-web.js` lädt ein fertiges Build hoch und aktiviert es. | `deploy-web.js` einmal ausführen |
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
- **Override-Datei vor dem Upgrade kürzen:** Sie führt alle Services von 1.9 mit `restart:` auf. `appwrite-worker-audits` und `appwrite-assistant` gibt es in 2.8.2 nicht mehr. Ein Service, der nur in der Override-Datei steht, hat kein Image, und `docker compose` bricht für das ganze Projekt ab. Der Installer behält die Datei seit 2.5, bereinigt sie aber nicht.
- **Topologie:** `upgrade` erkennt bei uns „separate“ (einzelne Worker) und behält das bei. `--topology=combined` spart Container und RAM.
- **Neue Ports:** Traefik veröffentlicht in 2.8.2 zusätzlich 8883 und 8084 (MQTT). Wir nutzen sie nicht; die Hetzner-Firewall (nur 22/80/443) muss sie blocken.
- Override-Datei, Labels: Traefik 3.6 → 3.8: Die `Cache-Control`-Labels für `app.guardian-com.de` nach dem Upgrade prüfen (`web-cache-headers.md`).
- Neue Container: ClickHouse, `appwrite-worker-mails`, `appwrite-worker-executions`; „combined topology“ hat weniger Container als 1.9. Der Embedding-Container ist in 2.x standardmäßig aus. RAM vorher und nachher messen (`docker stats --no-stream`).

## Prüfung 2026-12-30

| Voraussetzung | Ergebnis |
|---|---|
| 2.8 hat einen Patch | ja, 2.8.1 und 2.8.2, ohne neue Breaking Changes |
| Bekannte Upgrade-Fehler | in den Issues seit 2026-12-01 nichts gefunden, das uns trifft |
| Server | 1.9.10; Zertifikate gültig bis 2027-03-09 (API) und 2027-02-12 (Web) |
| Functions | 33, alle `node-16.0`; 6520 Executions in 7 Tagen, 0 Fehler; Trigger und Zeitpläne wie in `appwrite.config.json` |
| `node-16.0` in 2.8.2 | in der Runtime-Liste (deprecated), Images auf Docker Hub vorhanden |
| Android | `minVersionCode` 368 = aktuelle Version, ältere Apps müssen nicht getestet werden |
| Web | Build 368, gleicher Stand wie Android |
| Plattformen | `app.guardian-com.de` erlaubt, fremde Origins werden mit 403 abgelehnt → kein `*` |
| `.env` | `mongodb`, `_APP_OPENSSL_KEY_V1` gesetzt, `node-16.0` freigegeben, HTTPS erzwungen, Logging-Variablen leer → nichts zu ändern |
| Override-Datei | von 29 Services fehlt in 2.8.2 nur `appwrite-worker-audits` → im Wartungsfenster entfernen |
| RAM | 7,6 GB, 3,1 GB verfügbar. ClickHouse kommt dazu; `appwrite-embedding` (rund 780 MB) und die einzelnen Worker fallen mit `combined` weg → voraussichtlich ausreichend |
| Speicherplatz | 50 GB frei. Vorher 90 % belegt: 40 GB Images ohne Tag, am 2026-12-30 mit `docker image prune` entfernt. Nach dem Upgrade prüfen, ob sie sich wieder ansammeln |
| Seit dem Plan neu | Web Push, signierte Systemhinweise, `on-new-message` auch bei Updates → in die Tests aufgenommen |

## Ablauf

### Phase A: Vorbereitung (Produktion unverändert)

1. **Konfiguration ansehen** (auf dem Server, nur lesend, gibt keine Geheimnisse aus):

   ```bash
   cd ~/appwrite
   grep -E '^(_APP_VERSION|_APP_DB_ADAPTER|_APP_DOMAIN|_APP_OPTIONS_FORCE_HTTPS|_APP_FUNCTIONS_RUNTIMES|_APP_CONSOLE_URL|_APP_TRUSTED_PROXIES|_APP_STORAGE_DEVICE|COMPOSE_PROFILES)=' .env
   awk '/^_APP_OPENSSL_KEY_V1=/{v=substr($0,index($0,"=")+1); print "OPENSSL_KEY_V1:", (v==""?"LEER":(v ~ /your-secret-key/?"PLATZHALTER":"gesetzt"))}' .env
   grep -oE '^_APP_(LOGGING_[A-Z_]+|EXECUTIONS_DUAL_WRITE|CONSOLE_URL_SCHEME|ASSISTANT_OPENAI_API_KEY)=.?' .env | sed 's/=.$/= (gesetzt)/'
   echo '--- Services in der Override-Datei:'; grep -E '^  [a-z]' docker-compose.override.yml
   free -h; df -h /; docker system df
   docker stats --no-stream --format 'table {{.Name}}\t{{.MemUsage}}'
   ```

   Steht bei `OPENSSL_KEY_V1` „LEER“ oder „PLATZHALTER“: nicht ändern und nicht upgraden, erst klären.
2. **Plattformen** des Projekts in der Console ansehen: Web `app.guardian-com.de` vorhanden? Wildcard `*`?
3. **Termin** festlegen (2–3 Stunden, ruhige Zeit), Nutzer vorher informieren. Bereitlegen: ein Android-Gerät und ein Browser mit eingeschalteten Benachrichtigungen, beide mit der aktuellen App.
4. **Web-App** auf den Stand der Android-App bringen (`npm run deploy-web`).
5. Direkt vor dem Termin noch einmal auf neue 2.8-Releases und offene Upgrade-Issues sehen.

### Phase B: Upgrade auf der Produktion (ohne zweiten Server)

Warum ohne Staging: wenige Nutzer, kurze Wartung vertretbar, Rollback per Snapshot. Der Preis: Alles, was zwischen Snapshot und Rollback geschrieben wird, geht beim Zurückspielen verloren. Deshalb wird **im Wartungsfenster** vollständig getestet und dort über „bleibt“ oder „zurück“ entschieden. Fällt ein Fehler erst Tage später auf, wird vorwärts repariert statt zurückgespielt.

1. Wartung ankündigen; Function-Executions der letzten Tage als Vergleich notieren (gehen beim Upgrade verloren).
2. Sichern, in dieser Reihenfolge (`mongodump` braucht den laufenden MongoDB-Container):
   1. Alles außer MongoDB stoppen: `docker compose stop $(docker compose ps --services | grep -vx mongodb)`
   2. `mongodump` in eine Datei, Größe prüfen (nicht 0), Datei auf den eigenen Rechner kopieren; ebenso `.env`, `docker-compose.yml` und `docker-compose.override.yml`.
   3. `docker compose stop`, dann **Hetzner-Snapshot**. Erst weitermachen, wenn er fertig ist. Name und Zeit ins Protokoll.
   4. Übrige Function-Container entfernen, `docker compose stop` erfasst sie nicht (der Executor legt sie bei Bedarf neu an): `docker ps -aq --filter name=exc1- | xargs -r docker rm -f`
   5. In der Override-Datei den Block `appwrite-worker-audits` entfernen, Prüfung `docker compose config --quiet`.
3. Upgrade 1.9.10 → 2.8.2 aus dem Ordner **über** `appwrite`, Web-Installer per SSH-Tunnel (`ssh -L 20080:localhost:20080 …`):

   ```bash
   cd ~
   docker run -it --rm \
     --publish 127.0.0.1:20080:20080 \
     --volume /var/run/docker.sock:/var/run/docker.sock \
     --volume "$(pwd)"/appwrite:/usr/src/code/appwrite:rw \
     --entrypoint="upgrade" \
     appwrite/appwrite:2.8.2 --topology=combined
   cd ~/appwrite && docker compose exec appwrite migrate
   ```
4. Nacharbeiten: Restart-Policies (`docker inspect … RestartPolicy`), Override-Datei aktiv, von außen nur 22/80/443 erreichbar (auch 8883, 8084 und 27017 testen), RAM (`docker stats --no-stream`), `Cache-Control` der Web-App (`web-cache-headers.md`).
5. **Tests im Fenster**, auf Android und im Browser:
   - Anmeldung per E-Mail-OTP (bestehendes Konto; neues Konto mit einer Test-Adresse), Abmelden, Konto wechseln
   - Org-Liste, Chat senden/empfangen in Echtzeit, App aus dem Hintergrund, **Push** auf Android
   - **Web Push** im Browser bei geschlossener App; „Auf allen Geräten abmelden“
   - Bild, Mehrfachbild, Sprachnachricht, Datei (Upload und Anzeige)
   - **Systemhinweise** bleiben stehen (Mitglied zu Gruppe hinzufügen, Schach-Ergebnis); Keyword in eine Nachricht hineinbearbeiten → genau ein Alarm
   - Callables (z. B. `conversation-action`, `self-service`, `get-child-summary`), Schach-Zug, geplante Nachricht
   - `daily-error-report` per Hand ausführen, Executions aller Functions ansehen
   - Web-App laden (bestehendes Site-Deployment), danach einmal `deploy-web.js`
   - `node appwrite/check-tablesdb-events.mjs`, `node appwrite/check-sdk-responses.js`
6. **Entscheidung:** alles grün → Wartung beenden. Sonst Server per „Rebuild“ aus dem Snapshot zurücksetzen (IP bleibt), danach Login + Chat prüfen. Wegen MongoDB 8.3 gibt es kein Downgrade ohne Snapshot.
7. Am nächsten Morgen: Fehlerbericht und Executions.

### Phase C: SDKs (eigene PRs, erst wenn die Produktion stabil ist)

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

- Keine. Termin: 2027-01-02, vormittags.

## Rollout-Protokoll

| Datum | Schritt | Ergebnis |
|---|---|---|
| 2026-12-11 | Plan erstellt | — |
| 2026-12-11 | Entscheidung: kein Staging-Server, Upgrade direkt mit Snapshot in ca. 2 Wochen | — |
| 2026-12-30 | Voraussetzungen geprüft, Ziel 2.8.2, Ablauf korrigiert (Backup-Reihenfolge, Override-Datei, Ports) | Phase A offen |
| 2026-12-30 | Server-Werte, Plattformen und Web-Stand geprüft | in Ordnung bis auf den Speicherplatz |
| 2026-12-30 | `docker image prune`: 40 GB frei, alle Container laufen | Server bereit, Termin offen |
| 2026-12-30 | Termin festgelegt: 2027-01-02, vormittags | — |
