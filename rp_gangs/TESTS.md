# Testprotokoll und bekannte Einschränkungen

## Ausgeführt

| Prüfung | Ergebnis |
|---|---|
| Lua 5.4 | 18 Dateien kompiliert. 67 Prüfungen mit nachgebildeten FiveM- und Datenbank-Schnittstellen bestanden. |
| JavaScript | Vier Dateien mit `node --check` geprüft. |
| Tablet | Alle 15 Ansichten mit DOM-Testobjekten gerendert. Sichtbarkeit der Navigation, Sprachwechsel und Darstellung von Spielernamen als Text geprüft. |
| MariaDB 11.4.5 | Isolierte lokale Testdatenbank mit einer Testtabelle für Charaktere. Migration zweimal angewendet. Rang-Fremdschlüssel, Rollback bei doppelter Wochenprämie, Auftrags- und Saisonbuchung, Geschäftsvorgaben und Umbuchung in Rücklagen geprüft. |
| Manifest | Alle referenzierten Dateien der neuen Ressource vorhanden. |

Die Lua-Prüfungen decken unter anderem fehlende ACE-Rechte, Routing Buckets, Rate-Limits, gleichrangige Ziele, geschützte Führung, Rechteeskalation, wiederholte Auftrags- und Wochenprämien, belegte Flottenfahrzeuge und Offline-Verteidiger ab.

## Lokal wiederholen

- Tablet mit `node tests/tablet.cjs` prüfen.
- Lua mit `node tests/run.cjs <Pfad zum lokal installierten Wasmoon-Paket>` prüfen. Der Test verwendet Wasmoon für Lua 5.4; das Paket ist keine Laufzeitabhängigkeit von `rp_gangs`.
- Für MariaDB in einem leeren **Testschema** zuerst `tests/mariadb.sql`, dann `database/001.sql` zweimal und danach `tests/mariadb-check.sql` ausführen. Das Testschema enthält absichtlich nur ein minimales `characters`-Fixture.

## Vor Einsatz auf dem Server

- F7, Fokus, Dialoge und alle Tablet-Ansichten in FiveM/CEF testen. Die DOM-Tests messen kein echtes Browserlayout.
- Mit mehreren echten Spielern die Grenzfälle der Gebietsbesetzung, den Wechsel des Charakters bei laufenden Vorgängen, NUI-Aktualisierung, Lagerbewegungen und Dienstfahrzeugrechte testen. HQ-, Stellplatz- und Auftragskoordinaten sind ungeprüfte Konfigurationsbeispiele.
- Ressourcen- und FXServer-Neustart mit aktiver Garage, offenen Lagern und laufenden Missionen auf einer Testinstanz prüfen.
- Lasttest mit realistischer Spieleranzahl durchführen. Schreibzugriffe sind innerhalb einer Ressource serialisiert. Zustandslesungen sind ebenfalls kurz mit diesem Zugriff koordiniert; bei gleichzeitigem Zugriff kann das Tablet den Fehler `busy` melden. Die Karte fragt die Gebietsseite in Intervallen ab und sendet derzeit keine Web-NUI-Delta-Updates.

## Noch offene Anforderungen

- Persönliche Geldtransfers und Gründungsgebühren sowie einzelne Lagerbewegungen und vollständige Gang-Fahrzeugpersistenz erfordern die in [INTEGRATION.md](INTEGRATION.md) beschriebenen Ergänzungen.
- Die Karte ist eine eigene schematische Canvas-Darstellung konfigurierter Polygone. Straßen, Gelände und eine flächendeckende lizenzierte Regionskarte fehlen. Zwei Beispielgebiete sind vorkonfiguriert. Präsenz und Gebietsrunden wirken auf Gebietskontrolle oder -einfluss. Weitere wirtschaftliche Eroberungsbedingungen und Konfliktphasen brauchen Regelvarianten.
- Das HQ verwaltet konfigurierbare physische Standorte mit Garage und Lager. Innenrauminstanzen, Rangrechte pro Raum, Dekorationseditor und mehrere Lagerbereiche sind offen.
- Als Aufträge liegen zwei Vorlagen, ein Tagescooldown und ein Wochenziel vor. Eigene NPC-Auftragsgeber, tatsächlicher Inventarfrachttransport, gangübergreifende Missionsinstanzen und ein Missionseditor sind offen. Die Reputation schaltet eine Vorlage frei. Prestige und kosmetische Belohnungen sind offen.
- Die Produktion und Nachfrage der Beispielbetriebe sind virtuelle Mengen. Zusätzliche Geschäftsmodelle, Produktketten und Spezialbetriebe lassen sich erst nach weiterer Ausarbeitung an die Serverökonomie anschließen.
- Die Rangliste enthält sechs Bewertungsansichten einschließlich saisonaler XP. Mit Erlösen, Einfluss, Reputation und abgeschlossenen Aufträgen werden weitere dauerhafte Daten gezeigt. Ein getrennter Saisonverlauf je Kennzahl ist offen.
- Die tatsächliche Startreihenfolge, die oxmysql-Laufzeitanbindung, CEF und Ingame-Abläufe wurden in dieser Umgebung nicht auf FXServer geprüft. Für einen Produktiv-Pull-Request stehen diese Prüfungen noch aus.
