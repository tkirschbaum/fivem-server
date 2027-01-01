# rp_dealer

Autohaus in der Innenstadt: Fahrzeuge ansehen, vergleichen, Probe fahren, kaufen und verkaufen. Läuft automatisch, ohne Spielerberuf (Entscheidung von Tobias, 31.12.2026).

## Einrichten

In der `server.cfg` nach `rp_vehicles` (ab Version 1.1.0): `ensure rp_dealer`. Die Tabelle `dealer_orders` legt das Skript selbst an.
Orte, Farben, Probefahrt und Rückkauf: `shared/config.lua`. Preise: `shared/prices.lua`. Ein neues Modell braucht einen Eintrag in `rp_vehicles/shared/catalog.lua` und einen Preis hier.

## Regeln

- Preise kommen nur vom Server. Der Client schickt Modell, Farbe und Konto.
- **Kauf und Verkauf sind Aufträge** in `dealer_orders`, gespeichert, bevor Geld oder Fahrzeug bewegt werden. Die Nummer steht im Buchungsgrund in `money_log` (`Autokauf #12: ...`), das Kennzeichen liegt vorher fest. Bricht etwas ab, führt der Server offene Aufträge nach 2 Minuten zu Ende: bezahlt heißt geliefert, abgegeben heißt bezahlt, sonst storniert. Gründe und Kennzeichen deshalb nicht ändern.
- Gekaufte Fahrzeuge stehen vor dem Autohaus. Ist dort und auf der Straße kein Platz, bleiben sie in der Garage.
- Verkaufen kann der Besitzer, was höchstens 60 Meter entfernt steht und leer ist. Preis: 50 % vom Neupreis, bei Schäden bis hinunter auf 20 %. Geld geht aufs Bankkonto, der Inhalt des Kofferraums ist weg.
- Probefahrt: 90 Sekunden in eigenem Routing Bucket ohne Verkehr, unverwundbar, ohne Waffen. Die Position wird dabei nicht gespeichert.
- Das Ausstellungsfahrzeug gibt es nur beim eigenen Spieler, immer nur ein Modell zur Zeit.

Taste (änderbar): `E`. Tests: `tests/rp_dealer`, ausführen wie `tests/rp_vehicles`.
Tabelle `dealer_orders`: `kind` (`buy`, `sell`), `status` (`open`, `done`, `cancelled`), `character_id, model, plate, amount, vehicle_id`.
