# FiveM-Roleplay-Server: Anleitung für KI und Mitarbeitende

Lies diese Datei ganz, bevor du etwas baust. Danach die `README.md` jedes Skripts, das du benutzt: Dort stehen alle Funktionen, Events und Fehlercodes. Erfinde keine Funktionen, sieh im Code nach.

## Worum es geht

Ein deutschsprachiger Roleplay-Server auf der CFX-Basis, ohne ESX, QBCore oder ox_lib. Alle Skripte sind selbst geschrieben und aufeinander abgestimmt. Einzige fremde Abhängigkeit ist der Datenbanktreiber `oxmysql` (MariaDB). Das Repository enthält den Stand vom Server; die fremden Dateien `oxmysql`, die Automodelle aus `rp_cars` und das Gebäude aus `gnd_mechanics` fehlen hier absichtlich.

Antworte den Menschen hier auf Deutsch. Texte im Spiel, Kommentare und README sind deutsch, Namen im Code englisch.

## Zusammenarbeit

Zwei Leute bauen gleichzeitig, jeder mit seiner eigenen KI: Tobias mit Claude, sein Kollege mit Codex.

1. **Jeder baut eigene Skripte.** Nie gleichzeitig am selben Ordner arbeiten. Neue Funktion heißt meistens neues Skript `rp_<name>`.
2. **Erst absprechen, dann ändern:** `rp_core`, `rp_inventory` und `rp_ui` tragen alles andere. Änderungen daran nur nach Absprache zwischen beiden, möglichst klein, als eigener Pull Request. Dasselbe gilt für jedes Skript, das der andere gebaut hat oder gerade bearbeitet.
3. **Bestehendes bleibt heil:** Exports, Events, Tabellen und Item-Namen nicht umbenennen, nicht entfernen und ihre Bedeutung nicht ändern. Erweitern ist erlaubt. Fehlt dir eine Schnittstelle, beschreibe im Pull Request, was du brauchst, statt das fremde Skript umzubauen oder dessen Tabellen direkt zu lesen.
4. **Nie direkt auf `main`.** Vom aktuellen `main` einen Branch `<name>/<thema>` anlegen, Pull Request öffnen. Ein Pull Request enthält ein Thema.
5. **Claude prüft jeden Pull Request**, bevor etwas auf den Server kommt. Auf den Server spielt nur Tobias' Seite auf. Neustart und `server.cfg` liegen ebenfalls dort.

In den Pull Request gehört:
- was das Skript im Spiel tut und wie man es dort ausprobiert
- welche bestehenden Skripte geändert wurden und warum
- neue Tabellen, Items, Tasten, Befehle und die Stelle der `ensure`-Zeile
- was getestet wurde und was nur im Spiel zu prüfen ist (Koordinaten, Animationen). Nichts als getestet ausgeben, was es nicht ist.

**Nie ins Repository:** `server.cfg`, `datenbank.cfg`, andere `.cfg`, Passwörter, Lizenzschlüssel, Webhooks, IP-Adressen, Rechnernamen, E-Mail-Adressen, Datenbankauszüge. Auch keine fremden oder geleakten Skripte.

## Die Skripte

In Startreihenfolge, soweit sie voneinander abhängen. Maßgeblich sind die `dependencies` im `fxmanifest.lua`.

| Skript | Aufgabe | Für andere wichtig |
|---|---|---|
| `rp_core` | Spieler, Charaktere, Geld, Datenbankbasis | `Core.*`, Callbacks |
| `rp_ui` | Gemeinsames Design | `ui.css`, `ui.js` |
| `rp_appearance` | Gesicht, Haare, Kleidung | `OpenEditor`, `GetAppearance`, `SetAppearance` |
| `rp_characters` | Auswahl, Spawn, Respawn | Event `rp_characters:server:spawned`, `Revive`, `Respawn` |
| `rp_hud` | Leben, Hunger, Straße, Tempo, Tank | `SetHidden`, `SetCornerHidden` |
| `rp_inventory` | Items, Taschen, Waffen, Lager, Hunger und Durst | `AddItem`, `CanCarry`, `OpenStash`, Hinweise |
| `rp_cars` | Zusätzliche Automodelle | |
| `rp_vehicles` | Eigene Autos, Garagen, Schlüssel, Tank, Abschlepphof, Dienstfahrzeuge | `CreateVehicle`, `HasKey`, `CreateServiceVehicle`, `Impound` |
| `rp_dealer` | Autohaus | |
| `rp_bank` | Konten, Automaten, Karten | `PayByCard`, `GetCards`, `Transfer`, `RegisterCompanyAccount` |
| `rp_shops` | Läden, Waffenschein, Kleidung, Friseur | `SetShopOpen`, `HasWeaponLicense` |
| `rp_voice` | Sprachreichweite, Gespräche | `StartCall` |
| `rp_phone` | Handy, Nachrichten, Apps | `RegisterApp`, `RegisterService`, `Notify` |
| `rp_jobs` | Berufe, Ränge, Lohn, Firmenkasse, Chefbüro; Paketbote, Müll, Taxi, Trucker | `RegisterJob`, `HasRight`, `GetOnDuty` |
| `rp_wheel` | Das Rad (Alt) für alle Spieler: Person, Fahrzeug, Ich, Job | `Register` für eigene Kategorien, `SetBlocked` |
| `rp_injuries` | Verletzungen nach Körperteil und ihre Behandlung | `GetInjuries`, `IsBleeding`, `AddInjury`, `Heal` |
| `rp_emergency` | Polizei (Polizeicomputer, Strafzettel, Fahndung) und Medic (Medic-Computer, Patientenakten, Rechnungen) | `AddCall`, `IsCuffed`, `IsJailed` |
| `gnd_mechanics` | Gebäude der Werkstatt (fremdes Modell, `stream/` liegt nur auf dem Server) | |
| `rp_mechanic` | Werkstatt: Mechaniker als Beruf, Tuning und Reparatur; ohne Mechaniker im Dienst macht man es selbst | `GlobalState.rpMechanics` |
| `rp_gangs` | Fraktionen: Mitglieder, Ränge, Lager mit Lagerbuch, Spinde, Handy-App, Gebiete mit Angriffen, Labore, Schwarzhändler, Geldwäsche | `GetFaction` |
| `rp_housing` | Wohnungen mieten, Häuser kaufen: Innenraum, Lager, Kleiderschrank, Garage, Klingel, Einbruch, Alarmanlage, Durchsuchung | `FindHomes`, `GetHome` |
| `rp_minigames` | Minispiele mit der Maus für Handgriffe (Anbau, Kokain, Meth) | `Play` |
| `rp_weed` | Hanfanbau für alle: Töpfe überall aufstellen, gießen, ernten, abpacken; das Weed-Labor der Fraktionen ist nur eine Halle dafür | `CountPlants` |
| `rp_gathering` | Freie Arbeit ohne Anstellung (Steinbruch) | Vorbild für Holzfäller usw. |

Noch nicht gebaut: Tattoo-Studio (dafür muss `rp_appearance` erst Tattoos können), Safezone am Flughafen und an Krankenhäusern, Überfälle, Marktplatz-App mit Auktionen. Was davon wer baut, sprechen die beiden ab.

## Aufbau eines neuen Skripts

```
rp_beispiel/
  fxmanifest.lua
  README.md            Zweck, Einrichten, Regeln, Exports, Events, Fehlercodes
  shared/config.lua    alle Zahlen, Preise, Orte
  server/*.lua
  client/*.lua
  web/index.html, style.css, app.js
```

```lua
fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rp_beispiel'
description 'Ein Satz, was es tut'
version '1.0.0'

dependencies { '/onesync', 'oxmysql', 'rp_core', 'rp_ui', 'rp_inventory' } -- nur was du brauchst

shared_scripts { '@rp_core/import.lua', 'shared/config.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }

ui_page 'web/index.html'
files { 'web/index.html', 'web/style.css', 'web/app.js' }
```

- Jede neue Datei im Manifest eintragen. Version bei jeder Änderung erhöhen.
- Vorbilder: `rp_shops` (Laden mit Fenster), `rp_gathering` (freie Arbeit), `rp_emergency` (Beruf), `rp_characters/web` (Oberfläche).
- Kurz und lesbar schreiben, keine Vorratsfunktionen.

## Regeln für den Code

**Der Server entscheidet.** Der Client zeigt an und fragt. Der Server prüft jede Eingabe selbst: Typ, Menge, Abstand zum Ort, Besitz, Recht, Zeit. Preise, Beträge und Belohnungen nie vom Client übernehmen. State Bags vom Client nur lesen, nie darauf vertrauen.

**Fragen vom Client an den Server:**

```lua
-- Server
Core.RegisterCallback('rp_beispiel:buy', function(src, id) return true end)
-- Client
local ok, err = Core.Await('rp_beispiel:buy', 'water') -- false, 'timeout' nach 15 Sekunden
```

**Fehler** kommen immer als `false, 'fehlercode'`. Den Text dazu zeigt die Oberfläche auf Deutsch.

**Warten:** Funktionen, die in der README ein `*` haben, warten auf die Datenbank. Nach jedem Warten neu prüfen, ob Spieler, Charakter und Zustand noch stimmen. Doppelte Anfragen desselben Spielers sperren.

**Geld** nur über `Core`: ganze Zahlen über 0, Konten `cash` und `bank`, Grund ist Pflicht und verständlich (`'Kauf: Wasser'`). `GetMoney(src, 'cash')` enthält loses Geld aus den Taschen schon; nie mit `GetItemCount(src, 'cash')` addieren. Für Spieler, die nicht im Spiel sind: `AddMoneyTo`, `RemoveMoneyFrom`, `TransferBetween` mit Charakter-ID. Der Kontostand wird außerhalb von Bank und Handy nie angezeigt.

**Kauf** immer in dieser Reihenfolge, damit nie Geld oder Ware verloren geht:

```lua
local inv = exports.rp_inventory
local ok, err = inv:CanCarry(src, 'water', 1)
if not ok then return false, err end
ok, err = Core.RemoveMoney(src, 'cash', price, 'Kauf: Wasser')
if not ok then return false, err end
ok, err = inv:AddItem(src, 'water', 1)
if not ok then
    Core.AddMoney(src, 'cash', price, 'Rückgabe: Wasser')
    return false, err
end
return true
```

Kartenzahlung läuft über `rp_bank` (bis 100 $ ohne PIN), Vorbild ist `rp_shops/server/orders.lua`.

**Datenbank:** Eigene Tabellen legt das Skript beim Start selbst an (`CREATE TABLE IF NOT EXISTS`), Namen mit eigenem Vorsatz. Verweise gehen auf `characters.id` (`INT UNSIGNED`). Werte immer als Parameter übergeben, nie in SQL einsetzen. Charaktere werden nur als gelöscht markiert.

**Events:** `rp_<skript>:server:<name>` und `rp_<skript>:client:<name>`. Die Server-Events von `rp_core` mit `AddEventHandler` abonnieren, nie mit `RegisterNetEvent`, sonst kann ein Client sie auslösen. Anzeige und Spiellogik erst ab `rp_characters:client:spawned` bzw. `rp_characters:server:spawned` starten.

**Neustart einzelner Skripte:** Beim Stoppen Figuren, Objekte, Fahrzeuge, Markierungen, Kamera, Unschärfe und NUI-Fokus aufräumen. Anmeldungen bei anderen (`RegisterJob`, `RegisterApp`, `RegisterService`) wiederholen, wenn das andere Skript neu startet. Beim eigenen Start auch Spieler berücksichtigen, die schon im Spiel sind.

**Leistung:** Keine Schleife mit `Wait(0)`, solange der Spieler nicht in der Nähe ist. Weit weg 500 bis 1000 ms warten.

**Spielwelt:** NPC-Polizei, Passanten und fahrender Verkehr sind abgeschaltet. Nicht auf zufällige NPCs verlassen, sondern eigene Figuren erstellen.

**Hinweis am Bildschirm**, vom Client mit `TriggerEvent`, vom Server mit `TriggerClientEvent`:

```lua
TriggerClientEvent('rp_inventory:client:notice', src, { text = 'Aufgeschlossen.', error = false })
```

**Tasten** mit `RegisterKeyMapping`, damit Spieler sie ändern können. Belegt: `E` Aktion am Ort (viele Skripte, deshalb nur reagieren, wenn der Spieler bei dir steht und kein Fenster offen ist), `TAB` Inventar, `1` bis `6` Schnellzugriff, `R` Nachladen, `X` Abbrechen, `U` Fahrzeugschloss, `K` Kofferraum, `G` Notruf-Route, `F1` Handy, `F2` Sprachreichweite, `Alt` Rad (`rp_wheel`, neue Aktionen dort anmelden statt neue Tasten zu belegen). Keine neuen F-Tasten.

**Gefesselt, tot, im Gefängnis:** Vor Aktionen prüfen, ob der Spieler handeln darf: `exports.rp_inventory:IsRestrained(src)`, `exports.rp_emergency:IsJailed(src)`.

## Items

- So vieles wie möglich ist ein echtes Item, auch Bargeld, Schlüssel, Handy und Kleidung.
- Neue Items in `rp_inventory/shared/items.lua`, Felder wie bei den Nachbarn. Das ist eine Änderung an der Basis: nur ergänzen, im Pull Request nennen.
- Jedes Item braucht ein fotorealistisches Bild `rp_inventory/web/items/<name>.webp`, durchsichtiger Hintergrund, bis 320 Pixel. Keine Icons oder Zeichnungen. Fehlt das Bild noch, im Pull Request sagen.
- Hosentaschen fassen nur Kleinzeug, Größeres braucht Rucksack oder Dufflebag. Gewichte in Gramm.
- Lager, Schränke, Tresore: `OpenStash` mit dauerhafter id. Ob jemand es öffnen darf, prüft dein Skript.

## Oberfläche

Tobias' Vorgabe: simpel und übersichtlich, kein Schnickschnack, in allen Skripten gleich. Zuerst `rp_ui/README.md` lesen.

- Immer `rp_ui` verwenden: `ui.css` und `ui.js` einbinden, Farben nur über `var(--ui-...)`. Eigene `style.css` nur für die Anordnung. Keine fremden Bibliotheken, Schriften oder Internetadressen.
- Dunkles Anthrazit-Fenster mit Kopf, Inhalt, Fuß. Blau = ausgewählt, Grün = die eine bestätigende Aktion, Rot = löschen und Fehler. Größen in `rem`.
- Nie `color-scheme` setzen, sonst wird der Hintergrund im Spiel undurchsichtig.
- Knöpfe sagen, was passiert („Auto kaufen“, nicht „OK“). Per Du. Fehler stehen dort, wo sie entstehen.
- Mehrere Seiten: Der grüne Knopf führt weiter („Weiter: Haare“), erst die letzte Seite speichert und schließt. Menüs gehen nicht versehentlich zu. Esc schließt.
- Texte von Spielern mit `UI.el` oder `textContent` einsetzen, nie mit `innerHTML`.
- Kein Geld im HUD. Unten in der Mitte und unten rechts sitzt `rp_hud`, dort nichts darüberlegen. Ausrichtung vergrößert prüfen.

## Preise und Löhne

Maßstab sind die Autopreise (`rp_dealer/shared/prices.lua`). Alles Neue daran ausrichten.

| Was | Betrag |
|---|---|
| Startgeld | 5.500 $ (500 bar, 5.000 Bank) |
| Autos | Faggio 1.200 $, Asea 4.800 $, Sultan 26.000 $, Adder 600.000 $ |
| Lohn freie Jobs | etwa 2.000 $ je Stunde am Anfang, 3.500 $ mit höchstem Rang |
| Tuning | Motor 1.500 bis 8.000 $, Lack 500 $, mal Fahrzeugklasse (`rp_mechanic/shared/config.lua`) |
| Lohn Werkstatt | 1.600 bis 3.200 $ je Stunde, dazu 10 % Provision |
| Lohn Polizei und Medic | 2.400 bis 4.000 $ je Stunde |
| Kaution Firmenwagen | 250 $ |
| Abschleppen, Ersatzschlüssel, neues Schloss | 250 $, 100 $, 500 $ |
| Benzin | 2 $ je Liter |
| Waffenschein | 2.500 $ |
| Wohnung mieten | 400 bis 1.500 $ je Woche |
| Haus kaufen | 60.000 bis 1.200.000 $, Rückgabe 50 % |

Kleine Dinge des Alltags stehen in `rp_shops/shared/config.lua`. Bezahlt wird erledigte Arbeit, nicht Warten. Geldquellen brauchen eine Grenze auf dem Server (Zeit, Strecke, Menge).

## Beruf oder Firma bauen

Nicht selbst Ränge, Lohn oder Kasse programmieren: `exports.rp_jobs:RegisterJob` mit `kind = 'hired'`, dazu `office` für das Chefbüro und `service` für die Rufnummer. Beispiel in `rp_jobs/README.md`, vollständiges Vorbild `rp_emergency`. Dienstfahrzeuge über `exports.rp_vehicles:CreateServiceVehicle`. Rufnummern vergeben: 911 Polizei, 912 Rettungsdienst, 8294 Taxi, 4242 Werkstatt.

## Prüfen vor dem Pull Request

1. Syntax jeder Lua-Datei. Achtung: FiveM erlaubt `` `modellname` `` als Hash, normales Lua 5.4 nicht. Vor der Prüfung ersetzen, zum Beispiel: ``sed -E 's/`([^`]*)`/"\1"/g' datei.lua | luac5.4 -p -``. JavaScript mit `node --check`.
2. Alle Dateien im Manifest, alle benutzten Exports gibt es wirklich (im Code suchen).
3. Tests, wenn möglich: `tests/README.md`.
4. Durchdenken: Spieler trennt mitten in der Aktion die Verbindung, drückt doppelt, schickt erfundene Werte, stirbt, hat volle Taschen oder zu wenig Geld.
5. Keine geheimen Daten im Diff.
6. Koordinaten, Animationen und Modelle, die du nicht im Spiel gesehen hast, im Pull Request als ungeprüft nennen.
