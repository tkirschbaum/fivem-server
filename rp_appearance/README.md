# rp_appearance

Gesicht, Haare und Kleidung je Charakter: Editor, Speicherung und Anzeige in Auswahl und Spiel.

## Einrichten

In der `server.cfg` nach `rp_core` und `rp_ui`, direkt vor `rp_characters`:

```
ensure rp_appearance
```

Die Tabelle `character_appearance` legt das Skript selbst an.

## Ablauf

- Hat ein Charakter noch kein Aussehen, öffnet `rp_characters` vor dem Spawn den Editor. Abbrechen geht dabei nicht.
- `/aussehen [SpielerID]` öffnet ihn später noch einmal (Recht `command.aussehen`). Hier geht Abbrechen.
- Bei "divers" ist der Körper im Editor wählbar, sonst folgt er dem Geschlecht.

## Kleidung

`shared/outfits.lua` legt fest, welche Oberteile es gibt und welche Arme und Unterhemden dazu passen. Arme stellt das Skript selbst ein, Unterhemden bietet es nur passend an. Oberteile ohne gesicherte Kombination fehlen absichtlich. Eigene Kleidungspakete dort eintragen.

## Server: `exports.rp_appearance:<Name>(...)`

Fehler kommen als `false, 'fehlercode'`. Funktionen mit * warten auf die Datenbank.

| Funktion | Zweck |
|---|---|
| `OpenEditor(src, bereiche)` | Öffnet den Editor. Ohne `bereiche` alle, sonst z. B. `{'clothes'}` für einen Kleidungsladen, `{'hair'}` für einen Friseur. Nur diese Bereiche werden gespeichert. |
| `GetAppearance(src)` * | Aussehen des geladenen Charakters |
| `SetAppearance(src, aussehen, bereiche)` * | Setzt die genannten Bereiche vollständig und zeigt sie sofort an. Fehlende Werte darin werden auf Standard gesetzt, daher von `GetAppearance` ausgehen. |

Bereiche: `parents` (mit Körper), `face`, `skin`, `hair` (mit Bart und Augenbrauen), `clothes`.
Aufbau des Aussehens und Namen der Kleidungsteile: `shared/look.lua`.
Fehlercodes: `no_character, no_appearance, invalid_sections, invalid_data, dead, in_vehicle, database_error`

Server-Event `rp_appearance:server:saved` (src, characterId, aussehen). 

## Laden mit Preisen (ab 1.2.0)

`OpenEditor(src, {'clothes'}, { id, callback, label, note, thanks, prices, cash, cards, contactless })` zeigt Posten, Summe und Kasse. Ohne Bezahlen wird nichts gespeichert.
Beim Bezahlen ruft der Editor den Callback `callback` mit `(id, aussehen, zahlung, summe)` auf. Dessen Server holt mit `GetDraft(src, id, aussehen)` das gespeicherte und das geprüfte gewünschte Aussehen, rechnet den Preis selbst nach, speichert mit `SetAppearance` bzw. `rp_inventory:ChangeClothes` und antwortet mit `true, neues Aussehen`. Vorbild: `rp_shops/server/studio.lua`.

## Client (für `rp_characters`)

`Prepare()`, `IsLoading()`, `HasAppearance(id)` (nil = nicht geladen), `GetBody(id)`, `Open({id, gender, sections, hour, fadeOut})`, `IsOpen()`
