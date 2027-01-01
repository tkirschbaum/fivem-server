# rp_cars

Zusätzliche Fahrzeugmodelle, nur Modelle und Werte, keine Spiellogik. In der `server.cfg`: `ensure rp_cars`.

Neues Auto: `.yft` und `.ytd` nach `stream/<modell>/`, die `.meta`-Dateien nach `data/<modell>/`, Namen in `names.lua`, dazu eine Zeile in `rp_vehicles/shared/catalog.lua`. Erst damit kennt `/auto` das Modell. Zum Verkauf beim Händler zusätzlich `rp_dealer/shared/prices.lua`.
Eine `.ytd` sollte höchstens 16 MB Grafikspeicher brauchen, sonst drohen Texturfehler.

| Modell | Auto | Herkunft |
|---|---|---|
| `c63w205` | Mercedes-AMG C63 S (2017) | SaleeN's Mod Garage & SMGaming, Add-on von ahmeda1999. Texturen von 96 auf 16 MB verkleinert, `carcols.meta` weggelassen (unbenutzt) |
