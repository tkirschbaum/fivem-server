# Fahrzeuge und Garagen: Entwurf (31.12.2026, von Tobias freigegeben)

**Ziel:** Jeder Charakter besitzt eigene Fahrzeuge, die es immer genau einmal gibt.

- Eine Zeile in `vehicles` = ein Fahrzeug. `state` ist `garage`, `world` oder `impound`. Das Fahrzeug im Spiel ist nur die Anzeige dieser Zeile; im Arbeitsspeicher gibt es je Zeile höchstens eine Entity.
- Abgestellte Fahrzeuge bleiben stehen, auch nach einem Neustart. Nach 120 Minuten ohne Insassen (Besitzer online oder nicht) geht es zum Abschlepphof, Wracks nach 5 Minuten. Zeit, in der der Server aus ist, zählt nicht.
- Jedes Fahrzeug ist in jeder Garage abholbar, nur durch den Besitzer.
- Schlüssel sind Items (`keys`) am Schlüsselbund (neues Fach im Inventar, 10 Plätze). Wer einen passenden Schlüssel hat, kann auf-/zuschließen und fahren.
- Kofferraum: Lager über `rp_inventory`, nur bei aufgeschlossenem Fahrzeug, Größe je Modell.
- Tank rechnet der Server aus der gefahrenen Strecke.
- Verkehrsautos: fahrbar, nicht einparkbar.
- Nicht enthalten: Händler, Werkstatt, Tuning, Boote und Fluggeräte.

**Verworfen:** Fahrzeuge nur in Garagen speichern (weniger echt); Schlüsselbund als einzelnes Item mit Liste (einzelne Schlüssel ließen sich nicht weitergeben).
