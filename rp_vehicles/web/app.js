const $ = (id) => document.getElementById(id);
const { el } = UI;

const MESSAGES = {
    blocked: 'Die Ausfahrt ist blockiert. Warte kurz oder mach den Platz frei.',
    insufficient_funds: 'Dafür reicht dein Geld nicht.',
    no_space: 'Du hast keinen Platz für den Schlüssel.',
    too_heavy: 'Du trägst zu viel für den Schlüssel.',
    occupied: 'Gerade sitzt jemand darin.',
    too_early: 'Das Fahrzeug wurde gerade erst bewegt.',
    too_far: 'Du bist zu weit weg.',
    busy: 'Einen Moment noch.',
    tank_full: 'Der Tank ist voll.',
    not_here: 'Das Fahrzeug steht nicht mehr hier.',
    not_found: 'Das Fahrzeug ist nicht mehr da.',
    timeout: 'Der Server antwortet nicht. Versuche es gleich noch einmal.',
    spawn_failed: 'Das Fahrzeug konnte nicht bereitgestellt werden. Versuche es gleich noch einmal.',
};
const PLACES = { garage: 'In der Garage', world: 'Steht draußen', impound: 'Auf dem Abschlepphof' };
const REASONS = { parked: 'Zu lange abgestellt', wreck: 'Zerstört gefunden', lost: 'Verloren gegangen', called: 'Von dir gerufen' };

let garage = null;
let pump = null;
let chosen = null;
let account = 'cash';
let error = null;
let waiting = false;

const button = (label, onclick, kind = '', props = {}) => el('button', { class: `ui-btn ${kind}`, type: 'button', onclick, ...props }, label);
const facts = (rows) => el('dl', { class: 'ui-facts' }, rows.filter(Boolean).map(([name, value]) => el('div', {}, el('dt', {}, name), el('dd', {}, value))));
const errorNode = () => error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, MESSAGES[error] || 'Das hat nicht geklappt.');
const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen

function payNode() {
    const choice = (value, label) => el('button', { type: 'button', 'aria-pressed': String(account === value), onclick: () => { account = value; error = null; render(); } }, label);
    return el('div', { class: 'ui-field' }, el('span', { class: 'ui-label' }, 'Bezahlen mit'), el('div', { class: 'ui-segment' }, choice('cash', 'Bargeld'), choice('bank', 'Bankkonto')));
}

async function send(name, data) {
    if (waiting) return;
    waiting = true;
    error = null;
    const res = await UI.post(name, data);
    waiting = false;
    if (!res.ok) error = res.error || 'internal_error';
    else if (res.data) garage = res.data;
    render();
}

function header(title, subtitle) {
    return el('header', { class: 'ui-header' },
        el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, title), subtitle && el('p', { class: 'ui-subtitle' }, subtitle)),
        button([el('span', { class: 'key' }, 'ESC'), 'Schließen'], close));
}

// Garage und Abschlepphof --------------------------------------------------------------

const shown = () => list(garage.vehicles).filter((vehicle) => !garage.impound || vehicle.state !== 'garage');

function vehicleNode(vehicle) {
    return el('li', {}, el('button', {
        class: 'ui-item', type: 'button', 'data-id': vehicle.id, 'aria-pressed': String(vehicle.id === chosen), onclick: () => { chosen = vehicle.id; error = null; render(); },
    }, el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, vehicle.label), el('span', { class: 'ui-item__sub' }, PLACES[vehicle.state])),
    el('span', { class: 'plate' }, vehicle.plate)));
}

function actionsNode(vehicle) {
    const take = (label) => button(label, () => send('take', { id: vehicle.id, account }), 'ui-btn--confirm');
    if (garage.impound) {
        if (vehicle.state === 'world' && vehicle.wait > 0) {
            return el('div', { class: 'actions' }, errorNode(),
                el('p', { class: 'ui-notice' }, `Du kannst es abschleppen lassen, sobald es ${vehicle.wait === 1 ? 'eine weitere Minute' : `weitere ${vehicle.wait} Minuten`} niemand fährt.`),
                button('Auf der Karte zeigen', () => UI.post('mark', vehicle.position)));
        }
        return el('div', { class: 'actions' }, errorNode(), vehicle.fee > 0 && payNode(),
            take(`${vehicle.state === 'world' ? 'Herbringen lassen' : 'Freikaufen'} für ${UI.money(vehicle.fee)}`));
    }
    const { prices } = garage;
    const main = vehicle.state === 'garage' ? take('Ausparken')
        : vehicle.state === 'world' ? button('Auf der Karte zeigen', () => UI.post('mark', vehicle.position), 'ui-btn--primary')
            : button('Abschlepphof auf der Karte zeigen', () => UI.post('markImpound'), 'ui-btn--primary');
    return el('div', { class: 'actions' }, errorNode(), payNode(),
        el('div', { class: 'actions__row' },
            button(`Ersatzschlüssel ${UI.money(prices.key)}`, () => send('key', { id: vehicle.id, account })),
            button(`Neues Schloss ${UI.money(prices.lock)}`, () => send('key', { id: vehicle.id, account, newLock: true }), '', { title: 'Alle alten Schlüssel passen danach nicht mehr.' })),
        main);
}

function detailsNode(vehicle) {
    return el('section', { class: 'details' },
        el('div', {}, el('h2', { class: 'ui-title' }, vehicle.label), el('p', { class: 'ui-subtitle' }, vehicle.class)),
        facts([
            ['Kennzeichen', vehicle.plate], ['Tank', `${vehicle.fuel} %`], ['Motor', `${vehicle.engine} %`], ['Karosserie', `${vehicle.body} %`],
            ['Kofferraum', vehicle.trunk ? `${vehicle.trunk} Plätze` : 'Keiner'], ['Schlüssel dabei', vehicle.hasKey ? 'Ja' : 'Nein'],
            vehicle.state === 'impound' && ['Grund', REASONS[vehicle.reason] || vehicle.reason || REASONS.parked],
        ]),
        actionsNode(vehicle));
}

function garageNode() {
    const vehicles = shown();
    if (!vehicles.some((vehicle) => vehicle.id === chosen)) chosen = vehicles.length ? vehicles[0].id : null;
    const vehicle = vehicles.find((entry) => entry.id === chosen);
    const count = vehicles.length === 1 ? '1 Fahrzeug' : `${vehicles.length} Fahrzeuge`;
    return [
        header(garage.label, vehicles.length ? count : null),
        el('div', { class: 'columns' }, vehicle
            ? [el('ul', { class: 'ui-list' }, vehicles.map(vehicleNode)), detailsNode(vehicle)]
            : el('p', { class: 'empty ui-muted' }, garage.impound ? 'Keines deiner Fahrzeuge wurde abgeschleppt.' : 'Du besitzt noch kein Fahrzeug.')),
    ];
}

// Tankstelle ---------------------------------------------------------------------------

function pumpNode() {
    const pay = button('', () => send('fill', { liters: pump.liters, account }), 'ui-btn--confirm ui-btn--grow');
    const update = () => { pay.textContent = `Tanken für ${UI.money(Math.ceil(pump.liters * pump.price * (100 - (pump.discount || 0)) / 100))}`; };
    update();
    return [
        header('Tankstelle', `${pump.label}, ${pump.plate}`),
        el('div', { class: 'ui-body' },
            facts([['Preis pro Liter', UI.money(pump.price)], pump.discount > 0 && ['Frisch beliefert', `${pump.discount} % Rabatt`], ['Im Tank', `${pump.tank - pump.missing} von ${pump.tank} Litern`]]),
            UI.slider({ label: 'Menge', min: 1, max: pump.missing, value: pump.liters, format: (value) => `${value} Liter`, onchange: (value) => { pump.liters = value; update(); } }),
            payNode(), errorNode()),
        el('footer', { class: 'ui-footer' }, pay),
    ];
}

// Fenster ------------------------------------------------------------------------------

function render() {
    const window_ = $('window');
    if (!garage && !pump) return;
    const scroll = window_.querySelector('.ui-list')?.scrollTop || 0;
    const focus = document.activeElement?.dataset?.id;
    window_.className = `ui-window${pump ? ' pump' : ''}`;
    window_.replaceChildren(...(pump ? pumpNode() : garageNode()));
    window_.hidden = false;
    const items = window_.querySelector('.ui-list');
    if (items) items.scrollTop = scroll;
    if (focus) window_.querySelector(`[data-id="${focus}"]`)?.focus({ preventScroll: true });
}

function close() { UI.post('close'); }

UI.on('garage', (data) => { garage = data; pump = null; chosen = null; error = null; waiting = false; render(); });
UI.on('pump', (data) => { pump = { ...data, liters: data.missing }; garage = null; error = null; waiting = false; render(); });
UI.on('close', () => { garage = null; pump = null; $('window').hidden = true; });
UI.on('hint', (data) => {
    $('hint').hidden = !data;
    if (data) $('hint').replaceChildren(el('span', { class: 'key' }, data.key), data.text);
});
document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && !$('window').hidden) close(); });

UI.post('ready');
