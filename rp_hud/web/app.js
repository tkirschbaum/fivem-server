const $ = (id) => document.getElementById(id);

// row: Feld (id), in dem der Balken steht. Ohne Wert bleibt er ausgeblendet und die anderen teilen sich den Platz.
const METERS = [
    { key: 'health', row: 'bars', icon: 'heart', label: 'Leben' },
    { key: 'armour', row: 'bars', icon: 'shield', label: 'Rüstung', neverCritical: true },
    { key: 'hunger', row: 'bars', icon: 'food', label: 'Hunger' },
    { key: 'thirst', row: 'bars', icon: 'drop', label: 'Durst' },
    { key: 'fuel', row: 'vehicle', icon: 'fuel', label: 'Tank' },
];

// Rundes Tempolimit-Schild. Die Zahl wird nach ihrer sichtbaren Form zentriert, nicht nach
// der Textzeile: Ziffern haben je nach Schrift ungleiche Ränder und säßen sonst schief.
function createSign() {
    const SIZE = 46, MAX_WIDTH = 60; // in Einheiten des 100 x 100 großen Schildes
    const make = (tag, attributes) => {
        const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
        for (const key in attributes) node.setAttribute(key, attributes[key]);
        return node;
    };
    const svg = make('svg', { class: 'sign', viewBox: '0 0 100 100', role: 'img' });
    const number = make('text', { class: 'sign__number', 'font-size': SIZE });
    svg.append(make('circle', { class: 'sign__edge', cx: 50, cy: 50, r: 49 }), make('circle', { class: 'sign__ring', cx: 50, cy: 50, r: 41.5 }), number);
    const canvas = document.createElement('canvas').getContext('2d');
    let shown;

    function draw() {
        const text = String(shown);
        canvas.font = `600 ${SIZE * 10}px ${getComputedStyle(document.body).fontFamily}`;
        const ink = canvas.measureText(text);
        const left = -ink.actualBoundingBoxLeft / 10, right = ink.actualBoundingBoxRight / 10;
        const up = ink.actualBoundingBoxAscent / 10, down = ink.actualBoundingBoxDescent / 10;
        const narrow = Math.min(1, MAX_WIDTH / (right - left)); // dreistellige Zahlen schmaler, wie auf echten Schildern
        number.textContent = text;
        number.setAttribute('transform', `translate(${50 - narrow * (left + right) / 2} ${50 + (up - down) / 2}) scale(${narrow} 1)`);
        svg.setAttribute('aria-label', `Tempolimit ${text}`);
    }

    svg.set = (value) => {
        svg.toggleAttribute('hidden', value == null);
        if (value == null || value === shown) return;
        shown = value;
        draw();
        // Ist die Schrift noch nicht geladen, danach neu ausmessen
        document.fonts.load(`600 ${SIZE}px "RP Inter"`).then(draw);
    };
    return svg;
}

let critical = 20;
const meters = METERS.map((entry) => ({ ...entry, node: UI.meter(entry) }));
const speed = UI.el('strong', { class: 'ui-number' });
const limit = createSign();
const street = UI.el('span', { class: 'street__name' });

$('vehicle').append(
    UI.el('div', { class: 'speed' }, limit,
        UI.el('div', { class: 'speed__value' }, speed, UI.el('span', { class: 'ui-muted' }, 'km/h'))),
);
for (const { row, node } of meters) $(row).append(node);
const voice = UI.el('span');
$('voice').append(UI.icon('mic'), voice);
$('street').append(UI.icon('pin'), street);

UI.on('update', (state) => {
    $('hud').hidden = !state.visible;
    if (!state.visible) return;

    for (const name of ['right', 'bottom']) $('hud').style.setProperty(`--${name}`, state[name]);
    for (const { key, node, neverCritical } of meters) {
        const value = state[key];
        node.hidden = value == null;
        if (value != null) node.set(value, !neverCritical && value <= critical);
    }
    $('place').hidden = state.street == null && state.voice == null;
    $('corner').hidden = $('place').hidden && state.speed == null;
    $('vehicle').hidden = state.speed == null;
    speed.textContent = state.speed ?? '';
    limit.set(state.limit);
    $('corner').classList.toggle('beside-phone', Boolean(state.besidePhone));
    $('voice').hidden = state.voice == null;
    $('voice').classList.toggle('voice--talking', Boolean(state.talking));
    voice.textContent = state.voice ?? '';
    $('street').hidden = state.street == null;
    street.textContent = state.street ?? '';
});

UI.post('ready').then((res) => { if (res.ok) critical = res.data.critical; });
