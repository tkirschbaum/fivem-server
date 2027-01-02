# rp_emergency 1.12.1

Polizei und Rettungsdienst in einem Skript. Beide teilen sich Dienst, Spind, Dienstwagen und Notrufe. Ränge, Lohn, Kasse und Chefbüro kommen aus `rp_jobs`.

Braucht rp_core 1.2.0, rp_characters 1.3.0, rp_inventory 1.21.0, rp_vehicles 1.4.0, rp_shops 1.6.1, rp_jobs 1.3.0, rp_bank 1.3.0, rp_wheel. In der server.cfg steht `ensure rp_emergency` nach `ensure rp_jobs` und `ensure rp_wheel`. Die Tabellen `police_records`, `police_jail`, `police_reports`, `police_report_people`, `police_tickets`, `police_payments`, `police_wanted`, `police_wanted_vehicles`, `police_licenses`, `police_notes`, `police_evidence`, `police_evidence_log`, `police_report_evidence`, `police_signs` und `medic_entries` legt das Skript selbst an.

## Einstellen
- Erster Chef: `/job <SpielerID> police 5` oder `/job <SpielerID> medic 5` (Admin). Danach stellt der Chef im Chefbüro selbst ein, der andere muss zustimmen.

## Tasten
- **E** bei der Polizei: in der Umkleide nur Kleidung (Uniform oder Zivil beginnt den Dienst, eigene Kleidung beendet ihn), in der Waffenkammer Ausrüstung und Asservatenkammer, hinten an der Garage Dienstwagen ausleihen. Im Wagen auf dem Hof: zurückgeben.
- **E** beim Rettungsdienst: Die Tür am Krankenhaus führt in die Diensträume. Dort gibt es die Umkleide (nur Kleidung) und den Materialraum. Krankenwagen leiht man draußen neben der Einfahrt aus und gibt sie dort zurück. Fehlt der Innenraum im Spiel, merkt das Skript das, stellt einen zurück vor die Tür, und beides gibt es dort.
- **Alt**: Das Rad aus `rp_wheel`. Im Dienst hat die Polizei dort die Kategorie „Job“ mit allen Aktionen für die Person oder das Fahrzeug neben dir.
  Der Rettungsdienst hat dort: Untersuchen (`rp_injuries`), Wiederbeleben, Verletzungen versorgen, Notrufe (Auswählen übernimmt den Einsatz und setzt die Route). Die Rechte prüft immer der Server.
- **G**: letzten Notruf auf der Karte markieren. Wer bewusstlos ist, ruft damit den Rettungsdienst.
- Notruf im Handy: 911 Polizei, 912 Rettungsdienst.

## Polizeicomputer (MDT)
Über das Rad, überall im Dienst.
- **Übersicht:** Funk (Nachrichten an alle im Dienst, bleiben bis zum Neustart), neueste Berichte, Fahndungen, Kollegen mit Ort und Stand, Notrufe. Oben sucht ein Feld in Personen, Kennzeichen, Beweisnummern und Berichten.
- **Panikknopf:** oben im Fenster und im Rad, auch beim Rettungsdienst. Alle Polizisten und Medics im Dienst sehen 3 Minuten lang den wandernden Standort (`Config.PanicSeconds`). Noch einmal drücken beendet es.
- **Fahrzeugakte:** Halter, Standort, Notizen und Fahndung nach dem Fahrzeug. Beim Prüfen am Auto steht die Fahndung auch.
- **Lizenzen:** Der Waffenschein steht in der Personenakte. Wer ihn ausstellen darf (ab Sergeant), kann ihn entziehen. Dann verkauft `rp_shops` der Person keine Waffen und keinen neuen Schein mehr.
- **Beweismittel:** Was in die Asservatenkammer gelegt wird, bekommt von selbst eine Nummer (`BW-00012`). Sie klebt am Gegenstand und steht im Inventar. Berichte können darauf verweisen, der Verlauf zeigt, wer etwas entnommen hat. Wer es zurücklegt, behält die Nummer.
- **Strafkatalog:** `shared/laws.lua`. Strafzettel und Haft können mehrere Delikte zusammenzählen, Haft höchstens 60 Minuten.
- **Autobahnschilder:** auf der Karte anklicken, Zeichen und bis zu drei Zeilen Text wählen. Alle Spieler sehen sie über der Fahrbahn, nach einem Neustart sind sie leer. Die Orte stehen in `Config.Signs`, das Spiel sucht dort selbst die nächste Autobahnspur. Masten, Traverse und Tafel sind eigene Modelle in `stream/` mit fester Kollision (Bauplan: `tests/rp_emergency/schild_modell`), die Masten rücken von selbst an die Leitplanken. Sitzt ein Schild schlecht, setzt `/schild <ort>:1` (Admin) es dorthin, wo man gerade in Fahrtrichtung steht, `/schild <ort>:1 weg` nimmt das zurück.
- **Notrufe:** übernehmen, Route setzen, auf der Karte zeigen.
- **Karte:** alle Polizisten im Dienst, aktualisiert alle 2 Sekunden. Links steht die Liste, ein Klick springt hin. Ziehen und Mausrad. Die Kartenbilder kommen aus dem Spiel, ihre Lage steht in `Config.Map`.
- **Personen, Fahrzeuge, Waffen:** Jeder Charakter, jedes eigene Auto und jede im Laden gekaufte Waffe steht von selbst drin. Akten zeigen Einträge, Autos, Waffen und Berichte.
- **Strafzettel:** Person, Grund, Betrag und Frist (1 bis 14 echte Tage) eintragen und drucken. Der Drucker steht im Dienstwagen, man muss darin sitzen. Der Zettel ist das Item `police_ticket`, man gibt es der Person über das Inventar. Ein verlorener Zettel lässt sich neu drucken, ein falscher stornieren.
- **Zahlungen:** alles, was auf dem Polizeikonto eingeht. Ohne passenden Verwendungszweck ordnet hier ein Polizist die Zahlung einem Strafzettel zu.
- **Kassenbuch:** jede Buchung der Kasse mit Grund und Name, sichtbar für alle Polizisten.
- **Fahndung:** Ist die Frist vorbei, wird die Person gesucht, und alle Polizisten im Dienst bekommen einmal eine Meldung. Von Hand ausschreiben geht in der Akte.
- **Einsatzberichte:** schreibt jeder Polizist. Ändern und löschen darf, wer ihn geschrieben hat oder einstellen darf.

## Medic-Computer
Über das Rad, überall im Dienst. Notrufe, Karte, Zahlungen, Kassenbuch und Einsatzberichte wie bei der Polizei, aber getrennt: Keiner sieht die Daten des anderen.
- **Patienten:** Jede Behandlung steht von selbst in der Akte, eigene Einträge kommen dazu. Die Polizei sieht Patientenakten nicht.
- **Rechnungen:** Behandlung, Betrag bis 5.000 $ und Frist eintragen, im Krankenwagen oder Materialraum drucken. Die Rechnung ist das Item `medical_bill`, bezahlt wird per Überweisung mit dem Verwendungszweck `RE-00012`. Eine überfällige Rechnung meldet das Skript dem Patienten und dem Rettungsdienst, gesucht wird deswegen niemand.
- Geld aus der Kasse gibt es wie bei der Polizei nur für die Zwecke in `payouts`.

Strafzettel und Rechnungen liegen in `police_tickets`, die Spalte `job` trennt sie. Ebenso bei `police_payments` und `police_reports`.

## Regeln
- Leihausrüstung (`loan`) geht bei Dienstende zurück, nach einem Verbindungsabbruch beim nächsten Einloggen.
- Die Uniform liegt nur über der eigenen Kleidung, im Inventar ändert sich nichts.
- Ein geöffneter Strafzettel bleibt links am Rand, auch beim Laufen, in der Bank und am Handy. X oder noch einmal benutzen legt ihn weg.
- Ein Strafzettel wird überwiesen, in der Bank oder mit dem Handy, an die IBAN aus `bill.iban` und mit dem Verwendungszweck vom Zettel (`SZ-00012`). Dann ist er sofort verbucht, auch nach der Frist, und die Fahndung deswegen endet. Teilbeträge zählen zusammen. Ohne richtigen Zweck ist das Geld trotzdem in der Kasse, bis zur Zuordnung bleibt der Strafzettel offen.
- Geld aus der Kasse gibt es nur bar für die Zwecke in `payouts` und mit Begründung. Auszahlen darf im Chefbüro der Chief, ist er nicht im Dienst der Nächsthöhere, und so weiter. Alle Kollegen im Dienst bekommen eine Meldung. Offene Bußgelder aus Version 1.0 werden weiter von selbst abgebucht.
- Gefängnis: höchstens 60 echte Minuten, es zählt nur Zeit im Spiel. Die Zellentür schließt beim Einsperren von selbst ab und geht auf, wenn die letzte Person darin frei ist. Die Polizei kann jede Zelle an der Tür auf- und abschließen (E oder Rad). Wer schon in einer Zelle steht, bleibt in dieser.
- Mit Handschellen sind Inventar und Handy gesperrt.
- Bewusstlos: ist ein Medic im Dienst, kann man nach 5 Minuten selbst im Krankenhaus aufwachen, sonst nach 20 Sekunden. Wiederbeleben braucht einen Verbandskasten, Versorgen einen Verband. Mit `rp_injuries` gehört Geschicklichkeit dazu (Herzdruckmassage im Takt, Verband wickeln); misslingt sie, wird nichts verbraucht.

Ein eigener Ort `armory` oder `desk` in der Config trennt Waffenkammer und Dienstwagen vom Spind. Orte, Ränge, Ausrüstung, Fahrzeuge, Uniformen, Strafen und Zeiten stehen in `shared/config.lua`.

## Für andere Skripte (Server)
- `exports.rp_emergency:AddCall(job, { title, text, coords })`: Notruf an alle im Dienst, zum Beispiel bei einem Überfall. `job` ist `police` oder `medic`.
- `exports.rp_emergency:IsCuffed(src)` und `IsJailed(src)`.
- `exports.rp_emergency:IsLicenseRevoked(characterId)`: true, wenn die Polizei den Waffenschein entzogen hat. `rp_shops` fragt das vor dem Verkauf.
- `exports.rp_emergency:GetEscorted(src)`: Server-ID der Person, die dieser Polizist gerade abführt, sonst false (ab 1.11.0).
