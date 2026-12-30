# Release-Review 255 → 338

Stand 2026-12-21. Geprüft: `5b4b916` (Build 255, zuletzt geprüfter Stand aus Review 254; der Tag `reviewed-255` wurde nie gesetzt) bis `origin/main` `f0ce5d1` (Build 338).
Gemergt dazwischen: PR #28–#50 (u. a. node-appwrite 26.1, App und Functions auf TablesDB, Wartungsskripte auf TablesDB, Fixes aus Review 254, geplante Nachrichten serverseitig, `inviteByUid`, Schach ohne Chat, PWA, Flutter 3.47/AGP 9).

Ergebnis: **1 kritisch, 1 hoch, 4 mittel, 9 niedrig** (kritisch, hoch und mittel im Ziel-Stand nachvollzogen). Alle Befunde werden auf `fix/release-review-338` behoben.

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

### ⚪ Niedrig

| Befund | Fix | Ort |
|---|---|---|
| N1 Mock-Wächter gegen `Databases` zählte Functions außerhalb der Liste nur. | Schlägt jetzt auch für sie fehl. | Test |
| N2 Altskripte `migrate-to-chat-messages.js`, `migrate-read-receipts.js`, `rekey-read-receipts.js` liefen ohne Dry-Run und setzten zu breite Rechte. | Gelöscht (Migrationen erledigt). | Skripte |
| N3 Schach-Tageslimit zählte je Chat — mit N Chats N × 5 Herausforderungen samt Pushes. | Je Spieler über alle Chats (`whiteUid`/`blackUid`, indexiert). | Function |
| N4 Web: Browser-Kontextmenü im ganzen Chat aus → kein „Einfügen“ im Eingabefeld. | Nur über der Nachrichtenliste aus. | App |
| N5 Scheiterte beim Herausfordern ohne Chat das Anlegen des Chats, hieß es „Partie nicht verfügbar“. | Eigentliche Fehlermeldung. | App |
| N6 Gemerkter Org-Tab war ein Index: bei gleichzeitigem Wechsel von Schach und Mod-Rolle falscher Tab. | Tab-Kennung gemerkt, Key = Tab-Satz. | App |
| N7 Geteilte Ansicht: SnackBar der Org-Spalte verschwand mit dem Seitenwechsel (eigener Messenger je Seite). | Org-Spalte nutzt den App-Messenger, der Chat rechts einen eigenen. Meldungen aus Sheets des Chats erscheinen dadurch unter der Org-Spalte. | App |
| N8 `openBytesFile` bot bei jedem Öffnen-Fehler „Speichern unter“ an. | Nur bei `noAppToOpen`, sonst Fehlermeldung. | App |
| N9 Bearbeiten einer Nachricht löste keinen Keyword-Alarm aus. | `on-new-message` prüft auch Updates mit `editedAt`; `keywordSig` (HMAC) verhindert Doppel-Alarme (Reaktionen). Rest: ein manipulierter Client, der beim Bearbeiten `editedAt` weglässt, bleibt unerkannt. | Function, Schema |

## Rollout (Reihenfolge wichtig)

Alles aus `appwrite/`, jeweils erst ohne `--confirm` (Dry-Run).

1. **Schema:** `node setup.js` → Spalten `chat_messages.systemSig` und `chat_messages.keywordSig` (je 64) anlegen; Status „available“ prüfen.
2. **Signierende Functions zuerst:** `node deploy-functions.js --only=chess-action,delete-account --confirm=<projectId>` (chess-action bringt auch das Limit je Spieler). Alle drei Functions mit Signatur müssen denselben Schlüssel haben (`SYSTEM_MESSAGE_SIGNING_KEY`, sonst `APPWRITE_API_KEY`) — sonst löscht `on-new-message` echte Schach-Hinweise.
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
- L7: Nachricht ohne Keyword senden, dann ein Keyword hineinbearbeiten → Admin bekommt „Keyword erkannt“; Reaktion darauf → kein zweiter Alarm.
- L8: Sechs Herausforderungen an verschiedene Partner innerhalb von 24 h → die sechste wird abgelehnt.
- L6: Function-Fehlerbericht am Folgetag ohne neue Fehler in `on-new-message`.
