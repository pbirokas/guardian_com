# Release-Review 255 → 338

Stand 2026-12-21. Geprüft: `5b4b916` (Build 255, zuletzt geprüfter Stand aus Review 254; der Tag `reviewed-255` wurde nie gesetzt) bis `origin/main` `f0ce5d1` (Build 338).
Gemergt dazwischen: PR #28–#50 (u. a. node-appwrite 26.1, App und Functions auf TablesDB, Wartungsskripte auf TablesDB, Fixes aus Review 254, geplante Nachrichten serverseitig, `inviteByUid`, Schach ohne Chat, PWA, Flutter 3.47/AGP 9).

Ergebnis: **1 kritisch, 1 hoch, 4 mittel, 9 niedrig** (kritisch, hoch und mittel im Ziel-Stand nachvollzogen). Behoben werden kritisch, hoch und mittel auf `fix/release-review-338`.

## Befunde und Fix

| Befund | Fix | Ort |
|---|---|---|
| 🔴 **K1** `admin-member-action/addMember` nahm jede uid ohne Kontaktprüfung, ohne Elternzustimmung und ohne `childRoleBlocker` an. Ein Erwachsener mit eigener Org (Gründen ist frei) konnte ein Kind (uid bekannt, z. B. aus einer gemeinsamen Org) als `child` mit sich als Guardian anlegen, per `approveChild` freischalten und über `createDirect` sofort einen genehmigten Chat öffnen. Nebenbei verriet `addMember` per Fehlercode, ob eine uid existiert und ob sie ein Kind ist. Bestand seit Juni, App nutzt die Aktion seit Build 165 nicht mehr. | Aktion entfernt (unbekannte Aktion → 400). Mitglieder entstehen nur noch über `inviteByEmail`/`inviteByUid`. | Function |
| 🟠 **H1** Prüfung client-erstellter Systemnachrichten (Review 254) umgehbar: (a) ein Client legt `type: 'system'` nur mit `read team(convId)` an, ohne eigenen `user:`-Eintrag → galt als Server-Hinweis; (b) der Autor ändert eine geprüfte oder normale Nachricht nachträglich zur Systemnachricht (`on-new-message` lief nur bei create). Folge: Schach-Ergebnisse fälschen, Text am Keyword-/Guardian-Alarm vorbei. | HMAC-Signatur `systemSig` (`functions/_shared/system-sig.js`, Kopien in `chess-action`, `on-new-message`, `delete-account`). `chess-action` signiert beim Anlegen; `on-new-message` läuft bei create **und update**, signiert geprüfte Gruppen-Hinweise und löscht unsignierte bzw. nachträglich geänderte; `delete-account` signiert anonymisierte Hinweise neu. Zeilen ohne `user:`-Eintrag kann nur der Server ändern → bei update werden alte, unsignierte Server-Hinweise nicht angefasst. | Function, Schema |
| 🟡 **M1** Erwachsene ließen sich per `inviteByEmail`/`inviteByUid` gleich als `child` anlegen — durch Moderatoren und ohne `childRoleBlocker` (eigene Kinder, Admin/Mod irgendwo, Guardian in der Org). Der Einladende las danach als Guardian alle Chats der Person mit. | `adultChildRoleBlock` in `addMemberCore` und `inviteRegistered`: gleiche Regeln wie `updateRole` (nur Admin, Blocker). App zeigt `errorChildRoleBlocked`. | Function, App |
| 🟡 **M2** Wieder aufgenommene Kinder kamen nicht zurück in ihre Chat-Teams: der Rejoin aus Review 254 läuft nur bei `members.create` mit `active`, Kinder starten als `pending` und werden per Update aktiv. | `approveChild` und `on-parent-consent` (Aktivierung eines bestehenden Member-Docs) rufen dieselbe Rejoin-Logik auf. | Function |
| 🟡 **M3** Keyword-Import und CSV-Sammelimport lasen UTF-8 als Latin-1 (`String.fromCharCodes`): „Schläge“ → „SchlÃ¤ge“, importierte Keywords schlugen nie an. | `decodeTextFile` (UTF-8, BOM entfernen, Latin-1 nur als Rückfall). | App |
| 🟡 **M4** `fix-email-names.js` ließ die E-Mail als Namen in org-weit sichtbaren Daten ohne Ablauf stehen (Pinnwand, Umfragen, Audit-Log …). | Zusätzlich `announcements`, `polls`, `scheduled_messages`, `invitations`, `audit_log`, normale `chat_messages`. Bewusst nicht: Systemnachrichten (signierte Namen), Claims/Zustimmungen (update-Events lösen Functions aus). | Skript |

Nebenbei: `deploy-functions.js` meldet jetzt auch abweichende Zeitpläne (⚪ N5).

### Nicht behoben (⚪ niedrig, offen)

1. Mock-Wächter gegen `Databases` meldet Funktionen außerhalb der Liste nur, statt fehlzuschlagen (`test-functions-mock.cjs`).
2. Altskripte `migrate-to-chat-messages.js`, `migrate-read-receipts.js`, `rekey-read-receipts.js`: laufen ohne Dry-Run, setzen zu breite Rechte — löschen.
3. Schach-Tageslimit zählt je Chat, CLAUDE.md sagt je Spieler.
4. Web: Rechtsklick → Einfügen im Chat-Eingabefeld unzuverlässig (`_BrowserMenuGuard`).
5. Fehler beim Anlegen des Chats für eine Schach-Herausforderung erscheint als „Partie nicht verfügbar“.
6. Gemerkter Org-Tab ist ein Index (falscher Tab nach gleichzeitigem Wechsel von Schach und Mod-Rolle).
7. Geteilte Ansicht: SnackBar der linken Spalte kann beim Seitenwechsel verloren gehen.
8. `openBytesFile` bietet bei jedem Öffnen-Fehler „Speichern unter“ an.
9. Bearbeiten einer normalen Nachricht löst keinen Keyword-Alarm aus (Design, bestand schon immer; `on-new-message` schickt bei update bewusst keine Pushes).

## Rollout (Reihenfolge wichtig)

Alles aus `appwrite/`, jeweils erst ohne `--confirm` (Dry-Run).

1. **Schema:** `node setup.js` → Spalte `chat_messages.systemSig` (64) anlegen; Status „available“ prüfen.
2. **Signierende Functions zuerst:** `node deploy-functions.js --only=chess-action,delete-account --confirm=<projectId>`. Alle drei Functions mit Signatur müssen denselben Schlüssel haben (`SYSTEM_MESSAGE_SIGNING_KEY`, sonst `APPWRITE_API_KEY`) — sonst löscht `on-new-message` echte Schach-Hinweise.
3. **`on-new-message`:** deployen (`--only=on-new-message`), **danach** in der Console das Event `databases.guardian.collections.chat_messages.documents.*.update` ergänzen (`deploy-functions.js` ändert Events nicht, es meldet nur die Abweichung).
4. **Übrige Functions:** `--only=admin-member-action,on-parent-consent`.
5. **Bestand:** `node fix-email-names.js` (Dry-Run), dann `--confirm=<projectId>` (Backup in `backups/`).
6. **App-Teil** (Fehlertext Kind-Rolle, UTF-8-Import) kommt mit dem nächsten Release.

Rollback: vorige Deployment-ID der jeweiligen Function aktivieren; das update-Event von `on-new-message` wieder entfernen. Die Spalte `systemSig` kann bleiben.

## Live-Tests

- L1: Schach herausfordern → Hinweis im Chat bleibt, `systemSig` gesetzt; Partie beenden → Ergebnis-Hinweis bleibt.
- L2: Gruppe: Mitglied hinzufügen → „X hat Y hinzugefügt“ bleibt und wird signiert; Reaktion darauf → bleibt.
- L3: `admin-member-action` mit `action: 'addMember'` → 400.
- L4: Moderator lädt Erwachsenen per Adressbuch als Kind ein → Fehlermeldung; Admin lädt Erwachsenen mit eigenen Kindern als Kind ein → Fehlermeldung.
- L5: Kind entfernen, erneut einladen, bestätigen → alte Chats sofort lesbar.
- L6: Function-Fehlerbericht am Folgetag ohne neue Fehler in `on-new-message`.
