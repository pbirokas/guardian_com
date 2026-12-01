# Release-Review 141 → 182 — Notfall-Fix (Server)

Erstes `/release-review` (2026-11-26) über Build 141 → 182 (13 PRs). Dieses Dokument beschreibt den **reinen Server-Fix** für die kritischen, live ausnutzbaren Befunde. Kein App-Release nötig.

## Ursache

Die Phase-2-Collections hatten live noch breite Collection-Rechte:

| Collection | vorher | nachher |
|---|---|---|
| `organizations` | read/create/update/delete `users` | read/update `users` (Phase 2: update fällt mit App-Release) |
| `invitations` | read/create/delete `users` | keine |
| `org_invite_consents` | read/create/update/delete `users` | keine |

Mehrere Functions werteten Felder aus diesen **client-beschreibbaren** Docs als Berechtigung.

## Befunde und Fix

| # | Befund | Fix |
|---|---|---|
| K1 | `process-my-invitations` vertraute `invitedByUid`/`role` aus dem Einladungs-Doc → selbst angelegte Einladung = Admin einer fremden Org | Einladender = alleiniger `user:`-Eintrag der ACL **und** `invitedByUid`, live aktiver Admin/Mod. Rollen: `member`/`child`, `moderator` nur bei Admin als Einladendem, nie `admin`. Kind-Rolle nur für nach der Einladung angelegte Konten ohne verifizierte Eltern; Kind-Konten nie Nicht-Kind-Rolle. Guardians geprüft. Fehler pro Einladung isoliert. |
| K2 | `on-parent-consent` vertraute `status/childUid/orgId/proposedGuardianUids`; Einladender hatte `update` auf das Consent-Doc | Prüfung gegen Live-Daten: Kind-Konto, `parentUids` = verifizierte Eltern, jedes Elternteil hat `update` in der ACL und **nur** Eltern haben `update`, `approvedBy` ∈ Eltern, Einladender live Admin/Mod, nicht abgelaufen, Guardians gültig. Member-Doc ohne Kind-E-Mail, nur lesbar. `inviteByEmail` gibt dem Einladenden kein `update` mehr. |
| K3 | `org.adminUid` (client-beschreibbar) galt als Admin-Nachweis: `deleteOrg`-Fallback, `process-my-invitations`, Keyword-Alarm, `canApproveUids` | Rollen nur noch aus aktiven Member-Docs (`admin-member-action`, `process-my-invitations`, `on-new-message`, `conversation-action`, `sync-conversation-permissions`). Collection `organizations` ohne create/delete. |
| H1 | Moderator konnte die eigene Einladung auf `admin` umschreiben bzw. Kind-Einladungen an bestehende Konten richten | siehe K1 |
| H2 | `updateGuardians` prüfte nicht, ob das Ziel ein Kind ist | nur für `role: child`; `transferAdmin` nie an Kind/inaktive Mitglieder |
| H3 | `teams.listMemberships` ohne Pagination (25) → entfernte Mitglieder großer Chats behielten Zugriff | paginiert in beiden `sync-*`-Functions |
| H4 (teilweise) | Vorschau/Push für Nachrichten in nicht genehmigten Chats | `on-new-message`: keine Vorschau, kein Push bei `status != approved`; `sentAt` auf `$createdAt` begrenzt; `orgId` aus der Conversation |
| H7 | `fix-permissions.js` ohne Flags hätte Rechte wieder geöffnet | Live-Stand ist Standard; ohne `--rollback` fügt das Skript nie Rechte hinzu (`--allow-widen`) |

**Noch offen** (siehe Review-Bericht): ~~Teilnehmer nicht genehmigter Chats sind weiter im Conv-Team (H4 vollständig)~~ → Paket 3; `organizations.update` (Keywords, Name, `memberUids`, `adminUid` änderbar — mit Phase 2 + App-Release); FCM-Token beim Logout; Web-Ressourcen von gstatic; mittlere/niedrige Befunde.

## Audit vor dem Fix (nur lesend, 2026-11-26)

- 11 Orgs: `adminUid` = einziges aktives Admin-Mitglied in allen → keine Spur einer Übernahme.
- `invitations` (2) / `org_invite_consents` (4): keine verdächtigen ACLs, keine offenen Docs.

## Rollout (Reihenfolge)

Aus `appwrite/`:

1. Functions deployen (Dry-Run, dann `--confirm`):
   ```bash
   node deploy-functions.js --only=process-my-invitations,on-parent-consent,admin-member-action,on-new-message,conversation-action,sync-conversation-permissions,sync-supervisor-team
   node deploy-functions.js --only=process-my-invitations,on-parent-consent,admin-member-action,on-new-message,conversation-action,sync-conversation-permissions,sync-supervisor-team --confirm=<projectId>
   ```
2. Doc-ACLs offener Einladungen/Zustimmungen angleichen (aktuell 0 betroffen):
   ```bash
   node harden-invites.js
   node harden-invites.js --confirm=<projectId>
   ```
3. Collection-Rechte:
   ```bash
   node fix-permissions.js --only=invitations,org_invite_consents,organizations
   node fix-permissions.js --only=invitations,org_invite_consents,organizations --confirm=<projectId>
   ```

## Live-Stand

| Datum | Schritt | Ergebnis |
|---|---|---|
| 2026-11-26 | 1 Functions | alle 7 aktiv: process-my-invitations `6b0821a53e03516e400a`, on-parent-consent `6b0821b052e7000bf67a`, admin-member-action `6b0821bb59685d942e95`, on-new-message `6b0821c132dd3ec23281`, conversation-action `6b0821cc37bb7b73ce4b`, sync-conversation-permissions `6b0821d20de84c38100d`, sync-supervisor-team `6b0821d7d7410a52c739`. Vorher (Rollback): `6af965ab49658035b9e8`, `6a61cdb01bbb4871ce6a`, `6b07161a3ff9005c30a0`, `6af965c00bff26505a80`, `6af965df83aa5cba8565`, `6b07e339454d40591d2f`, `6af965c0ab645cd52e93` |
| 2026-11-26 | 2 harden-invites | 0 Docs betroffen (Backup `backups/invites-acl-2026-11-26T12-11-17-717Z.json`) |
| 2026-11-26 | 3 Collections | `invitations` → `[]`, `org_invite_consents` → `[]`, `organizations` → `[read, update]`; `fix-permissions.js` Dry-Run danach: 0 Abweichungen |
| 2026-11-26 | Nachfix | Kind-Einladung (R2) wurde verworfen: Guardian-Leserechte galten als fremder Ersteller. `process-my-invitations` → `6b08240018842ca6aae8` (Ersteller = einziger Nutzer mit update/delete). Betroffene Einladung `6b082319001aed5ba1c6` wieder auf pending gesetzt; sonst keine betroffen. |
| 2026-11-26 | Tests R1–R6 | ✓ vom Owner bestätigt (Web-App/Geräte) |
| 2026-11-26 | Tests R7–R8 | ✓ 8/8 mit Wegwerf-Konto (per Server-API angelegt, JWT, danach gelöscht): list invitations/consents → 0; create invitation/consent/organization und delete organization → 401; `adminUid` auf sich setzen geht noch (Rest-Lücke bis Phase 2), `deleteOrg` danach → 403, Org unverändert; `adminUid` zurückgesetzt. Vor dem Fix hätte der `adminUid`-Fallback das Löschen erlaubt. |

## Tests nach dem Rollout (Gerät / Wegwerf-Konto)

| # | Test | erwartet |
|---|---|---|
| R1 | Admin lädt neue E-Mail als Mitglied ein, Empfänger registriert sich | wird Mitglied |
| R2 | Moderator lädt neue E-Mail als Kind mit Guardian ein; Guardian öffnet die Org | Guardian sieht die ausstehende Kind-Einladung; nach Registrierung Kind (ausstehend) |
| R3 | Admin lädt registriertes Kind mit verifizierten Eltern ein; Elternteil stimmt in der App zu | Kind wird Mitglied |
| R4 | Elternteil lehnt ab | Einladender bekommt „abgelehnt“ |
| R5 | Admin ändert Org-Einstellungen / Keywords / archiviert | funktioniert |
| R6 | Admin löscht eine Test-Org; Mitglied verlässt eine Org | funktioniert |
| R7 | Wegwerf-Konto ohne Org: `list invitations`, `list org_invite_consents`, `create invitations`, `delete organizations/<id>` per API | 0 Treffer bzw. 401 |
| R8 | Wegwerf-Konto setzt per API `adminUid` einer Test-Org auf sich und ruft `deleteOrg` auf | 403, Org bleibt |

## Rollback

- Functions: in der Console das vorherige Deployment je Function aktivieren.
- Collection-Rechte: `node fix-permissions.js --only=invitations,org_invite_consents,organizations --rollback --confirm=<projectId>` (öffnet die Lücken wieder — nur Notfall).
- Doc-ACLs: `node harden-invites.js --rollback=backups/invites-acl-<ts>.json --confirm=<projectId>`.

## Paket 2 (Server-Fixes, 2026-12-01)

Ebenfalls ohne App-Release.

| Befund | Fix |
|---|---|
| `on-new-report` übernahm `orgId`, `orgAdminUid`, Text und Absendername vom Client → Push-Spam mit beliebigem Text an die Aufsicht fremder Orgs | Melder = einziger `user:`-Eintrag der ACL = `reportedByUid`; Nachricht → Conversation → Org müssen passen; Melder muss den Chat lesen dürfen (Teilnehmer/Guardian/aktive Aufsicht), sonst wird die Meldung gelöscht. Empfänger = aktive Admins/Mods laut Member-Docs; gespeicherter Text/Name aus der echten Nachricht; Push **ohne** Nachrichtentext. |
| Einladungsmail: `orgName`/`inviterName` ungeescaped im HTML (Phishing über den offiziellen Absender) | `on-new-invitation` escapt alle frei wählbaren Texte, Betreff/Push einzeilig und gekürzt. |
| Kinder konnten Eltern-Anfragen senden; ein Erwachsener (Admin/Mod oder selbst Elternteil) wurde durch einen Klick auf „Bestätigen“ zum Kind-Konto | `self-service/sendClaim`: Kind-Konten → 403. `respondClaim(confirmed)`: abgelehnt, wenn der Bestätigende eigene verifizierte Kinder hat oder aktiv Admin/Mod ist (`is_parent`/`has_supervisor_role`) oder der Anfragende ein Kind ist. Collection `claim_requests` ohne `create` (App ≥ 167 nutzt `sendClaim`). |
| `mark-as-read` lieferte 403 für später ernannte Moderatoren (Backlog #6) | Fallback: live aktive Admin/Mod-Rolle aus dem Member-Doc, nur wenn die Schnellprüfung fehlschlägt. |
| `delete-account/resumeStale`: ein dauerhaft fehlschlagendes Konto blockierte alle folgenden | Fehler pro Konto isoliert. |
| `deploy-functions.js` beendete sich bei Fehlern mit Exit 0 und machte weiter | Abbruch nach dem ersten Fehlschlag, Exit-Code 1. |
| `set-function-vars.js` ersetzte Variablen per delete + create (nicht atomar) | `updateVariable`; Hinweis auf `deploy-functions.js` statt `appwrite push`. |

### Rollout Paket 2

```bash
node deploy-functions.js --only=on-new-report,on-new-invitation,self-service,mark-as-read,delete-account
node deploy-functions.js --only=on-new-report,on-new-invitation,self-service,mark-as-read,delete-account --confirm=<projectId>
node fix-permissions.js --only=claim_requests
node fix-permissions.js --only=claim_requests --confirm=<projectId>
```

Tests: Nachricht melden (Moderator bekommt Push „Eine Nachricht von … wurde gemeldet“, Meldungs-Tab zeigt den echten Text); Eltern-Anfrage senden und als Kind bestätigen; Anfrage an ein Admin-Konto → Bestätigen zeigt einen Fehler; neuer Moderator öffnet einen alten Chat → Ungelesen-Zähler verschwindet.

Rollback-Deployments vor Paket 2: on-new-report `6af8715987d1c3b38b71`, on-new-invitation `6b07f90139a6c79df2c0`, self-service `6b08020119d8af2c0fb6`, mark-as-read `6b0705a63a875f092b78`, delete-account `6b08080347e7e83c9c1c`. Collection: `fix-permissions.js --only=claim_requests --rollback --confirm=<projectId>`.

**Live seit 2026-12-01:** on-new-report `6b0ea8ddb7c930d9fe96`, on-new-invitation `6b0ea8e8e4e81a08b1b8`, self-service `6b0ea8f40233b3908546`, mark-as-read `6b0ea8f9d4cbd368ba9d`, delete-account `6b0ea8ffb2cf85920df7` (Schedule-Läufe danach 200); `claim_requests` → `[]`, `fix-permissions.js`-Dry-Run: 0 Abweichungen. Gerätetests vom User bestanden (2026-12-01).

## Paket 3: H4 vollständig (nicht genehmigte Chats, 2026-12-01)

Befund: Wer an einer Chat-Anfrage (`status: pending`) beteiligt war, war sofort Mitglied von `team(convId)` und konnte damit per API vor der Genehmigung Nachrichten schreiben und lesen — die App ließ es sogar über die Oberfläche zu (ausstehende Chats waren ganz normal beschreibbar). Paket 1 hatte nur Vorschau und Push unterdrückt.

| Teil | Änderung |
|---|---|
| `sync-conversation-permissions` | Bei `pending`/`rejected` sind **nur Guardians und Aufsicht** im Conv-Team; die Teilnehmer bekommen `read user(uid)` auf das Conversation-Doc (Anfrage bleibt in ihrer Liste sichtbar). Mit der Genehmigung (update-Event) kommen sie ins Team, die Extra-Leserechte fallen weg. `archived` unverändert (Verlauf lesbar). |
| `sync-supervisor-team` | Gleiche Regel beim Propagieren von Rollenwechseln — holte sonst die Teilnehmer wieder ins Team. |
| `appwrite/restrict-pending-chats.js` | Migration bestehender `pending`/`rejected`-Chats (Dry-Run default, `--confirm=<projectId>`). Dry-Run 2026-12-01: 0 betroffen (alle 33 Chats `approved`). |
| App (`chat_screen.dart`) | Ausstehender Chat ist schreibgeschützt wie ein archivierter: Hinweis „Wartet auf Genehmigung – Schreiben erst danach möglich“, keine Eingabe, keine Antworten/Reaktionen/Pins. Kommt mit dem nächsten Release. |

Folgen für App 2.1.0 (Build 182) bis zum nächsten Release: In einer neuen Chat-Anfrage sieht der Anfragende keine Nachrichten, und Senden schlägt mit einer Fehlermeldung fehl (vorher ging beides). Nach der Genehmigung funktioniert der Chat normal; die Aufnahme ins Team läuft per Event und braucht wenige Sekunden.

Nicht abgedeckt: In **archivierten** Chats sperrt nur die App das Schreiben; per API kann ein Teilnehmer dort weiter Nachrichten anlegen (niedrig: nur bereits genehmigte Teilnehmer, keine neue Leserschaft).

### Rollout Paket 3

```bash
node deploy-functions.js --only=sync-conversation-permissions,sync-supervisor-team
node deploy-functions.js --only=sync-conversation-permissions,sync-supervisor-team --confirm=<projectId>
node restrict-pending-chats.js
node restrict-pending-chats.js --confirm=<projectId>   # nur falls der Dry-Run etwas zeigt
```

Tests (Gerät + Wegwerf-Konto):

| # | Test | erwartet |
|---|---|---|
| R9 | Mitglied fragt einen Chat an; Team per Console/API ansehen | Team = Guardians + Admin/Mods, Anfragender und Gegenüber **nicht** drin; Anfrage erscheint bei beiden unter „Ausstehende Anfragen“ |
| R10 | Anfragender schreibt per API eine Nachricht mit `read team(convId)` in die Anfrage | 401 |
| R11 | Guardian/Mod genehmigt; Teilnehmer öffnen den Chat und schreiben | nach wenigen Sekunden im Team, Senden klappt |
| R12 | Admin ernennt einen Moderator, während eine Anfrage aussteht | neuer Mod im Team der Anfrage, Teilnehmer weiter nicht |

Rollback-Deployments vor Paket 3: sync-conversation-permissions `6b0821d20de84c38100d`, sync-supervisor-team `6b0821d7d7410a52c739`.

**Live seit 2026-12-01:** sync-conversation-permissions `6b0eb94a910fa8648601`, sync-supervisor-team `6b0eb955afc7411d7c77` (beide `ready`, Spezifikation `s-8vcpu-8gb` unverändert). `restrict-pending-chats.js`-Dry-Run nach dem Deploy: 0 nicht genehmigte Chats → kein `--confirm`-Lauf nötig. App-Teil kommt mit dem nächsten Release.

Tests 2026-12-01 (Web 197 aus main, also **ohne** App-Teil, gegen ältere Android-Apps): Senden in einer offenen Anfrage → `user_unauthorized (401)`, Rechteliste ohne `team(convId)` (R10 ✓); nach der Genehmigung Senden ohne Fehler (R11 ✓). Das Eingabefeld ist in dieser Version noch sichtbar — erwartet, verschwindet mit dem App-Teil. R9 (Team-Inhalt) und R12 offen.
