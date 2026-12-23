# Ende-zu-Ende-Verschlüsselung (E2EE) – Langfristplanung

Stand: 2026-12-09 · **Reine Planung, keine Umsetzung angesetzt.** Ziel dieses Dokuments: Voraussetzungen und Hürden festhalten, damit neue Features nicht ungewollt gegen eine spätere Verschlüsselung gebaut werden.

## 1. Ziel und Bedrohungsmodell

Inhalte werden auf dem Gerät verschlüsselt, bevor sie hochgeladen werden. **Server, Datenbank, Backups und ein gestohlener API-Key sehen keine Inhalte mehr**, sondern nur Metadaten (wer mit wem wann, Gruppen-Zugehörigkeit, Zeitstempel). Die Metadaten bleiben sichtbar, weil das Team-/ACL-Modell darauf beruht.

Aufsicht (Admin/Mods) und Guardians lesen weiter mit, und zwar als **Empfänger mit eigenem Schlüssel**, nicht weil der Server ihnen Zugriff gibt. Das Guardian-Modell bleibt also inhaltlich unverändert.

| Stufe | Schützt gegen | Status |
|---|---|---|
| Transport (TLS) | Mitlesen im Netz | vorhanden |
| Ruhende Daten (Platte/DB/Backups) | gestohlene Platte, Hoster-Zugriff | offen, durch E2EE mit abgedeckt |
| **E2EE (Ziel)** | zusätzlich Betreiber-Server, kompromittierte Functions, gestohlener API-Key | geplant |

Nicht abgedeckt (bewusst, siehe §6 Frage 5): ein Entwickler mit Deploy-/Signier-Rechten, der eine manipulierte App ausliefert.

## 2. Getroffene Entscheidungen (Owner, 2026-12-09)

- **Umfang:** Texte, Bilder, Sprachnachrichten, Dateien, Umfragen, Ankündigungen (Pinnwand) und Termine. Schach ist nicht enthalten (der Server prüft Züge mit `chess.js`); in den Chat gehen ohnehin nur Systemhinweise.
- **Keyword-Prüfung auf dem Absendergerät** vor dem Verschlüsseln. Die Keyword-Liste wird damit für alle Org-Mitglieder (auch Kinder) per API lesbar, was akzeptiert ist. Das Gerät meldet nur „Treffer“ (ohne Wort und Text); der Server erzeugt daraus den Hinweis an die Aufsicht, dass in der Org etwas zu prüfen ist. Ein manipulierter Client kann die Prüfung umgehen, das ist akzeptiert.
- **Push ohne Inhalt.** Chat-Pushes sind bereits ohne Vorschau. `on-new-announcement` schickt noch `📢 Org: Titel` + 100 Zeichen Inhalt und muss auf „Neue Ankündigung in …“ umgestellt werden.
- **Wiederherstellung:** (a) langer Wiederherstellungscode (≥ ~24 Zeichen bzw. starkes Passwort, KDF Argon2id; eine kurze PIN kann der Betreiber offline durchprobieren) **und** (b) bei Kindern Wiederherstellung durch die verifizierten Eltern von deren Gerät aus.
- **Verlauf für neue Leser:** Wer einlädt bzw. genehmigt (Einladender, Admin/Mod), entscheidet pro Fall, ob der Neue den bisherigen Verlauf bekommt.

## 3. Hürden (nach Gewicht)

### 3.1 Der Server bestimmt heute, wer Schlüssel bekommt

Das ist der Kern des Problems. Empfänger eines Chats (Teilnehmer, Guardians, Aufsicht) und Org-Rollen stehen in Docs, die nur Functions schreiben (`members`, `conversations`, Teams). Mit dem API-Key könnte ein Angreifer:

- sich zum Admin einer Org machen. Er wäre dann Aufsicht, und die Geräte der Mitglieder würden ihm die Schlüssel aller neuen Nachrichten automatisch mitverschlüsseln.
- sich als Guardian eines Kindes eintragen (`guardianUids`, `verifiedParentUids`).
- einem Nutzer ein zusätzliches Gerät mit eigenem Schlüssel unterschieben.

**Gegenmittel:** Alles, was über Empfänger entscheidet, wird **auf den Geräten signiert und geprüft**:

| Was | Signiert von |
|---|---|
| Geräteliste eines Nutzers | einem bestehenden Gerät oder dem Wiederherstellungscode |
| Org-Rollen (Admin/Mod) | einem Admin; Vertrauenswurzel ist der Gründer der Org |
| Eltern-Kind-Verknüpfung | beiden Seiten (heute schon „gegenseitig verifiziert“) |
| Chat-Teilnehmer | Einladender bzw. genehmigender Admin/Mod |

Clients verschlüsseln nur für Empfänger mit gültiger Signaturkette. Die Server-ACLs bleiben für Verfügbarkeit und Zustellung, sind aber kein Vertraulichkeitsschutz mehr. Faktisch entsteht ein **zweites Berechtigungssystem** parallel zu `self-service`/`org-action`/`conversation-action`/`sync-*`. Das ist der größte Kostenblock.

Dazu kommt ein sichtbarer Hinweis im Chat bei Schlüsseländerungen („Neues Gerät bei …“) und optional eine QR-Verifizierung, bei Kindern im Beisein der Eltern.

### 3.2 Web-App: Der Server liefert den Code selbst aus

Wer die PWA (`app.guardian-com.de`, Appwrite Site) ersetzen kann, kann Schlüssel abgreifen; im Browser hebelt das jede E2EE aus.

- Für das Szenario „API-Key gestohlen“: Deploy-Key (`APPWRITE_DEPLOY_KEY`, `sites.*`) strikt vom Function-Key trennen; der Function-/Admin-Key darf **keine** Sites-Rechte haben. → **API-Key-Split (Tech-Backlog #3b) ist Voraussetzung.**
- Gegen den Entwickler selbst (Deploy-Rechte, APK-Signatur) schützt keine Technik ohne erheblichen Zusatzaufwand (reproduzierbare Builds, Code-Verifikation im Browser).

### 3.3 Schlüsselspeicher im Browser (iPhone)

Safari löscht den Speicher (IndexedDB) nicht installierter Seiten nach 7 Tagen ohne Nutzung; Home-Screen-PWAs sind davon ausgenommen. Folge: E2EE auf dem iPhone praktisch nur als installierte PWA, sonst ist bei jeder Rückkehr der Wiederherstellungscode nötig. **Früh im Prototyp testen.** Schlüssel im Web als nicht exportierbare WebCrypto-Keys, auf Android im Keystore.

### 3.4 Gruppen-Schlüsselverwaltung

- Ein Schlüssel pro Chat (`team(convId)`) mit **Epochen**: neuer Schlüssel bei jedem Austritt/Entfernen (Entfernte lesen nichts Neues mehr).
- Ein **Org-Schlüssel** für Pinnwand/Termine (`team(org_<orgId>)`) und ein **Aufsichts-Schlüssel** (`sup_<orgId>`) für Meldungen.
- Weitergabe des Verlaufs nur durch ein Gerät, das die alten Schlüssel hat. Ein Mod, der selbst ohne Verlauf beigetreten ist, kann keinen Verlauf weitergeben.
- Verfahren: **MLS (RFC 9420)** ist der Standard, aber es gibt kein ausgereiftes Dart-/Web-Paket (OpenMLS = Rust → Brücke + WASM). Alternative: eigenes Schema auf libsodium-Basis (Schlüsselpakete pro Gerät, ähnlich Megolm; Pakete z. B. `sodium_libs` oder `cryptography`). Eigene Kryptografie braucht vor dem Start **ein externes Audit**.
- Größenordnung: 200 Mitglieder × 2 Geräte = 400 Schlüsselpakete pro Wechsel des Org-Schlüssels, technisch unkritisch.

### 3.5 Serverfunktionen, die heute Inhalte lesen

| Function / Stelle | Änderung |
|---|---|
| `on-new-message` | `lastMessage` nur noch Typ („Nachricht“, „Bild“ …). Die Chatliste muss die letzte Nachricht selbst laden und entschlüsseln (mehr Requests). Keyword-Block 3 → Treffer-Flag vom Absender |
| `on-new-report` | Meldung verweist auf die Nachricht (die Aufsicht ist Empfänger). Für gelöschte Nachrichten verschlüsselt der Melder eine Kopie für `sup_<orgId>` |
| `send-scheduled-messages` | Entwurf wird beim Planen verschlüsselt. Hat sich die Epoche bis zum Versand geändert, gilt der Entwurf als veraltet und der Autor muss neu senden |
| `on-new-announcement` | Push ohne Titel/Inhalt; `eventDate` bleibt im Klartext (`cleanup-expired-announcements`); Titel, Inhalt, Ort und Zusagen werden verschlüsselt |
| `on-poll-vote` | zählt nur Abstimmende aus `votesJson`, das geht weiter; Optionen verschlüsselt (siehe §6 Frage 3) |
| `moderate-message`, `delete-account` | funktionieren weiter (verschlüsselten Inhalt leeren bzw. neu schreiben). `replyToText` gehört in den verschlüsselten Block |
| `set-reaction` | Emoji bleibt Metadatum (vertretbar) oder wird verschlüsselt, ist noch zu entscheiden |
| `get-child-summary` | prüfen, ob Inhalte zurückgegeben werden |
| `chess-action` | unverändert (nicht im Umfang) |
| Medien (`core/media/media_access.dart`) | Dateien vor dem Upload mit Zufallsschlüssel verschlüsseln; Schlüssel und Hash in der (verschlüsselten) Nachricht; Bild-Cache und Audio-Player laden Bytes und entschlüsseln, statt eine URL zu laden |
| Chat-Suche | läuft schon heute auf dem Gerät (`chat_screen.dart`), bleibt |

### 3.6 Umstellung und alte Apps

- Altbestand lässt sich nicht nachträglich verschlüsseln: Der Server darf es nicht, Clients dürfen nur eigene Nachrichten ändern. → Stichtag pro Chat/Org (Flag „E2EE aktiv“), Altbestand läuft über `cleanup-old-messages` aus.
- Alte Apps können nicht entschlüsseln → `minVersionCode` zum Stichtag.
- Windows wird vorher abgekündigt und nicht mehr umgestellt.

### 3.7 Eltern-Wiederherstellung bei Kindern

Die Eltern-Geräte bewahren eine verschlüsselte Kopie des Kind-Schlüssels auf. Damit können Eltern technisch alles lesen, was das Kind liest, auch Chats, in denen sie nicht als Guardian eingetragen sind. Das passt zum Modell, muss aber bewusst entschieden und in der Datenschutzerklärung beschrieben werden.

### 3.8 Recht und Betrieb

- DSGVO-Auskunft (Art. 15): Inhalte kann nur die App exportieren, nicht der Server.
- Behördenanfragen: Der Betreiber kann nur Metadaten herausgeben; das sollte dokumentiert sein.
- Support: verlorener Wiederherstellungscode bei Erwachsenen = Verlauf verloren.

## 4. Voraussetzungen, die schon vorher umsetzbar sind

- [ ] **API-Key-Split (#3b):** Functions-Key, Deploy-Key und Admin-Skripte getrennt, jeweils minimale Rechte, kein Sites-Recht außerhalb des Deploy-Keys.
- [ ] **Mehrere Geräte pro Nutzer:** heute gibt es nur ein `users.fcmToken`; E2EE braucht eine Geräteliste mit öffentlichen Schlüsseln.
- [ ] **Inhaltsfelder bündeln:** neue Inhaltsfelder (Texte, Zitate, Termin-Ort …) so anlegen, dass sie später in einen verschlüsselten Block wandern können; keine neuen verstreuten Klartextfelder mit Inhalten.
- [ ] **Keine neuen Functions, die Inhalte auswerten** (Filter, Zusammenfassungen, Pushes mit Text).
- [ ] **Prototyp Schlüsselspeicher:** Android Keystore + IndexedDB in der installierten iPhone-PWA (Hürde 3.3).

## 5. Grobe Reihenfolge einer späteren Umsetzung

1. Voraussetzungen aus §4.
2. Geräteschlüssel + Wiederherstellungscode + Eltern-Wiederherstellung (noch ohne Verschlüsselung von Inhalten).
3. Signierte Rollen/Mitgliedschaften/Verknüpfungen (§3.1) und Prüfung im Client.
4. Verschlüsselung für 1:1-Chats, dann Gruppen, Medien, Umfragen.
5. Org-Schlüssel für Pinnwand/Termine, Aufsichts-Schlüssel für Meldungen.
6. Externes Audit, Stichtag, `minVersionCode`.

## 6. Offene Fragen

1. **Neu verknüpfter Elternteil:** Wer entscheidet über den Verlauf? Es gibt keinen „Einladenden“, in Frage kommen das Kind, der andere Elternteil oder die Aufsicht.
2. **Neuer Moderator:** Bekommt er den Verlauf aller Org-Chats, entschieden vom ernennenden Admin?
3. **Umfragen:** Darf sichtbar bleiben, *wer* abgestimmt hat (Optionen verschlüsselt)? `on-poll-vote` braucht die Anzahl für die Push.
4. **Verfahren:** MLS (Standard, Rust/WASM-Brücke) oder eigenes Schema mit libsodium (schneller, Audit nötig)?
5. Soll auch der Zugriff des Entwicklers mit Deploy-Rechten ausgeschlossen sein (reproduzierbare Builds, Code-Verifikation)?
