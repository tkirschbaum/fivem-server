# rp_minigames 1.0.0

Minispiele mit der Maus für Handgriffe: Erde aufschneiden, gießen, Paste streichen, Meth kochen und mehr. Nur Client, keine Tabellen, keine Items.

## Einrichten
`ensure rp_minigames` ist nicht nötig, solange ein Skript es als Abhängigkeit nennt (`rp_weed`, `rp_gangs`): FiveM startet es dann mit. Braucht `rp_ui`.

## Für andere Skripte (Client)

```lua
local result = exports.rp_minigames:Play({ title = 'Hanf einpflanzen', steps = { { game = 'soil_cut', text = 'Erdsack aufschneiden' }, { game = 'seedling' } } })
```

Wartet, bis das Spiel vorbei ist. Liefert `{ ok, failed, scores, count }`: `ok` alle Schritte geschafft, `failed` Nummer des verpatzten Schritts, `scores` 0 bis 1 je Schritt, `count` Treffer oder Stück. `false`: abgebrochen, gestorben, umgefallen, oder es ist schon ein Fenster offen.

**Der Server darf dem Ergebnis nicht trauen.** Er prüft vorher Ort und Zutaten, merkt sich den Beginn und verlangt danach eine Mindestzeit und eine mögliche Menge. Vorbilder: `rp_weed/server/care.lua`, `rp_gangs/server/drugs.lua`.

| Spiel | Was man tut | Angaben |
|---|---|---|
| `soil_cut`, `soil_fill`, `seedling` | Erdsack aufschneiden, Topf füllen, Setzling einsetzen | |
| `water` | Gießkanne neigen, im grünen Bereich bleiben | `big` große Pflanze |
| `harvest` | Blüten im richtigen Moment schneiden | `count` Blüten, liefert Treffer |
| `bag` | Blüten in Tütchen legen und zudrücken | `count` Tütchen, `per` Blüten je Tütchen |
| `pick` | Kokablätter abziehen | `count`, liefert heile Blätter |
| `stir`, `spread`, `press`, `wrap` | Rühren, streichen, pressen, einwickeln | |
| `cook` | Temperatur halten, Ventil öffnen | der Server rechnet, siehe unten |
| `crush`, `weigh` | Platte zerschlagen, Kristalle abwiegen | `count` bei `weigh` |

Bei `bag` und `weigh` kann man mit Esc aufhören und behält, was fertig ist.

`cook`: `exports.rp_minigames:State({ temp, from, to, danger, left, total, quality, valve, phase })` schickt den Zustand ins Spiel. Was der Spieler einstellt, kommt als lokales Event `rp_minigames:client:input` mit `{ level = 0 bis 10 }` oder `{ valve = true }`. Ende mit `exports.rp_minigames:Finish({ ok = true })`.

Außerdem: `IsPlaying()`, `Stop()`.

## Aufbau
`web/stage.js` Zeichenfläche, Ringe, Anzeigen, Teilchen, Töne. `web/weed.js`, `coke.js`, `meth.js` die Spiele. `web/app.js` Ablauf und Leben. Bilder in `web/img`, ausgeschnitten mit `tests/rp_minigames/bilder.py`. Alle Spiele im Browser durchspielen: `node tests/rp_minigames/spiele.js <Ordner mit den Skripten> <Zielordner> [spiel ...]`.
