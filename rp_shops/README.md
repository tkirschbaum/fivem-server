# rp_shops

Supermarkt, Apotheke, Baumarkt, Waffenladen, Kleidungsläden und Friseure. Entscheidungen von Tobias, 31.12.2026.

## Einrichten

In der `server.cfg` nach `rp_core` (ab 1.2.0), `rp_appearance` (ab 1.2.0), `rp_inventory` (ab 1.10.0) und `rp_bank` (ab 1.1.0): `ensure rp_shops`. Die Tabelle `shop_orders` legt das Skript selbst an.
Läden, Waren, Preise: `shared/config.lua`. Taste (änderbar): `E`.

## Regeln

- **Kleidung und Friseur:** Anprobe im Editor von `rp_appearance`, kostenlos. Bezahlt wird jedes geänderte Teil, Ausziehen ist kostenlos. Ein neues Unterhemd gehört zum Oberteil. Die alten Teile kommen ins Inventar; passen sie nicht, sagt der Laden das vor dem Bezahlen. Ohrschmuck, Uhr und Armband sind keine Items, das alte Stück ist weg. Preise: `prices` in `shared/config.lua`, Ablauf: `server/studio.lua`.
- **Bezahlen:** Bargeld aus dem Portemonnaie oder Bankkarte. Bis 100 $ ohne PIN (`rp_bank`, `Config.ContactlessLimit`). Mit fremder Karte zahlt deren Besitzer, auch wenn er offline ist.
- **Waffenschein:** Item `weapon_license`, gilt nur für die Person darauf und muss dabei sein. 2.500 $ im Waffenladen, später von der Polizei: dann in der Config die Zeile mit `sells = 'license'` löschen und `GiveWeaponLicense` benutzen.
- **Alles oder nichts:** Passt nicht alles ins Inventar, wird nichts gekauft und nichts bezahlt. Ein Rucksack aus demselben Einkauf zählt schon mit.
- **Abbruch:** Jeder Einkauf steht vor der Zahlung in `shop_orders`. Ist bezahlt, aber die Ware nicht übergeben, kommt das Geld von selbst zurück. Die Gründe `Einkauf #<Nummer>:` und `Erstattung Einkauf #<Nummer>` in `money_log` nicht ändern, daran hängt die Erstattung.
- Verkaufte Waffen stehen mit Seriennummer und Käufer in `shop_orders.items` (für die Polizei).

## Server: `exports.rp_shops:<Name>(...)`

| Funktion | Ergebnis |
|---|---|
| `GetShops()` | alle Läden `{id, type, label, x, y, z, h}` |
| `SetShopOpen(id, true/false)` | Laden schließen oder öffnen, z. B. nach einem Überfall. Gilt bis zum Neustart. |
| `SetDiscount(id, prozent, minuten)` | alle Waren außer dem Waffenschein sind eine Weile billiger, z. B. nach einer Lieferung des Truckers. Gilt höchstens bis zum Neustart |
| `HasWeaponLicense(src)` | true, wenn der eigene Schein dabei ist |
| `GiveWeaponLicense(src)` | stellt einen Schein kostenlos aus |
| `FindWeapons({text, characterId}, anzahl)` | im Laden verkaufte Waffen: `{serial, name, label, characterId, day}`, neueste zuerst. Wartet auf die Datenbank (für die Polizei) |

Server-Event `rp_shops:server:sold` (src, ladenId, betrag, items). items: Liste `{name, count, meta}`, Waffen mit `meta.serial`.

Kleidung und Friseur gehören nicht hierher, sie brauchen eine Anprobe (`rp_appearance`).
Tests: `tests/rp_shops`.
