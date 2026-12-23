# Web Push (Benachrichtigungen in der Web-App)

Standard-Web-Push der Browser mit eigenem VAPID-Schlüsselpaar, **ohne Firebase** (Entscheidung 2026-12-23): Das Firebase-Web-SDK lädt Skripte von `gstatic.com` und bräuchte einen zweiten Service Worker. Android bleibt unverändert bei FCM.

| Teil | Inhalt | Stand |
|---|---|---|
| PR 1 (#53) | Benachrichtigungs-Schalter wirken serverseitig | live seit 2026-12-23 |
| PR 2 | Server: Tabelle, An-/Abmelden, Versand, Kontolöschung | Code fertig, nicht ausgerollt |
| PR 3 | App: `web/sw.js`, Schalter, Hinweiskarte, Ziel beim Kaltstart, Abmelden nur dieses Gerät, Datenschutzerklärung | offen |

## Server

- **`push_subscriptions`**: ein Doc je Browser, ID = SHA-256 des Endpunkts (36 Zeichen) → ein Browser gehört immer nur zu einem Konto. Weder Collection- noch Doc-Rechte: Endpunkt und Schlüssel erlauben, das Gerät zu adressieren. Ob dieses Gerät angemeldet ist, weiß die App vom Browser selbst.
- **`self-service/addWebPush { subscription, vapidKey }`**: bei jedem Start der Web-App erneut aufrufen. Nur Endpunkte bekannter Push-Dienste (Google, Apple, Mozilla, Microsoft), weil der Server sie später selbst aufruft. `409 vapid_key_mismatch`, wenn die Web-App einen anderen öffentlichen Schlüssel hat als der Server. Höchstens 10 Geräte je Konto, das am längsten unbenutzte fällt weg.
- **`self-service/removeWebPush { endpoint }`**: beim Ausschalten und Abmelden, **vor** dem Löschen der Session.
- **`sendToUsers`** (`functions/_shared/fcm.js` + `web-push.js`, Kopien in 12 Functions): sendet parallel an FCM und Web Push und liefert die erreichten uids. Fehler im Web-Teil (auch fehlende Tabelle oder Schlüssel) werden nur geloggt. 404/410 löscht das Abo.
- **Nutzlast** im Format „Declarative Web Push“ (`web_push: 8030`), Ende-zu-Ende verschlüsselt, ohne Nachrichtentext. `notification.data.path` ist das Ziel in der App, `navigate` dieselbe Seite als `https://app.guardian-com.de/?open=<Pfad>`.
- **`web-push` bleibt auf 3.6.7:** 4.x zieht `https-proxy-agent` 9 nach (Node ≥ 20), die Functions laufen auf Node 16.

## Rollout (PR 2)

Aus `appwrite/`. Reihenfolge einhalten: `delete-account` liest die Tabelle und schlägt ohne sie fehl. Solange kein Browser angemeldet ist, ändert sich für niemanden etwas.

1. **Tabelle:** `node setup.js`, danach in der Console prüfen, dass alle Spalten von `push_subscriptions` und `uid_idx` auf „available“ stehen. Bricht der Index ab, weil die Spalten noch angelegt werden: Befehl wiederholen.
2. **Schlüssel (einmalig):** `node generate-vapid-keys.js` ergänzt `.env`. Den privaten Schlüssel sichern — geht er verloren, müssen alle Nutzer Benachrichtigungen neu einschalten.
3. **Variablen:** `node set-function-vars.js --vapid --dry-run`, dann ohne `--dry-run`.
4. **Functions:** `node deploy-functions.js --only=self-service,delete-account,chess-action,on-child-org-invite,on-claim-confirmed,on-claim-request,on-new-announcement,on-new-conversation-request,on-new-invitation,on-new-report,on-parent-consent,on-poll-vote,on-new-message --confirm=<projectId>`
5. **Prüfen:** Nachricht an ein Android-Konto → Push kommt wie bisher; Log von `on-new-message` zeigt „Block1: reached …“.

Rollback: vorige Deployments aktivieren. Tabelle und Variablen können bleiben.

## Grenzen

- **iPhone/iPad:** ab iOS 16.4 und nur für die auf dem Home-Bildschirm installierte App. Die Erlaubnis lässt sich nur nach einem Tippen abfragen. Zeigt ein Push nichts an, entzieht Safari das Abo → `sw.js` muss immer eine Benachrichtigung zeigen.
- Wer Android-App und Web-App nutzt, bekommt den Push auf beiden Geräten.

## iPhone-Test vor der Freigabe (PR 3, durch Bekannte des Owners)

1. App zum Home-Bildschirm hinzufügen, von dort starten, anmelden, Benachrichtigungen einschalten.
2. Push bei geschlossener App, im Hintergrund und bei offenem Chat.
3. Antippen öffnet den richtigen Chat, auch wenn die App geschlossen war.
4. Zahl am App-Symbol.
5. Nach dem Abmelden kommt kein Push mehr.
