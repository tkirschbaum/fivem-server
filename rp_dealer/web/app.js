const $ = (id) => document.getElementById(id);
const { el } = UI;

const MESSAGES = {
    insufficient_funds: 'Dafür reicht dein Geld nicht. Bezahle anders oder wähle ein günstigeres Fahrzeug.',
    delivery_pending: 'Das Fahrzeug ist bezahlt, die Lieferung dauert aber noch. Es steht in ein paar Minuten in deiner Garage. Kaufe es nicht noch einmal.',
    payment_pending: 'Dein Fahrzeug ist verkauft. Das Geld kommt in ein paar Minuten auf dein Konto.',
    database_error: 'Das hat gerade nicht geklappt. Warte ein paar Minuten und sieh nach, bevor du es noch einmal versuchst.',
    timeout: 'Der Server antwortet nicht. Sieh in der Garage nach, bevor du es noch einmal versuchst.',
    not_here: 'Das Fahrzeug steht nicht mehr beim Autohaus.',
    not_owner: 'Das Fahrzeug gehört dir nicht mehr.',
    occupied: 'Im Fahrzeug sitzt noch jemand.',
    price_changed: 'Der Zustand des Fahrzeugs hat sich geändert. Öffne das Autohaus noch einmal für den neuen Preis.',
    spawn_failed: 'Die Probefahrt konnte nicht starten. Versuche es gleich noch einmal.',
    too_far: 'Du bist zu weit weg.',
    busy: 'Einen Moment noch.',
};
const ALL = 'Alle';
const CLASSES = ['Kleinwagen', 'Limousine', 'Sportwagen', 'Muscle-Car', 'Supersportwagen', 'SUV', 'Pick-up', 'Transporter', 'Motorrad'];
const STATS = [
    ['speed', 'Höchsttempo', (value) => `${value} km/h`],
    ['acceleration', 'Beschleunigung'],
    ['braking', 'Bremsen'],
    ['traction', 'Bodenhaftung'],
    ['trunk', 'Kofferraum', (value) => (value ? `${value} Plätze` : 'Keiner')],
    ['tank', 'Tank', (value) => `${value} Liter`],
];

let shop = null;
let best = {};
let selling = false;
let group = ALL;
let search = '';
let chosen = null;     // Modell beim Kaufen
let chosenOwn = null;  // eigenes Fahrzeug beim Verkaufen
let reference = null;  // Modell zum Vergleichen
let colour = 111;
let account = 'bank';
let confirming = false;
let error = null;
let waiting = false;

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const button = (label, onclick, kind = '', props = {}) => el('button', { class: `ui-btn ${kind}`, type: 'button', onclick, disabled: waiting, ...props }, label);
const segment = (options, value, onpick, name = '') => el('div', { class: `ui-segment ${name}` },
    options.map(([key, label]) => el('button', { type: 'button', 'aria-pressed': String(key === value), onclick: () => onpick(key) }, label)));
const errorNode = () => error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, MESSAGES[error] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.');
const valueOf = (entry, key) => (key in entry.stats ? entry.stats[key] : entry[key]);
const byModel = (model) => shop.models.find((entry) => entry.model === model);

function setup(data) {
    shop = { ...data, models: list(data.models), own: list(data.own) };
    shop.models.sort((a, b) => a.price - b.price || a.label.localeCompare(b.label, 'de'));
    best = Object.fromEntries(STATS.map(([key]) => [key, Math.max(...shop.models.map((entry) => valueOf(entry, key)), 0.001)]));
}

const matching = () => {
    const words = search.toLowerCase().split(/\s+/).filter(Boolean);
    return shop.models.filter((entry) => (group === ALL || entry.class === group) && words.every((word) => entry.label.toLowerCase().includes(word)));
};

// Ausstellungsfahrzeug passend zur Auswahl
let sent = null;
function preview() {
    const own = selling && shop.own.find((vehicle) => vehicle.id === chosenOwn);
    const next = selling ? { model: own ? own.model : null, colour: own ? own.colour ?? 111 : 111 } : { model: chosen, colour };
    const text = JSON.stringify(next);
    if (text === sent) return;
    sent = text;
    UI.post('show', next);
}

async function send(name, data) {
    if (waiting) return;
    waiting = true;
    error = null;
    render();
    const res = await UI.post(name, data);
    waiting = false;
    confirming = false;
    if (!shop) return;
    if (!res.ok) error = res.error || 'internal_error';
    else if (res.data) setup({ ...shop, ...res.data });
    render();
}

const change = (fn) => () => { if (waiting) return; fn(); error = null; confirming = false; render(); };

// Liste --------------------------------------------------------------------------------

function modelNode(entry) {
    return el('li', {}, el('button', { class: 'ui-item', type: 'button', 'aria-pressed': String(entry.model === chosen), onclick: change(() => { chosen = entry.model; }) },
        el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, entry.label), el('span', { class: 'ui-item__sub' }, entry.class)),
        el('span', { class: 'price' }, UI.money(entry.price))));
}

function ownNode(vehicle) {
    return el('li', {}, el('button', { class: 'ui-item', type: 'button', 'aria-pressed': String(vehicle.id === chosenOwn), onclick: change(() => { chosenOwn = vehicle.id; }) },
        el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, vehicle.label), el('span', { class: 'ui-item__sub' }, vehicle.plate)),
        el('span', { class: 'price' }, UI.money(vehicle.price))));
}

// Suchfeld und Liste bleiben stehen, nur ihr Inhalt wechselt. So gehen Eingabe und Scrollstand nicht verloren.
const input = el('input', { class: 'ui-input', type: 'text', placeholder: 'Fahrzeug suchen', 'aria-label': 'Fahrzeug suchen', maxlength: 30, oninput: () => { search = input.value; rows.scrollTop = 0; change(() => {})(); } });
const rows = el('div', { class: 'ui-body scroll' });
const head = el('header', { class: 'ui-header' });
const filters = el('div', { class: 'filters' });
const mode = el('div');
const classes = el('div');
filters.append(mode, input, classes);
$('list').append(head, filters, rows);

function renderList() {
    const entries = selling ? shop.own : matching();
    const count = entries.length === 1 ? '1 Fahrzeug' : `${entries.length} Fahrzeuge`;
    head.replaceChildren(
        el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, shop.label), el('p', { class: 'ui-subtitle' }, count)),
        button([el('span', { class: 'key' }, 'ESC'), 'Schließen'], close));
    mode.replaceChildren(segment([[false, 'Kaufen'], [true, 'Verkaufen']], selling, (value) => change(() => { selling = value; rows.scrollTop = 0; })()));
    input.hidden = classes.hidden = selling;
    const present = CLASSES.filter((name) => shop.models.some((entry) => entry.class === name));
    classes.replaceChildren(segment([ALL, ...present].map((name) => [name, name]), group, (value) => change(() => { group = value; rows.scrollTop = 0; })(), 'classes'));

    const top = rows.scrollTop;
    rows.replaceChildren(entries.length ? el('ul', { class: 'ui-list' }, entries.map(selling ? ownNode : modelNode))
        : el('p', { class: 'empty ui-muted' }, selling ? 'Vor dem Autohaus steht keines deiner Fahrzeuge. Parke das Fahrzeug, das du verkaufen willst, draußen und steig aus.' : 'Kein Fahrzeug gefunden.'));
    rows.scrollTop = top;
}

// Rechts: Werte, Vergleich, Farbe, Kauf ----------------------------------------------------

function meter(value, key, label, other) {
    const node = UI.meter({ icon: '', label });
    node.querySelector('.ui-icon').remove();
    node.set(Math.max(0, Math.min(100, Math.round(value / best[key] * 100))));
    if (other) node.classList.add('other');
    return node;
}

function statNode(entry, other, [key, label, format]) {
    const text = (value) => (format ? format(value) : `${Math.round(value / best[key] * 100)} %`);
    const value = valueOf(entry, key);
    return el('div', { class: 'stat' },
        el('div', { class: 'stat__top' }, el('span', { class: 'ui-muted' }, label),
            el('span', { class: 'stat__values' }, other && el('span', { class: 'ui-muted' }, text(valueOf(other, key))), el('strong', {}, text(value)))),
        meter(value, key, label), other && meter(valueOf(other, key), key, `${label}: ${other.label}`, true));
}

function compareNode(entry, other) {
    if (reference === entry.model) {
        return el('div', { class: 'ui-notice compare' }, el('span', {}, 'Zum Vergleich gemerkt. Wähle links ein anderes Fahrzeug.'), button('Aufheben', change(() => { reference = null; })));
    }
    if (other) return el('div', { class: 'ui-notice compare' }, el('span', {}, el('span', { class: 'ui-muted' }, 'Grau: '), `${other.label}, ${UI.money(other.price)}`), button('Aufheben', change(() => { reference = null; })));
    return button('Zum Vergleich merken', change(() => { reference = entry.model; }));
}

function detailsHeader(title, subtitle, price) {
    return el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h2', { class: 'ui-title' }, title), el('p', { class: 'ui-subtitle' }, subtitle)), el('span', { class: 'ui-title price' }, UI.money(price)));
}

function buyNodes(entry) {
    const other = reference && reference !== entry.model ? byModel(reference) : null;
    const chosenColour = shop.colours.find((item) => item.id === colour);
    const body = el('div', { class: 'ui-body scroll sections' },
        el('div', { class: 'stats' }, STATS.map((stat) => statNode(entry, other, stat))),
        compareNode(entry, other),
        el('div', { class: 'ui-field' }, el('span', { class: 'ui-label' }, `Farbe: ${chosenColour.label}`),
            el('div', { class: 'colours' }, shop.colours.map((item) => el('button', {
                class: 'colour', type: 'button', title: item.label, 'aria-label': item.label, 'aria-pressed': String(item.id === colour), style: `background:${item.hex}`, onclick: change(() => { colour = item.id; }),
            })))),
        el('div', { class: 'ui-field' }, el('span', { class: 'ui-label' }, 'Bezahlen mit'),
            segment([['cash', 'Bargeld'], ['bank', 'Bankkonto']], account, (value) => change(() => { account = value; })())));
    const footer = confirming
        ? [el('p', { class: 'ui-notice' }, `${entry.label} in ${chosenColour.label} für ${UI.money(entry.price)} ${account === 'cash' ? 'bar bezahlen' : 'vom Bankkonto bezahlen'}?`),
            el('div', { class: 'actions__row' }, button('Zurück', change(() => {})), button(waiting ? 'Wird gekauft' : 'Jetzt kaufen', () => send('buy', { model: entry.model, colour, account }), 'ui-btn--confirm'))]
        : [errorNode(), el('div', { class: 'actions__row' }, button('Probefahrt', () => send('test', { model: entry.model, colour })),
            button('Kaufen', () => { error = null; confirming = true; render(); }, 'ui-btn--confirm'))];
    return [detailsHeader(entry.label, entry.class, entry.price), body, el('footer', { class: 'ui-footer' }, el('div', { class: 'actions ui-btn--grow' }, footer))];
}

function sellNodes(vehicle) {
    const facts = [['Kennzeichen', vehicle.plate], ['Neupreis', UI.money(vehicle.new)], ['Motor', `${vehicle.engine} %`], ['Karosserie', `${vehicle.body} %`]];
    const body = el('div', { class: 'ui-body scroll sections' },
        el('dl', { class: 'ui-facts' }, facts.map(([name, value]) => el('div', {}, el('dt', {}, name), el('dd', {}, value)))),
        el('p', { class: 'ui-notice' }, 'Räum vorher den Kofferraum aus. Was darin liegt, geht mit dem Fahrzeug weg.'),
        el('p', { class: 'ui-muted' }, 'Du bekommst die Hälfte des Neupreises, bei Schäden weniger. Das Geld kommt auf dein Bankkonto.'));
    const footer = confirming
        ? [el('p', { class: 'ui-notice' }, `${vehicle.label} (${vehicle.plate}) samt Inhalt für ${UI.money(vehicle.price)} verkaufen?`),
            el('div', { class: 'actions__row' }, button('Zurück', change(() => {})), button(waiting ? 'Wird verkauft' : 'Jetzt verkaufen', () => send('sell', { id: vehicle.id, price: vehicle.price }), 'ui-btn--confirm'))]
        : [errorNode(), button('Verkaufen', () => { error = null; confirming = true; render(); }, 'ui-btn--confirm')];
    return [detailsHeader(vehicle.label, vehicle.class, vehicle.price), body, el('footer', { class: 'ui-footer' }, el('div', { class: 'actions ui-btn--grow' }, footer))];
}

function render() {
    if (!shop) return;
    if (selling) {
        if (!shop.own.some((vehicle) => vehicle.id === chosenOwn)) chosenOwn = shop.own.length ? shop.own[0].id : null;
    } else {
        const entries = matching();
        if (entries.length && !entries.some((entry) => entry.model === chosen)) chosen = entries[0].model;
    }
    renderList();
    const own = selling && shop.own.find((vehicle) => vehicle.id === chosenOwn);
    const entry = !selling && byModel(chosen);
    const top = $('details').querySelector('.scroll')?.scrollTop || 0;
    // Nach dem letzten Verkauf ist rechts nichts mehr, der Fehlertext muss trotzdem sichtbar sein.
    $('details').hidden = !own && !entry;
    $('details').replaceChildren(...(own ? sellNodes(own) : entry ? buyNodes(entry) : []));
    if (top) $('details').querySelector('.scroll').scrollTop = top;
    preview();
}

function close() { if (!waiting) UI.post('close'); }

UI.on('open', (data) => {
    setup(data);
    selling = confirming = waiting = false;
    error = sent = reference = null;
    search = input.value = '';
    $('stage').hidden = $('list').hidden = false;
    render();
});
UI.on('close', () => {
    shop = null;
    waiting = false;
    $('stage').hidden = $('list').hidden = $('details').hidden = true;
});

UI.on('hint', (data) => {
    $('hint').hidden = !data;
    if (data) $('hint').replaceChildren(el('span', { class: 'key' }, data.key), data.text);
});

let ticking = null;
UI.on('clock', (seconds) => {
    clearInterval(ticking);
    $('clock').hidden = !seconds;
    if (!seconds) return;
    const end = performance.now() + seconds * 1000;
    const time = el('strong');
    const update = () => {
        const left = Math.max(0, Math.ceil((end - performance.now()) / 1000));
        time.textContent = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`;
    };
    $('clock').replaceChildren(el('span', {}, 'Probefahrt'), time, el('span', { class: 'ui-muted' }, 'Aussteigen beendet sie'));
    update();
    ticking = setInterval(update, 250);
});

document.addEventListener('keydown', (event) => {
    if (event.key !== 'Escape' || !shop) return;
    if (confirming && !waiting) change(() => {})(); else close();
});

// Ziehen dreht, Mausrad zoomt. Höchstens eine Nachricht je Bild.
const stage = $('stage');
let dragX = null;
let turned = 0;
let queued = false;
stage.addEventListener('pointerdown', (event) => { dragX = event.clientX; stage.setPointerCapture(event.pointerId); });
stage.addEventListener('pointermove', (event) => {
    if (dragX === null) return;
    turned += (event.clientX - dragX) * 0.4;
    dragX = event.clientX;
    if (queued) return;
    queued = true;
    requestAnimationFrame(() => { queued = false; UI.post('turn', { delta: turned }); turned = 0; });
});
const release = () => { dragX = null; };
stage.addEventListener('pointerup', release);
stage.addEventListener('pointercancel', release);
stage.addEventListener('wheel', (event) => UI.post('zoom', { delta: event.deltaY > 0 ? 0.08 : -0.08 }), { passive: true });

UI.post('ready');
