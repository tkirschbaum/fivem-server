# rp_inventory

Inventar mit Hosentaschen, Portemonnaie, Rucksack oder Dufflebag, Waffengurt, Kleidung und Waffen als Items. Dazu Hunger und Durst.

## Einrichten

In der `server.cfg` nach `rp_core`, `rp_ui`, `rp_appearance` und `rp_characters`:

```
ensure rp_inventory
```

Die Tabelle `inventories` legt das Skript selbst an. Einstellungen: `shared/config.lua`. Items: `shared/items.lua`. Zu jedem Item gehört ein Bild `web/items/<name>.webp` (durchsichtiger Hintergrund, bis 320 Pixel).

## Regeln

- **Hosentaschen:** nur kleine Dinge, Getränke und eine Handfeuerwaffe. **Rucksack:** auch Größeres. **Dufflebag:** auch Langwaffen. **In den Händen** (`size = 'hands'`, z. B. Pakete): eines, belegt einen Platz in den Hosentaschen und passt in keine Tasche. Man trägt nur eine Tasche. Abgelegt behält sie ihren Inhalt.
- **Kübel:** liegt in den Händen und hat ein eigenes Fach mit 10 Plätzen für Items mit `bucket` (Kohle, Erze, Edelsteine). Neue kommen zuerst dorthin, dann in die Tasche.
- **Umpacken:** Liegt eine Tasche oder ein Gurt am Boden oder im Lager, zeigt das Menü den Inhalt (Fach `inner`). Man kann ihn einzeln ziehen oder mit einem Knopf ganz in die getragene Tasche packen und umgekehrt. Aufheben tauscht mit der getragenen Tasche. Liegen mehrere da, wählt man eine und klickt `Inhalt zeigen`.
- **Schlüsselbund:** eigenes Fach mit 10 Plätzen für Items mit `key`. Ist er voll, kommt von selbst eine Reihe dazu. Das Menü zeigt davon nur die belegten Reihen und mindestens einen freien Platz. Belegt keine Hosentasche und bleibt beim Tod erhalten. Schlüssel zeigen `meta.plate` und `meta.model`.
- **Bargeld:** Im Portemonnaie liegt genau das Konto `cash` aus `rp_core`. Herausgenommenes Geld ist das Item `cash`. Beim Bezahlen zählt es trotzdem mit, egal ob in Rucksack, Dufflebag oder Hosentasche: `Core.GetMoney` liefert die Summe, `Core.RemoveMoney` nimmt erst das Portemonnaie, dann die Taschen. Geld am Boden oder im Kofferraum zählt nicht.
- **Kleidung:** Was im Inventar angezogen ist, gilt. `rp_appearance` zeigt und speichert es. Speichert der Editor neue Kleidung, ersetzt sie die angezogenen Items; die alten verschwinden. Ein Kleidungsladen muss selbst entscheiden, ob er sie vorher zurückgibt.
- **Tod:** Im Krankenhaus bleiben Items mit `personal`, das Portemonnaie samt Inhalt und die Kleidung. Der Rest liegt am Ort des Todes. Abschalten: `Config.LoseItemsOnDeath`.
- **Am Boden** Liegendes verschwindet 30 Minuten nach der letzten Änderung und bei einem Neustart.

Tasten (in den FiveM-Einstellungen änderbar): `TAB` Inventar, `1` bis `6` Schnellzugriff, `R` Nachladen, `X` Benutzen abbrechen.
Im Menü: Doppelklick benutzt oder hebt auf, Umschalt + Klick legt ab oder in die offene Tasche und nimmt von dort heraus.

Admin: `/item <SpielerID> <Name> [Anzahl]` (Recht `command.item`). Ohne Angaben erscheinen alle Namen.

## Server: `exports.rp_inventory:<Name>(...)`

Fehler kommen als `false, 'fehlercode'`. * wartet auf die Datenbank.

| Funktion | Ergebnis |
|---|---|
| `GetItemDef(name)` | Eintrag aus `items.lua` oder false |
| `GetItemCount(src, name)` | Anzahl (bei `cash` nur loses Geld) |
| `GetItems(src, name)` | Liste `{id, name, count, meta}`, ohne `name` alles |
| `CanCarry(src, name, anzahl)` | true, wenn alles hineinpasst |
| `AddItem(src, name, anzahl, meta)` | true, alles oder nichts |
| `CanCarryItems(src, {{name, anzahl, meta}, ...})` | true, wenn alles zusammen hineinpasst, sonst `false, code, name` des Items, das nicht passt. Neue Taschen zählen gleich mit. |
| `AddItems(src, {{name, anzahl, meta}, ...})` | true und Liste `{name, count, meta}`, alles oder nichts, ohne Hinweis am Bildschirm |
| `RemoveItem(src, name, anzahl)` | true, alles oder nichts; Angezogenes zählt nicht |
| `RemoveItems(src, {{name, anzahl}, ...})` | true, alles oder nichts, ohne Hinweis am Bildschirm; Angezogenes zählt nicht |
| `RemoveItemById(src, id, count)` | true. Ohne `count` der ganze Stapel |
| `SetItemMeta(src, id, werte)` | ändert Merkmale eines Items |
| `OpenStash(src, id, {label, slots, maxWeight, coords, reach, deny})` * | öffnet ein dauerhaftes Lager (Kofferraum, Schrank) neben dem Inventar. Gewicht in Gramm. `deny = {'cash'}`: diese Items darf er nur hineinlegen. Ob der Spieler das darf, prüft das aufrufende Skript. |
| `GetStashContents(id)` * | `{ name = anzahl }`, auch in Taschen darin |
| `GetStashItems(id)` * | `{ { id, name, label, count, meta } }`, ohne den Inhalt von Taschen |
| `SetStashItemMeta(id, itemId, werte)` * | ändert Merkmale eines Items im Lager |
| `AddToStash(id, name, anzahl, plätze)` * | legt Items in ein Lager, auch wenn es niemand offen hat, alles oder nichts |
| `CloseInventory(src)` | true |
| `GetOpenStash(src)` | id des gerade offenen Lagers oder false |
| `ShowDocument(src, name)` | Ausweis, Führerschein oder Waffenschein allen direkt daneben zeigen. Fehler: `item_gone, not_usable, restrained, dead` |
| `SetRestrained(src, true/false)`, `IsRestrained(src)` | gefesselt: kein Inventar, kein Handy, keine Waffe. Endet beim Abmelden |
| `DeleteStash(id)` * | löscht ein Lager samt Inhalt |
| `CanChangeClothes(src, aussehen)` | true, wenn die getragene Kleidung beim Umziehen in die Tasche passt, sonst `false, code, name` |
| `ChangeClothes(src, aussehen)` * | zieht die Kleidung aus dem Aussehen an, die alten Teile kommen in die Tasche. Für Kleidungsläden, alles oder nichts. |
| `CreateDrop(coords, {{name, anzahl, meta}, ...})` | legt Items in die Welt. `coords.bucket` wählt die Dimension (ab 1.18.0). Abgelegtes sieht nur, wer in derselben Dimension ist |

Kauf: erst `CanCarry`, dann `Core.RemoveMoney`, dann `AddItem`; schlägt `AddItem` fehl, Geld zurückgeben.
Merkmale (`meta`): Waffen `serial`, `ammo`; Weste `armour`; Kleidung `body, style, texture`, Oberteil dazu `arms` und `undershirt`. Ausweis und Führerschein `name, birthdate, gender, number`. Bankkarte `card, account, name`, ausgestellt nur von `rp_bank`. Paket `tour, stop`, vergeben nur von `rp_jobs`. Handy `number, device`, vergeben nur von `rp_phone`. Waffenschein `name, birthdate, gender, number, character`, ausgestellt nur von `rp_shops`.

Server-Events: `rp_inventory:server:stashChanged` (src, id, `{ name = unterschied }`) nach jedem Hineinlegen oder Herausnehmen (src 0: `AddToStash`), `rp_inventory:server:loaded` (src), `rp_inventory:server:changed` (src), `rp_inventory:server:used` (src, name), `rp_inventory:server:use` (src, {id, name, meta}): Item mit `use.external` soll geöffnet werden, z. B. das Handy.

Fehlercodes stehen mit Text in `web/app.js` (`MESSAGES`), dazu `unknown_item, invalid_count, not_enough, needs_meta, database_error`.

## Client

- `TriggerEvent('rp_inventory:client:notice', { text = 'Aufgeschlossen.', error = false })`: Hinweis oben am Bildschirm, auch vom Server mit `TriggerClientEvent`
- `exports.rp_inventory:IsOpen()`, `Close()`
- `exports.rp_inventory:SetWeaponsBlocked(true/false)`: keine Waffen, z. B. in einer Safezone. Gilt je Skript.
- Bilder: `<script src="https://cfx-nui-rp_inventory/web/icons.js"></script>`, dann `ItemIcons.get('water')`.
