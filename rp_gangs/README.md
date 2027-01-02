# rp_gangs 1.1.0

Fraktionen mit Mitgliedern, Rängen, Lager samt Lagerbuch, aufbrechbaren Spinden und einer Handy-App. Gebiete (Stufe 2) und Labore (Stufe 3) kommen dazu, ihre Seiten im Kontrollzentrum sind noch leer.

Braucht rp_core, rp_ui, rp_characters, rp_inventory ab 1.16.0, rp_wheel, rp_phone. In der server.cfg steht `ensure rp_gangs` nach `ensure rp_wheel`. Die Tabellen `factions`, `faction_ranks`, `faction_members`, `faction_places`, `faction_lockers`, `faction_log`, `faction_aliases` und `faction_chat` legt das Skript selbst an. Zahlen, Rechte, Farben und Startränge stehen in `shared/config.lua`.

Ersetzt das frühere rp_gangs 0.1.0. Dessen Tabellen `gang_*` werden nicht mehr benutzt und nicht angefasst.

## Im Spiel
- **Verwaltung:** `/fraktionen` (Recht `command.fraktionen`) oder im Rad (Alt) unter „Fraktion“, auf einem Tablet. Nur für Admins. Fraktion anlegen, Chef per Spieler-ID bestimmen, an die Stelle gehen und Lager, Cheftisch, Spinde und Kontrollzentrum festlegen.
- **Aufnehmen:** Rad (Alt), Kategorie „Fraktion“, für die Person neben dir. Sie muss zustimmen.
- **App „Crew“ im Handy:** haben nur Mitglieder. Wer ist gerade da, Nachricht vom Chef und ein Gruppenchat unter Decknamen. Den Decknamen kann jeder ändern. Wer wirklich geschrieben hat, steht nur in der Datenbank (`faction_chat.character_id`) und geht nie an die Spieler. Hinweise aufs Handy nennen den Inhalt nicht.
- **Lager:** nur mit Recht. Wer das Recht fürs Geld nicht hat, kann Geld nur hineinlegen, auch keine Tasche mit Geld herausnehmen. Jede Bewegung steht im Lagerbuch (Finanzen), 30 Tage lang.
- **Cheftisch:** Überblick, Mitglieder, Finanzen, Einstellungen. Jedes Mitglied darf ihn öffnen und sieht, was sein Rang erlaubt. Man bestimmt nur über Ränge unter dem eigenen. Gibt der Chef seinen Rang ab, rutscht er eins herunter.
- **Spinde:** Jedes Mitglied hat einen. Jeder Spieler kann fremde mit einem Dietrich (Baumarkt) aufbrechen, auch wenn der Besitzer nicht da ist. Das steht in keinem Protokoll. Das Schloss bleibt kaputt, bis der Besitzer für 150 $ ein neues einbaut. Wer die Fraktion verlässt, kommt weiter an seinen Spind.
- **Kontrollzentrum:** Karte mit Territorien, Labore.
- Nur Mitglieder sehen ihre Orte am Boden und das Versteck auf der Karte. Fremde bekommen den Hinweis erst direkt vor den Spinden.

## Für andere Skripte (Server)
- `GetFaction(src)`: `{ id, name, color, rank, boss }` oder false
- Lager: `fraktion:<id>:lager`, Spind: `fraktion:<id>:spind:<charakterId>` in rp_inventory

Aufbau: `server/factions.lua` hält alle Fraktionen im Speicher und ist die einzige Stelle, die Mitglieder und Ränge ändert. `Do.read` und `Do.change` (`server/base.lua`) melden Anfragen an; Änderungen laufen nacheinander. Eine neue Seite ist ein Eintrag in `PAGES` und `CONTENT` (`web/pages.js`), ein neues Recht ein Eintrag in `Config.Rights`.

Grenze: Ob das Knacken geklappt hat, meldet der Client. Der Server prüft Ort, Zeit und Dietrich.

Fehlercodes mit Text: `web/app.js` (`MESSAGES`).
