# rp_phone

Handy mit Telefon, Nachrichten, Kontakten, Bank und Einstellungen. Andere Skripte können eigene Apps und Dienste (Taxi, Notruf) anmelden. Entscheidungen von Tobias, 31.12.2026. Seit 2.0.0 (02.01.2027) mit neuem Aussehen.

## Einrichten

In der `server.cfg` nach `rp_core` (ab 1.5.0), `rp_inventory` (ab 1.6.0), `rp_bank` (ab 1.2.0) und `rp_voice`: `ensure rp_phone`. Dazu `rp_ui` ab 1.5.0. Die Tabellen `phones`, `phone_contacts`, `phone_messages`, `phone_calls` legt das Skript selbst an.
Taste (änderbar): `F1`. Zahlen und Grenzen: `shared/config.lua`.

## Regeln

- **Handy ist ein Item.** Nummer (6 Ziffern), Kontakte, Nachrichten und Code hängen am Handy, nicht am Charakter. Das Item hat `meta { number, device }`, vergeben nur von diesem Skript.
- **Neues Handy:** Der Spieler wählt eine eigene alte Nummer samt Daten oder eine neue. Beim Übernehmen wird das alte Handy sofort gesperrt. Höchstens 5 Nummern je Charakter.
- **Code:** freiwillig, 4 Ziffern. Der Besitzer entsperrt ohne ihn, nur andere brauchen ihn (`Config.OwnerNeedsNoCode`). 5 falsche Versuche sperren 5 Minuten. Beim Übernehmen auf ein neues Handy fällt er weg.
- **Bank:** fragt immer nach der PIN der Bankkarte und zeigt das Konto dessen, der das Handy bedient. Fehlversuche zählen wie am Automaten.
- **Anrufe** klingeln 30 Sekunden und laufen über `rp_voice`. Sie enden bei Tod, Verlassen und wenn das Handy weg ist.
- **Nachrichten** kommen auch an, wenn der Empfänger nicht im Spiel ist.
- **Gelesen:** Der Absender sieht "gelesen" unter seiner letzten Nachricht.
- **Nummer teilen** schickt die eigene Nummer an alle Handys bis 5 Meter (`Config.ShareDistance`). Gespeichert wird sie erst mit einem Klick des anderen. Den Namen wählt der Absender frei.
- **Mitteilungszentrale:** Klick auf die Zeile ganz oben. Sie merkt sich Hinweise bis zum Abmelden, nichts davon steht in der Datenbank.
- **Dienste** zeigen nicht, ob gerade jemand im Dienst ist. Das erfährt man erst beim Anruf.
- Hintergrund, Klingelton, Gehäusefarbe und Größe (80 bis 115 %) gehören zum Handy.
- Laufen und Fahren geht bei offenem Handy, beim Tippen steht die Figur.
- In Wohnungen und Laboren (eigene Dimension) geht das Handy auch. Als Standort gilt dort die Haustür (`Core.GetPlace`). Nur in Charakterauswahl und Probefahrt ist es aus.
- Der Server prüft bei jeder Anfrage, ob der Spieler das Handy bei sich hat und es entsperrt ist.

## Server: `exports.rp_phone:<Name>(...)`

Fehler kommen als `false, 'fehlercode'`.

| Funktion | Ergebnis |
|---|---|
| `GetNumber(src)` | Nummer des Handys, das er bei sich hat (eigenes zuerst), oder false |
| `GetHolder(nummer)` | src des Spielers, der das Handy gerade hat, oder false |
| `Notify(src, {app, title, text})` | Hinweis auf dem Handy, wird nicht gespeichert. `app`: `messages`, `phone`, `bank` oder die id einer eigenen App |
| `RegisterService(nummer, {label, messages, calls})` | Dienst mit Nummer 1 bis 9999, steht bei allen in den Kontakten. `messages` und `calls` sind ohne Angabe an |
| `SetServiceAgents(nummer, {src, ...})` | bei diesen Spielern klingeln Anrufe an den Dienst. Der Erste, der rangeht, bekommt das Gespräch. Nach jedem Dienstbeginn und Dienstende neu setzen |
| `SendServiceMessage(dienst, nummer, text)` | Nachricht vom Dienst an ein Handy |

Server-Event `rp_phone:server:serviceMessage` (nummer, `{src, from, text, isLocation, coords}`): Jemand hat dem Dienst geschrieben. `coords` ist seine Position laut Server. Die Nachricht verteilt das Skript, das den Dienst angemeldet hat.

```lua
exports.rp_phone:RegisterService(911, { label = 'Notruf' })
exports.rp_phone:SetServiceAgents(911, polizistenImDienst)
AddEventHandler('rp_phone:server:serviceMessage', function(nummer, m)
    if nummer == 911 then -- m.src, m.from, m.text, m.coords
    end
end)
```

- Dienste sehen die Nummer immer, auch wenn sie unterdrückt ist.
- Ein Dienst verschwindet, wenn sein Skript stoppt. Startet `rp_phone` neu, muss er neu angemeldet werden: beim Event `onResourceStart` für `rp_phone`.

## Client: eigene Apps

```lua
exports.rp_phone:RegisterApp({
    id = 'taxi', label = 'Taxi', icon = 'pin', color = 'yellow',
    url = 'https://cfx-nui-rp_taxi/web/phone.html',
})
```

- `icon`: Name aus `rp_ui`. `color`: green, blue, sand, teal, grey, red, yellow, orange, purple, pink. Die Seite muss im eigenen `fxmanifest.lua` unter `files` stehen.
- Die Seite bindet `ui.css` und `ui.js` aus `rp_ui` ein und zeigt nur ihren Inhalt, Titel und Rahmen kommen vom Handy. `UI.post` geht an das Skript der App. Tippen und Esc meldet `ui.js` von selbst ans Handy.
- Im Handy lädt `ui.js` dazu `web/app.css` von hier: schwarzer Hintergrund, runde Knöpfe und Felder, feste Schriftgröße. Die App ordnet nur an und nimmt die Farben über die Variablen aus `rp_ui`. Außerhalb des Handys sieht sie normal aus.
- `Notify` mit der id der App zählt als Zahl an der Kachel, bis die App geöffnet wird.
- `SendAppMessage(id, action, data)`: kommt in der offenen App mit `UI.on(action, ...)` an.
- Lokales Event `rp_phone:client:close`: legt das Handy weg.
- `RemoveApp(id)`: zum Beispiel bei Dienstende. Beim Stoppen des Skripts verschwindet die App von selbst, nach einem Neustart von `rp_phone` neu anmelden (Event `onClientResourceStart`).
- Apps hat jeder, der ein Handy öffnet. Rechte prüft das Skript der App auf dem Server.

## Aufbau der Oberfläche

`web/core.js` (Zustand, Seitenwechsel, Bausteine), `web/apps.js` (die Apps), `web/main.js` (Startbildschirm, Sperre, Anrufe, Hinweise, Mitteilungen), `web/icons.js` (Symbole), `web/sound.js` (Töne, im Browser erzeugt), `web/app.css` (Aussehen für Apps aus anderen Skripten). Die Hintergründe sind selbst gezeichnet, Quelle: `tests/rp_phone/wallpapers`.

Tests: `tests/rp_phone`.
