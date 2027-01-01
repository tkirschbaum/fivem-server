# Tests

Die Tests bilden die FiveM-Umgebung in Lua nach (`rp_inventory/fx.lua`) und nutzen eine echte MariaDB. Sie ersetzen nicht den Test im Spiel.

Gebraucht werden Lua 5.4 mit `cjson` und `luasql-mysql` sowie eine lokale MariaDB mit einer leeren Testdatenbank `t`, Benutzer `t`, Passwort `t`. `TESTDB` wählt eine andere Datenbank. Nie die Datenbank des Servers nehmen.

Die Testdateien erwarten die Skriptordner eine Ebene über sich. Deshalb einen Arbeitsordner anlegen, in den die Testdateien kopiert werden:

```bash
mkdir /tmp/w && ln -s "$PWD"/rp_* /tmp/w/ && mkdir /tmp/w/t
cp tests/rp_inventory/*.lua tests/rp_vehicles/*.lua /tmp/w/t/   # Grundlage für alle Tests
cp tests/rp_shops/*.lua /tmp/w/t/                       # die gewünschten Tests
cd /tmp/w/t && lua5.4 shops.lua
```

`*_client.lua` prüft den Client ohne Datenbank. `*_ui.js` macht Bilder der Oberfläche und braucht `puppeteer-core` und Chrome; manche Pfade darin sind fest eingetragen und müssen angepasst werden.

Für ein neues Skript: `tests/rp_<name>/` nach dem Vorbild von `tests/rp_emergency`.
