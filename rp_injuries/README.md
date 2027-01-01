# rp_injuries 1.0.0

Verletzungen nach Körperteil, ihre Folgen und die Behandlung. Zahlen, Schritte und Orte stehen in `shared/config.lua`.

Braucht rp_core, rp_ui, rp_characters, rp_inventory 1.14.0, rp_jobs, rp_wheel. In der server.cfg steht `ensure rp_injuries` nach `ensure rp_wheel` und vor `ensure rp_emergency`. Die Tabelle `injuries` legt das Skript selbst an. rp_emergency läuft auch ohne dieses Skript.

## Im Spiel
| Verletzung | Woher | Folge | Behandlung |
|---|---|---|---|
| Schusswunde | Schüsse | blutet stark, Bein: humpeln, Arm: zittert beim Zielen | Verband, Pinzette, Nahtset |
| Schnittwunde | Messer und Klingen | blutet, sonst wie oben | Verband, Nahtset |
| Knochenbruch | Sturz, Auto, harte Schläge | humpeln oder zittern | Schiene, danach 10 Minuten |
| Gehirnerschütterung | harter Treffer am Kopf, tiefer Sturz | schwindlig | Schmerztablette, danach 3 Minuten, sonst 20 Minuten |
| Verbrennung | Feuer, Explosion | keine | Brandsalbe |
| Prellung | leichte Schläge und Stöße | keine | Schmerztablette oder 5 Minuten warten |

- Rad (Alt), Kategorie „Gesundheit“: eigene Verletzungen ansehen, Person untersuchen. Verband und Tablette kann jeder geben, den Rest nur der Rettungsdienst im Dienst, und nicht bei sich selbst.
- Wer blutet, verliert Leben, bis ein Verband drauf ist. Bewusstlose muss man erst verbinden, dann wiederbeleben.
- Schmerztablette aus dem Inventar: 5 Minuten keine Folgen, geheilt ist damit nichts.
- Ist kein Rettungsdienst im Dienst, behandelt die Aufnahme am Krankenhaus alles für 400 $ (E). Wer im Krankenhaus aufwacht, ist gesund.
- Verletzungen bleiben beim Abmelden. Zeit zählt nur im Spiel.

## Für andere Skripte (Server)
- `GetInjuries(src)` Liste mit `kind`, `part`, `label`, `place`, `bleeding`, `need`
- `IsBleeding(src)`, `AddInjury(src, kind, part)`, `Heal(src)`
- Client: `Open(target)` öffnet die Untersuchung.

`kind`: gunshot, cut, fracture, burn, concussion, bruise. `part`: head, torso, arm_l, arm_r, leg_l, leg_r.

Fehlercodes: `nobody_near`, `not_now`, `need_medic`, `already_done`, `in_vehicle`, `no_<item>`, `too_far`, `medic_there`, `healthy`, `insufficient_funds`, `busy`.

Grenze: Der Client meldet seine eigenen Treffer. Ein Betrüger könnte sich so Verletzungen ersparen, anderen aber keine zufügen.
