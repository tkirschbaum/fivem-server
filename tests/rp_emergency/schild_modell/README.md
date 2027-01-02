# Modell der Autobahnschilder

Selbst erzeugt, keine fremden Dateien. `modell.py` beschreibt Mast, Traverse und Tafel, `Umwandeln.cs` macht daraus die Spieldateien in `rp_emergency/stream` und liest sie zur Kontrolle wieder ein.

```
pip install szio pillow numpy
python modell.py xml
dotnet run -- xml <repo>/rp_emergency/stream
```
