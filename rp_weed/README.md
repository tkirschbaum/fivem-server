# rp_weed 1.0.1

Hanf anbauen, ohne Fraktion und ohne Labor. Entscheidungen von Tobias, 02.01.2027: überall pflanzen, keine Grenze je Person, Gangs brauchen dieselben Zutaten.

## Einrichten
`ensure rp_weed` nach `rp_inventory`, am besten nach `rp_gangs`. Braucht `rp_inventory` ab 1.20.0. Die Tabelle `weed_pots` legt das Skript selbst an. Zeiten und Mengen: `shared/config.lua`. Tasten (änderbar): `E` Handgriff, `X` abbrechen.

## Ablauf
1. **Einkaufen:** Blumentopf, Erde, Gießkanne und Tütchen im Baumarkt, Hanfsamen beim Schwarzhändler (`rp_gangs`).
2. **Aufstellen:** Topf im Inventar benutzen, auf den Boden zielen, E. Geht draußen überall, in Wohnungen und im Weed-Labor. Abstand 60 cm.
3. **Einpflanzen:** E am leeren Topf, kostet 1 Erde und 1 Samen.
4. **Gießen:** E, zweimal bis zur Ernte. Die Kanne füllt man, indem man sie im Inventar benutzt: in Gebäuden und im Wasser ganz, sonst mit einer Flasche Wasser für 5 Pflanzen.
5. **Ernten:** nach 2 Stunden mit Wasser, im Weed-Labor nach 45 Minuten. 4 Blüten, der Topf bleibt stehen.
6. **Abpacken:** Blüten im Inventar benutzen, 2 Blüten und 1 Tütchen werden 1 Weed. Verkauft wird es beim Drogenabnehmer.

## Regeln
- Pflanzen wachsen auch, wenn niemand da ist oder der Server neu startet. Ohne Wasser stehen sie still: je 6 Stunden eine Blüte weniger, nach 24 Stunden am Stück vertrocknet.
- Reife Pflanzen warten 3 Tage. Draußen verschwinden leere Töpfe und Vertrocknetes nach 3 weiteren Tagen, drinnen nicht.
- Jeder kann jede Pflanze gießen, ernten und herausreißen und leere Töpfe mitnehmen. Das Rad (Alt) hat dafür vor einem Topf die Kategorie „Pflanze“.
- Polizei im Dienst kann dort beschlagnahmen: Topf und Pflanze sind weg.
- Wird ein Weed-Labor abgerissen, sind die Töpfe darin weg. Erobert jemand das Gebiet, gehören sie ihm mit.

## Für andere Skripte
`exports.rp_weed:CountPlants(dimension)` (Server): `{ pots, growing, thirsty, ripe, dead }`. Das Skript hört auf `rp_gangs:server:labRemoved` (dimension).

## Aufbau
`shared/plant.lua` rechnet aus, was nach einer Zeit aus einem Topf geworden ist. In der Datenbank steht nur der Stand der letzten Änderung. Server und Client rechnen damit gleich, deshalb läuft nirgends eine Schleife über alle Pflanzen. `server/pots.lua` teilt die Karte in Felder von 60 Metern, jeder Client kennt nur die Töpfe in seiner Nähe. `server/care.lua` prüft und erledigt jeden Handgriff.

Der Client meldet nur, wohin ein Topf soll und ob er im Wasser steht. Alles andere prüft der Server. Meldungen zu den Fehlercodes stehen in `client/main.lua`.
