# rp_hud

Anzeige im Spiel. Unten in der Mitte: Leben, Rüstung, Hunger und Durst. Unten rechts: Straße und Sprachreichweite, im Fahrzeug darüber Geschwindigkeit, Tempolimit und Tank. Geld zeigt das HUD absichtlich nicht: Bargeld steht im Portemonnaie, der Kontostand nur bei der Bank.

## Einrichten

In der `server.cfg` nach `rp_core`, `rp_ui` und `rp_characters`:

```
ensure rp_hud
```

Einstellungen: `config.lua`.

## Tempolimit

Straßenname mit "Fwy": Autobahn (130, in Los Santos 100). "Hwy": Landstraße (100). Los Santos und die Orte aus `Config.Towns`: 50. Umland sonst 100, Feldwege 50. Einzelne Straßen lassen sich in `Config.StreetLimits` festlegen. Boote, Fluggeräte und Züge haben kein Limit.

## Wann es zu sehen ist

Ab `rp_characters:client:spawned`. Ausgeblendet bei abgemeldetem Charakter, Pausenmenü, schwarzem Bild und sobald ein Skript eine eigene Kamera zeigt (Charakterauswahl, Aussehen-Editor, Zwischenszenen). `/hud` blendet es samt Karte aus und wieder ein.

Die Anzeigen von GTA für Leben, Rüstung, Geld, Fahrzeug-, Gebiets- und Straßennamen sind ausgeblendet.

## Für andere Skripte

Eine Anzeige ohne Wert bleibt unsichtbar. Alle Werte gehen von 0 bis 100 (100 = voll), ab 20 werden sie rot.

| Anzeige | So erscheint sie |
|---|---|
| Hunger, Durst | Server: `Core.SetMetadata(src, 'hunger', 80)` und `'thirst'` (100 = satt). Entfernen mit `nil`. |
| Tank | Server: `Entity(fahrzeug).state:set('fuel', 65, true)` |
| Sprachreichweite | kommt von `rp_voice`, das Mikrofon wird grün, solange man spricht |
| Leben, Rüstung | folgen der Spielfigur; Rüstung nur über 0 |

Client: `exports.rp_hud:SetHidden(true)` blendet HUD und Karte aus, `false` wieder ein. Gilt je Skript und endet, wenn das Skript stoppt.
`exports.rp_hud:SetCornerHidden(true/false)` meldet die Ecke unten rechts als belegt (nutzt das Handy). Das Feld mit Tacho und Straße rückt solange links daneben. Gilt ebenfalls je Skript.
