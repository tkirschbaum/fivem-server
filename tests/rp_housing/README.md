# Tests rp_housing

- `housing.lua` Server mit MariaDB. `rp_vehicles`, `rp_jobs`, `rp_emergency` und `rp_phone` sind nachgestellt.
- `housing_client.lua` Client ohne Datenbank.
- `housing_ui.js` bedient die Oberfläche und macht Bilder: `node housing_ui.js <Ordner mit den Skripten> <Zielordner>` (Playwright).

Die Garage am Haus prüfen `tests/rp_vehicles/vehicles.lua` und `vehicles_client.lua`.
