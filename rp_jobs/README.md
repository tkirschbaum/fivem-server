# rp_jobs 1.4.0

Berufe mit Rang, Dienst, Lohn, Rechten und Firmenkasse. Dazu vier freie Jobs: Paketbote, Müllabfuhr, Taxi, Trucker.
In der `server.cfg` nach `rp_phone`. Braucht rp_core ab 1.2.0, rp_inventory ab 1.7.0, rp_vehicles ab 1.3.0. Ohne rp_phone läuft alles außer dem Taxi-Ruf, ohne rp_shops (ab 1.1.0) beliefern Trucker keine Läden. Tabellen legt das Skript selbst an.

## Im Spiel

- Jobcenter (Karte: „Jobcenter“): Job annehmen oder kündigen. Ein Beruf gleichzeitig, Wechsel jederzeit, der Rang je Beruf bleibt.
- Am Depot `E`: Schicht beginnen (250 $ Kaution, Konto oder bar), Neue Tour, Schicht beenden. Alles unterwegs läuft über das Rad (`Alt`, Kategorie „Job“): die Aktion am Ort, Halt überspringen, Gruppe, Übersicht, Schicht beenden oder abbrechen. Dafür braucht es `rp_wheel`.
- **Paketbote:** 8 Adressen je Tour. Paket hinten aus dem Transporter nehmen, zur Haustür tragen. Das Paket ist ein echtes Item.
- **Müllabfuhr:** 6 Halte zu je 5 Säcken. Tonnen in der Nähe sind mit Pfeilen markiert, Säcke hinten einwerfen.
- **Taxi:** `E` im Taxi holt den nächsten Fahrgast. Spieler schreiben im Handy an „Taxi“ (8294), ihr Standort kommt mit. Mit echten Fahrgästen läuft das Taxameter (10 $ + 40 $ je km), am Ende zahlt der Fahrgast oder lehnt ab.
- **Trucker:** siehe unten.
- Gruppe: Leiter erlaubt im Schichtfenster das Mitarbeiten, Kollegen steigen am Depot ein. Höchstens vier.

## Regeln

- Bezahlt wird erledigte Arbeit: die Zeit, die eine Strecke und die Handarbeit üblicherweise dauern, mal Lohn des Rangs. Trödeln bringt nichts, schneller sein lohnt sich. 2.000 $ je Stunde am Anfang, 3.500 $ mit Rang 5 nach 30 Stunden.
- Der Lohn kommt nach der Tour aufs Konto, beim Taxi nach jeder Fahrt. Trinkgeld (5 bis 20 %) bar, weniger bei langsamer Fahrt oder Schäden.
- Gruppe: jeder bekommt den vollen Lohn plus 8, 12 oder 15 %, die Handarbeit geht aber schneller. Wer zwei Halte nicht hilft oder weiter als 120 m weg ist, bekommt nichts.
- Halt überspringen kostet den Lohn dafür. Abbrechen, Wagen zerstört oder 45 Minuten herrenlos: Kaution weg. Erledigte Halte werden immer bezahlt. Verbindung weg: Lohn und Kaution kommen.
- Offener Lohn und Kaution stehen in der Datenbank und werden nach einem Absturz beim nächsten Spielen ausgezahlt.
- Der Server prüft Ort, Fahrzeug, Reihenfolge und Zeit. Mehr als das 1,5-Fache der vergangenen Zeit wird nie bezahlt.

Alle Zahlen stehen in `shared/config.lua`, die Orte in `shared/places.lua`, die der Trucker in `shared/haulage.lua`.

## Trucker

- Ablauf: Zugmaschine am Depot wählen (weitere ab Rang 2, 3 und 5), in der Frachtbörse (`E` im stehenden Truck oder über das Rad) eine von sechs Frachten annehmen, Auflieger abholen, rückwärts ankuppeln, fahren, an der Rampe abstellen. Nur allein.
- Zugmaschinen: Phantom, Packer (Rang 2), Hauler Custom (3), Phantom Custom (5). `pull` in der Config gibt ihnen mehr Kraft als im Spiel üblich.
- Der Auflieger entsteht erst, wenn der Truck näher als 45 m ist (`placeReach`), und verschwindet nach dem Abliefern, sobald man wegfährt, spätestens nach 2 Minuten. Nie mehr als einer je Fahrer, außer dem eben abgestellten.
- Ankuppeln: Ab 1,3 m zwischen Sattelplatte und Zapfen hängt das Skript den Auflieger selbst an, bis 5 m mit `E`, auch wenn der Rahmen nicht darunter passt (`AUTO`, `MANUAL` in `client/truck.lua`).
- Rampe: höchstens 2,2 m und 9° daneben. Umriss auf dem Boden und Einparkhilfe zeigen die Lage. Im Umkreis von 30 m geht „Auf dem Hof abstellen“, das kostet nur die 5 % Rampenbonus.
- Vorher sucht der Client (`client/yard.lua`) am Abholort und am Ziel nach Hindernissen. Ist der Platz oder der Raum davor verstellt, dreht er ihn um oder weicht bis zu 25 m aus. Klappt es trotzdem nicht, setzt „Auflieger umsetzen“ im Schichtfenster ihn kostenlos um.
- Ladung: ab 95 % voller Lohn, darunter anteilig, ab 20 % oder umgekippt ist sie verloren. Blechschaden, Lage und Tempo liest der Server selbst. Der Client meldet nur Stöße, und die können den Zustand nur verschlechtern.
- Lohn kommt nach jeder Fracht aufs Konto. `factor` je Fracht: 1,0 bis 1,15 mal Lohn des Rangs. Die Rückfahrt zum Depot wird beim Beenden bezahlt.
- Lieferung an Orte mit `shops` oder `stations` macht es dort 60 Minuten lang 20 % günstiger (`SetDiscount` in rp_shops, `SetStationDiscount` in rp_vehicles). Ohne Trucker gelten die normalen Preise, leer wird nie etwas.

Neue Fracht: Eintrag in `Config.Jobs.truck.freights` (die Felder sind dort erklärt). Neuer Ort: Eintrag in `Haulage.Places` mit Stellplätzen; fehlt er in `Haulage.Roads`, zählt die Luftlinie mal `detour`. `h` ist die Richtung, in die der abgestellte Auflieger vorn zeigt.

## Admin

`/job <SpielerID> <Beruf oder keiner> [Rang]`, braucht das Recht `command.job`. Bei freien Jobs setzt ein angegebener Rang die Arbeitszeit auf den Anfang dieses Rangs, ohne Rang bleibt sie, wie sie ist. Beispiel: `/job 1 truck 5`.

## Eigenen Beruf anmelden (Polizei, Medic, Fraktionen)

```lua
-- Server. Bei jedem Start von rp_jobs und vom eigenen Skript aufrufen.
local function register()
    exports.rp_jobs:RegisterJob('police', {
        label = 'Polizei',
        kind = 'hired',             -- nur durch SetJob, nicht im Jobcenter
        account = true,             -- Firmenkasse
        salary = true,              -- Gehalt alle 10 Minuten im Dienst, AFK zählt nicht
        salaryFrom = 'account',     -- aus der Firmenkasse. Weglassen: Geld kommt vom Staat
        office = { x = 448.4, y = -973.2, z = 30.69 }, -- Chefbüro: E öffnet dort Mitarbeiter, Einstellen, Kasse
        service = { number = 911, label = 'Notruf' }, -- Rufnummer im Handy, Anrufe klingeln bei allen im Dienst
        grades = {
            { label = 'Anwärter', wage = 2400 },                             -- wage je Stunde
            { label = 'Chief', wage = 4000, rights = { 'hire', 'funds' } },  -- Namen der Rechte sind frei
        },
    })
end
register()
AddEventHandler('onResourceStart', function(name) if name == 'rp_jobs' then register() end end)
```

Stoppt das Skript, ist der Beruf weg, Mitarbeiter und Ränge bleiben gespeichert. Zwei Rechte wirken hier: `hire` (einstellen, befördern, entlassen) und `funds` (Kasse). Wer eines davon hat, kommt ins Chefbüro. Einstellen ist ein Angebot, dem die andere Person zustimmt. Ändern kann man nur Leute unter dem eigenen Rang, den höchsten Rang vergibt nur, wer ihn selbst hat. Den ersten Chef setzt ein Admin mit `/job`. Alle anderen Rechte fragt das eigene Skript mit `HasRight` ab.
Nachrichten an die Rufnummer kommen als `rp_phone:server:serviceMessage` (siehe rp_phone), verteilen muss sie das eigene Skript, z. B. an `GetOnDuty('police')`.
Dienstfahrzeuge: `exports.rp_vehicles:CreateServiceVehicle` (siehe dort), Vorbild ist `server/shift.lua`.

## Exports (Server)

| Funktion | Ergebnis |
|---|---|
| `IsReady()` | Tabellen sind da |
| `RegisterJob(name, def)` | siehe oben. Name: a-z, 0-9, _ |
| `GetJobs()` | Liste `{name, label, kind, grades, account}` |
| `GetJob(src)` | `{name, label, kind, grade, gradeLabel, wage, duty}`, ohne Beruf ist `name = false` |
| `SetJob(charakterId, beruf oder nil, rang)` * | einstellen, befördern, entlassen. Auch offline |
| `GetEmployees(beruf)` * | Liste `{characterId, name, grade, source, duty}`, auch offline |
| `HasRight(src, recht)`, `IsOnDuty(src[, beruf])` | true oder false |
| `SetDuty(src, an)` | Dienst an oder aus. Bei den vier Jobs hier gehört er zur Schicht |
| `GetOnDuty(beruf)` | Liste der Spieler-IDs im Dienst |
| `GetBalance(beruf)` * | Stand der Firmenkasse |
| `AddFunds` / `RemoveFunds(beruf, betrag, grund[, charakterId])` * | nie unter 0 |
| `DepositFunds` / `WithdrawFunds(src, 'cash' oder 'bank', betrag)` * | Mitarbeiter zahlt ein oder hebt ab (Recht `funds`) |
| `GetFundsLog(beruf[, anzahl[, text]])` * | letzte Buchungen mit `name`, text sucht in Grund und Name |

Mit `payouts = { 'Geiselnahme', ... }` in der Anmeldung gibt es Geld aus der Kasse nur bar, für einen dieser Zwecke und mit Begründung (`WithdrawFunds(src, 'cash', betrag, zweck, begründung)`). Auszahlen darf dann nicht `funds`, sondern wer im Dienst gerade den höchsten Rang hat (`not_highest, payout_purpose, payout_note`). Vorbild: Polizei.


\* wartet auf die Datenbank, nur in einem Thread oder Callback. Fehler kommen als `false, 'code'`: `not_loaded, invalid_data, unknown_job, job_taken, invalid_grade, character_not_found, no_job, no_account, no_right, invalid_amount, invalid_account, insufficient_funds, on_shift, database_error`.

Server-Events: `rp_jobs:server:loaded` (src, charakterId), `rp_jobs:server:jobChanged` (src oder false, charakterId, beruf oder false, rang), `rp_jobs:server:dutyChanged` (src, beruf, an).
Client-Event: `rp_jobs:client:job` (wie `GetJob`).

Tests: `tests/rp_jobs`.
