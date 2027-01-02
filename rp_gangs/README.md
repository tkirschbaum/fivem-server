# rp_gangs 1.5.0

Fraktionen mit Mitgliedern, Rängen, Lager samt Lagerbuch, aufbrechbaren Spinden und einer Handy-App. Sie kämpfen um Gebiete, die Schwarzgeld bringen, und betreiben dort Labore.

Braucht rp_core ab 1.5.0, rp_ui, rp_characters, rp_inventory ab 1.19.0, rp_wheel, rp_phone. In der server.cfg steht `ensure rp_gangs` nach `ensure rp_wheel`. Die Tabellen `factions`, `faction_ranks`, `faction_members`, `faction_places`, `faction_lockers`, `faction_log`, `faction_aliases`, `faction_chat`, `faction_areas`, `faction_attacks`, `faction_labs`, `faction_batches`, `faction_spots` und `faction_wash` legt das Skript selbst an. Zahlen, Rechte, Farben und Startränge stehen in `shared/config.lua`, die Regeln für Gebiete dort unter `Config.War`, alles zu Laboren und Händlern in `shared/labs.lua`.

Ersetzt das frühere rp_gangs 0.1.0. Dessen Tabellen `gang_*` werden nicht mehr benutzt und nicht angefasst.

## Im Spiel
- **Verwaltung:** `/fraktionen` (Recht `command.fraktionen`) oder im Rad (Alt) unter „Fraktion“, auf einem Tablet. Nur für Admins. Fraktion anlegen, Chef per Spieler-ID bestimmen, an die Stelle gehen und Lager, Cheftisch, Spinde und Kontrollzentrum festlegen. Unter „Gebiete“ Grenzen auf der Karte setzen, Name, Einnahmen, erlaubte Labore und Besitzer ändern, Gebiete löschen.
- **Aufnehmen:** Rad (Alt), Kategorie „Fraktion“, für die Person neben dir. Sie muss zustimmen.
- **App „Crew“ im Handy:** haben nur Mitglieder. Wer ist gerade da, Nachricht vom Chef und ein Gruppenchat unter Decknamen. Den Decknamen kann jeder ändern. Wer wirklich geschrieben hat, steht nur in der Datenbank (`faction_chat.character_id`) und geht nie an die Spieler. Hinweise aufs Handy nennen den Inhalt nicht.
- **Lager:** nur mit Recht. Wer das Recht fürs Geld nicht hat, kann Geld nur hineinlegen, auch keine Tasche mit Geld herausnehmen. Jede Bewegung steht im Lagerbuch (Finanzen), 30 Tage lang.
- **Cheftisch:** Überblick, Mitglieder, Finanzen, Einstellungen. Jedes Mitglied darf ihn öffnen und sieht, was sein Rang erlaubt. Man bestimmt nur über Ränge unter dem eigenen. Gibt der Chef seinen Rang ab, rutscht er eins herunter.
- **Spinde:** Jedes Mitglied hat einen. Jeder Spieler kann fremde mit einem Dietrich (Baumarkt) aufbrechen, auch wenn der Besitzer nicht da ist. Das steht in keinem Protokoll. Das Schloss bleibt kaputt, bis der Besitzer für 150 $ ein neues einbaut. Wer die Fraktion verlässt, kommt weiter an seinen Spind.
- **Kontrollzentrum:** Karte mit allen Gebieten in der Farbe ihrer Besitzer, graue sind frei. Hier kündigt man Angriffe an.
- Nur Mitglieder sehen ihre Orte am Boden und das Versteck auf der Karte. Fremde bekommen den Hinweis erst direkt vor den Spinden.

## Gebiete
- **Zwölf zum Start** aus `shared/areas.lua`. Die Datei wird nur gelesen, solange die Tabelle `faction_areas` leer ist. Danach ändert man Gebiete in der Verwaltung.
- **Recht „Gebiete angreifen und einnehmen“:** Chefs haben es immer, andere Ränge nur, wenn der Chef es am Cheftisch vergibt.
- **Freies Gebiet:** von 18 bis 23 Uhr zu dritt hinfahren, Rad (Alt), „Gebiet einnehmen“, 15 Minuten halten. Ohne Ankündigung.
- **Fremdes Gebiet:** von 14 bis 18 Uhr im Kontrollzentrum eine Uhrzeit am Abend wählen, frühestens in einer Stunde, alle 30 Minuten. Die Besitzer wissen es sofort und werden beim Anmelden erinnert. Jede Fraktion hat höchstens einen Angriff vor sich, und niemand kämpft an zwei Orten zugleich.
- **Kampf:** 15 Minuten. Es zählt, wer mehr lebende Leute im Gebiet hat, Hubschrauber und Flugzeuge zählen nicht. Die Angreifer müssen erst zu dritt da sein. Sie gewinnen, wenn sie mehr als die halbe Zeit in der Mehrheit waren, sonst bleibt es bei den Besitzern. Danach zwei Tage Schutz.
- **Geld:** einmal am Tag Schwarzgeld ins Lager, sobald jemand von den Besitzern zusammen 5 Minuten im Gebiet war, zum ersten Mal am Tag nach der Eroberung. Ist das Lager voll, versucht es der Server später noch einmal.
- **Verfall:** War drei Tage niemand da, ist das Gebiet wieder frei. Höchstens 5 Gebiete je Fraktion.
- Die Uhrzeiten sind die des Servers. Ein Neustart behält angekündigte Angriffe.

## Labore
- **Einrichten:** Der Chef kauft im Kontrollzentrum ein Labor je Gebiet, nur die Arten, die das Gebiet erlaubt. Bezahlt wird mit Schwarzgeld und Bargeld aus seinen Taschen.
- **Tür:** E am Eingang. Mitglieder gehen hinein und können auf- und absperren. Fremde brauchen den vierstelligen Code, ein Hack-Gerät oder eine offene Tür. Nach drei falschen Codes ist das Tastenfeld 15 Minuten gesperrt, und die Besitzer bekommen eine Nachricht. Den Code sieht und ändert nur der Chef.
- **Hacken:** Mindestens zwei Besitzer müssen im Spiel sein. Sie erfahren es sofort. Klappt es, ist die Tür offen und zwei Stunden lang kein weiterer Hack möglich. Geht es schief, brennt das Gerät zu 50 % durch.
- **Kokain und Meth** laufen in Schritten mit Minispielen, siehe unten.
- **Falschgeld und Dokumente:** An der einen Stelle Rohstoffe ansetzen (nur Mitglieder, mehr Treffer bringen mehr Ware), warten, an der anderen abholen. Abholen und ans Laborlager kann jeder, der drin ist. Vier Ansätze zugleich. Sie laufen auch weiter, wenn niemand da ist oder der Server neu startet.
- **Verloren:** Das Labor geht samt Ware und laufenden Ansätzen an den neuen Besitzer, mit neuem Code. Ist das Gebiet frei, wartet es auf den nächsten.
- **Räume:** Innenräume von GTA Online, jedes Labor in seiner Dimension (Nummer des Gebiets, 1 bis 999). Ein Admin kann im Tablet unter „Labore und Händler“ jeden Raum ansehen und Eingänge, Händler und die Stellen im Raum versetzen.
- **Weed-Labor:** eine leere Halle mit Licht. Statt anzusetzen, stellt man dort so viele Töpfe auf, wie man will (`rp_weed`, ohne dieses Skript bleibt die Halle leer). Pflanzen wachsen hier schneller, brauchen aber dasselbe wie draußen. Das Kontrollzentrum zeigt, wie viele Wasser brauchen und reif sind.

## Kokain und Meth
Zahlen und Zutaten: `shared/drugs.lua`, Spiele: `rp_minigames`. Verpatzte Schritte kosten einen Teil der Zutaten.

**Kokain**
1. Blätter pflücken, jeder darf: Feld am Nordufer des Alamo-Sees, 24 Sträucher, je bis zu 5 Blätter, wächst in 30 Minuten für alle gemeinsam nach. Kein Punkt auf der Karte, der Schwarzhändler gibt den Hinweis.
2. Im Labor (Mitglieder): 8 Blätter und 1 Chemikalie werden 2 Paste.
3. Paste auf ein Blech streichen und ins Trockengestell legen: 30 Minuten, läuft ohne jemanden weiter, 12 Plätze.
4. 2 Pulver pressen und mit Klebeband einwickeln: 1 Block.

**Meth**
1. Kochen (Mitglieder), ein Topf je Labor, 5 Minuten dabeibleiben: 3 Chemikalien und 1 Blech. Der Server rechnet die Temperatur, der Anteil im grünen Bereich bestimmt die Güte: ab 85 % rein, ab 55 % gut, sonst gestreckt, unter 30 % ist alles verloren. 4 Sekunden im roten Bereich: Explosion, Verbrennung, alles weg. Weggehen oder Abbrechen: verloren, nur in den ersten 8 Sekunden nicht.
2. Solange gekocht wird, verliert jeder im Labor ohne Gasmaske langsam Leben, aber niemand stirbt daran. Wer eine dabeihat, setzt sie von selbst auf.
3. Platte 20 Minuten im Kühlgestell auskühlen lassen.
4. Mit dem Holzhammer zerschlagen (bis zu 8 Portionen), abwiegen und abpacken. Gleiche Güte stapelt sich. Preis: gestreckt 60 %, gut 100 %, rein 135 %.

Aus den Gestellen nehmen kann jeder, der drin ist. Fertige Ansätze aus der Zeit vor 1.5.0 kommen beim ersten Start ins Laborlager.

## Händler
Schwarzhändler (Rohstoffe, Hack-Gerät), Drogenabnehmer, Hehler und Geldwäscher stehen an festen Orten, ohne Zeichen auf der Karte. Abnehmer zahlen Schwarzgeld, jeder Verkauf drückt den Preis eine Weile. Zu 10 % bekommt die Polizei einen Hinweis, höchstens alle 10 Minuten. Der Geldwäscher behält 30 % und nimmt je Person 30.000 $ am Tag.

## Für andere Skripte (Server)
- `GetFaction(src)`: `{ id, name, color, rank, boss }` oder false
- Lager: `fraktion:<id>:lager`, Spind: `fraktion:<id>:spind:<charakterId>`, Laborlager: `fraktion:labor:<gebiet>` in rp_inventory

Aufbau: `server/factions.lua` hält alle Fraktionen im Speicher und ist die einzige Stelle, die Mitglieder und Ränge ändert. `Do.read` und `Do.change` (`server/base.lua`) melden Anfragen an; Änderungen laufen nacheinander. Eine neue Seite ist ein Eintrag in `PAGES` und `CONTENT` (`web/pages.js`), ein neues Recht ein Eintrag in `Config.Rights`.

Grenze: Ob das Knacken oder Hacken geklappt hat und wie viele Treffer es im Labor waren, meldet der Client. Der Server prüft Ort, Zeit und Gerät.

`server/areas.lua` hält Gebiete, Anwesenheit und Einnahmen, `server/war.lua` die Angriffe, `server/labs.lua` die Labore, `server/trade.lua` die Händler. Beide laufen alle 5 Sekunden unter derselben Sperre wie die Änderungen (`Do.alone`).

Fehlercodes mit Text: `web/app.js` (`MESSAGES`).
