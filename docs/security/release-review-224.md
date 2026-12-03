# Release-Review 182 → 224 — Notfall-Fix (Server)

Stand 2026-12-02. Reiner Server-Fix (Functions + Migration), **kein App-Release nötig**.
Befundliste und Bewertung: Memory `release_review_224.md`; hier nur Fix, Rollout, Test, Rollback.

## Befunde und Fix

| # | Problem | Fix |
|---|---|---|
| 🔴 K-A | `claim_requests` trugen `update(user:toUid)`. Das angefragte Konto konnte `toUid` auf ein beliebiges Opfer umschreiben und `status: confirmed` setzen, wodurch `on-claim-confirmed` das Opfer zum Kind-Konto des Anfragenden machte (Rollen → `child`). | `self-service/sendClaim` und `on-claim-request` vergeben **kein** `update` mehr (ACL: read+delete Anfragender, read Ziel). `on-claim-confirmed` verarbeitet nur Claims ohne jede `update("user:…")`-Rolle und mit `read(user:toUid)`, prüft `fromUid ≠ toUid` und wiederholt die Sperren aus `respondClaim` (Anfragender kein Kind; Ziel ohne eigene Kinder und nirgends aktiv Admin/Mod). Neues Feld `linkedAt` sorgt dafür, dass ein Claim nur einmal verarbeitet wird. Ohne dieses Feld würde ein späteres update-Event, z. B. aus der Migration, eine inzwischen aufgehobene Verknüpfung wiederherstellen. Bestand: `harden-claims.js`. |
| 🔴 K-B | Bei `org_invite_consents` waren `orgId`, `invitedByUid` und Rollen nicht gebunden. Die Eltern (mit `update`) oder eine Fälschung konnten die Zustimmung auf eine andere Org umlenken. | `admin-member-action/inviteByEmail` signiert die Zustimmung per HMAC (`sig`, Schlüssel `CONSENT_SIGNING_KEY` oder sonst `APPWRITE_API_KEY`) über Kind, Org, Einladenden, Guardians, Eltern und Ablauf. `on-parent-consent` verarbeitet nur gültig signierte Docs, deren Einladender in der ACL steht. Nach Zustimmung oder Veto entzieht die Function den Eltern das `update`. Namen für Pushes kommen live aus den Docs. |
| 🟠 H-1 | Aus der Org entfernte oder ausgetretene Mitglieder blieben in den Conv-Teams und lasen weiter mit. Das gilt auch für sie als Guardian eines Kindes. | `admin-member-action` (`removeMember`, `leaveOrg`) ruft `detachFromOrg` auf: Die uid wird aus `guardianUids` aller Member-Docs der Org entfernt, und ihre Memberships in allen Conv-Teams, in denen sie Teilnehmer oder Guardian ist, werden gelöscht. `sync-conversation-permissions` und `sync-supervisor-team` nehmen nur noch **aktive** Teilnehmer und Guardians ins Team auf. |

Neue Attribute in `setup.js` (Array-Felder wie `guardianUids` lassen sich auf 1.9.x nicht indexieren; die Abfragen in `detachFromOrg` grenzen über den `orgId`-Index ein):
- `org_invite_consents.sig`
- `claim_requests.linkedAt`

Mock-Tests: `node appwrite/test-functions-mock.cjs`, Blöcke „on-claim-confirmed K-A“, „removeMember H-1“ und die Consent-Signatur-Tests.

## Rollout (Reihenfolge einhalten)

Alle Befehle laufen aus `appwrite/`.

1. **Schema anlegen:**
   ```
   node setup.js
   ```
   Danach in der Console prüfen, dass `sig`, `linkedAt` den Status **available** haben. Die Functions schreiben `sig`/`linkedAt`; ohne die Attribute schlagen Einladungen fehl.
2. **Functions deployen.** Erst den Dry-Run, danach `--confirm`:
   ```
   node deploy-functions.js --only=self-service,on-claim-request,on-claim-confirmed,admin-member-action,on-parent-consent,sync-conversation-permissions,sync-supervisor-team
   ```
   Danach prüfen, dass die `deploymentId` jeder Function die neue ist.
3. **Bestehende Claims härten.** Erst den Dry-Run (zeigt alle Claims, bestätigte mit `+ linkedAt`), danach:
   ```
   node harden-claims.js --confirm=<projectId>
   ```
   Rechte und `linkedAt` werden in **einem** Schreibvorgang gesetzt, sodass das ausgelöste Event übersprungen wird. Stand des Dry-Runs: 11 Claims (10 confirmed, 1 cancelled).
4. **Offene Zustimmungen:** Vor dem Rollout gab es 0 pending Consents. Ältere unsignierte Zustimmungen würden ab jetzt ignoriert; die Einladung müsste dann neu verschickt werden.

## Testanleitung (live)

- **T1 (Claim):** Elternteil schickt eine Anfrage an ein Testkonto. Die ACL des Docs enthält kein `update`. Das Ziel bestätigt in der App, die Verknüpfung entsteht, und `linkedAt` ist gesetzt.
- **T2 (Consent):** Admin lädt ein Kind mit Eltern ein. Das Consent-Doc hat `sig`, die Eltern stimmen zu, das Kind ist Mitglied, und die Eltern haben danach kein `update` mehr. Prüfen, ob das Veto analog funktioniert.
- **T3 (Entfernen):** Ein Mitglied, das Teilnehmer und Guardian in Chats der Org ist, wird entfernt. Es verschwindet aus den Teams `<convId>`, und `guardianUids` der Kinder enthält es nicht mehr.
- **T4 (Regression):** Nachrichten in bestehenden Chats senden; Rollenwechsel zum Mod sieht alle Chats der Org.

## Rollback

- **Functions:** Die vorherige Deployment-ID in der Console aktivieren. Die IDs vor dem Rollout notieren (die Ausgabe von `deploy-functions.js` enthält sie).
- **Claims:**
  ```
  node harden-claims.js --rollback=backups/claims-acl-<ts>.json --confirm=<projectId>
  ```
  Das öffnet K-A wieder, also nur im Notfall.
- Die Attribute `sig`/`linkedAt` sind harmlos und bleiben stehen.

## Rollout-Protokoll 2026-12-02

- `node setup.js`: `sig` und `linkedAt` sind **available**. Die geplanten `guardianUids`-Indexe hat der Server mit `index_invalid` abgelehnt (Array-Attribute), deshalb wurden sie aus `setup.js` entfernt. Nebeneffekt: setup.js hat den ungenutzten Bucket mit der ID `media` auf `create(users)` gesetzt. Der echte Media-Bucket `6a02e524…` ist davon nicht betroffen (wurde von der Media-Bucket-Härtung bereits um 14:54 geschlossen).
- Functions deployt und aktiv. Rollback-IDs, jeweils vorher → neu:

  | Function | vorher | neu |
  |---|---|---|
  | self-service | `6b103066c4552657ed62` | `6b1046c112ee6af5bc9e` |
  | on-claim-request | `6af965bee66afd8ba251` | `6b1046cc451db372bf39` |
  | on-claim-confirmed | `6af965bf72a523c34cd8` | `6b1046d756823d2f9d6c` |
  | admin-member-action | `6b0ecfe51a4c1b1dfe20` | `6b1046e2674067f424c8` |
  | on-parent-consent | `6b0ecff6a73590410ff3` | `6b1046e8481e9dd1342a` |
  | sync-conversation-permissions | `6b0eb94a910fa8648601` | `6b1046f3564056c40ebc` |
  | sync-supervisor-team | `6b0fe5ed24905a390417` | `6b1046f9361f5753a88e` |

- `harden-claims.js --confirm`: 11/11 umgestellt, Backup `backups/claims-acl-2026-12-02T16-27-57-495Z.json`.
  - Alle 11 ausgelösten `on-claim-confirmed`-Läufe wurden übersprungen (10× `linkedAt`, 1× cancelled).
  - Die Eltern-Kind-Verknüpfungen aller 28 users-Docs sind vorher und nachher identisch.
  - Ein erneuter Dry-Run findet 0 abweichende Claims.
- **Offen:** Live-Tests T1–T4 mit echten Konten.
