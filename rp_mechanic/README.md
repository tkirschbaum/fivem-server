# rp_mechanic 1.0.0

Werkstatt am Flughafen: Mechaniker ist ein Beruf für Spieler. Ist keiner im Dienst, tunt und repariert jeder sein Auto dort selbst, mit denselben Teilen und Preisen.

Braucht rp_core, rp_ui, rp_characters, rp_inventory, rp_vehicles 1.5.0, rp_jobs 1.4.0, rp_wheel; rp_phone für Aufträge übers Handy. Das Gebäude steckt in `gnd_mechanics`. In der `server.cfg` stehen `ensure gnd_mechanics` und danach `ensure rp_mechanic`, beide nach `ensure rp_wheel`. Eigene Tabellen und Items gibt es nicht, das Tuning speichert rp_vehicles am Fahrzeug.

## Einrichten
- Erster Chef: `/job <SpielerID> mechanic 5` (Admin). Danach stellt er im Chefbüro selbst ein.
- Preise, Ränge, Anteile und Orte stehen in `shared/config.lua`.

## Regeln
- „Kein Mechaniker online“ heißt: keiner ist **im Dienst**. Dann reicht ein Schlüssel für das Auto, das auf einer der acht Hebebühnen steht (`E`, Befehl `werkstatt`).
- Ist einer im Dienst, arbeiten nur Mechaniker an Autos. Der Mechaniker wählt aus und schickt ein Angebot an einen Kunden im Umkreis von 15 m, der es 60 Sekunden lang annehmen kann. „Ich selbst“ zahlt der Mechaniker.
- Änderungen sieht vorher nur, wer auswählt. Der Server rechnet Preis und Ergebnis selbst aus.
- Bezahlt wird am Ende der Arbeit (6 bis 20 Sekunden), bar oder vom Bankkonto. Ein Abbruch kostet nichts, das Auto bleibt wie vorher.
- Preise mal Fahrzeugklasse (Kleinwagen 0,6 bis Supersportwagen 3,0). Zurück auf Serie ist kostenlos.
- Vom Betrag gehen 40 % in die Firmenkasse und 10 % an den Mechaniker, der Rest sind Teile. Zahlt der Mechaniker selbst oder ist keiner im Dienst, gibt es keinen Anteil.
- Mit dem eigenen Firmenwagen in der Nähe (20 m) kann ein Mechaniker auch unterwegs reparieren, nicht tunen, 100 $ Aufpreis. Über das Rad (`Alt`), Kategorie Werkstatt.
- Dienstfahrzeuge lassen sich nur reparieren.
- Kunden schreiben im Handy an die 4242. Aufträge stehen im Rad.

| Rang | Lohn je Stunde | Rechte |
|---|---|---|
| Aushilfe | 1.600 $ | |
| Geselle | 2.000 $ | großer Abschleppwagen |
| Meister | 2.400 $ | |
| Werkstattleiter | 2.800 $ | einstellen |
| Chef | 3.200 $ | einstellen, Kasse |

## Für andere Skripte
Keine Exports. `GlobalState.rpMechanics` ist die Zahl der Mechaniker im Dienst.

## Fehlercodes
`too_far`, `no_mechanic` (nicht angestellt), `off_duty`, `not_service`, `not_owned`, `not_yours`, `in_use`, `busy`, `not_now`, `no_session`, `offer_open`, `offer_expired`, `customer_gone`, `customer_busy`, `has_vehicle`, `rank_locked`, `call_gone`, `invalid_data`, `invalid_account`, `insufficient_funds`. Die Texte dazu stehen in der Oberfläche.

## Nur im Spiel zu prüfen
Stellplätze und Abgabe der Firmenwagen vor den Toren, Höhe der Markierungen, Kamera, Animation und ob alle Teile am Auto richtig sitzen.
