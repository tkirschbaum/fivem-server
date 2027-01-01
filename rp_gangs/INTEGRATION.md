# Framework-Bridge und Schnittstellen

## Geprüfte Anbindungen

| Aufgabe | Verwendung in `rp_gangs` |
|---|---|
| Spieler und Charakter | `Core.GetPlayer`, `GetCharacter`, `GetActiveSources`, `GetSourceByCharacterId`. Die dauerhafte Identität ist `characters.id`. Die FiveM-Server-ID dient nur dazu, online eingeladene Spieler aufzulösen. |
| Lebenszyklus | Serverseitig `rp_characters:server:spawned` und `rp_core:server:characterUnloaded` als lokale Events. Beim Ressourcenstart werden geladene Charaktere in Routing Bucket 0 übernommen. |
| Geld | Separate Gangkonten mit Betriebsbudget und Rücklagen. Der vorhandene Core kann Charakterkonten buchen, bietet aber keinen gemeinsamen atomaren Buchungsvorgang mit dem Gangjournal. Siehe Schnittstellenbedarf unten. |
| Inventar | `OpenStash`, `GetOpenStash`, `CloseInventory`, `IsRestrained`. Das Inventar prüft die Entfernung auch bei Folgeaktionen. Gangrechte werden beim Öffnen geprüft. Berechtigungsänderungen schließen zuvor geöffnete Ganglager. |
| Benachrichtigungen | `rp_inventory:client:notice` aus der Client- oder Server-Bridge, für eingehende Einladungen und relevante Gebiets- oder Diplomatieänderungen. |
| Rechte | Eigene Gangrollen, geschützter Einstiegsrang und genau eine geschützte Führung. Administration über FiveM ACE `rp_gangs.admin`. Gangrollen und Berufsrechte aus `rp_jobs` werden unabhängig verwaltet. |
| Datenbank | `MySQL.query/single/scalar/insert/update/transaction.await` aus der vorhandenen oxmysql-Ressource. Migrationen gehören `rp_gangs`; andere Ressourcen werden über ihre dokumentierten Schnittstellen angesprochen. |
| Fahrzeuge | `GetCatalog`, `IsReady`, `CreateServiceVehicle`, `GetVehicle`, `SetServiceAccess`, `SetFuel`, `DeleteVehicle`, lokales Event `rp_vehicles:server:serviceLost`. Gangflotteneinträge liegen in `gang_vehicles`; die Instanzen sind vorübergehende Dienstfahrzeuge. |
| Interaktion | Tablet über `RegisterKeyMapping`. Aktionen am Standort prüfen die serverseitige Ped-Position und den Routing Bucket. Das Frontend nutzt `rp_ui` für Styling, DOM-Elemente und NUI-Aufrufe. |

## Aufrufe

- **Befehl** `/gang`, Standardtaste `F7`.
- **Framework-Callback** `rp_gangs:request`. Eingabe ist `action, payload`. Ausgabe ist `true, data` oder `false, fehlercode`. Eine Spielersitzung mit geladenem und handlungsfähigem Charakter wird auf dem Server geprüft. `read` liefert die angeforderte Seite und die aktuellen Berechtigungen.
- **NUI** `request` mit `{ action, payload }` sowie `close`. Antworten folgen dem `rp_ui`-Format `{ ok, data, error }`. Lua übermittelt die Fensterereignisse `open` mit dem initialen Datensatz und `close`.
- **Server-Exports** Diese Version stellt für andere Ressourcen keine öffentlichen Schreib-Exports bereit. Aufrufe anderer Ressourcen verlaufen ausschließlich über `bridge/server.lua` und `bridge/client.lua`.

| Aktionen | Mindestrecht |
|---|---|
| `found`, `answer_invite`, `activate` | Geladener Charakter, passende Mitgliedschaft beziehungsweise Einladung und Gründungsstatus |
| `invite` | `invite` oder Leitung eines noch nicht freigegebenen Antrags |
| `remove`, `note`, `warning`, `assign_rank` | `members`, Ziel unterhalb des eigenen Rangs, niemals die Leitung |
| `transfer`, `leave` | Leitung mit Bestätigung für die Übertragung. Austritt nur für Mitglieder ohne Leitung. |
| `set_rank`, `delete_rank` | `ranks`, eigene Hierarchiegrenze und eigener Rechteumfang |
| `reserve_move` | `finances`, einer der serverseitig konfigurierten Beträge und ausreichendes Guthaben |
| `business_buy`, `business_upgrade`, `business_toggle` | `business` |
| `hq_claim`, `hq_upgrade`, `stash` | `headquarters` für HQ, `stash` für Lager |
| `fleet_buy`, `fleet_out`, `fleet_in` | `garage` und passender Standort für Spawn oder Rückgabe |
| `mission_start`, `mission_cancel`, `weekly_claim` | `missions` |
| `mission_step` | Aktives Gangmitglied, passende Schritt-ID, erforderliche Teilnehmer und serverseitige Präsenz |
| `skill`, `territory_start`, `diplomacy`, `profile` | Jeweils `skills`, `territory`, `diplomacy`, `profile`. Bei Gebietsangeboten brauchen beide Seiten zusätzlich `territory`. |
| `admin_*` | ACE `rp_gangs.admin` und Begründung |

## Schnittstellenbedarf für die volle Spezifikation

1. **Charakterkonto ↔ Gangkasse** benötigt einen idempotenten Core-Buchungsvorgang mit einer externen Buchungsreferenz und gemeinsamem Commit oder ein nachweisbar wiederanlaufbares Gegenbuchungsverfahren. Die existierenden Charakter-zu-Charakter-Transfers oder zwei getrennte Exports reichen für diese Zusicherung nicht. Darum führt diese Version nur interne, atomare Gangbuchungen und Umbuchungen zwischen Betriebsbudget und Rücklagen aus. Eine persönliche Abbuchung als Gründungsgebühr nutzt dieselbe fehlende Schnittstelle.
2. **Lagerjournal pro Gegenstand** benötigt ein Inventar-Event nach erfolgreicher Lagerbuchung mit Lager-ID, betroffenen Slots, Charakter und verbindlicher Menge. `OpenStash` meldet nur das Öffnen. Eine versionsübergreifende Rechteprüfung für jeden einzelnen Transfer würde einen serverseitigen Autorisierungshook im Inventar benötigen.
3. **Vollständig persistente Gangfahrzeuge** benötigen einen Fahrzeugbesitzertyp für Fraktionen oder eine Erweiterung des Dienstfahrzeug-Exports. Flottenregistrierung und beim Einparken gespeicherter Tankstand bleiben erhalten. Schäden, Fahrzeugweltzustand und temporäre Dienstfahrzeug-ID werden durch die vorhandenen Exports bei einem Neustart nicht erhalten.

Änderungen an `rp_core`, `rp_inventory` oder bestehenden Fahrzeug-Exports müssen nach den Projektregeln separat mit Tobias abgestimmt werden.
