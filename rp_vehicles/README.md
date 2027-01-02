# rp_vehicles

Eigene Fahrzeuge je Charakter: Garagen, Schlüssel, Kofferraum, Tank, Tankstellen und Abschlepphof. Aufbau und Entscheidungen: `PLAN.md`.

## Einrichten

In der `server.cfg` nach `rp_inventory` (ab Version 1.2.0): `ensure rp_vehicles`. Braucht OneSync. Die Tabelle `vehicles` legt das Skript selbst an.
Preise, Zeiten und Orte: `shared/config.lua`. Modelle: `shared/catalog.lua`.

## Regeln

- Jedes Fahrzeug ist eine Zeile in `vehicles` und existiert höchstens einmal in der Welt. Nur `Vehicles.spawn` stellt es hin. Fahrzeuge nie mit eigenem Code nachbauen.
- `state`: `garage`, `world` (steht irgendwo, auch nach einem Neustart) oder `impound` (Abschlepphof).
- Nach 120 Minuten, in denen niemand darin sitzt, geht es zum Abschlepphof, zerstört nach 5 Minuten. Zeit, in der der Server aus ist, zählt nicht. Der Besitzer kann es nach 10 Minuten Stillstand selbst holen lassen.
- Ein- und Ausparken darf nur der Besitzer, in jeder Garage. Fahren und Abschließen darf, wer einen passenden Schlüssel bei sich hat.
- Schäden werden nur schlimmer, bis ein Skript `Repair` aufruft. Repariert wird in der Werkstatt (`rp_mechanic`). Die Garage macht das Fahrzeug nur notdürftig fahrbereit (Motor mindestens 30 %, Abschlepphof 50 %).
- Tasten (änderbar): `U` Schloss, `E` Garage, Einparken und Tanken, `K` Kofferraum.

Admin: `/auto <SpielerID> <Modell>` (Recht `command.auto`), `/autoweg <Kennzeichen>` löscht samt Kofferraum. `/auto` ohne Angaben zeigt alle Modelle.

## Server: `exports.rp_vehicles:<Name>(...)`

Fehler kommen als `false, 'fehlercode'`. * wartet auf die Datenbank. `id` ist die Nummer aus der Tabelle, nicht die Netz-ID.

| Funktion | Ergebnis |
|---|---|
| `GetCatalog()` | alle Modelle: `{label, class, type, tank, trunk={slots,weight}}` |
| `CreateVehicle(charakterId, modell, {plate, props, noKey})` * | id. Steht in der Garage, der Besitzer bekommt den Schlüssel, wenn er da ist |
| `GetVehicle(id)`, `GetVehicleByPlate(kennzeichen)`, `GetVehicleByEntity(entity)` | `{id, characterId, model, label, class, plate, state, locked, fuel, position, condition, props, entity}` |
| `FindVehicles(text, anzahl)` | zugelassene Fahrzeuge nach Kennzeichen oder Modell, neueste zuerst, ohne Dienstwagen (für die Polizei) |
| `GetVehicles(charakterId)` | Liste davon |
| `HasKey(id, src)`, `GiveKey(id, src)`, `ChangeLock(id)` | Schlüssel; nach `ChangeLock` passen alte nicht mehr |
| `SetLocked(id, true/false)`, `SetFuel(id, 0-100)`, `Repair(id)` | true |
| `SetProperties(id, props)` | Tuning, nur angegebene Werte ändern sich |
| `Impound(id, grund, gebühr)` | schickt es zum Abschlepphof, z. B. Polizei. Der Grund steht dort im Menü |
| `Release(id, {pos, spots}, vorschläge)` * | stellt es aus der Garage auf einen freien Platz, Ergebnis: Position `{x,y,z,h}`. Sonst bleibt es in der Garage (`blocked, not_here, busy, spawn_failed`) |
| `Transfer(id, charakterId)` * | neuer Besitzer, Schloss wird getauscht, danach `GiveKey` |
| `DeleteVehicle(id)` * | löscht es samt Kofferraum |

`props`: `color1, color2, pearl, wheelColor, interiorColor, dashColor, rgb1, rgb2, neon, tyreSmoke ({r,g,b} oder false), windowTint, plateStyle, livery, wheelType, customTyres, xenonColor, mods ({{art, stufe}, ...}), toggles ({18 = Turbo, 20 = Reifenrauch, 22 = Xenon})`. Seit 1.5.0 gilt: Was nicht in `mods`, `toggles`, `neon` und `rgb1/2` steht, ist Serie. `SetProperties(id, {})` stellt den gespeicherten Stand am Auto wieder her.

Client: `exports.rp_vehicles:ApplyProperties(entity, props)` zeigt `props` nur am Auto an (Vorschau in rp_mechanic), gespeichert wird nichts.

Kauf und Verkauf erledigt `rp_dealer`.

### Dienstfahrzeuge (ab 1.2.0)

Für Jobs, Polizei, Medic. Sie gehören einer Firma, stehen nicht in der Datenbank und verschwinden, wenn das anlegende Skript stoppt. Schloss (`U`), Tank und Schäden laufen wie sonst. Statt eines Schlüssels gilt eine Liste von Charakteren. Einparken geht nicht.

| Funktion | Ergebnis |
|---|---|
| `SetPrivateGarage(id, {label, pos, reach}, {charakterId, ...})` | Garage am Haus: Nur diese Charaktere nutzen sie, eingeparkt wird im Umkreis von `reach` Metern (höchstens 30), ausgeparkt auf der Straße daneben. `false` statt des Orts entfernt sie. Geht beim Neustart verloren, also neu anmelden. Das Menü öffnet auf dem Client `exports.rp_vehicles:OpenGarage(id)` (ab 1.6.0) |
| `CreateServiceVehicle(modell, {owner, label, plate, access={charakterId, ...}, props, tank, trunk={slots,weight}, type, idleMinutes}, {pos, spots}, vorschläge)` * | id (negativ). `owner` ist ein freier Name, z. B. der Beruf. Fehler wie bei `Release`. Der Kofferraum wird mit dem Fahrzeug gelöscht |
| `SetServiceAccess(id, {charakterId, ...})` | wer fahren und aufschließen darf |

Auflieger (ab 1.3.0): `type = 'trailer'`, ohne `access`. Sie gelten als benutzt, solange sie gezogen werden. Im State Bag `rpVehicle` steht dann `trailer = true`.

`GetVehicle`, `GetVehicleByEntity`, `Repair`, `SetFuel`, `SetLocked`, `SetProperties`, `HasKey`, `GiveKey` (fügt zur Liste hinzu) und `DeleteVehicle` gehen auch hier. `GetVehicle` liefert dann `service` (der `owner`).
Server-Event `rp_vehicles:server:serviceLost` (id, grund, owner): zerstört (`wreck`), verschwunden (`lost`) oder zu lange herrenlos (`parked`), das Fahrzeug ist schon weg.

### Tankstellen (ab 1.3.0)

`SetStationDiscount(nummer, prozent, minuten)`: Tanken ist dort eine Weile billiger, z. B. nach einer Lieferung des Truckers. Nummer: Reihenfolge in `Config.Stations`, neue Tankstellen deshalb nur hinten anfügen. `prozent = 0` beendet es.

Server-Events: `rp_vehicles:server:created` (id, charakterId), `rp_vehicles:server:stateChanged` (id, state), `rp_vehicles:server:deleted` (id).

State Bags zum Lesen: `rpVehicle {id, plate, label, trunk}`, `rpLocked`, `rpDriver`, `fuel`. Nie darauf vertrauen, der Server prüft über die Exports.

Fehlercodes: `not_ready, not_found, invalid, unknown_model, invalid_plate, plate_taken, character_not_found, already_impounded, busy, database_error`, bei Schlüsseln auch die von `rp_inventory`.

Noch nicht enthalten: Boote, Fluggeräte.
Tests: `tests/rp_vehicles`.
