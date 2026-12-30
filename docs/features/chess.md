# Schach (Fernschach zwischen Chat-Partnern)

Stand: 2026-12-06 · Branch `feature/chess` · **nicht live** (Server-Schritte brauchen das OK des Owners)

## Was es ist

Mitglieder einer Organisation fordern jemanden zu einer Partie heraus, mit dem sie einen **genehmigten 1:1-Chat** haben (Schach-Tab → „Zum Spiel einladen“ oder Mitglieder-Tab → Mitglied antippen → „♟ Schach herausfordern“). Gespielt wird **Fernschach ohne Uhr**: jeder zieht, wann er will, Partien laufen beliebig lange. Laufende Partien stehen im Tab **Schach** (neben der Pinnwand, nur wenn der Admin Schach für die Org eingeschaltet hat). Unter dem Brett ist der normale Chat der beiden eingeblendet (breit: daneben).

Abgestimmt (Planung 2026-11-24):

| Thema | Entscheidung |
|---|---|
| Integration | Bereich in Guardian Com, gleiches Appwrite-Projekt |
| Wer gegen wen | nur Partner eines genehmigten 1:1-Chats (Guardian- und Sheltered-Modus gleich), keine Gruppen. Die Option „Schach herausfordern“ steht trotzdem bei jedem aktiven Mitglied: fehlt der Chat, legt `challengeMember` ihn an (`createDirect` für Aufsicht/Guardian des Gegenübers, sonst Chat-Anfrage `request`); wartet er auf Freigabe, erklärt die App das. Bewusst **keine** Herausforderung vor der Freigabe — sonst erreicht ein Push das Gegenüber (z. B. ein Kind) vor der Zustimmung von Guardian/Aufsicht |
| Freischaltung | pro Org durch den Admin (`organizations.chessEnabled`, Standard aus) |
| Sichtbarkeit | **nur die beiden Spieler** sehen die Partie; Eltern/Aufsicht verfolgen den Chat (Hinweise zu Herausforderung und Ergebnis stehen dort) |
| Spielweise | Fernschach ohne Uhr; Aufgeben, Remis anbieten/annehmen; **kein** Zug zurücknehmen |
| Mehrere Partien | ja, auch mehrere gegen dieselbe Person (max. 20 offene pro Chat, abgelaufene Herausforderungen zählen nicht) |
| Herausfordern | max. 5 Herausforderungen pro Spieler und 24 h (429 `too_many_challenges`) — sonst ließe sich per Herausfordern/Zurückziehen unbegrenzt pushen und der Chat mit Hinweisen fluten |
| Farbe | Herausforderer wählt Weiß/Schwarz/Zufall (Standard Zufall) |
| Herausforderung | verfällt nach 7 Tagen ohne Antwort |
| Beendete Partien | bleiben dauerhaft (Löschung mit Chat/Org/Konto) |
| Push | bei jedem gegnerischen Zug, Intervall einstellbar (immer/stündlich/täglich/nie) |
| Design | 6 Brettfarben, 2 Figurensätze, Koordinaten, mögliche Züge — am Konto gespeichert |

## Technik

- **Collection `chess_games`** (`setup.js`): keine Collection-Rechte; Doc-ACL `read user(white)` + `read user(black)`. Felder: `orgId, convId, whiteUid, blackUid, whiteName, blackName, challengerUid, status (challenged|active|finished|declined|cancelled), fen, movesJson (SAN-Liste), moveCount, turnUid, lastMove, drawOfferedBy, endReason, winnerUid, alertStateJson, createdAt, lastMoveAt, endedAt`.
- **Callable `chess-action`** (einziger Schreiber): `challenge, accept, decline, cancel, move, resign, offerDraw, respondDraw`. Prüft jeden Zug mit `chess.js` 1.4.0 (Partie wird aus der Zugliste nachgespielt → Dreifachwiederholung). `expectedMoveCount` verhindert doppelte Züge. **Eingefroren** (Züge → 409 `not_playable`/`chess_disabled`), solange der Chat nicht genehmigt ist, ein Spieler nicht aktiv ist oder Schach in der Org aus ist; Aufgeben/Ablehnen/Zurückziehen/Remis beantworten gehen immer — aber nur als aktives Mitglied der Org (Release-Review 254). Die App zeigt eingefrorene Partien als „Pausiert“ (`chessFrozenProvider`: Chat nicht genehmigt, Schach aus, Org archiviert, Gegner nicht aktiv); sie zählen nicht im Tab-Zähler, das Chat-Panel ist dann nur lesbar.
- **Systemnachrichten** im Chat (`systemEvent` `chessChallenge` / `chessResult`, neue Felder `chessGameId`, `systemDetail`), ACL `read team(convId)`. `systemTargetName` trägt einen deutschen Fallback-Text für ältere Apps. `on-new-message` pusht Systemnachrichten nicht — den Push schickt `chess-action` (`data.type = 'chess'`, `gameId`).
- **Push-Intervall** `chessMovesInterval` in `users.notificationSettingsJson` (kein neues Feld). Herausforderung, Annahme, Remis und Ergebnis ignorieren nur die Abkühlzeit, nie „nie“. Ist die App offen (Android), zeigt sie statt der Systembenachrichtigung einen Hinweis — außer die Partie ist gerade offen.
- **Design** `users.chessPrefsJson` über `self-service/setChessPrefs` (Whitelist; Theme-IDs nur Format-geprüft).
- **Admin-Schalter** `org-action/updateSettings { chessEnabled }`.
- **Löschpfade:** `admin-member-action` (`deleteOrg`, `deleteConversation`) und `delete-account` (1:1-Chat, Spieler-UID, Solo-Org) löschen Partien mit.
- **App:** `core/models/chess_game.dart`, `chess_prefs.dart`, `core/services/chess_service.dart`, `features/chess/` (Tab, Partie-Screen, Brett, Chat-Panel, Design-Einstellungen), Route `/chess/:gameId`, Öffnen aus Benachrichtigung über `openChessFromNotification`; Chat ↔ Partie gehen per `popIfBelow` zurück statt zu stapeln.

## Rollout (jeder Server-Schritt mit OK des Owners)

1. `cd appwrite && node setup.js --dry-run`, dann `node setup.js` → Collection `chess_games`, Attribute `organizations.chessEnabled`, `users.chessPrefsJson`, `chat_messages.chessGameId`/`systemDetail`, Indexe. Index-Status auf „available“ prüfen.
2. `node fix-permissions.js --only=chess_games` (Dry-Run) → Soll: keine Collection-Rechte.
3. Functions: `node deploy-functions.js --only=chess-action,org-action,self-service,admin-member-action,delete-account` (Dry-Run), dann mit `--confirm=<projectId>`. `chess-action` wird neu angelegt.
4. `node set-function-vars.js` (API-Key/Endpoint für `chess-action`) und **`FCM_SERVICE_ACCOUNT_B64` + `FCM_PROJECT_ID`** auf `chess-action` setzen (wie bei `on-new-message`), dann Redeploy/aktiv prüfen.
5. App-Release (Android + Web). Ältere Apps sehen die Chat-Hinweise als deutschen Text, den Schach-Tab nicht.
6. In einer Test-Org Schach einschalten und durchspielen (Tests unten).

Rollback: Schach in der Org ausschalten (Partien frieren ein); Function `chess-action` deaktivieren.

## Tests

- Mock: `cd appwrite/functions/chess-action && npm install`, dann `cd ../.. && node test-functions-mock.cjs` (Herausforderung, Rechte, Züge, Narrenmatt, Remis, Aufgabe, Verfall, Einfrieren, Push-Intervall, `setChessPrefs`).
- Flutter: `flutter test test/chess_test.dart` (Brett: Grundstellung, Antippen, fremde Figuren, Umwandlung; Modell; Route; Design-Fallback).
- Geräte (offen): C1 Admin schaltet Schach ein/aus; C2 Herausfordern nur bei genehmigtem Chat; C3 Annehmen/Ablehnen/Zurückziehen; C4 Züge live auf zweitem Gerät; C5 Push bei Zug (App im Hintergrund) und Hinweis bei offener App in anderem Chat, keiner bei offener Partie; C6 Intervall „stündlich“/„nie“; C7 Eltern sehen Hinweise im Chat, aber keine Partie; C8 Design auf zweitem Gerät übernommen; C9 Web-App (iPhone): Figuren werden als Schachzeichen (nicht als Emoji) dargestellt.

## Offen

- **Figurensätze als Grafiken:** bisher Unicode-Schachzeichen (keine Lizenzfrage). Gezeichnete SVG-Sätze (z. B. „Cburnett“ von Wikimedia, u. a. BSD-lizenziert — Lizenz vor Einbau prüfen) brauchen `flutter_svg` und einen Download.
- **Darstellung der Zeichen** auf allen Plattformen prüfen (C9): ♟ ist auch ein Emoji. Die Figuren kommen deshalb aus einer eigenen Asset-Schrift `ChessGlyphs` (`assets/fonts/NotoSansSymbols2-Chess.ttf`, nur U+2654–265F aus Noto Sans Symbols 2, OFL, 5,5 KB), nie aus Ersatzschriften — im Web griff Flutter beim ersten Laden sonst zur Emoji-Schrift (graue Bauern auf beiden Seiten; U+FE0E half nicht). Neu erzeugen: `pyftsubset <NotoSansSymbols2> --unicodes=U+2654-265F --flavor= --layout-features='' --no-hinting --name-IDs='*'`, danach die Höhenwerte auf Ascent 860 / Descent 140 setzen (hhea, OS/2 typo + win; fontTools): die Figuren reichen von −49 bis 767 Einheiten, so liegen sie mittig in einem 1-em-Kasten statt ~14 % darüber hinaus (Original 1069/630).
- **Abgelaufene Herausforderungen** werden nur ausgeblendet/abgelehnt, nicht serverseitig gelöscht (Schedule fehlt noch).
- **Chat-Panel** setzt keinen Lesestatus (nur der volle Chat ruft `mark-as-read`).
- **Windows** bekommt keine Schach-Benachrichtigungen (App wird abgekündigt). **Web** erst mit Web-Push (Stufe 2).
