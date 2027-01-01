# rp_characters

Charakterauswahl beim Verbinden, Erstellung, Löschen und Spawn. Ersetzt den Standard-Spawn von `basic-gamemode` und `spawnmanager`; beide dürfen gestartet bleiben.

## Einrichten

In der `server.cfg` nach `ensure rp_core`:

```
ensure rp_ui
ensure rp_characters
```

Einstellungen in `config.lua`: Ankunftsort neuer Charaktere, Ort der Auswahl, Krankenhäuser. Anzahl der Charaktere, Alter und Startgeld stehen in `rp_core/shared/config.lua`.

## Ablauf

1. Beim Verbinden öffnet sich die Auswahl. Jeder Spieler ist dabei in einer eigenen Welt (Routing Bucket) allein.
2. Ein neuer Charakter wird nach dem Erstellen sofort geladen. Hat ein Charakter noch kein Aussehen, öffnet sich zuerst der Editor aus `rp_appearance` (falls gestartet).
3. Nach "Spielen" (oder `/corechar <ID> select <CharID>`) spawnt der Charakter an seiner letzten Position, ein neuer am Ankunftsort.
4. `/corechar <ID> logout` führt zurück in die Auswahl.
5. Nach dem Tod geht es nach 10 Sekunden am nächsten Krankenhaus weiter. Läuft `rp_emergency`, bestimmt dieses Skript, wann.
6. Spieler können einander verletzen, mit Waffen und Fäusten.

## Für andere Skripte

- Server-Event `rp_characters:server:spawned` (src, charakter): Der Charakter steht in der Welt.
- Server-Event `rp_characters:server:respawned` (src, {x, y, z}): Der Charakter war tot und wacht gleich im Krankenhaus auf. Der Ort ist der des Todes.
- Client-Exports: `SetDeathHandled(true)` (ein Skript übernimmt den Tod, endet mit dem Skript), `Respawn()` (jetzt im Krankenhaus aufwachen, nur wenn tot), `Revive(leben)` (am Ort wiederbeleben, 101 bis 200, nur wenn tot).
- Client-Event `rp_characters:client:spawned` ({id, gender, position, isNew}): dasselbe auf dem Client. HUD und Inventar erst jetzt anzeigen.
- Client-Event `rp_characters:client:modelApplied` (ped, {id, gender, preview}): Die Figur hat gerade ihr Modell bekommen. Hier setzt `rp_appearance` Gesicht, Haare und Kleidung. `preview` ist in der Auswahl true, `id` fehlt beim Erstellen.
