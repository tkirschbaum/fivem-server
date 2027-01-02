# rp_ui

Gemeinsames Design für alle Oberflächen. Farben, Schrift und Bausteine werden nur hier geändert und gelten dann überall.

## Einbinden

`fxmanifest.lua` des Skripts: `dependency 'rp_ui'`, `ui_page 'web/index.html'` und die eigenen Dateien unter `files`.

```html
<link rel="stylesheet" href="https://cfx-nui-rp_ui/ui.css">
<link rel="stylesheet" href="style.css">
<script src="https://cfx-nui-rp_ui/ui.js"></script>
<script src="app.js"></script>
```

In `style.css` des Skripts steht nur die Anordnung (Größe, Position). Farben immer über `var(--ui-...)`.
Nie `color-scheme` setzen: Der Hintergrund würde im Spiel undurchsichtig.

## Regeln

- Blau = ausgewählt, Grün = die eine bestätigende Aktion, Rot = löschen und Fehler. Sonst Grau.
- Ein Fenster hat Kopf (`ui-header`: Titel, darunter eine kurze Zeile), Inhalt (`ui-body`) und Fuß (`ui-footer`) mit den Aktionen.
- Knöpfe sagen, was passiert ("Charakter löschen", nicht "OK"). Texte auf Deutsch, per Du, normale Groß- und Kleinschreibung.
- Fehler stehen dort, wo sie entstehen, und sagen, was zu tun ist.
- Größen in `rem`, damit alles mit der Auflösung wächst.
- Steht das Fenster über dem Spiel statt vor einer eigenen Kameraszene, den Hintergrund mit `TriggerScreenblurFadeIn(200)` weichzeichnen und mit `TriggerScreenblurFadeOut(200)` zurücksetzen.

## Bausteine (`ui.css`)

| Klasse | Zweck |
|---|---|
| `ui-window`, `ui-header`, `ui-heading`, `ui-title`, `ui-subtitle`, `ui-body`, `ui-footer` | Fenster |
| `ui-btn` mit `--primary` (Hauptaktion am ausgewählten Eintrag), `--confirm`, `--danger`, `--icon`, `--grow` | Knöpfe |
| `ui-list`, `ui-item` mit `aria-pressed="true"`, `ui-item--add`, `ui-item__text/__title/__sub` | Auswahlliste |
| `ui-facts` (`dl > div > dt + dd`) | Wertepaare |
| `ui-form`, `ui-field`, `ui-label`, `ui-input` mit `aria-invalid="true"`, `ui-hint`, `ui-hint--error` | Formular |
| `ui-segment` mit Knöpfen und `aria-pressed` | Umschalter |
| `ui-group` | Zwischenüberschrift im Fenster |
| `ui-notice`, `ui-notice--error` | Hinweis |
| `ui-panel` | Kleines Feld für dauerhafte Anzeigen über dem Spiel |
| `ui-meter` mit `--critical` | Balken von 0 bis 100 mit Symbol, am besten über `UI.meter` |

## Helfer (`ui.js`)

- `UI.on('open', (data) => {})` empfängt `SendNUIMessage({ action = 'open', data = {...} })`
- `await UI.post('name', data)` ruft `RegisterNUICallback('name', ...)` auf. Antwort immer `{ ok, data, error }`.
- `UI.el(tag, props, ...kinder)`, `UI.icon(name)`, `UI.money(500)`, `UI.date('1998-04-12')`
- `UI.slider({ label, values oder min/max/step, value, arrows, format, colors, onchange })`: Regler, auf Wunsch mit Pfeilen oder Farbverlauf
- `UI.meter({ icon, label })`: Balken, neuer Wert mit `.set(80, istKritisch)`

Beispiele: `rp_characters` (Liste, Formular), `rp_appearance` (Reiter, Regler), `rp_hud` (Balken).

Seiten, die als App im Handy laufen (`rp_phone`), melden Tippen und Esc über `ui.js` von selbst und bekommen das Aussehen des Handys (Klasse `in-phone`, `rp_phone/web/app.css`).
