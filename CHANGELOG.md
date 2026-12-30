# Changelog

Alle nennenswerten Änderungen an diesem Projekt werden hier dokumentiert.

---

## 2026-12-30

- **Organisationen nach Aktualität sortiert.** Oben steht jetzt die Organisation mit dem neuesten Eintrag (Nachricht in einem für dich sichtbaren Chat oder Pinnwand-Beitrag); bisher war die Reihenfolge zufällig. Archivierte Organisationen stehen am Ende.
- **Chat-Übersicht mit Symbolen statt „Gruppiert / Neueste zuerst“.** Drei Symbole wechseln zwischen Einzelchats, Gruppenchats und – nur falls vorhanden – überwachten Chats, jeweils mit dem neuesten Chat oben. Symbole mit neuen Nachrichten tragen die Zahl der ungelesenen Chats, bei überwachten Chats einen Punkt. Die Auswahl wird je Organisation gemerkt; archivierte Chats stehen unter den Chats derselben Art.
- **Meldungen oben in der Kopfzeile.** Admins und Moderatoren öffnen die Meldungen über das Fahnen-Symbol neben der Glocke statt über einen eigenen Tab; die Zahl der offenen Meldungen steht am Symbol.
- **Schach-Tab: „Zum Spiel einladen“ und Schach-Design.** Neue Schaltfläche, um direkt im Schach-Tab ein Mitglied auszuwählen und einzuladen (bisher nur über den Mitglieder-Tab). Die Schach-Einstellungen aus dem Profil sind oben im Tab direkt erreichbar.

## 2026-12-23

- **Benachrichtigungs-Einstellungen wirken jetzt wirklich.** „Neue Nachrichten“ (Jede/stündlich/täglich/nie), „Chat-Anfragen“ und „Einladungen“ unter Profil → Benachrichtigungen wurden gespeichert, vom Server aber ignoriert. Jetzt gelten sie für alle Pushes dieser Art. Ein strengeres Intervall über die Glocke einer Organisation geht weiterhin vor; steht sie auf „Jede Nachricht“, gilt die globale Einstellung. Keyword-Alarme, Meldungen und der Eltern-Alarm sind davon nicht betroffen. Nur Server, kein App-Update nötig.
- **Keyword-Alarme werden nicht mehr verdeckt.** Kam nach einem Keyword-Alarm eine weitere Nachricht im selben Chat, ersetzte deren Benachrichtigung den Alarm auf dem Gerät. Jetzt bleibt jeder Alarm als eigene Benachrichtigung stehen.
- **Benachrichtigungen in der Web-App.** Die Web-App meldet neue Nachrichten, Anfragen, Einladungen, Alarme und Schachzüge jetzt auch, wenn sie geschlossen ist. Einschalten über die Karte in der Übersicht oder unter Profil → Benachrichtigungen, getrennt je Gerät. Antippen öffnet den richtigen Chat. Auf iPhone und iPad geht das ab iOS 16.4 und nur mit der App auf dem Home-Bildschirm. Technisch Standard-Web-Push ohne Firebase, Inhalt Ende-zu-Ende verschlüsselt (`docs/features/web-push.md`).
- **Abmelden gilt nur noch für dieses Gerät.** Bisher beendete jedes Abmelden und jede neue Anmeldung die Sitzungen auf allen Geräten. Neu unter Profil → Datenschutz: „Auf allen Geräten abmelden“, zum Beispiel nach dem Verlust eines Geräts. Das stoppt auch alle Benachrichtigungen.
- **Schalter „Org-Änderungen“ entfernt.** Dazu gab es nie eine Benachrichtigung.
- **Web-App: Kurzanleitungen für Eltern auf der Anmeldeseite.** Zwei PDFs (je eine A4-Seite, Deutsch) für Android und für iPhone/iPad erklären, wie man die App einrichtet, ein Kind verknüpft und es im Alltag begleitet. Sie liegen unter `guardian_app/web/anleitungen/`, die HTML-Quellen unter `docs/anleitungen/`.
- **Hilfe zu Schlüsselwörtern und Datenschutzerklärung korrigiert.** Benachrichtigt werden Admins und Moderatoren, nicht Guardians.
- **Play-Store-Text korrigiert.** Beschrieben waren noch die Anmeldung mit Google, die Verknüpfung per QR-Code und eine automatische Aufsicht in allen Organisationen. Der Text nennt jetzt den E-Mail-Code, die Verknüpfung über die E-Mail-Adresse des Kindes, dass der Admin Eltern als Guardian einträgt und dass Keyword-Alarme an Admins und Moderatoren gehen.

## 2026-12-21

- **Sicherheit (Release-Review 338): Kinder nur mit Zustimmung der Eltern in fremde Organisationen.** Eine alte Server-Aktion zum direkten Hinzufügen von Mitgliedern prüfte weder, ob man die Person kennt, noch ob die Eltern eines Kindes zustimmen. Ein Fremder mit eigener Organisation hätte so ein Kind aufnehmen und ihm schreiben können. Die Aktion ist entfernt; die App nutzt sie seit Langem nicht mehr. Außerdem darf ein Erwachsener beim Einladen nur noch vom Admin und nur unter denselben Bedingungen wie beim Ändern der Rolle als Kind angelegt werden (nicht bei eigenen Kindern, Admin-/Moderator-Rolle oder Guardian-Rolle).
- **Sicherheit: Gefälschte Systemhinweise werden gelöscht.** Systemhinweise im Chat (Schach-Ergebnisse, „X hat Y hinzugefügt“) tragen jetzt eine Server-Signatur. Ein Hinweis ohne gültige Signatur – auch einer, der nachträglich bearbeitet wurde – wird gelöscht. Bisher ließ sich so Text am Keyword- und Eltern-Alarm vorbeischleusen oder ein Schach-Ergebnis fälschen.
- **Wieder aufgenommene Kinder sehen ihre alten Chats sofort.** Wurde ein Kind aus einer Organisation entfernt und später wieder eingeladen und bestätigt, blieben seine bisherigen Chats unlesbar, bis jemand darin schrieb.
- **Keyword- und Mitglieder-Import mit Umlauten.** Importierte Keyword-Listen und CSV-Dateien wurden falsch gelesen („Schläge“ wurde zu „SchlÃ¤ge“), dadurch schlugen importierte Keywords nie an. Jetzt werden die Dateien als UTF-8 gelesen; CSV-Dateien aus Excel funktionieren weiterhin.
- **E-Mail-Adressen als Namen auch auf der Pinnwand, in Umfragen und im Protokoll bereinigt** (`appwrite/fix-email-names.js`).
- **Keyword-Alarm auch für bearbeitete Nachrichten.** Wer ein Keyword nachträglich in eine Nachricht schreibt, löst jetzt ebenfalls den Alarm für Admins und Moderatoren aus – einmal je Text, nicht bei jeder Reaktion.
- **Schach: höchstens 5 Herausforderungen pro Tag und Spieler,** jetzt über alle Chats gezählt statt je Chat.
- **Web: Rechtsklick → Einfügen im Chat-Eingabefeld** zeigt wieder das Menü des Browsers; über Nachrichten erscheint weiter das App-Menü.
- **Kleinere Korrekturen:** Scheitert beim Herausfordern zum Schach das Anlegen des Chats, erscheint die echte Fehlermeldung statt „Partie nicht verfügbar“. Die Organisation öffnet nach Rollen- oder Schach-Änderungen den richtigen Tab. In der geteilten Ansicht bleiben Meldungen der linken Spalte beim Wechsel des Chats sichtbar. „Speichern unter“ erscheint beim Öffnen eines Anhangs nur noch, wenn keine App ihn öffnen kann.

## 2026-12-11

- **Keyword-Export speichert wirklich (Android).** „Keywords als CSV exportieren“ zeigt jetzt den „Speichern unter“-Dialog. Bisher wurde die Datei nur an eine App zum Öffnen übergeben; gab es keine (z. B. keine Tabellen-App), lag sie unsichtbar im App-Speicher, und trotzdem erschien „Keywords als Datei gespeichert“. Auch Chat-Anhänge, für die keine App installiert ist, lassen sich jetzt speichern statt dass nichts passiert.
- **Technik: Flutter 3.47, aktuelle Pakete, Android-Build mit AGP 9.** Flutter 3.41 → 3.47.9 (Dart 3.13), Firebase-Pakete auf die nächste Hauptversion (Android-SDK 35), go_router 18, file_picker 13 (Datei-Auswahl auf die neue Schnittstelle umgestellt), record 7, showcaseview 5, cached_network_image 4 u. a.; Android-Build auf AGP 9.1, Gradle 9.3.1 und Kotlin 2.4. flutter_riverpod 3.5 behebt die Debug-Meldung „markNeedsBuild() called during build“ in der Organisationsliste. Keine sichtbare Änderung beabsichtigt.
- **Chat löschen fragt jetzt nach.** Bisher löschte „Löschen“ im Menü eines Chats (eigene, beaufsichtigte und archivierte Chats in der Organisation) den Chat sofort. Jetzt erscheint vorher ein Dialog mit „Abbrechen“ und „Löschen“, der erklärt, dass Chat und Nachrichten für alle Teilnehmer endgültig gelöscht werden.

## 2026-12-09

- **Web-App: „Installieren“-Button für Android und Windows.** In Chrome und Edge erscheint auf der Anmeldeseite und in der Organisationsliste ein Hinweis mit Button, der Guardian Com als App installiert (eigenes Symbol, eigenes Fenster, ohne Browserleiste). Bisher ging das nur versteckt über das Browsermenü. Auf iPhone/iPad bleibt die Anleitung „Teilen → Zum Home-Bildschirm“. Der Hinweis erscheint nur, wenn der Browser die App für installierbar hält, und lässt sich mit „Später“ dauerhaft ausblenden.
- **Web-App: Zahl ungelesener Chats am App-Symbol.** Ist die Web-App installiert, zeigt das App-Symbol (Taskleiste unter Windows, Dock unter macOS) die Zahl der Chats mit ungelesenen Nachrichten. Auf dem iPhone braucht das die Benachrichtigungs-Erlaubnis und kommt deshalb erst mit Web-Push; Android-Chrome unterstützt es nicht.
- **Web-App: Offline-Seite und Schnellzugriff.** Startet man die Web-App ohne Internet, erscheint eine Seite „Keine Internetverbindung“ statt der Fehlerseite des Browsers; sobald die Verbindung zurück ist, lädt die App von selbst. Dafür gibt es jetzt einen schlanken Service Worker (`web/sw.js`), der bewusst keinen App-Code zwischenspeichert, damit neue Versionen sofort ankommen. Ein langer Druck bzw. Rechtsklick aufs App-Symbol bietet „Profil & Einstellungen“ als Schnellzugriff.

- **Schach: Herausfordern auch ohne bestehenden Chat.** Bisher erschien „♟ Schach herausfordern“ im Mitglieder-Tab nur, wenn man mit der Person schon einen freigegebenen Einzel-Chat hatte – ohne Hinweis, warum die Option sonst fehlt. Jetzt steht sie bei jedem aktiven Mitglied, sobald Schach in der Organisation eingeschaltet ist:
  - **Chat vorhanden:** wie bisher Farbe wählen und herausfordern.
  - **Kein Chat:** Die App erklärt, dass Schach einen freigegebenen Einzel-Chat braucht, und schickt auf Wunsch eine Chat-Anfrage. Nach der Freigabe durch die Organisation kann man herausfordern.
  - **Admins, Moderatoren und Guardians des Gegenübers** bekommen den Chat wie bei „Chat starten“ sofort freigegeben; nach der Farbwahl geht die Herausforderung direkt raus.
  - **Anfrage wartet noch:** Die App sagt, dass der Chat noch auf Freigabe wartet.

## 2026-12-08

- **Einladen aus dem Adressbuch klappt auch bei verborgener E-Mail.** Wer beim Einladen unter „Aus Adressbuch“ jemanden auswählte, dessen E-Mail-Adresse verborgen ist (Einstellung „E-Mail verbergen“ oder Kind-Konto), bekam eine Fehlermeldung statt einer Einladung. Jetzt lädt die App solche Kontakte über ihr Konto ein, ohne die E-Mail-Adresse zu kennen (`admin-member-action/inviteByUid`). Der Server erlaubt das nur für Personen, mit denen man gemeinsam aktives Mitglied einer Organisation ist oder als Eltern/Kind gegenseitig verknüpft ist. Für Kind-Konten gilt wie bisher: Haben sie verknüpfte Eltern, müssen diese zustimmen. Kontakte, die in ihrer Organisation Kind sind, werden im Adressbuch gleich mit der Rolle „Kind“ vorgeschlagen, und Fehlermeldungen beim Einladen sind verständlich formuliert.
- **Absturz in der Organisation behoben.** Änderte sich die Zahl der Tabs einer Organisation, während sie offen war (man wird Moderator oder Admin, der Admin schaltet Schach ein oder aus), stürzte die App beim nächsten Tab-Wechsel ab. Betroffen war vor allem der Wechsel von 4 auf 5 Tabs (Crashlytics, Build 268). Jetzt baut sich die Tab-Leiste in diesem Fall neu auf; der gewählte Tab bleibt erhalten.

## 2026-12-07

- **Geplante Nachrichten kommen zuverlässig an.** Bisher hat die App eine geplante Nachricht nur verschickt, wenn genau dieser Chat zur geplanten Zeit geöffnet war — sonst blieb sie liegen. Jetzt verschickt der Server sie (Function `send-scheduled-messages`, jede Minute), auch wenn die App geschlossen ist. Die Nachricht kommt spätestens etwa 3 Minuten nach der geplanten Zeit an, mit Push und Elternhinweisen wie jede andere Nachricht. Ist der Chat zur geplanten Zeit nicht mehr freigegeben (archiviert, abgelehnt, gelöscht) oder gehört man ihm nicht mehr an, wird die geplante Nachricht verworfen statt gesendet; ebenso, wenn sie schon über 7 Tage überfällig ist.
- **Technik: Die App liest und schreibt Daten über die neue Appwrite-Schnittstelle (TablesDB).** Die bisherige Schnittstelle (Collections/Documents) ist seit Appwrite 1.8 veraltet; die Umstellung bereitet das Upgrade auf Appwrite 2.x vor. Für Nutzer ändert sich nichts Sichtbares. Push-Benachrichtigungen und Live-Aktualisierungen laufen unverändert weiter, weil der Server für beide Schnittstellen dieselben Ereignisse auslöst; geprüft wird das mit `appwrite/check-tablesdb-events.mjs`, das nach jedem Server-Upgrade erneut laufen soll.

## 2.2.0 — 2026-12-06

- **Verbesserungen und Fehlerbehebungen aus der Prüfung seit Build 224.**
  - **Schach:** Partien, die gerade nicht weitergespielt werden können (Chat nicht freigegeben, Schach ausgeschaltet, Gegenüber nicht mehr Mitglied), stehen als „Pausiert“ in der Liste und zählen nicht mehr als „am Zug“. Der Chat unter dem Brett ist dann nur lesbar. Eigene Herausforderungen lassen sich jetzt auch in der Partie zurückziehen, und nach dem Annehmen öffnet sich die Partie zuverlässig. Pro Tag gehen höchstens 5 Herausforderungen raus. Fehlermeldungen sind verständlich formuliert. Zwischen Chat und Partie hin und her zu wechseln stapelt keine Seiten mehr.
  - **Anzeigename:** Wer keinen Namen im Profil eingetragen hat, erscheint für andere nicht mehr mit der vollständigen E-Mail-Adresse, sondern nur mit dem Teil vor dem @.
  - **Eltern-Verknüpfung:** Wird ein Konto als Kind bestätigt, ist seine E-Mail-Adresse danach für die Organisation nicht mehr sichtbar.
  - **Wieder beigetreten:** Wer eine Organisation verlässt und später wieder beitritt, sieht seine bisherigen Chats wieder.
  - **Systemhinweise im Chat** (z. B. „… hat das Spiel gewonnen“) können nicht mehr gefälscht werden.
  - **Große Bildschirme:** Passen nicht alle Tabs einer Organisation in die linke Spalte (z. B. mit Schach als Admin), zeigt eine Scrollleiste, dass es weitergeht; am PC scrollt auch das Mausrad. Der gewählte Tab bleibt beim Chat-Wechsel erhalten, Hinweise erscheinen nicht mehr doppelt, ein Ladefehler der Organisation schließt nicht mehr den offenen Chat, und „Organisation verlassen“ führt zur Übersicht. In der Web-App öffnet ein Rechtsklick auf eine Nachricht nur noch das Menü der App.
  - **Benachrichtigungen:** Kann eine Einstellung nicht gespeichert werden, erscheint ein Hinweis. Ältere App-Versionen setzen die Schach-Einstellung beim Speichern nicht mehr zurück.

### Schach (neu in 2.2.0)


- **Neu: Schach mit Chat-Partnern.** Wer mit jemandem einen freigegebenen Einzel-Chat hat, kann ihn im Mitglieder-Tab zu einer Partie Schach herausfordern (Farbe: Weiß, Schwarz oder Zufall). Gespielt wird ohne Uhr: Jeder zieht, wann er will, eine Partie kann also beliebig lange pausieren. Laufende, angebotene und beendete Partien stehen im neuen Tab **Schach** neben der Pinnwand; ein Zähler zeigt, wo man am Zug ist. Unter dem Brett ist der normale Chat der beiden eingeblendet, auf großen Bildschirmen daneben.
  - **Freischaltung:** Der Admin schaltet Schach pro Organisation ein (Organisation bearbeiten). Standard ist aus.
  - **Sichtbarkeit:** Die Partie sehen nur die beiden Spieler. Eltern und Aufsicht sehen im Chat, dass herausgefordert wurde und wie die Partie ausging.
  - **Regeln:** Jeder Zug wird auf dem Server geprüft (Schach, Matt, Patt, Rochade, en passant, Umwandlung, Remis durch Wiederholung, 50-Züge-Regel, zu wenig Material). Aufgeben und Remis anbieten gehen über das Menü der Partie, Züge zurücknehmen geht nicht. Herausforderungen verfallen nach 7 Tagen.
  - **Benachrichtigungen:** Push bei jedem gegnerischen Zug, einstellbar unter Benachrichtigungen → Schach (jeder Zug, max. stündlich, max. täglich, nie). Ist die App offen, erscheint stattdessen ein kurzer Hinweis, außer die Partie ist gerade offen.
  - **Design:** Profil → Schach-Design: sechs Brettfarben, zwei Figurensätze, Koordinaten und mögliche Züge ein-/ausblenden. Die Auswahl gilt auf allen Geräten.

## 2026-12-05

- **Moderneres Erscheinungsbild (Schritt 1).** Die App hat jetzt ein eigenes, einheitliches Design statt der Flutter-Standardoptik. Das Blau ist kräftiger und entspricht dem App-Icon. Eingabefelder sind gefüllt und abgerundet, beim Tippen erscheint eine blaue Linie. Untere Auswahlfenster haben einheitlich einen Griff oben und größere Rundungen. Hinweise unten im Bildschirm schweben als abgerundete Karte, Dialoge und Menüs sind runder, Überschriften etwas kräftiger. Hell- und Dunkelmodus nutzen dieselben Regeln. Die Tabs einer Organisation (Mitglieder, Chats, Pinnwand, Meldungen) sitzen jetzt in einem farblich abgesetzten Band, der aktive Tab ist blau hinterlegt, und alle Tab-Beschriftungen sind gleich groß.
- **Einheitliche Farben, besser lesbar im Dunkelmodus (Schritt 2).** Rund 250 fest eingestellte Farben (Grau für Nebentexte, Rot für Löschen und Fehler, Grün und Orange für Erfolg und Warnung, Blau für Hinweise) kommen jetzt aus dem Design der App. Im Dunkelmodus sind sie dadurch heller und besser lesbar, im hellen Modus kräftiger. Rollen-Kennzeichen (Admin, Moderator, Mitglied, Kind), Terminzusagen, Zähler und das Offline-Banner nutzen dieselben Töne. Unverändert bleiben die Farben der Organisations-Kategorien und der schwarze Bildbetrachter.
- **Neue Schrift: Inter.** Die App nutzt jetzt die Schrift Inter statt der Systemschrift Roboto. Inter ist auf Bildschirmen besonders gut lesbar und wirkt moderner. Die Schrift ist in der App enthalten und wird auch in der Web-App vom eigenen Server geladen, nicht von Google. Zusätzlich wurden die vielen leicht unterschiedlichen Textgrößen vereinheitlicht (10 → 11 und 13 → 12 Pixel). Die Lizenz von Inter steht unter „Über die App“ → Lizenzen. Emojis wie ❤️, ☀️ oder ⚠️ bleiben farbig: Inter hätte dafür eigene schwarze Zeichen, die sind aus der Schrift entfernt.
- **Chat aufgeräumt (Schritt 3).**
  - **Nachrichten-Folgen:** Mehrere Nachrichten derselben Person hintereinander rücken enger zusammen und wirken wie ein Block; zwischen verschiedenen Personen bleibt mehr Abstand.
  - **Datum:** Der Datumstrenner ist jetzt ein kleines Etikett in der Mitte. „Gestern“ wird jetzt auch am Monatsersten und über den Jahreswechsel richtig erkannt.
  - **Eingabezeile:** Emoji, Text und Anhang sitzen in einer gemeinsamen abgerundeten Zeile. Ist das Feld leer, zeigt der runde Knopf daneben ein Mikrofon für Sprachnachrichten (Android und Windows); sobald man tippt, wird daraus der Senden-Knopf.
  - **Gedrückt halten:** Langes Drücken auf eine Nachricht (am Rechner: Rechtsklick) zeigt die Reaktionen direkt über der Nachricht und die Aktionen (Antworten, Kopieren, Bearbeiten, Löschen, Melden …) daneben, statt eines Fensters vom unteren Rand.
- **Listen und leere Seiten (Schritt 4).**
  - **Avatare:** Personen ohne Profilbild bekommen eine feste Farbe für ihre Initialen, überall dieselbe. So lassen sich Personen in Listen schneller unterscheiden.
  - **Leere Seiten:** Keine Organisationen, keine Chats, keine Nachrichten, keine Ankündigungen oder Meldungen zeigen jetzt einheitlich ein Symbol im Kreis mit Text.
  - **Laden:** Beim ersten Laden von Organisationen, Chats, Mitgliedern, Pinnwand, Meldungen und Nachrichten erscheinen graue Platzhalter in der Form der Einträge statt eines Drehkreises. Wer in den Systemeinstellungen Animationen reduziert hat, sieht sie ohne Pulsieren.
  - **Fehler behoben:** In der Chat-Liste zeigte eine Nachricht vom selben Tag eines früheren Monats (z. B. 5.11. am 5.12.) nur die Uhrzeit, als wäre sie von heute. Jetzt steht dort das Datum, bei älteren Jahren mit Jahr.
- **Sanfte Übergänge (Schritt 5).**
  - **Chat öffnen:** Das Bild des Chats fliegt aus der Liste in die Kopfzeile. Die Kopfzeile zeigt jetzt bei jedem Chat ein Bild, auch bei Einzel-Chats (Profilbild oder Initialen) und bei Gruppen ohne eigenes Bild.
  - **Seitenwechsel:** Am PC und in der Web-App am Rechner gleiten Seiten jetzt wie unter Android von rechts herein, statt heranzuzoomen. Android und iPhone/iPad behalten ihre gewohnten Übergänge samt Wischgeste.
  - **Listen:** Nach dem Laden blenden die Einträge weich ein, statt abrupt die Platzhalter zu ersetzen.
  - **Zähler:** Ungelesen-Punkte und Zähler-Badges (Organisationen, Tabs) wachsen beim Erscheinen auf und schrumpfen beim Verschwinden.
  - **Hinweise im Chat:** „Anfrage ausstehend“/„Archiviert“, die angeheftete Nachricht und die Eingabezeile klappen auf und zu, wenn sich der Zustand eines Chats ändert.
  - Wer in den Systemeinstellungen Animationen reduziert hat, bekommt die Wechsel sofort und ohne Bewegung.
- **Geteilte Ansicht auf großen Bildschirmen (Schritt 6).** Ist das Fenster mindestens 840 Pixel breit (iPad quer, Web-App und Windows am Rechner, Android-Tablets), zeigt eine Organisation links ihre Tabs mit der Chat-Liste und rechts den gewählten Chat. Ein Klick auf einen anderen Chat wechselt nur die rechte Seite, der offene Chat ist links hervorgehoben. Ohne gewählten Chat steht rechts ein Hinweis. „Zurück“ in der linken Spalte führt zur Übersicht der Organisationen; die Zurück-Taste oder -Geste des Geräts schließt den Chat. Auf schmalen Bildschirmen und beim Verkleinern des Fensters bleibt alles wie bisher, ein offener Chat bleibt dabei offen.

## 2026-12-03

- **Technik: App-Bibliotheken auf den neuesten Stand gebracht (ohne Versionssprünge).** 97 Pakete wurden innerhalb ihrer bisherigen Hauptversion aktualisiert, darunter Firebase (Push, Absturzberichte), Bildauswahl, Bild-Zwischenspeicher, Navigation und Sprachaufnahme. Für Nutzer ändert sich nichts Sichtbares. Ausnahme: Das Kalender-Paket bleibt auf 3.1.0, weil 3.1.1 eine neuere Android-Build-Umgebung voraussetzt. Das Appwrite-SDK bleibt bei 26.1.0, weil neuere Versionen für Appwrite 2.x gebaut sind.
- **Sicherheit und Datenschutz: weitere Punkte aus der Prüfung seit Build 182.**
  - **Einladungen:** Einladungen werden nur noch mit bestätigter E-Mail-Adresse angenommen. Wer seine E-Mail-Adresse nachträglich ändert, kann damit keine fremde Einladung mehr übernehmen.
  - **Rollen:** Nur der Admin kann ein Erwachsenen-Konto zum Kind machen, und nie bei Eltern mit verknüpften Kindern, Guardians eines Kindes der Organisation oder Admins und Moderatoren. Wer nicht mehr Kind ist, hat keine Guardians mehr, die seine Chats mitlesen. Ausstehende Kinder bestätigen Admins und Moderatoren; Guardians sehen keinen Bestätigen-Knopf mehr, der bisher nur eine Fehlermeldung brachte, und können weiterhin ablehnen.
  - **Meldungen:** Gemeldete Nachrichten sehen immer die aktuellen Admins und Moderatoren. Abgesetzte Moderatoren verlieren den Zugriff.
  - **Änderungsprotokoll:** Es wird lückenlos geführt.
  - **E-Mail verstecken:** Die Adresse wird jetzt wirklich nicht mehr gespeichert, wo andere Mitglieder sie lesen könnten. Bei Kindern war das ohnehin vorgesehen und gilt jetzt auch für ältere Einträge.
  - **Profil- und Gruppenbilder:** Sie müssen auf dem eigenen Server liegen. Fremde Bildadressen, die IP-Adressen an Dritte schicken würden, werden abgelehnt.
  - **App (ab dem nächsten Update):** Bilder werden nur noch verschlüsselt und nur vom eigenen Server angemeldet geladen. Genehmigen, Ablehnen, Archivieren, Löschen, Anpinnen und Moderieren zeigen bei Fehlern einen Hinweis, statt still zu scheitern.

## 2026-12-02

- **Sicherheit: Eltern-Verknüpfungen, Eltern-Zustimmungen und entfernte Mitglieder abgesichert (Server, kein App-Update nötig).** Eine Prüfung aller Änderungen seit Build 182 hat Lücken gefunden:
  - **Eltern-Verknüpfungen:** Wer eine Eltern-Anfrage erhielt, konnte sie auf ein fremdes Konto umschreiben und dieses so zum Kind-Konto machen. Anfragen kann jetzt niemand mehr nachträglich ändern; der Server prüft jede Bestätigung erneut und verarbeitet sie nur einmal.
  - **Eltern-Zustimmungen:** Zustimmungen zu Einladungen sind jetzt fälschungssicher signiert und lassen sich nicht auf eine andere Organisation umlenken.
  - **Entfernte Mitglieder:** Wer aus einer Organisation entfernt wird oder austritt, verliert sofort den Zugriff auf deren Chats, auch auf die Chats der Kinder, deren Guardian er war.

- **Sicherheit: Bilder, Sprachnachrichten und Dateien nur noch für Berechtigte (vorbereitet, noch nicht live).** Bisher konnte jeder, der den Link zu einem Chat-Bild, einer Sprachnachricht, einer Datei oder einem Profilbild kannte, sie ohne Anmeldung abrufen – auch Personen, die längst aus dem Chat entfernt wurden. Künftig sehen Chat-Anhänge nur die Mitglieder des Chats (inklusive Eltern und Moderation), Profilbilder nur Mitglieder derselben Organisationen und verknüpfte Eltern/Kinder. Die App lädt Medien dafür angemeldet; Dateien öffnen sich in der passenden App bzw. im Web als Download statt im Browser. Beim Abmelden wird der Bild-Zwischenspeicher geleert. Wird aktiv, sobald alle das App-Update haben.
- **Abmelden beendet Push-Benachrichtigungen für dieses Gerät.** Bisher bekam ein Gerät nach dem Abmelden weiter die Benachrichtigungen des abgemeldeten Kontos – auf gemeinsam genutzten Geräten z. B. die Guardian-Hinweise der Eltern, während das Kind angemeldet war. Jetzt wird das Gerät beim Abmelden abgemeldet, und ein Gerät gehört immer nur zu einem Konto.
- **Verständliche Fehler bei „Meine Verknüpfungen“ und „Meine Familie“.** Konnten Listen nicht geladen werden, sahen sie bisher einfach leer aus; jetzt erscheint ein Hinweis mit „Erneut versuchen“. Fehler beim Senden oder Bestätigen einer Eltern-Anfrage werden verständlich erklärt (z. B. wenn ein Admin oder Moderator kein Kind-Konto werden kann).
- **Web-App lädt nichts mehr von Google-Servern.** Grafik-Engine und Schriften kommen jetzt vom eigenen Server; vorher wurden dafür Dateien von Google geladen (Nutzer-IPs an Dritte). Ausnahme: GIFs aus der GIF-Suche kommen weiterhin direkt von den GIF-Anbietern. Chinesische, japanische und koreanische Schriftzeichen werden in der Web-App deshalb nicht dargestellt.
- **Datenschutz: Bilder, Sprachnachrichten und Dateien werden mit der Aufbewahrungsfrist gelöscht.** Die automatische Löschung alter Nachrichten nach dem Aufbewahrungszeitraum der Organisation ließ die Anhänge bisher in der Ablage liegen. Jetzt werden sie zusammen mit der Nachricht gelöscht. Ein einmaliges Aufräumskript entfernt außerdem rund 2000 übrig gebliebene Dateien (überwiegend aus der Test- und Umstellungsphase im Mai/Juni 2026), die zu keiner Nachricht und keinem Profil- oder Gruppenbild mehr gehören. Kein App-Update nötig.
- **Termin ohne Uhrzeit: Hinweis statt Stillstand.** Fehlten beim Anlegen oder Bearbeiten eines Termins Titel, Datum oder Uhrzeit, schloss sich der Dialog ohne Meldung und der Termin wurde nicht angelegt. Jetzt bleibt der Dialog offen, die fehlenden Angaben werden rot markiert und ein Hinweis erscheint. Außerdem löscht das Abbrechen der Endzeit-Auswahl keine bereits gewählte Endzeit mehr.

## 2026-12-01

- **Sicherheit: Organisationsdaten nur noch für Mitglieder (komplett live seit 02.12., App ab Build 205).** Bisher konnte jedes angemeldete Konto die Daten aller Organisationen lesen – darunter die E-Mail-Adressen aller Mitglieder – und Einstellungen, Schlüsselwörter und Pinnwand fremder Organisationen ändern. Künftig sehen nur Mitglieder ihre Organisation, Mitgliederliste und Pinnwand; das Änderungsprotokoll nur Admins und Moderatoren. Einstellungen, Schlüsselwörter, Archivieren und die Pinnwand ändert die App über den Server, der die Rolle prüft und das Protokoll selbst schreibt (ab dem nächsten App-Update).
- **Sicherheit: Chat-Anfragen erst nach der Genehmigung nutzbar.** Wer an einer noch nicht genehmigten Chat-Anfrage beteiligt war, konnte darin schon Nachrichten schreiben und lesen – auch an der Genehmigung durch Eltern oder Moderatoren vorbei. Jetzt kommen die Beteiligten erst mit der Genehmigung in den Chat; bis dahin zeigt die App „Wartet auf Genehmigung“ und kein Eingabefeld (ab dem nächsten App-Update; mit App 2.1.0 schlägt Senden in einer offenen Anfrage mit einer Fehlermeldung fehl).
- **Sicherheit: Meldungen, Einladungsmails und Eltern-Anfragen abgesichert.** Gemeldete Nachrichten werden jetzt gegen den echten Chat geprüft (keine gefälschten Meldungen an fremde Organisationen mehr), und die Push-Benachrichtigung zu einer Meldung enthält keinen Nachrichtentext mehr. Namen in Einladungsmails werden sicher dargestellt. Kinder können keine Eltern-Anfragen mehr senden, und ein Admin, Moderator oder Elternteil kann nicht mehr versehentlich durch Bestätigen einer Anfrage zum Kind-Konto werden.
- **Ungelesen-Zähler für später ernannte Moderatoren.** Wer erst nach dem Anlegen eines Chats Moderator wurde, konnte ihn nicht als gelesen markieren; der Zähler blieb stehen. Behoben.

---

## 2026-11-26

- **Sicherheit: Einladungen, Eltern-Zustimmungen und Organisationen abgesichert.** Bei einer Prüfung aller Änderungen seit Build 141 wurden Lücken gefunden, über die ein beliebiges Konto sich per gefälschter Einladung zum Admin einer fremden Organisation machen, eine Eltern-Zustimmung vortäuschen oder eine fremde Organisation löschen konnte. Der Server prüft Einladungen und Zustimmungen jetzt gegen die echten Rollen und Eltern-Verknüpfungen; Einladungen und Zustimmungen sind nur noch für Beteiligte sichtbar. Außerdem: Entfernte Mitglieder verlieren auch in großen Gruppen zuverlässig den Zugriff, Moderatoren können Guardians nur noch Kindern zuordnen, und Nachrichten in noch nicht genehmigten Chats erzeugen keine Vorschau und keine Benachrichtigung mehr. Kein App-Update nötig.
- **Eltern können das Konto ihres Kindes löschen (ab App 2.1.0).** Unter *Meine Verknüpfungen* hat jedes verknüpfte Kind ein Menü (⋮) mit *Konto des Kindes löschen*. Ein verifizierter Elternteil reicht; weitere verknüpfte Elternteile bekommen eine Push-Benachrichtigung. Gelöscht wird genauso wie bei der Selbstlöschung, das Kind wird abgemeldet und verschwindet aus den Verknüpfungen aller Eltern. Kinder mit verknüpften Eltern können ihr Konto weiterhin nicht selbst löschen – die App verweist jetzt auf die Eltern.
- **Konto löschen funktioniert jetzt (ab App 2.1.0).** Der Knopf unter *Profil → Datenschutz → Konto löschen* tat bisher nichts. Jetzt löscht der Server Profil, Mitgliedschaften, Einstellungen, Lesestatus, geplante Nachrichten, Verknüpfungsanfragen und das Anmeldekonto. 1:1-Chats werden komplett gelöscht; in Gruppen bleiben die eigenen Nachrichten als „Nachricht gelöscht“ von „Gelöschter Nutzer“ stehen – ohne Text, Bilder oder Dateien; eigene Umfragen, Stimmen und Reaktionen verschwinden. Organisationen, in denen man allein ist, werden gelöscht. In Änderungsprotokoll, Meldungen, Einladungen und Pinnwand steht statt des Namens „Gelöschter Nutzer“. Nicht möglich ist das Löschen weiterhin für Kinder mit verknüpften Eltern, Eltern mit verknüpften Kindern und Admins einer Organisation mit weiteren Mitgliedern (vorher Admin-Rolle übertragen) – das prüft jetzt auch der Server.
- **Mitglieder-Tab zeigt Kinder ohne Guardian.** Verliert ein Kind seinen einzigen Guardian (z. B. weil dieser sein Konto gelöscht hat), sehen Admins und Moderatoren am Mitglieder-Tab einen roten Zähler und beim Kind „Kein Guardian – Aktion erforderlich“; Tippen öffnet die Guardian-Auswahl.
- **Sicherheits-Härtung abgeschlossen (live mit App-Build 167).** Die am 15.11. vorbereiteten Schutzmaßnahmen gegen selbst verschaffte Rechte sind jetzt vollständig aktiv: Chats, Mitgliedschaften und Profile kann die App nur noch über den Server ändern, der jede Aktion prüft. Ältere App-Versionen müssen aktualisiert werden.
- **Fix: Einladen per E-Mail an noch nicht registrierte Adressen funktioniert wieder.** Die Einladung scheiterte mit „Unknown attribute invitedByUid“, weil der Datenbank ein Feld fehlte; das betraf auch ältere App-Versionen.
- **Fix: Ausstehende Einladungen lassen sich wieder zurücknehmen.** Der Knopf „Einladung zurückziehen“ tat bisher nichts (die App las die Einladungs-ID unter einem falschen Namen); Fehler werden jetzt angezeigt.
- **Einladungs-Mails auch an Adressen, deren Anmeldung nie abgeschlossen wurde.** Wer früher nur einen Login-Code angefordert hatte, bekam keine Einladungs-Mail.
- **Kind-Konten sehen „Organisation erstellen“ nicht mehr, sobald sie Kind werden.** Bestätigte ein Kind eine Eltern-Anfrage, zeigte die App bis zum nächsten Neustart noch den Knopf (das Erstellen selbst lehnte der Server ab). Die App beobachtet ihr eigenes Profil jetzt live.
- **Weniger Server-Hänger auf der Verknüpfungs-Seite.** Eltern- und Kinderliste laden ihre Daten jetzt mit einem gemeinsamen Aufruf statt zwei gleichzeitigen; parallele Aufrufe konnten den Server bis zum Timeout blockieren.

---

## 2026-11-25

- **Sicherheit (seit 2026-11-26 live, ab App-Build 167): Profile anderer Nutzer nicht mehr abrufbar.** Bisher konnte jedes angemeldete Konto über die Programmierschnittstelle die Profildaten aller Nutzer abrufen – E-Mail-Adresse (auch bei „E-Mail verbergen“), ob es ein Kind-Konto ist, verknüpfte Eltern/Kinder, Organisations-Mitgliedschaften. Künftig sieht jedes Konto nur sein eigenes Profil. Einladen per E-Mail und Verknüpfungsanfragen an Kinder sucht jetzt der Server; verknüpfte Eltern, Kinder und Mit-Eltern liefert der Server nur mit Name, E-Mail und Foto; Namen in der Teilen-Auswahl kommen aus der Mitgliederliste. Für Nutzer ändert sich nichts.
- **Fix: Chats werden beim Öffnen wieder als gelesen markiert.** Seit App 2.0.0 blieb der Ungelesen-Zähler stehen, weil die App einen aus der Übersicht geöffneten Chat nicht als oberste Seite erkannte und deshalb nie „gelesen“ meldete.
- **Lesestatus-Häkchen funktionieren wieder (mit dem App-Update live).** An eigenen Nachrichten stand seit längerem immer nur „gesendet“, auch wenn der andere längst gelesen hatte: Die App las die Lesezeitpunkte noch aus einem Feld, das es nicht mehr gibt, und seit der Rechte-Härtung durfte ohnehin jeder nur seinen eigenen Lesezeitpunkt sehen. Jetzt sehen die Teilnehmer eines Chats gegenseitig, bis wann sie gelesen haben, und die Häkchen springen live um („einer hat gelesen“ / „alle haben gelesen“). Wann Eltern (Guardians) oder Admins/Moderatoren einen Chat mitlesen, bleibt privat und zählt nicht als „gelesen“; für Kinder gilt dasselbe wie für alle anderen Teilnehmer. Konten außerhalb des Chats sehen weiterhin nichts.

---

## 2026-11-15

- **Sicherheit (vorbereitet, noch nicht live): Niemand kann sich mehr selbst Rechte verschaffen.** Bisher konnte ein Mitglied über die Programmierschnittstelle seine eigene Rolle auf „Admin“ setzen (und damit alle Chats der Organisation lesen), sich als Admin in eine fremde Organisation eintragen, ein Kind seine Guardians entfernen oder seine Eltern-Verknüpfung lösen, ein Chat-Teilnehmer eine Chat-Anfrage selbst genehmigen, Mitglieder ändern oder den Chat löschen, und ein Elternteil seine eigene Verknüpfungsanfrage bestätigen. Profil, Benachrichtigungs-Einstellungen, Organisation gründen und alle Chat-Verwaltungsaktionen laufen jetzt über den Server, der Rolle und Berechtigung jedes Mal prüft; die Chat-Vorschau in der Liste setzt ebenfalls der Server. Moderatoren können Mitglieder nicht mehr direkt als Moderator anlegen und den Admin nicht mehr herabstufen.

---

## 2026-11-14

- **Firebase-Altlasten entfernt.** Firebase dient nur noch Push (FCM) und Absturzberichten (Crashlytics) auf Android; die alten Firestore-/Storage-Regeln, Firebase-Konfiguration, die früheren Firebase Cloud Functions und die Migrationsskripte sind aus dem Projekt entfernt. Unter Windows wird Firebase nicht mehr gestartet. Datenschutzerklärung und Doku beschreiben jetzt den tatsächlichen Stand (keine Google-Anmeldung, kein Firestore, kein App Check; Web-App ergänzt).
- **Guardian Com im Browser (Web-App, Stufe 1).** Die App läuft jetzt auch im Browser unter app.guardian-com.de – gedacht vor allem für iPhone- und iPad-Nutzer. Über „Teilen → Zum Home-Bildschirm“ lässt sie sich wie eine App installieren; ein Hinweis erklärt das beim ersten Öffnen. Chats, Bilder, Dateien, Umfragen und Ankündigungen funktionieren wie in der Android-App; Push-Benachrichtigungen und Sprachnachrichten folgen. Einladungs-E-Mails nennen jetzt beide Wege (Play Store und Browser).
- **An- und Abmelden ohne Fehler.** Beim Abmelden brach das Schließen der Live-Verbindung mit einem Fehler ab (wurde an Crashlytics gemeldet), und direkt nach dem Anmelden konnte die Organisations-Übersicht einen Fehler auslösen, der die App auf Android zeitweise hängen ließ. Beides ist behoben.
- **Sicherheit (vorbereitet, noch nicht live): Chat-Daten nur noch für Berechtigte lesbar.** Auf Datenbank-Ebene waren Chats, Nachrichten, Abstimmungen, Meldungen und Lesebestätigungen bisher für jedes angemeldete Konto abrufbar, obwohl die einzelnen Dokumente schon auf Chat-Teilnehmer und Aufsicht beschränkt waren. Diese breiten Rechte werden stufenweise entzogen. Dafür laufen Reaktionen auf fremde Nachrichten und Ankündigungen, Termin-Zusagen, das Löschen eines Chats durch Admins/Moderatoren, das Löschen einer gemeldeten Nachricht und das Ablehnen einer Kind-Einladung jetzt über den Server; der Zähler offener Meldungen wird serverseitig berechnet.
- **Klarere Benachrichtigungen für Guardians aus überwachten Chats.** Statt „Kassandra hat eine Nachricht gesendet in Kassandra“ heißt es jetzt z. B. „👁 Überwachter Chat: Kassandra – Kassandra hat Max geschrieben“ bzw. „Max hat Kassandra geschrieben“; bei Gruppen wird der Gruppenname genannt.

- **Chats nach Aktualität sortieren.** In der Chat-Übersicht einer Organisation lassen sich die eigenen Chats jetzt wahlweise gruppiert (Gruppen / Einzel-Chats) oder als eine Liste mit der neuesten Nachricht zuerst anzeigen. Die Wahl wird gemerkt. „Überwachte Chats“ bleiben weiterhin eine eigene Gruppe.
- **Letzter Chat wird nicht mehr vom „Gruppe erstellen“-Button verdeckt.** Unter der Liste ist jetzt genug Platz, um auch den untersten Eintrag vollständig zu sehen.
- **Weniger Last und Fehler beim Gelesen-Markieren in aktiven Chats.** Nach einer neuen Nachricht konnte dasselbe Gerät die Gelesen-Markierung mehrfach gleichzeitig an den Server schicken (z. B. wenn der Chat mehrfach geöffnet war), und ein Server-Timeout wurde fälschlich als Erfolg gewertet — dadurch griff die eingebaute Wartezeit vor dem nächsten Versuch nicht. Jetzt läuft pro Chat höchstens ein Aufruf, Fehler lösen wieder die Wartezeit aus, und nur der tatsächlich sichtbare Chat wird als gelesen markiert. Außerdem wird die Gelesen-Markierung jetzt im Hintergrund (asynchron) an den Server übergeben: Der bisher wartende Aufruf konnte den Server-Rückruf der Function blockieren, sodass beide bis zum Timeout hingen (8–10 s, auch andere Functions hingen dabei mit).

---

## 2026-11-13

- **Mehrere Bilder als eine Nachricht.** Wer mehrere Fotos auswählt (oder aus einer anderen App teilt), verschickt sie jetzt gemeinsam in einer Nachricht — mit nur einer Benachrichtigung statt einer pro Bild. Im Chat erscheinen sie als Raster; in der Vollbildansicht lässt sich durch die Bilder blättern. Bis zu 10 Bilder pro Nachricht. Ältere App-Versionen zeigen von einer solchen Nachricht nur das erste Bild.
- **„Zurück“ aus einem Chat führt wieder direkt zur Übersicht.** Wurde ein Chat mehrfach über Benachrichtigungen geöffnet, stapelte er sich bisher mehrfach übereinander und man musste entsprechend oft zurückgehen.
- **Tippen auf eine Ankündigungs-Benachrichtigung öffnet die Organisation** (führte bisher nur zur Organisations-Übersicht).
- **Sicherheit: Beim Löschen einer Organisation werden nur noch Mediendateien entfernt, die der Verfasser der jeweiligen Nachricht selbst hochgeladen hat.** Bisher genügte ein Verweis in einer Nachricht, um auch eine fremde Datei mitlöschen zu lassen.

---

## 2026-10-13

- **Aktivitätszusammenfassung für Kinder funktioniert wieder.** Seit dem SDK-Update (26.1) zeigte sie immer „konnte nicht geladen werden“, obwohl der Server die Daten korrekt lieferte. Ursache: Das neue SDK erwartet bei Function-Aufrufen ein Feld, das Server 1.9.6 noch nicht sendet. Betroffen waren alle Server-Aufrufe aus der App — u. a. auch Mitglieder-Verwaltung (Fehlermeldung trotz erfolgreicher Aktion), Moderation, Verbindung trennen und Gelesen-Markierung. Alle laufen jetzt über einen gemeinsamen, robusten Aufruf.

---

## 2026-10-10

- **Server auf Appwrite 1.9.6 aktualisiert.** Fehlerbehebungen bei Teams, Sitzungen, Functions und Echtzeit-Verbindung; die Datenbank ist nicht mehr direkt aus dem Internet erreichbar (Firewall).
- **App nutzt das aktuelle Appwrite-SDK (26.1).** Passend zur neuen Server-Version. Erfordert Appwrite-Server ≥ 1.9.6.
- **Echtzeit-Verbindung sparsamer.** Verlassene Chats und Listen werden jetzt sauber vom Server abgemeldet, statt bei jedem Wiederverbinden erneut angemeldet zu werden. Alte Verbindungen nach Rückkehr aus dem Hintergrund bauen sich nicht mehr endlos neu auf.
- **App bleibt nach der Rückkehr aus dem Hintergrund im selben Bildschirm.** Bisher sprang sie zurück auf „Meine Organisationen" — auch nach dem Auswählen eines Bildes oder einer Datei zum Senden.
- **Live-Updates nach Ab- und Anmelden (auch mit anderem Konto).** Nach dem Login wird die Echtzeit-Verbindung jetzt immer mit der neuen Sitzung aufgebaut.
- **Windows: Benachrichtigungen bleiben nach Rückkehr aus dem Hintergrund aktiv**, und Fehlermeldungen der Taskleiste bei ins Tray minimiertem Fenster werden abgefangen.
- **Stabilere Zustandsverwaltung.** Riverpod auf 3.3.2 aktualisiert (behebt einen internen Fehler beim Zurückkehren auf zuvor verdeckte Bildschirme); ungenutzte Code-Generatoren entfernt.

---

## 2026-08-03

- **Google-Anmeldung entfernt.** Die Anmeldung läuft jetzt ausschließlich über E-Mail (Einmal-Code). Der „Mit Google anmelden"-Knopf und die Google-Verknüpfung im Profil sind entfallen; bestehende Konten melden sich mit derselben E-Mail-Adresse per Code an.
- **Weniger Google-Abhängigkeiten (Datenschutz).** Die App-Check-Komponente von Firebase wurde entfernt (wurde nicht erzwungen und ist mit dem Appwrite-Backend überflüssig).
- **Interne Aufräumarbeiten.** Doppelter Bild-Upload-Code zusammengeführt sowie wiederkehrende Bausteine (Avatar-Initialen, „im Browser öffnen") in gemeinsame Helfer ausgelagert. Keine sichtbare Änderung.

---

## 2026-08-02

- **Moderatoren können jetzt Gruppen-Chats erstellen.** Die Schaltfläche „Gruppe erstellen" stand bisher nur Administratoren zur Verfügung.
- **Beim Erstellen einer Gruppe kann man sich selbst hinzufügen.** Der eigene Account erscheint jetzt in der Personenauswahl und ist standardmäßig vorausgewählt — man muss sich nicht mehr nachträglich selbst zur Gruppe hinzufügen.
- **Mehrere Bilder auf einmal senden.** Beim Teilen von Bildern im Chat lassen sich jetzt mehrere Bilder gleichzeitig auswählen; sie werden nacheinander als einzelne Nachrichten gesendet.
- **Kein ungewolltes Abmelden mehr bei fehlender Verbindung.** Startet die App ohne Internet oder ist der Server nicht erreichbar, erscheint jetzt ein Hinweis „Keine Verbindung" statt der Anmeldemaske. Die Anmeldung bleibt erhalten und die App macht automatisch weiter, sobald wieder eine Verbindung besteht.
- **Löschen von Organisationen repariert.** Das Löschen einer Organisation brach mit einem internen Fehler ab; es funktioniert jetzt wieder zuverlässig.

---

## 2026-07-23

- **Weitere Abschottung: Meldungen und Abstimmungen.** Gemeldete Nachrichten sind jetzt ausschließlich für die Aufsicht (Admin/Moderatoren) der jeweiligen Organisation einsehbar (bisher technisch für jedes angemeldete Konto lesbar) — die Umstellung greift serverseitig sofort, ohne App-Update. Abstimmungen (Umfragen) sind nur noch für die Chat-Beteiligten zugänglich.

---

## 2026-07-22

- **Datenschutz: Chats und Nachrichten sind jetzt strikt abgeschottet.** Bisher waren Chat- und Nachrichten-Einträge technisch für jedes angemeldete Konto lesbar (die App zeigte zwar nur die eigenen Chats an, die Absicherung lag aber nur in der Anzeige). Jetzt kann jeden Chat und jede Nachricht ausschließlich lesen, wer wirklich beteiligt ist: die Chat-Teilnehmer, die Guardians der beteiligten Kinder sowie die Aufsicht (Admin/Moderatoren) der jeweiligen Organisation. Beim Beitritt zu einem Gruppenchat und bei einer späteren Beförderung zum Moderator wirkt der Zugriff auch rückwirkend auf die bestehende Historie.
- **Nachbesserung zur Chat-Abschottung:** Im ersten Wurf war die Aufsicht technisch falsch eingebunden, wodurch normale Mitglieder keine Nachrichten mehr senden oder Bilder hochladen konnten. Behoben — die Absicherung greift jetzt korrekt für alle Rollen, und die Moderation fremder Nachrichten durch Admins/Moderatoren bleibt erhalten.
- **Ungelesen-Zähler auf dem Chats-Tab korrigiert:** Der Zähler bezog fremde Chats mit ein, an denen man gar nicht beteiligt war, und zeigte dadurch zu hohe Werte (die sich nicht auf null zurücksetzen ließen). Er zählt jetzt nur noch die eigenen Chats mit ungelesenen Nachrichten. Offene Beitritts-/Chat-Anfragen (für Admins/Moderatoren) werden getrennt als eigenes rotes Zeichen dargestellt statt mit den Ungelesenen vermischt.

---

## 2026-07-20

- **Sehen, wer wie reagiert hat:** Ein Tipp auf eine Reaktion unter einer Nachricht öffnet jetzt eine Übersicht, die zeigt, welche Person mit welchem Emoji reagiert hat — mit Filter nach einzelnen Reaktionen. Zum Reagieren selbst weiterhin lange auf die Nachricht drücken (das kurze Antippen einer Reaktion setzt sie nicht mehr direkt).
- **Abgelaufene Ankündigungen und Termine werden wieder zuverlässig entfernt:** Die nächtliche Aufräum-Funktion brach bei einem internen Datenbankfehler komplett ab — abgelaufene Einträge blieben dadurch stehen. Sie räumt jetzt auch dann auf, wenn ein Teilschritt scheitert, und wiederholt kurzzeitige Serverfehler automatisch.
- **Wartungsläufe im Hintergrund laufen stabiler:** Mehrere fehlende Datenbank-Indexe ergänzt. Das nächtliche Aufräumen alter Nachrichten sowie das Löschen von Organisationen sind dadurch deutlich schneller und laufen nicht mehr in Zeitüberschreitungen.

---

## 2026-07-15

- **Update-Hinweis beim App-Start:** Die App prüft jetzt beim Start, ob eine neuere Version verfügbar ist. Ist eine neuere Version da, erscheint ein Hinweis („Update verfügbar"); liegt die installierte Version unter der Mindestversion, wird zum Update aufgefordert, bevor es weitergeht. Der Button führt Play-Store-Nutzer zum Store und Nutzer der direkt geladenen APK zur GitHub-Releases-Seite. Schlägt die Prüfung fehl (z. B. offline), läuft die App normal weiter.
- **Wartung: Löschen alter Nachrichten repariert:** Die tägliche Aufräum-Funktion brach mit einem internen Fehler ab; sie läuft jetzt wieder zuverlässig durch.

---

## 2026-07-10

- **Ungelesen-Status in Chats wieder zuverlässig:** In sehr aktiven Chats konnte der „Gelesen"-Status hängen bleiben (das Ungelesen-Zeichen verschwand nicht). Ursache war eine Rückkopplung zwischen App und Server, die sich bei einzelnen Chats aufschaukelte. Der Serverablauf wurde verschlankt und die App wiederholt fehlgeschlagene Versuche jetzt mit wachsendem Abstand statt im Dauerfeuer.

---

## 2026-06-27

- **App stürzt nicht mehr ab, wenn ein Profil- oder Gruppenbild nicht geladen werden kann:** Bisher konnte ein nicht erreichbares Bild (z. B. nach Ablauf des kostenlosen Firebase-Speicherzeitraums) die App zum Absturz bringen. Jetzt erscheinen in dem Fall überall einfach die Initialen bzw. das Gruppen-Symbol.
- **Profilbild-Upload migriert:** Profilbilder werden jetzt auf dem eigenen (EU-gehosteten) Speicher abgelegt statt bei Firebase. Bestehende alte Bilder werden zurückgesetzt — Nutzer können ihr Profilbild einfach neu hochladen.
- **Schlankere App:** Nicht mehr benötigte Firebase-Komponenten (Datenbank, Auth, Functions) wurden entfernt; die App ist dadurch kleiner und startet mit weniger Hintergrund-Diensten.

---

## 2026-06-24

- **Gelesen-Status (Mark-as-read) wieder zuverlässig:** Trotz der vorherigen Optimierung warf die Server-Funktion weiterhin täglich dutzende Timeout-Fehler. Sie sucht den vorhandenen Lese-Eintrag jetzt nicht mehr per Datenbankabfrage, sondern greift direkt darauf zu — das beseitigt die Timeouts vollständig und verhindert nebenbei doppelte Einträge.
- **Reaktions-Symbole auf schmalen Bildschirmen erreichbar:** Beim Reagieren auf eine Nachricht wurden auf manchen Smartphones nicht alle Emojis angezeigt (das letzte war abgeschnitten). Die Symbolleiste lässt sich jetzt horizontal scrollen, sodass alle Reaktionen erreichbar sind.

---

## 2026-06-19

- **Organisation löschen funktioniert wieder:** Admins konnten ihre Organisation nicht löschen (401-Fehler). Das Löschen läuft jetzt vollständig auf dem Server ab und bereinigt alle Mitglieder, Mitgliedschaften und die Organisation selbst — ohne Timeout-Fehler auch bei großen Orgs.
- **Gelöschte Organisation verschwindet sofort auf allen Geräten:** Nach dem Löschen einer Organisation wurde diese auf anderen Geräten weiterhin angezeigt bis zur App-Neustart. Die Echtzeit-Aktualisierung greift jetzt auch für Org-Deletes.
- **Mitgliederliste aktualisiert sich automatisch:** Neu beigetretene Mitglieder wurden in der Mitgliederliste und in Chats als „Unbekannt" angezeigt bis zur App-Neustart. Die Liste wird jetzt regelmäßig aktualisiert.
- **Teilen-Dialog erscheint sofort beim Kaltstart:** Wurde die App über die Android-Teilen-Funktion gestartet, erschien der Auswahl-Dialog erst nach Minimieren und Wiederherstellen der App. Der Dialog erscheint jetzt unmittelbar nach dem App-Start.
- **Mark-as-read zuverlässiger:** Die Cloud-Funktion zum Setzen des Gelesen-Status warf täglich bis zu 137 Fehlermeldungen (Timeouts und 500-Fehler). Lesevorgänge laufen jetzt parallel, und bei vorübergehenden Serverfehlern wird automatisch ein erneuter Versuch gestartet.
- **Datenschutz: Org-Daten werden bei Löschung vollständig entfernt:** Nachrichten, Umfragen, Ankündigungen, Einladungen und alle weiteren Inhalte einer Organisation waren nach deren Löschung noch für alle angemeldeten Nutzer lesbar. Beim Löschen einer Organisation werden jetzt alle zugehörigen Daten (Conversations, Nachrichten, Umfragen, Read-Receipts, Ankündigungen, Einladungen, Audit-Log, Berichte) und alle hochgeladenen Dateien (Bilder, Audio, Anhänge) serverseitig vollständig gelöscht.
- **Datenschutz: Einmalig-Bereinigung alter Daten möglich:** Ein neues Wartungs-Script (`appwrite/cleanup-orphaned-data.js`) findet und löscht Dokumente in der Datenbank, deren Organisation bereits gelöscht wurde — für alle Orgs die vor diesem Fix gelöscht wurden.

---

## 2026-06-13

- **Sicherheit: Rollenänderungen nur noch über Server möglich:** Alle privilegierten Mitglieder-Operationen (Rolle ändern, Mitglied entfernen, Kind bestätigen, Admin übertragen) laufen jetzt über eine gesicherte Cloud-Funktion. Dadurch können Nutzer ihre eigene Rolle nicht mehr direkt in der Datenbank manipulieren.
- **Sicherheit: Eigenständiges Verlassen einer Organisation datenkonsistent:** Das Verlassen einer Organisation wird jetzt ebenfalls serverseitig abgewickelt, sodass alle Verweise (Mitgliederliste, Mitgliedschafts-Cache) korrekt bereinigt werden.
- **Datenschutz: E-Mail-Adresse von Kinder-Accounts geschützt:** Die E-Mail-Adresse minderjähriger Nutzer wird nicht mehr in der Mitgliederliste gespeichert, die für alle Organisationsmitglieder lesbar ist.
- **Einladung bestehender Mitglieder repariert:** Ein Fehler verhinderte, dass ein Admin einen Nutzer erneut einladen konnte, nachdem dieser die Organisation verlassen hatte. Die Berechtigungsstruktur wurde grundlegend korrigiert.

---

## 2026-06-01

- **Uhrzeit-Anzeige in Nachrichten korrekt:** Nachrichten wurden in der falschen Zeitzone angezeigt (z. B. 21:28 statt 23:28 für Nutzer in UTC+2). Alle Zeitstempel werden jetzt korrekt in der lokalen Gerätezeit dargestellt.
- **App-Absturz beim Öffnen von Chats behoben:** Ein seltener Crash trat auf, wenn der Chat-Bildschirm noch geöffnet war während der Nutzer gleichzeitig ausgeloggt wurde. Die App bleibt in diesem Fall nun stabil.
- **Zeitstempel konsistent in UTC gespeichert:** Alle Datum-/Zeitangaben werden beim Speichern einheitlich in UTC mit Zeitzonenkennung abgelegt, um stille Fehler bei gemischten Schreibpfaden zu verhindern.

---

## 2026-05-31 (2)

- **Sicherheit: Ungelesen-Status manipulationssicher:** Das Setzen des eigenen „Gelesen"-Zeitstempels läuft jetzt über eine gesicherte Server-Funktion statt direkt in die Datenbank. Andere Nutzer können den eigenen Lesestatus nicht mehr von außen verändern.
- **Hilfsskript für Deployments robuster:** Das Script zum Setzen der Serverkonfiguration schlägt nicht mehr zufällig fehl wenn viele Funktionen gleichzeitig aktualisiert werden.

---

## 2026-05-31

- **Ungelesen-Badge zuverlässig:** Eigene Nachrichten wurden fälschlicherweise als ungelesen angezeigt; beim Öffnen eines Chats wurde der Badge manchmal erst nach mehreren Versuchen zurückgesetzt. Beides ist nun behoben.
- **Nachrichten erscheinen sofort nach dem Senden:** Eine Race Condition konnte dazu führen, dass eine gesendete Nachricht im Chat-Fenster nicht angezeigt wurde, obwohl sie erfolgreich übertragen wurde.
- **Nachrichtenreihenfolge bei verschiedenen Zeitzonen:** Nachrichten von Geräten in anderen Zeitzonen wurden falsch sortiert. Alle Zeitstempel werden nun einheitlich in UTC gespeichert.
- **Schaltflächen in der Organisations-Ansicht vollständig sichtbar:** Aktions-Schaltflächen am unteren Bildschirmrand (z. B. „Mitglieder vorschlagen") wurden auf Geräten mit Navigationsleiste abgeschnitten.

---

## 2026-05-26 (2)

- **Stabilere Echtzeit-Verbindung:** Ein Fehler führte dazu, dass die WebSocket-Verbindung für Echtzeit-Updates regelmäßig mit einem Verbindungsfehler abbricht. Alle Dienste teilen sich nun eine gemeinsame Verbindung, was Verbindungsabbrüche deutlich reduziert.

---

## 2026-05-26

- **Geplante Backend-Funktionen laufen wieder zuverlässig:** Zeitgesteuerte Aufgaben (z. B. Aufräumen abgelaufener Inhalte) schlugen bei automatischer Ausführung mit einem Verbindungsfehler fehl. Der Endpunkt wird nun korrekt konfiguriert.
- **Vergangene Events werden automatisch gelöscht:** Events auf der Organisations-Pinnwand, deren Datum abgelaufen ist, werden jetzt täglich automatisch entfernt — auch wenn kein explizites Ablaufdatum gesetzt wurde.

---

## 2026-05-22 (2)

- **Google Play Store Freigabe:** Nicht erforderliche Medien-Berechtigungen (`READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_MEDIA_AUDIO`) wurden entfernt. Die App nutzt den systemnativen Android Photo Picker, der keine expliziten Berechtigungen benötigt.

---

## 2026-05-22

- **Täglicher Fehler-Report per E-Mail:** Administratoren erhalten täglich um 07:00 Uhr eine automatische E-Mail mit einer Übersicht aller fehlgeschlagenen Backend-Funktionen der letzten 24 Stunden — inklusive Fehleranzahl und Fehlerauszug je Funktion.

---

## 2026-05-18 (3)

- **Passwort-Login entfernt:** Der "Mit Passwort anmelden"-Button wurde vom Login-Screen entfernt. Die Anmeldung erfolgt ausschließlich über Google oder E-Mail-Code.
- **Automatische Datenaktualisierung nach Verbindungsunterbrechung:** Wenn die App aus dem Hintergrund zurückkehrt oder das Netz nach einer Unterbrechung wiederhergestellt wird, werden alle Chats und Organisationen automatisch neu geladen.

---

## 2026-05-18 (2)

- **Eltern-Kind-Verknüpfung funktioniert wieder:** Die Bestätigung einer Verknüpfungsanfrage wurde durch einen internen Verbindungsfehler blockiert. Dieser Fehler wurde in allen Backend-Funktionen behoben.
- **"Meine Verknüpfungen" aktualisiert sich automatisch:** Nach einer bestätigten Verknüpfungsanfrage wurde die Ansicht erst nach einem Neustart der App aktualisiert. Die Seite lädt sich jetzt selbst neu.
- **Kontenzusammenführung berücksichtigt jetzt alle Verknüpfungen:** Beim Zusammenführen eines bestehenden Kontos mit dem Google-Login wurden bestehende Eltern-Kind-Verknüpfungen in anderen Konten nicht immer aktualisiert. Dieser Fehler wurde behoben.

---

## 2026-05-18

- **Google-Anmeldung:** Nutzer können sich jetzt direkt mit ihrem Google-Konto anmelden. Der Login erkennt automatisch, ob bereits ein Konto mit dieser E-Mail existiert, und verbindet beide Konten.
- **E-Mail-Code-Anmeldung:** Statt einem Anmeldelink wird jetzt ein 6-stelliger Code per E-Mail gesendet, der direkt in der App eingegeben werden kann — kein Wechsel in den Browser nötig.
- **Google-Konto verknüpfen:** Im Profil kann ein bestehendes Konto nachträglich mit Google verknüpft werden, um künftig per Google-Login einzusteigen.
- **Anmeldebildschirm überarbeitet:** Google, E-Mail-Code und Passwort sind jetzt als drei klare Optionen strukturiert.
- **Fehlerbehebung:** Ungültige OTP-Codes (unter 6 Stellen) zeigen jetzt eine verständliche Fehlermeldung statt stillschweigend abgebrochen zu werden.

---

## 2026-05-17

- **Chat zeigt neueste Nachrichten sofort:** Neue Nachrichten in einer Gruppe wurden in der Chat-Übersicht angezeigt, im Chat selbst jedoch erst nach manuellem Scrollen. Dieser Fehler wurde behoben.
- **App friert nicht mehr ein beim Schließen von Dialogen:** Das Bearbeiten einer Ankündigung, eines Termins oder eines Chat-Namens und anschließendes Wegtippen führte zu einem kompletten App-Freeze. Dieser Fehler wurde behoben.
- **Aktivitätszusammenfassung lädt zuverlässig:** Die Kindübersicht für Eltern schlug gelegentlich fehl (Timeout). Abfragen wurden optimiert und Ergebnisse werden 5 Minuten zwischengespeichert. Ein Refresh-Button ermöglicht manuelles Neu-Laden.
- **Server-Migration:** Appwrite läuft jetzt auf einem leistungsstärkeren Server (8 GB RAM, Helsinki) für stabileren Betrieb.

---

## 2026-05-12

- **Bilder werden nicht mehr unnötig komprimiert:** Bilder unter 2 MB werden jetzt unverändert hochgeladen. Nur größere Dateien werden schrittweise komprimiert, wobei erst die Qualität reduziert wird, bevor die Auflösung verringert wird.
- **RSVP-Rückmeldungen werden sofort angezeigt:** Die Stimmabgabe in der Termin-Detailansicht aktualisiert sich jetzt in Echtzeit, ohne das Modal schließen zu müssen.
- **RSVP-Berechtigung korrigiert:** Mitglieder konnten in bestimmten Fällen keine Rückmeldung abgeben (Fehler: fehlende Berechtigungen). Dieser Fehler wurde behoben.

---

## 2026-05-08 (4)

- **Termin-Ort öffnet jetzt Google Maps:** Der „In Maps öffnen"-Button verwendet auf allen Geräten die Google Maps-Website und funktioniert damit zuverlässig, auch ohne installierte Karten-App.
- **RSVP-Sichtbarkeit steuerbar:** Beim Erstellen oder Bearbeiten eines Termins können Admins/Moderatoren festlegen, ob die Teilnehmernamen für alle Mitglieder sichtbar sind oder nur für Admins/Moderatoren.
- **Sicherheit:** RSVP-Antworten können jetzt serverseitig nur noch für die eigene Benutzer-ID geschrieben werden – kein Überschreiben fremder Antworten mehr möglich.

---

## 2026-05-08 (3)

- **Gruppen-Events / Termine auf der Pinnwand:** Admins und Moderatoren können neben Ankündigungen jetzt auch Termine erstellen. Der neue Speed-Dial-FAB ("+") bietet die Auswahl zwischen „Ankündigung" und „Termin".
- Ein Termin enthält Datum, Uhrzeit, optionale Endzeit, Ort und optionale Beschreibung. Der Ort lässt sich direkt in der Maps-App öffnen.
- Alle Mitglieder (auch Kinder) können auf Termine mit „Zusagen", „Vorbehalt" oder „Absagen" antworten.
- Die Detailansicht zeigt RSVP-Zähler für alle; Admins/Moderatoren sehen auch Namen. Erziehungsberechtigte sehen die Antwort ihrer verknüpften Kinder.
- Termine können mit einem Klick in den Geräte-Kalender exportiert werden (Android: nativer Intent, Windows: ICS-Export).
- Vergangene Termine bleiben auf der Pinnwand archiviert und werden visuell als „Vergangener Termin" markiert.

---

## 2026-05-08 (2)

- Gruppen können jetzt ein eigenes Bild erhalten: Admins und Moderatoren finden im Menü „Gruppe bearbeiten" und können dort Name und Bild (aus der Galerie) in einem Dialog anpassen
- Das Gruppenbild erscheint als Avatar in der Chat-Übersicht und im Chat-Header
- Bild kann auch wieder entfernt werden

---

## 2026-05-08

- Aktivitätszusammenfassung für Kinder funktioniert jetzt korrekt: Nachrichten werden angezeigt und die Zeitstempel der letzten Aktivität stimmen

---

## 2026-05-07 (4)

- Eltern können in „Meine Verknüpfungen" für jedes verknüpfte Kind eine Aktivitätszusammenfassung abrufen (letzten 24 Stunden oder 7 Tage): Anzahl gesendeter und empfangener Nachrichten pro Organisation und Chat, jeweils mit Zeitstempel der letzten Aktivität

---

## 2026-05-07 (3)

- Geführte Tour für Organisations-Ansicht: Beim ersten Betreten einer Organisation blinkt das (?) auf — ein Tipp startet eine rollenbasierte Tour durch alle Tabs und Funktionen (Admins/Moderatoren sehen mehr Schritte als normale Mitglieder oder Guardians)
- Guardians erhalten in der Tour eine eigene Erklärung zum Tab "Kind-Aktivität"

---

## 2026-05-07 (2)

- Automatischer Löschzeitraum für Chat-Nachrichten: Admins können pro Organisation festlegen, wie lange Nachrichten aufbewahrt werden (30 bis 365 Tage, Standard 90 Tage) — ältere Nachrichten, Umfragen und Anhänge werden automatisch täglich bereinigt
- Der Aufbewahrungszeitraum ist für alle Mitglieder einer Organisation sichtbar (im Kopfbereich der Org-Ansicht)

---

## 2026-05-07

- Fix: Nach einem Admin-Rollenwechsel sieht der neue Admin nun alle Chats der Organisation — zuvor waren diese nach dem Rollenwechsel nicht mehr sichtbar
- Fix: Ausstehende Chat-Anfragen sind für den neuen Admin nach einem Rollenwechsel ebenfalls wieder sichtbar
- Fix: Chats als gelesen markieren funktioniert jetzt zuverlässig

---

## 2026-05-06 (2)

- Nachrichten können jetzt gelöscht werden: Jeder Nutzer kann eigene Nachrichten löschen — für alle anderen erscheint ein grauer Platzhalter
- Löschen rückgängig machen: Wer eine eigene Nachricht gelöscht hat, kann das jederzeit über langes Drücken auf die Nachricht rückgängig machen
- Admins und Moderatoren sehen den Inhalt gelöschter Nachrichten weiterhin (markiert mit einem roten Rahmen und Badge) — können sie aber nicht mehr bearbeiten, solange sie gelöscht sind
- Fix: Nachrichten in Einzel-Chats konnten nicht versendet werden (falscher Feldname in der Zugriffsregel)

---

## 2026-05-06

- Sicherheit: Absturz behoben, der auftreten konnte wenn man den Chat-Bildschirm in einem ungünstigen Moment verlässt
- Sicherheit: Token-Verifizierung bei der Desktop-Anmeldung per E-Mail-Link abgesichert — gefälschte Tokens werden jetzt korrekt abgewiesen
- Sicherheit: Zugriffsregeln für Chats, Nachrichten, Einladungen und Nutzerdaten präzisiert — nur noch erlaubte Feldänderungen werden akzeptiert
- Sicherheit: Dateiübertragung bricht jetzt sauber ab wenn eine Datei die 50-MB-Grenze überschreitet (statt Speicherfehler)
- Sicherheit: Moderatoren, deren Rolle entzogen wurde, können Konversationsstatus nicht mehr über einen veralteten Eintrag ändern
- Sicherheit: Einladungs-Lookup-Dokumente können nur noch von berechtigten Admins/Moderatoren der jeweiligen Organisation geschrieben werden

---

## 2026-05-05 (2)

- GIFs, die über die Tastatur eingefügt werden, werden jetzt animiert angezeigt (vorher: statisches Bild)
- GIF-Links (z. B. von Tenor) werden ebenfalls animiert dargestellt

---

## 2026-05-05

- Chatliste zeigt Gruppen und Einzel-Chats jetzt in getrennten Abschnitten mit Überschriften
- Hilfe-Symbol direkt in der AppBar sichtbar (statt im 3-Punkte-Menü) — für alle Rollen erreichbar
- 3-Punkte-Menü in der Org-Übersicht wird nur noch für Admins und Moderatoren angezeigt
- Überwachte Chats (Guardian-Ansicht) werden jetzt effizienter geladen — weniger Datenbankabfragen

---

### 2026-05-04 — Einheitlicher Org-Modus, Adressbuch & E-Mail-Datenschutz

#### Neue Funktionen

**Einheitlicher Org-Modus (Guardian + Sheltered vereint)**
- Jede Organisation unterstützt jetzt beide Chat-Typen: Mitglieder können Chat-Anfragen stellen (wie im früheren Guardian-Modus) *und* Admins können Gruppen anlegen (wie im früheren Sheltered-Modus)
- Der bisherige `ChatMode`-Schalter (Guardian / Sheltered) entfällt bei der Org-Erstellung und im Bearbeiten-Dialog vollständig
- Abstimmungen (Polls) sind in allen Gruppenkonversationen verfügbar — nicht mehr auf Sheltered-Gruppen beschränkt
- Bestehende Orgs in Firestore sind ohne Migration lauffähig; das `chatMode`-Feld wird ignoriert

**Adressbuch beim Einladen**
- Mitglieder einladen öffnet jetzt zwei Tabs: „E-Mail" (wie bisher) und „Adressbuch"
- Das Adressbuch aggregiert aktive Mitglieder aus allen anderen Orgs des Admins/Moderators, dedupliziert nach UID und schließt aktuelle Org-Mitglieder sowie das eigene Konto aus
- Pro Person kann direkt eine Rolle und (bei Kind-Konten) ein Guardian ausgewählt werden — ohne erneute E-Mail-Eingabe

**E-Mail-Datenschutz**
- Neues Schalter „E-Mail-Adresse verbergen" in den Datenschutz-Einstellungen (Profil → Datenschutz)
- Ist der Schalter aktiv, wird die E-Mail-Adresse in der Mitgliederliste durch ein Datenschutz-Icon ersetzt
- Die Einstellung wird auf alle Mitglieds-Dokumente des Nutzers synchron übertragen (`hideEmail`-Feld in `users` und `members`)
- Neuer Menüpunkt „Datenschutz" in der Profil-Übersicht

#### Fehlerbehebungen

| Bereich | Änderung |
|---|---|
| **PERMISSION_DENIED: Moderator-Konversationen** | `watchShelteredModeratorConversations` filterte bisher nur nach `orgAdminUid` — orgsübergreifende Ergebnisse verursachten Firestore-PERMISSION_DENIED. Filter um `orgId` ergänzt; neuer Composite-Index `(orgId, orgAdminUid)` in `firestore.indexes.json` |
| **PERMISSION_DENIED: Adressbuch** | Veraltete Mitgliedschafts-Einträge im User-Dokument konnten auf Orgs zeigen, in denen kein Mitglieds-Dokument mehr existiert. Per-Org-Abfrage ist jetzt in try/catch gekapselt, fehlerhafte Orgs werden übersprungen |

---

### 2026-05-01 — Share-Target: Org-Gruppierung, Chat-Direktsenden & Tastatur-GIF

#### Neue Funktionen

**GIF-Einfügen über die Tastatur**
- Das Chat-Textfeld deklariert jetzt via `ContentInsertionConfiguration` die unterstützten MIME-Typen (`image/gif`, `image/png`, `image/jpeg`, `image/webp`) gegenüber Android
- Gboard und andere Tastaturen können GIFs direkt in den Chat einfügen, ohne den Share-Dialog zu öffnen
- Die Bytes kommen entweder direkt aus dem Tastatur-Callback oder werden via `ShareService.readUri()` nachgeladen

#### Fehlerbehebungen & Verbesserungen

**Share-Target: Direktsenden bei offenem Chat**
- Wird ein Inhalt geteilt (z. B. GIF per Tastatur) während ein Chat bereits geöffnet ist, wird er direkt in diesen Chat gesendet — der Picker erscheint nicht
- Implementiert via `router.routeInformationProvider.value.uri.path`-Prüfung in `_ShareListener`

**Share-Picker: Chats nach Organisation gruppiert**
- Konversationen werden jetzt nach Org unterteilt: ein farbiger Org-Header (Icon + Name) gefolgt von den zugehörigen Chats mit leichtem Einzug
- Orgs ohne genehmigte Chats erscheinen nicht in der Liste

---

### 2026-05-01 — Emoji-Picker, GIF-Rendering, AppBar-Vereinfachung & Share-Target

#### Neue Funktionen

**Emoji-Picker im Chat**
- Neuer 😊-Button in der Chat-Eingabeleiste öffnet einen Emoji-Picker direkt unterhalb der Eingabe
- Wechselt automatisch zwischen System-Tastatur (⌨️) und Emoji-Picker
- Schließt sich beim Tippen in das Textfeld automatisch

**GIF-Rendering**
- Geteilte oder eingefügte GIF-URLs werden im Chat direkt als animiertes Bild angezeigt (via `CachedNetworkImage`)
- Fehlerhafte oder nicht ladbare URLs fallen auf anklickbaren Linktext zurück

**AppBar-Vereinfachung im Chat**
- Alle Chat-Aktionen (Suche, Umbenennen, Mitglieder, Mitglied hinzufügen) wurden in ein einziges `⋮`-Menü zusammengefasst
- Die AppBar zeigt nun nur noch `?` (Hilfe) und `⋮` (Aktionen) statt mehrerer Einzelicons

**Share-Target (Android)**
- Die App registriert sich als Share-Ziel für Text, Bilder und Dateien
- Beim Teilen aus einer anderen App öffnet sich ein Bottom Sheet mit der Liste aller eigenen genehmigten Chats
- Direktchats zeigen den Display-Namen des Gesprächspartners (Firestore-Lookup, gecacht)
- Nach dem Senden wird direkt in den Ziel-Chat navigiert
- Unterstützte Typen: `text/plain`, `image/*`, `*/*` (Einzel- und Mehrfachauswahl)
- Nur Chats aus Organisationen, in denen der Nutzer aktuell Mitglied ist, werden angezeigt

#### Technische Details
- Neues `MethodChannel com.guardianapp.guardian_app/share` in `MainActivity.kt`: `getSharedData()` und `readUri()` für nativen Datei-Zugriff
- `ShareService`, `pendingShareProvider`, `SharePickerSheet` als neue Flutter-Schicht
- `_ShareListener`-Widget innerhalb des `MaterialApp.router`-Builders löst Navigator-Kontext-Fehler
- `userDisplayNameProvider` (FutureProvider.family) für gecachte UID→Name-Auflösung

---

### 2026-04-30 — Abstimmungs-Verbesserungen & Benachrichtigungen aufräumen

#### Neue Funktionen

**Abstimmungs-Details für alle sichtbar**
- Der „Abstimmungs-Details"-Button wird jetzt für alle Teilnehmer angezeigt, unabhängig davon ob sie bereits abgestimmt haben
- Zuvor war der Button nur nach eigener Stimmabgabe sichtbar

**Einfachauswahl: Stimme wieder entfernbar**
- Bei Umfragen mit Einfachauswahl kann die eigene Stimme durch erneutes Antippen der gewählten Option wieder zurückgezogen werden — gleiches Verhalten wie bei Mehrfachauswahl

**Benachrichtigungen beim App-Start automatisch schließen (Android)**
- Wechselt der Nutzer in die App, werden alle noch offenen Push-Benachrichtigungen der App automatisch aus der Statusleiste entfernt
- Technisch: `WidgetsBindingObserver` in `main.dart` ruft bei `AppLifecycleState.resumed` eine neue `NotificationService.clearAll()`-Methode auf, die per Method-Channel `NotificationManager.cancelAll()` auf Android aufruft

---

### 2026-04-24 — Chat umbenennen, Chat-Start-Logik, Mitglieder-Aktionen & Rollensperre

#### Neue Funktionen

**Gruppen umbenennen (Admin & Moderator)**
- „Umbenennen"-Option im `⋮`-Menü der Chat-Kachel für Gruppenkonversationen
- Edit-Icon (✏️) in der AppBar des Chat-Screens — nur für Admin und Moderatoren sichtbar
- Der neue Name wird in Echtzeit in Kachel und AppBar übernommen

**Persönlicher Chatname für Direktnachrichten**
- Jeder Teilnehmer kann für sich einen eigenen Anzeigenamen für einen 1-zu-1-Chat vergeben
- Erreichbar über das Edit-Icon in der AppBar oder über „Eigener Chatname" im `⋮`-Menü
- Nutzer ohne `⋮`-Zugang (Nicht-Admin/Mod) können per Long-Press auf die Chat-Kachel umbenennen
- Name ist nur für den jeweiligen Nutzer sichtbar — gespeichert im Feld `personalNames` der Konversation
- Kein persönlicher Name gesetzt → Originalname des Gesprächspartners wird angezeigt

#### Fehlerbehebungen

| Bereich | Änderung |
|---|---|
| **TextEditingController disposed zu früh** | `controller.dispose()` in Rename-Dialogen entfernt — lokal erstellte Controller dürfen während der Dialog-Schließ-Animation nicht manuell disposed werden |

---

### 2026-04-24 — Chat-Start-Logik, Mitglieder-Aktionen & Rollensperre

#### Neue Funktionen

**Typ-Indikator in überwachten Chats**
- Jede Kachel in der „Überwachte Chats"-Liste zeigt ein kleines „Gruppe" oder „Direktnachricht"-Label mit passendem Icon, damit Gruppen- und 1-zu-1-Chats klar unterscheidbar sind

#### Fehlerbehebungen

| Bereich | Änderung |
|---|---|
| **Chat Starten navigiert in Gruppenkonversation** | `createApprovedConversation` ignoriert jetzt bestehende Gruppenkonversationen beim Suchen nach einem vorhandenen Chat — ein neuer 1-zu-1-Chat wird immer separat angelegt |
| **„No action available" bei Mitgliedern** | `⋮`-Button wird nur noch angezeigt wenn tatsächlich Aktionen verfügbar sind; reguläre Mitglieder ohne Aktionen sehen den Button gar nicht mehr |
| **Rolle ändern für Kinder (Exception)** | „Rolle ändern" und „Admin übertragen" werden für Kind-Mitglieder komplett ausgeblendet |
| **Rolle ändern blendet „Kind" für Guardians aus** | Mitglieder, die Guardian eines Kindes sind, dürfen ihre Rolle ändern (z. B. zu Moderator), erhalten aber „Kind" nicht als Zieloption angeboten |

---

### 2026-04-23 — FCM-Zuverlässigkeit, Chat-Info & Überwachungs-Korrekturen

#### Neue Funktionen

**Chat-Info-Blatt für überwachte Chats (ⓘ)**
- Guardians, Eltern, Admins und Moderatoren sehen in der Liste der überwachten Chats ein ⓘ-Icon
- Antippen öffnet ein `DraggableScrollableSheet` mit zwei Sektionen: „Teilnehmer" und „Supervisoren"
- Teilnehmer werden aus `conv.participantUids` gelesen; Supervisoren aus `guardianUids` plus aktiven Admin-/Mod-Mitgliedern ohne direkten Chat-Zugriff

#### Fehlerbehebungen

| Bereich | Änderung |
|---|---|
| **FCM-Benachrichtigungen (Doze-Modus)** | `android.priority: 'high'` auf Nachrichten-Ebene gesetzt — Android ignorierte Benachrichtigungen nach einigen Stunden, weil der Doze-Modus die FCM-Verbindung unterbrach |
| **FCM-Token beim Kaltstart** | `ref.listen` auf `authStateProvider` in `main.dart` erneuert den FCM-Token nach dem Login, sodass bereits angemeldete Nutzer nach App-Neustart zuverlässig Benachrichtigungen erhalten |
| **Falsche Namen in überwachten Chats** | Für Supervisoren wird jetzt das Kind in `participantUids` per `OrgRole.child`-Filter gesucht — vorher wurde gelegentlich der Name des zweiten Guardians statt des Kindes angezeigt |
| **PERMISSION_DENIED beim Öffnen überwachter Chats** | Firestore-Regel für Conversations erweitert: neue Hilfsfunktion `canAccessConv()` prüft zusätzlich `guardianUids` und `isAdminOrMod(orgId)` (dynamisch) — `canApproveUids` war veraltet |
| **PERMISSION_DENIED für Supervisor im Chat** | `ChatScreen` prüft `_isParticipant`; Supervisoren (nicht in `participantUids`) dürfen lesen, aber nicht schreiben — schützt `_markRead()` und `_onTextChanged()` |
| **Admin sieht eigene Chats unter „Überwachte Chats"** | `approved`- und `archivedConvs`-Listen filtern jetzt auf `participantUids.contains(currentUid)` — Chats ohne eigene Teilnahme fließen korrekt in `allSupervisorConvs` |
| **Nachträglich hinzugefügter Guardian sieht keine Kinder-Chats** | Neue Cloud Function `onMemberGuardiansChanged` reagiert auf Änderungen an `members/{memberId}.guardianUids` und propagiert Ergänzungen/Entfernungen per `FieldValue.arrayUnion/arrayRemove` in alle betroffenen Conversations — serverseitig via Admin SDK, ohne Firestore-Regeln |
| **PERMISSION_DENIED bei Moderator entfernt Guardian** | Clientseitige Conversation-Abfrage in `updateGuardians()` entfernt; Propagation erfolgt ausschließlich über die Cloud Function — Moderatoren dürfen keine org-weiten Queries ausführen |

#### Infrastruktur

- `firestore.indexes.json`: fehlende Compound-Indizes ergänzt (`conversations` — `orgId` + `participantUids`, `orgInviteConsents`, `memberSuggestions`, `claimRequests` ×2, `scheduledMessages`)

---

### 2026-04-17 — Akku-Optimierung & Spenden-Einstellung

#### Neue Funktionen

**Akku-Optimierungs-Hinweis (Android)**
- Beim App-Start wird geprüft, ob Android die Akku-Optimierung für Guardian Com aktiv hat
- Falls ja, erscheint ein einmaliger Dialog mit Erklärung und direktem „Jetzt einrichten"-Button, der den Android-Systemdialog öffnet
- „Vielleicht später" schließt den Dialog, er erscheint beim nächsten Start erneut
- „Nicht mehr fragen" unterdrückt den Hinweis dauerhaft
- Technisch: eigener Platform-Channel (`com.guardianapp.guardian_app/battery`) in `MainActivity.kt`, kein zusätzliches Package nötig

**Spenden-Aufruf deaktivierbar**
- Neuer Button „Nicht mehr anzeigen" im wöchentlichen Spenden-Dialog
- Wird er gedrückt, erscheint der Dialog dauerhaft nicht mehr (gespeichert in SharedPreferences)

---

### 2026-04-16 — Ablaufdatum für Umfragen & Chat-Übersicht verbessert

#### Neue Funktionen

**Ablaufdatum für Umfragen (Sheltered-Gruppen)**
- Beim Erstellen einer Umfrage kann optional ein Ablaufdatum mit Uhrzeit gesetzt werden
- Abgelaufene Umfragen werden automatisch als geschlossen angezeigt (kein Abstimmen mehr möglich), ohne dass ein Admin manuell eingreifen muss
- Das Ablaufdatum wird in der Umfragekachel angezeigt, solange die Umfrage noch offen ist
- Neue Cloud Function `cleanupExpiredPolls` schließt täglich um 03:05 Uhr alle Umfragen mit überschrittenem Ablaufdatum (setzt `isClosed: true`)

**Verbesserte Chat-Übersicht (Guardian-Modus)**
- Doppelte Einträge entfernt: Chats, in denen man selbst Mitglied ist, erscheinen nicht mehr zusätzlich unter „Überwachte Chats"
- Sektion „Überwachte Chats" ist jetzt ein- und ausklappbar (Tipp auf den Abschnittstitel)

---

### 2026-04-15 — Reaktionen auf Ankündigungen, Chat-Systemnachrichten & Änderungsprotokoll

#### Neue Funktionen

**Emoji-Reaktionen auf Pinnwand-Ankündigungen**
- Mitglieder können Ankündigungen per langem Druck mit einem von 7 Emojis reagieren (👍❤️😂😮😢😡👎)
- Reaktions-Chips erscheinen unterhalb des Inhalts; eigene Reaktion ist farblich markiert
- Erneutes Antippen eines Chips entfernt die eigene Reaktion (Toggle)
- Firestore-Sicherheitsregel angepasst: Mitglieder dürfen ausschließlich das `reactions`-Feld aktualisieren

**System-Nachrichten in Sheltered-Gruppen-Chats**
- Beim Hinzufügen oder Entfernen eines Mitglieds aus einem Gruppen-Chat wird automatisch eine zentrierte, graue Info-Zeile in den Chatverlauf geschrieben
- Neues `type`-Feld im `Message`-Modell (`'user'` / `'system'`) mit `systemEvent`, `systemActorName`, `systemTargetName`
- System-Nachrichten werden in der `_MessageBubble` ohne Blase, Avatar oder Aktionsmenü gerendert

**Änderungsprotokoll für Organisationen**
- Neuer Menüpunkt „Änderungsprotokoll" im `⋮`-Menü des Org-Details (sichtbar für Admins & Moderatoren)
- Protokolliert werden: Einladung verschickt, Mitglied bestätigt, Mitglied entfernt, Einstellungen geändert, Rolle geändert, Admin-Rolle übertragen, Schlüsselwörter aktualisiert
- Jeder Eintrag zeigt Aktion, beteiligte Person(en), Ausführer und Zeitstempel
- Einträge sind unveränderlich (keine Update/Delete-Berechtigung in den Sicherheitsregeln)
- Neue Firestore-Subcollection `auditLog` mit eigener Sicherheitsregel

**Chat-Schriftgröße einstellbar**
- Neue Einstellung im Profil: Chat-Schriftgröße (Klein / Mittel / Groß / Sehr groß)
- Einstellung wird über `chatFontSizeProvider` mit `SharedPreferences` persistiert

#### Fehlerbehebungen

| Bereich | Änderung |
|---|---|
| **Abstimmungs-Trefferzone** | Stimmenanzahl bei Umfragen als `InkWell` mit Padding — Trefferzone war zuvor zu klein |
| **Ankündigungs-Reaktionen: Permission Denied** | Firestore-Regel für `announcements` erweitert: alle Org-Mitglieder dürfen ausschließlich `reactions` schreiben |
| **Änderungsprotokoll: Permission Denied** | Neue Firestore-Regel für `auditLog`-Subcollection: Mitglieder dürfen erstellen, Admins/Mods dürfen lesen |

---

### 2026-04-13 — In-App-Hilfe, UI-Fixes & Eltern-Kind-Stabilisierung

#### Neue Funktionen

**In-App-Hilfe-System (`HelpSheet`)**
- Neues wiederverwendbares Widget `HelpSheet` / `HelpTopic` in `core/widgets/help_sheet.dart`
- Kontextsensitiver `?`-Hilfe-Button auf allen wichtigen Screens: Organisations-Übersicht, Org-Detail, Chat, Meine Verknüpfungen, Massenimport, Profil
- Schlüsselwörter-Dialog erhält inline Hilfe-Button im Titelbereich
- Alle Hilfetexte vollständig zweisprachig (Deutsch / Englisch)
- Themen passen sich der Nutzerrolle an (z. B. Admin-Tipps nur für Admins)

**Schritt-für-Schritt-Tour (Organisations-Übersicht)**
- Interaktive Tour mit `showcaseview` hebt Profil-Avatar, Verknüpfungen-Symbol, erste Org-Karte und FAB hervor
- Startet über den `?`-Button im HelpSheet; dynamisch je nach Kontostand

**Org-Detail AppBar aufgeräumt**
- Alle Aktionen (Hilfe, Schlüsselwörter, Bearbeiten) in ein `⋮`-Overflow-Menü zusammengefasst
- Nur noch Glocken-Symbol + `⋮` in der AppBar → mehr Platz für den Org-Namen

**Pinnwand-Hilfe erweitert**
- Neuer Admin/Mod-only Topic „Ankündigungen erstellen & verwalten" (inkl. Ablaufdatum)

**Mitglieder-Tab-Hilfe erweitert**
- Neuer Topic „Einladen, vorschlagen & importieren" erklärt rollenspezifische Workflows (Admin, Mitglied, Kind, Elternteil)

#### Fehlerbehebungen & Verbesserungen

| Bereich | Änderung |
|---|---|
| **Cloud Function `onClaimConfirmed`** | try/catch mit `console.error` + `throw` hinzugefügt (war bisher lautlos fehlgeschlagen); setzt `isChild: true` und stuft Kind-Rollen in allen Orgs auf `child` herab |
| **AppBar-Overflow (Org-Detail)** | `Row`-Overflow durch `Flexible` + `TextOverflow.ellipsis` auf Subtitle-Labels behoben |
| **HelpSheet-Hintergrund** | `DraggableScrollableSheet`-Inhalt in `Material`-Widget eingebettet — Sheet war transparent |
| **Kategorien-Übersetzung** | `OrgTag.localizedLabel(AppLocalizations l)` ergänzt; Labels sind jetzt vollständig übersetzt (DE/EN) |
| **Chat-Modus aus Bearbeiten-Dialog entfernt** | Chat-Modus einer Organisation kann nach Erstellung nicht mehr geändert werden |
| **Konto-Löschung blockiert** | Löschen ist gesperrt, solange verifizierte Eltern- oder Kind-Verbindungen bestehen |
| **Kind-Konto: „Meine Kinder" ausgeblendet** | Nutzer mit `isChild: true` sehen den Abschnitt nicht mehr |
| **„Meine Eltern" bedingt angezeigt** | Abschnitt erscheint nur, wenn mindestens ein verifizierter Elternteil vorhanden ist |
| **Datenschutz & Lösch-Seite** | `privacy_policy.html` und `delete_account.html` um Eltern-Kind-Verknüpfungs-Abschnitt erweitert |
| **Neuer ARB-Schlüssel `close`** | Für semantisch korrekte Schliessen-Buttons in reinen Info-Dialogen |
