# rp_injuries 1.1.1

Verletzungen nach Körperteil, ihre Folgen und die Behandlung. Zahlen, Schritte und Orte stehen in `shared/config.lua`.

Braucht rp_core, rp_ui, rp_characters, rp_inventory 1.14.0, rp_jobs, rp_wheel. In der server.cfg steht `ensure rp_injuries` nach `ensure rp_wheel` und vor `ensure rp_emergency`. Die Tabelle `injuries` legt das Skript selbst an. rp_emergency läuft auch ohne dieses Skript.

## Im Spiel
| Verletzung | Woher | Folge | Behandlung |
|---|---|---|---|
| Schusswunde | Schüsse | blutet stark, dazu Folgen nach Körperteil | Verband, Pinzette, Nahtset |
| Schnittwunde | Messer und Klingen | blutet, dazu Folgen nach Körperteil | Verband, Nahtset |
| Knochenbruch | Sturz, Auto, harte Schläge | schwere Folgen nach Körperteil | Schiene, danach 10 Minuten |
| Gehirnerschütterung | harter Treffer am Kopf, tiefer Sturz | schwere Folgen am Kopf | Schmerztablette, danach 3 Minuten, sonst 20 Minuten |
| Verbrennung | Feuer, Explosion | leichte Folgen | Brandsalbe |
| Prellung | leichte Schläge und Stöße | leichte Folgen | Schmerztablette oder 3 Minuten warten |

| Körperteil | Leicht | Schwer |
|---|---|---|
| Bein | humpeln, kein Rennen | dazu langsamer, kein Springen, man knickt manchmal weg |
| Oberkörper | etwas langsamer, kein Rennen | ebenso, öfter Schmerzen |
| Arm | Zielen zittert | Zielen zittert stark |
| Kopf | leichter Schwindel | starker Schwindel, Bild wird kurz unscharf |

- Jede Verletzung meldet sich sofort mit Text und rotem Bild, dann kommen Schmerzen in Wellen. Am rechten Rand zeigt eine kleine Figur, was verletzt ist (rot: blutet, gelb: verletzt).
- Rad (Alt), Kategorie „Gesundheit“: eigene Verletzungen ansehen, Person untersuchen. Verband und Tablette kann jeder geben, den Rest nur der Rettungsdienst im Dienst, und nicht bei sich selbst.
- Wer blutet, verliert Leben, bis ein Verband drauf ist. Bewusstlose muss man erst verbinden, dann wiederbeleben.
- Behandeln ist Geschicklichkeit (`web/games.js`): Verband wickeln, Kugel mit der Pinzette herausziehen, Wunde nähen, Knochen richten und Gurte festziehen, Salbe verteilen, Herzdruckmassage im Takt. Jeder Fehler kostet den Patienten etwas Leben (tödlich ist es nie), nach drei Fehlern ist es misslungen und das Material verbraucht. Esc bricht ab, ohne etwas zu verbrauchen.
- Schmerztablette aus dem Inventar: 5 Minuten keine Folgen, geheilt ist damit nichts.
- Ist kein Rettungsdienst im Dienst, behandelt die Aufnahme am Krankenhaus alles für 400 $ (E). Wer im Krankenhaus aufwacht, ist gesund.
- Heilen im txAdmin-Menü (eine Person oder alle) entfernt auch alle Verletzungen.
- Verletzungen bleiben beim Abmelden. Zeit zählt nur im Spiel.

## Für andere Skripte (Server)
- `GetInjuries(src)` Liste mit `kind`, `part`, `label`, `place`, `bleeding`, `need`
- `IsBleeding(src)`, `AddInjury(src, kind, part)`, `Heal(src)`
- Client: `Open(target)` öffnet die Untersuchung. `Check(kind, titel)` startet `'cpr'` oder `'bandage'`, wartet und liefert geschafft, abgebrochen. Der Server des anderen Skripts muss selbst prüfen, ob genug Zeit vergangen ist (Vorbild `rp_emergency/server/medic.lua`).

`kind`: gunshot, cut, fracture, burn, concussion, bruise. `part`: head, torso, arm_l, arm_r, leg_l, leg_r.

Fehlercodes: `nobody_near`, `not_now`, `need_medic`, `already_done`, `in_vehicle`, `no_<item>`, `too_far`, `medic_there`, `healthy`, `insufficient_funds`, `busy`, `slipped` (misslungen), `too_slow`.

Grenze: Der Client meldet seine eigenen Treffer. Ein Betrüger könnte sich so Verletzungen ersparen, anderen aber keine zufügen. Auch das Ergebnis der Geschicklichkeit meldet der Client, der Server prüft nur Zeit, Abstand, Material und Beruf.
