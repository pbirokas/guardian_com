# Release-Review 224 → 254/255 — vor Release 2.2.0

Stand 2026-12-06. Geprüft: `reviewed-224` (b6e5dfa, Build 224) bis `origin/main` 5b4b916 (Build 255, Merge von PR #31 Schach; Inhalt = de1ed2b, Build 254).
Gemergt dazwischen: PR #24, #25 (Review 224), #26 (Google-Avatare), #27 (Pakete), #30 (App-Design), #31 (Schach) sowie #23 (Media-Bucket).

Ergebnis: **kein kritischer Befund**, 1 hoch, 9 mittel, 11 niedrig (alle im Ziel-Stand nachvollzogen). Alle Pakete werden auf `fix/release-review-254` behoben.

## Befunde und Fix

### Server / Sicherheit

| Befund | Fix | Ort |
|---|---|---|
| 🟠 Alte Rechte-Skripte (`lock-own-docs.js` für members/claims, `fix-member-permissions.js`, `fix-user-permissions.js`, `fix-conversation-permissions.js`) hätten beim Ausführen Member-Docs, Claims bzw. users-Docs wieder client-beschreibbar gemacht (Selbst-Eskalation). Latent: nur bei manuellem Aufruf. | `fix-*-permissions.js` gelöscht; `lock-own-docs.js` verweigert members/claims ohne `--rollback` (Standard users,conversations). `harden-permissions.js` Phase 8 setzt `linkedAt` für bestätigte Claims. | Skripte |
| Nach bestätigter Eltern-Anfrage blieb die E-Mail des (jetzt) Kind-Kontos in seinen Member-Docs (org-weit lesbar). | `on-claim-confirmed` setzt in **allen** Member-Docs des Kindes (paginiert, `Query.equal('uid')`) `role: 'child'` und `email: ''`. | Function |
| Clients konnten Nachrichten mit `type: 'system'` anlegen: Keyword- und Guardian-Alarm wurden umgangen, Schach-Ergebnisse und beliebige Hinweise ließen sich fälschen. | `on-new-message` lässt von Clients (`user:`-ACL) nur `memberAdded`/`memberRemoved` ohne Inhalt/Medien zu, Akteur = Name des Autors, Ziel = Name eines Org-Mitglieds; alles andere wird gelöscht. Server-Systemnachrichten (ohne `user:`-ACL) bleiben unberührt. | Function |
| Wer eine Org verlässt (H-1-Fix entfernt ihn aus allen Chat-Teams) und später wieder beitritt, kam nicht zurück in seine alten Chats. | `sync-supervisor-team` nimmt bei `members.create` eines aktiven Mitglieds die uid wieder in die Teams der genehmigten/archivierten Chats auf, in denen sie Teilnehmer oder Guardian ist (nur hinzufügen, nie entfernen). | Function |

### Schach

| Befund | Fix | Ort |
|---|---|---|
| Herausfordern/Zurückziehen ließ sich beliebig wiederholen → unbegrenzt Pushes und Chat-Hinweise; abgelaufene Herausforderungen blockierten das Limit offener Partien. | `chess-action`: max. 5 Herausforderungen pro Spieler/24 h (429 `too_many_challenges`); abgelaufene zählen nicht mehr als offen. | Function |
| Aus der Org entfernte Spieler konnten noch ablehnen, zurückziehen, aufgeben und Remis beantworten. | `activeMember` in `decline`, `cancel`, `resign`, `respondDraw`. | Function |
| Alte Apps kennen `chessMovesInterval` nicht und setzten es beim Speichern der Benachrichtigungen zurück. | `self-service/setNotificationSettings` führt mit dem bestehenden JSON zusammen. | Function |
| Archivierter/abgelehnter Chat war über das Chat-Panel der Partie noch beschreibbar (Eingabe scheiterte). Eingefrorene Partien wirkten spielbar, der Zähler blieb. | App: `chessFrozenProvider` (gleiche Bedingungen wie der Server) → „Pausiert“, kein Ziehen/Annehmen, zählt nicht im Tab; Chat-Panel nur lesbar; Höhe ohne Tastatur (Querformat). | App |
| Annehmen öffnete die Partie nicht (Kachel war nach dem Realtime-Update schon ausgehängt). Eigene Herausforderung im Partie-Screen nicht zurückziehbar. | Router/Messenger vor dem `await` holen; „Zurückziehen“ im Partie-Screen. | App |
| Fehlercodes (`not_active`, `too_many_challenges`, `Forbidden` …) erschienen roh. | Alle Codes von `chess-action` übersetzt (DE/EN). | App |
| Chat → Partie → Chat stapelte Seiten. | `popIfBelow` in `chat_navigation.dart`. | App |
| `cleanup-orphaned-data.js` kannte `chess_games` nicht. | ergänzt (Conv- und Org-bezogen). | Skript |

### Geteilte Ansicht

| Befund | Fix |
|---|---|
| Ladefehler der Org-Spalte neben einem Chat schloss den Chat (`pop`). | Hinweis mit „Erneut versuchen“; außerhalb der geteilten Ansicht wie bisher zurück. |
| „Organisation verlassen“ schloss in der geteilten Ansicht nur den Chat. | `context.go('/organizations')`. |
| SnackBars doppelt (zwei Scaffolds auf einer Seite). | Linke Spalte mit eigenem `ScaffoldMessenger` (`SplitView`). |
| Tab sprang beim Chat-Wechsel auf „Chats“. | Tab-Index im `orgPaneStorage` gemerkt. |
| Web: Rechtsklick zeigte zusätzlich das Browser-Menü. | `BrowserContextMenu` im Chat deaktiviert (gezählt). |
| Wunsch des Owners: In der schmalen Org-Spalte mit Schach war der 5. Tab (Admin/Mod) kaum zu sehen. | `AppTabBar`: ziehbare Scrollleiste, Mausrad/Maus-Ziehen scrollt seitwärts (Widget-Test). |

### Anzeigename ≠ E-Mail (vorbestehend)

Konten ohne Profilnamen hatten ihre volle E-Mail als `displayName` — sichtbar in Member-Docs, Schach-Partien, Systemhinweisen und Pushes, trotz `hideEmail` bzw. Kinderschutz.
Fix: `self-service` (`nameFromEmail`, `ensureUserDoc`) und `admin-member-action` nehmen den Teil vor dem @ (sonst „Mitglied“). Bestand: `appwrite/fix-email-names.js` (users/members/chess_games; Dry-Run zeigte 8 Änderungen). Alte `senderName` in Nachrichten bleiben bis zur Aufbewahrungsfrist.

### Sonstiges

- Benachrichtigungs-Einstellungen: Speicherfehler werden angezeigt (`runReportingErrors`).

## Bewusst nicht behoben (niedrige Konfidenz / kein konkretes Szenario)

Gleichzeitige Züge in `chess-action` (durch `expectedMoveCount` abgefangen), automatisches Remis bei Dreifachwiederholung (nur auf Antrag), `updateRole` fail-open bei Lesefehlern, `setHideEmail` mit `allSettled`, Kind ohne verbleibenden Guardian, Timeout von `detachFromOrg` bei sehr großen Orgs.

## Rollout (Reihenfolge, jeder Schritt mit OK des Owners)

Aus `appwrite/`:

1. Functions — erst Dry-Run, dann `--confirm=<projectId>`:
   ```
   node deploy-functions.js --only=on-claim-confirmed,on-new-message,sync-supervisor-team,chess-action,self-service,admin-member-action,delete-account
   ```
   Danach `deploymentId` jeder Function prüfen. `delete-account`/`admin-member-action` bringen auch die Schach-Löschpfade aus PR #31.
2. FCM-Variablen an `chess-action` (`FCM_SERVICE_ACCOUNT_B64`, `FCM_PROJECT_ID`) in der Console setzen (geheim, per API nicht kopierbar), danach `chess-action` erneut deployen.
3. Anzeigenamen: `node fix-email-names.js` (Dry-Run), dann `--confirm=<projectId>` (Backup in `backups/`, Rückweg `--rollback=<backup.json>`).
4. App 2.2.0: Android-Build + Web-Deploy (`npm run deploy-web`), danach `app_config/android` `latestVersionCode`/`latestVersionName` (minVersionCode bleibt 205).

Rückweg Functions: vorheriges Deployment in der Console aktivieren.

## Tests

- `node appwrite/test-functions-mock.cjs` — Block „Release-Review 254“ (Name, Einstellungen, Claim-E-Mail, Systemnachrichten, Wiederbeitritt) und „chess-action Limit/Entfernte“.
- `flutter test` (inkl. `test/app_tab_bar_test.dart`), `flutter analyze`, `flutter build web --release --no-wasm-dry-run --no-web-resources-cdn`.
- Nicht automatisiert geprüft: Verhalten auf echten Geräten (Pausiert-Zustand, Tab-Scrollleiste am iPad/PC, Rechtsklick im Web) — nach dem Web-Deploy manuell.
