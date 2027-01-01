# rp_gathering

Freie Arbeit ohne Anstellung, Schicht oder Lohn. Den Anfang macht der Steinbruch (Davis Quartz): Spitzhacke und Kübel im Baumarkt kaufen, Erze abbauen, in der Gießerei (Cypress Flats) verkaufen. Geht jederzeit, auch neben einem Beruf aus `rp_jobs`.

## Einrichten

In der `server.cfg` nach `rp_core` (ab 1.2.0) und `rp_inventory` (ab 1.8.0): `ensure rp_gathering`. Alle Werte: `shared/config.lua`. Taste (änderbar): `E`.

## Regeln

- **Abbauen:** Auf dem Felsen erscheinen acht Punkte nacheinander. Man klickt jeden an, wenn der Ring ihn erreicht. Ab der halben Punktzahl zwei Funde, nur perfekte Schläge drei, zu viele Fehler nichts.
- **Felsen:** Ein abgebauter Fels fehlt nur der Person, die ihn abgebaut hat, und ist nach 3 Minuten wieder da. Niemand nimmt anderen etwas weg.
- **Funde** kommen in den Kübel, dann in die Tasche. Grenze ist das Gewicht (700 g je Stück). Mehr passt in den Kofferraum.
- **Ertrag:** im Schnitt 12,30 $ je Fund. Gerechnet sind das ungefähr 2.000 bis 3.500 $ in der Stunde, je nach Geschick und ob man den Kofferraum nutzt.
- **Preise** schwanken je Ware um bis zu 30 % um den normalen Preis und wandern alle 30 Minuten ein Stück weiter (`Config.PriceSwing`, `PriceMinutes`, `PriceStep`). Der Stand übersteht einen Neustart. Ändern sie sich, während das Fenster offen ist, sieht man erst die neuen Preise, bevor verkauft wird.
- **Der Server bestimmt** Punkte, Treffer, Mindestzeit, Ort, Werkzeug, Zufall und Preis. Der Client schickt nur, wann und wohin geklickt wurde.

## Weiteren Ort anlegen

Alles in `shared/config.lua`: Fundtabelle in `Config.Loot`, Ort in `Config.Places` (Werkzeug unter `needs`), Ankauf in `Config.Buyers`. Andere Bewegung und anderes Werkzeug: neuer Eintrag in `Config.Work`. Neue Items in `rp_inventory/shared/items.lua`, mit `bucket = true` passen sie in den Kübel. Das Modell eines anderen Objekts (z. B. Bäume) steht in `models`, die Größe in `size`.

## Server-Events

- `rp_gathering:server:found` (src, ortId, { [name] = anzahl })
- `rp_gathering:server:sold` (src, händlerId, betrag, { { name, anzahl }, ... })

Tests: `tests/rp_gathering`.
