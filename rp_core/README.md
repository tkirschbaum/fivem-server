# rp_core

Fundament des Servers: Spielerkonten, Charaktere, Bargeld und Bank.

## Regeln für alle weiteren Skripte

- Im `fxmanifest.lua`: `dependency 'rp_core'` und `shared_script '@rp_core/import.lua'`.
- Geld und Spielerdaten ändert nur der **Server**. Niemals einen Betrag vom Client übernehmen.
- Fehler kommen immer als `false, 'fehlercode'`, sonst kommt das Ergebnis.
- Funktionen mit * warten auf die Datenbank. Sie brauchen einen Thread, ein Event oder einen Callback.
- Eigene Tabellen verweisen auf `characters.id` (INT UNSIGNED).
- Charaktere werden nur als gelöscht markiert (`deleted_at`).

## Server: `Core.<Name>(...)`

| Funktion | Ergebnis |
|---|---|
| `IsReady()` | true, sobald die Datenbank bereit ist |
| `GetPlayer(src)` | `{source, userId, name, ready, characterId}` (characterId ist false ohne Charakter) |
| `GetCharacter(src)` | Kopie: `{id, source, firstname, lastname, name, birthdate, gender, money={cash,bank}, position={x,y,z,heading} oder nil, metadata}` |
| `GetActiveSources()` | Server-IDs mit geladenem Charakter |
| `GetSourceByCharacterId(id)` | Server-ID |
| `GetCharacters(src)` * | Liste `{id, firstname, lastname, birthdate, gender, cash, bank}` |
| `CreateCharacter(src, {firstname, lastname, birthdate='JJJJ-MM-TT', gender='male'/'female'/'diverse'})` * | Charakter-ID |
| `SelectCharacter(src, id)` * | true |
| `LogoutCharacter(src)` * | true |
| `DeleteCharacter(src, id)` * | true |
| `SetSpawned(src, true/false)` | Ab true wird die Position gespeichert. Nach dem Spawn aufrufen. |
| `SetPlace(src, {x, y, z, heading})`, `SetPlace(src)` | Innenraum, den es mehrfach gibt: Gespeichert wird der Ort davor. Ohne Ort endet es (ab 1.5.0) |
| `GetPlace(src)` | `{x, y, z}` auf der Karte, in so einem Innenraum der Ort davor. Für Notrufe und Standorte (ab 1.5.0) |
| `GetMoney(src, 'cash'/'bank')` | Betrag. Bei `cash` zählt auch loses Geld in Rucksack, Dufflebag und Hosentaschen mit; mit `true` als drittem Wert nur das Portemonnaie. Abbuchungen nehmen zuerst das Portemonnaie, dann die Taschen. |
| `AddMoney(src, konto, betrag, grund)` * | true |
| `RemoveMoney(src, konto, betrag, grund)` * | true |
| `TransferMoney(vonSrc, anSrc, konto, betrag, grund)` * | true, alles oder nichts |
| `MoveMoney(src, vonKonto, zuKonto, betrag, grund)` * | true, Einzahlen und Abheben |
| `TransferBetween(vonCharakterId, vonKonto, anCharakterId, anKonto, betrag, grund, grundEmpfaenger)` * | true, alles oder nichts. Klappt auch mit Charakteren, die gerade nicht im Spiel sind. Ohne `grundEmpfaenger` gilt `grund` für beide. |
| `AddMoneyTo(charakterId, konto, betrag, grund)` *, `RemoveMoneyFrom(...)` * | true. Wie `AddMoney` und `RemoveMoney`, aber per Charakter-ID und auch offline (ab 1.2.0) |
| `GetMetadata(src, key)` / `SetMetadata(src, key, wert)` | Kleine Werte wie Hunger; alle 5 Minuten und beim Abmelden gespeichert |

Beträge sind ganze Zahlen über 0. Der Grund ist Pflicht (höchstens 100 Bytes) und steht mit dem Skriptnamen in `money_log`.
Erst `RemoveMoney` prüfen, dann die Ware geben:

```lua
local ok, err = Core.RemoveMoney(src, 'cash', 50, 'Kauf: Wasser')
if not ok then return false, err end
```

Fehlercodes: `player_not_loaded, no_character, target_no_character, same_character, character_not_found, character_already_loaded, too_many_characters, invalid_data, invalid_firstname, invalid_lastname, invalid_birthdate, invalid_gender, invalid_account, invalid_amount, invalid_reason, invalid_key, invalid_value, insufficient_funds, balance_limit, database_error`

## Server-Events (`AddEventHandler`, nie `RegisterNetEvent`)

- `rp_core:server:ready` ()
- `rp_core:server:playerLoaded` (src): Konto geladen
- `rp_core:server:playerReady` (src): Client läuft, jetzt Charakterauswahl öffnen
- `rp_core:server:characterLoaded` (src, charakter)
- `rp_core:server:characterUnloaded` (src, characterId, grund: 'logout' oder 'dropped'): der Charakter ist hier schon nicht mehr abrufbar
- `rp_core:server:moneyChanged` (src, konto, stand, änderung, grund)
- `rp_core:server:metadataChanged` (src, key, wert)

## Client

- `Core.IsCharacterLoaded()`, `Core.GetCharacter()` (gleiche Form wie oben oder false)
- Events (`RegisterNetEvent`): `rp_core:client:characterLoaded` (charakter), `rp_core:client:characterUnloaded` (), `rp_core:client:moneyChanged` (konto, stand, änderung, grund), `rp_core:client:metadataChanged` (key, wert)

## Spielwelt (ab 1.4.0)

`Config.World` in `shared/config.lua` schaltet NPC-Polizei, Passanten, Verkehr und geparkte Autos einzeln ein oder aus. Von Skripten erstellte Figuren und Fahrzeuge bleiben.

## Fragen vom Client an den Server

```lua
-- Server
Core.RegisterCallback('rp_shop:buy', function(src, itemName) return true end)
-- Client
local ok, err = Core.Await('rp_shop:buy', 'water') -- false, 'timeout' nach 15 Sekunden
```

Der Server muss alle Werte vom Client selbst prüfen.

## Admin-Befehle (Konsole ohne /, im Chat mit /)

- `corestatus`
- `corechar <SpielerID> list | create <Vorname> <Nachname> <JJJJ-MM-TT> <male/female/diverse> | select <CharID> | logout`
- `coremoney <SpielerID> <add/remove> <cash/bank> <Betrag>`

Ein Neustart nur von `rp_core` meldet alle Charaktere ab. Einstellungen: `shared/config.lua`.
