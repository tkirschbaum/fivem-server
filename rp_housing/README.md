# rp_housing

Wohnungen mieten und Häuser kaufen. Entscheidungen von Tobias, 02.01.2027.

## Einrichten

In der `server.cfg` nach `rp_emergency`: `ensure rp_housing`. Braucht `rp_core` ab 1.5.0, `rp_inventory` ab 1.18.0, `rp_vehicles` ab 1.6.0, `rp_phone` ab 1.2.0 und `rp_emergency` ab 1.11.0. Die Tabellen `housing_*` legt das Skript selbst an.
Preise und Zeiten: `shared/config.lua`. Orte: `shared/places.lua`. Taste (änderbar): `E`.

**Orte** sind in `shared/places.lua` fertig gesetzt. Passt einer nicht: `/immobilien` (nur Admins, ACE `command.immobilien`), hinteleportieren, an die richtige Stelle stellen und dort setzen. Das steht dann in `housing_points` und hat Vorrang. „Auf Vorgabe zurücksetzen“ nimmt es wieder weg.

## Regeln

- **Wohnungen:** 6 Anlagen mit je 10 Plätzen. Die Miete geht alle 7 Tage vom Konto ab, auch offline. Ist sie 7 Tage offen, fliegt man raus. Die Sachen liegen dann noch 30 Tage an der Tür bereit.
- **Häuser:** 25, jedes nur einmal. Rückgabe an den Staat bringt 50 %. Verkauf an eine Person daneben zum freien Preis. Je Charakter 1 Wohnung und 2 Häuser.
- Gekündigt, zurückgegeben oder verkauft wird nur mit leerem Lager und Tresor.
- **Drinnen** ist jede Wohnung eine eigene Dimension (1001 bis 1085, Besichtigung 7000 bis 8999). Wer sich drinnen ausloggt, steht danach vor der Tür.
- **Schlüssel** ist das Item `home_key`. Wer ihn hat, kommt hinein und ans Lager. Nach einem neuen Schloss passt er nicht mehr. Der Tresor gehört nur dem Besitzer.
- **Klingel:** erscheint bei allen, die drinnen sind. Eine Person kann hereinlassen.
- **Kleiderschrank:** Ein Outfit hängt entweder im Schrank oder man trägt es. Beim Umziehen kommt das Getragene in den Schrank, so lässt sich Kleidung nicht vermehren. Die Outfits hängen am Charakter und sind in jeder seiner Wohnungen da.
- **Garage** (nur Häuser): öffnen an der Tür, einparken im Umkreis von 25 Metern. Ausgeparkt wird auf der Straße.
- **Einbruch** mit Dietrich, auch wenn niemand da ist. Die Tür ist 15 Minuten offen, danach 24 Stunden geschützt. An den Tresor kommt man nicht.
- **Alarmanlage** für Häuser ab 250.000 $. Nur mit ihr erfahren Polizei und Bewohner vom Einbruch. Die Kamera über der Haustür läuft über die App „Zuhause“.
- **Polizei** im Dienst: ab Sergeant mit Begründung durchsuchen (15 Minuten, auch der Tresor), Chief versiegelt und gibt frei. Steht im Polizeicomputer unter „Häuser“. Stille Einbrüche stehen dort nicht.
- Sanitäter im Dienst kommen hinein, solange drinnen jemand bewusstlos ist.

## Für andere Skripte (Server)

| Export | Ergebnis |
|---|---|
| `GetHome(src)` | Wohnung, in der er gerade ist: `{place, label, role}`, `role` ist `'owner'`, `'member'` oder false. Draußen false |
| `FindHomes(text)` * | Bewohnte Adressen nach Adresse oder Name, höchstens 40: `{place, label, rent, owner, characterId, members, alarm, sealed, events, x, y}` |

\* wartet auf die Datenbank.

Lager heißen `wohnung:<Vertrag>:lager` und `wohnung:<Vertrag>:tresor`.

## Aufbau

Ein Kauf steht erst als `pending` in `housing_tenures`, dann wird gebucht, dann gilt er. Bricht dazwischen etwas ab, entscheidet `Deals.settle` nach spätestens 3 Minuten anhand von `money_log`. Miete und Rückgabe tragen die Vertragsnummer im Grund und werden deshalb nie doppelt gebucht.

`server/`: `homes` Zustand, `inside` Dimensionen und Klingel, `deals` Verträge und Geld, `door` Ansicht an der Tür, `storage` Lager und Schrank, `crime` Einbruch, Kamera und Polizei, `phone` App, `admin` Verwaltung.

Fehlercodes stehen mit ihrem Text in `web/app.js` und `client/main.lua`.
