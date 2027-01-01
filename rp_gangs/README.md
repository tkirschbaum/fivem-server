# rp_gangs 0.1.0

Eigenständige Ressource für den deutschsprachigen FiveM-Server `tkirschbaum/fivem-server`. Entwicklungsstand ist `main` bei `09e0581`. Das Gang-Tablet verwendet die vorhandenen NUI-Helfer von `rp_ui`. Es gibt keine zusätzlichen Lua- oder Frontend-Pakete für den Betrieb.

## Einrichten

1. Den Ordner `rp_gangs` in den Ressourcenordner der **Testinstanz** kopieren. Der Ordnername ist Bestandteil der Callback-Namen und der Registrierung bei FiveM.
2. OneSync und den vorhandenen MariaDB-Zugang über `oxmysql` verwenden. Die Ressource braucht `rp_core`, `rp_ui`, `rp_characters`, `rp_inventory` und `rp_vehicles` aus dem Projekt. Auf dem geprüften Stand sind das Core 1.4.0, UI 1.4.0, Charaktere 1.3.0, Inventar 1.11.0 und Fahrzeuge 1.3.0.
3. In der Testkonfiguration nach den Abhängigkeiten `ensure rp_gangs` setzen. Beim Start führt die Ressource [Migration 001](database/001.sql) aus und schreibt ihre Version in `gang_migrations`. Der bestehende Core muss seine Tabelle `characters` bereits angelegt haben. Die Ressource auf einer einzelnen FXServer-Instanz pro Datenbankschema betreiben.
4. Für das Admin-Tablet den vorgesehenen ACE-Principals `rp_gangs.admin` gewähren, zum Beispiel `add_ace group.admin rp_gangs.admin allow`. Das Tablet öffnet mit `F7` oder `/gang`. Die Taste ist in FiveM umbelegbar.
5. Unter `config/rules.lua` die Startorte und Stellplätze auf der Testkarte ablaufen und auf Bodenhöhe und Zufahrt prüfen.

Die zentrale Projekt-`.gitignore` ignoriert `*.sql`. Falls Tobias das Modul in das Server-Repository übernimmt, muss er die versionierte Quellmigration `rp_gangs/database/001.sql` ausdrücklich aufnehmen. Die beiden SQL-Dateien unter `tests/` sind Testfixtures. Ein Produktionsdump gehört laut Projektregeln nicht in den Pull Request.

## Ablauf im Spiel

- **Gründung.** Charakter öffnet das Tablet und beantragt eine Gang. Die Leitung kann weitere Spieler per Server-ID einladen. Diese bestätigen unabhängig über ihr Tablet. Ab der eingestellten Mindestgröße kann ein Admin den Antrag freigeben. Bei ausgeschalteter Freigabepflicht kann die Leitung einen Antrag nach Erreichen der Mindestgröße abschließen. Administrativ angelegte Gangs können bei erfüllter Mindestgröße direkt aktiv sein.
- **Mitglieder.** Leitung und berechtigte Ränge verwalten Einladungen, Entlassungen, Rangzuordnung, Verwarnungen und Notizen. Mitglieder können austreten. Die Führung kann übertragen werden. Der Einstiegsrang `Recruit` ist geschützt und erhält keine Rechte.
- **Erste Einnahmen.** Als Leitung an den Startpunkt eines Auftrags gehen, Auftrag starten und die im Tablet gezeigten Ziele ablaufen. Eine erfolgreiche Abgabe schreibt Guthaben, XP, Reputation und den Abschluss gemeinsam. Das Wochenziel zählt abgeschlossene Aufträge ab Montag UTC.
- **HQ und Flotte.** Am konfigurierten Standort ein freies HQ übernehmen. Am Lagerpunkt das Inventar öffnen. Nach Erreichen des Freischaltlevels und mit ausreichendem Betriebsbudget Fahrzeuge im Tablet kaufen. Aus- und Einparken erfolgt am konfigurierten Stellplatz. Vor dem Einparken müssen alle Spieler aussteigen.
- **Gebiet und Diplomatie.** Während des UTC-Konfliktfensters mit genügend Mitgliedern im Polygon einen Anspruch eröffnen. Bei bestehenden Eigentümern müssen genügend Verteidiger online sein. Über Diplomatie lassen sich Bündnisse, Waffenstillstände, Friedensangebote und Gebietsübergaben verwalten.
- **Verwaltung.** Admins sehen eine eigene Tablet-Seite. Dort können sie Gangs anlegen, bearbeiten, genehmigen und archivieren, Mitglieder und XP korrigieren, Gebiete zuweisen, Konflikte und Missionen beenden, Betriebe freigeben und die letzten Logeinträge durchsuchen. Änderungen verlangen eine Begründung. Eine Auflösung archiviert die Gang, beendet die laufenden Aktivitäten und gibt belegte Gebiete, Betriebe und das HQ frei.

## Konfiguration und Betrieb

| Datei oder Einstellung | Inhalt |
|---|---|
| `config/general.lua` | Sprache für Tablet und Systemhinweise, Befehl und Taste |
| `config/rules.lua` → `features` | Gebiete, Geschäfte, Diplomatie, HQ, Garage und Missionen getrennt abschaltbar. Die Garage braucht ein aktiviertes HQ. |
| `founding`, `permissions`, `logos` | Selbstgründung, Freigabe, Grenzen, gemessene Spielzeit, erlaubte Rechte und lokale Logos. Spielzeit wird ab Installation erfasst. |
| `levels`, `skills`, `weekly`, `seasonDays` | 50 konfigurierbare XP-Schwellen, Kosten, Höchststufen, Voraussetzungen, wöchentliches Ziel und Saisonlänge |
| `territories` | ID, Polygonpunkte im Uhrzeiger- oder Gegenuhrzeigersinn, Höhenband, UTC-Konfliktfenster, Mindestbesetzung, Fortschritt, Schutz und Verfall |
| `businesses`, `reserveAmounts` | Kosten, Produktionsrate, Lagerkapazität, Nachfrage, Einnahmeobergrenzen, Intervalle und feste Umbuchungsbeträge |
| `headquarters`, `garage` | Standorte, Lagergrenzen, Stellplätze, Winkel, Fahrzeugmodelle und Preise |
| `missions` | Vorlagen mit Stufen, Reputation, Teilnahmezahl, Dauer, Wartezeiten, Zielkoordinaten und serverseitigen Belohnungen |
| `web/locales.js` | Deutsche und englische Tablet-Texte. Standort- und Geschäftsnamen liegen in der Serverkonfiguration. |
| `rp_gangs_discord_webhook` | Optionaler serverseitiger Convar. Ohne Wert bleibt der Versand aus. Webhook darf nur auf eine Discord-Webhook-URL zeigen. Übertragen werden generische Aktionsnamen aus abgeschlossenen Buchungen. Zugangsdaten gehören in die private Serverkonfiguration. |

Geschäftstakte holen ausgefallene Takte nach einem Neustart nicht nach. Gebietsbesitz und Einfluss bleiben bestehen. Ein gerade laufender Eroberungsfortschritt ist an die aktuelle Serverlaufzeit gebunden.

Siehe auch [Framework-Bridge, Schnittstellen und Rechte](INTEGRATION.md) und [Testprotokoll und Einschränkungen](TESTS.md).
