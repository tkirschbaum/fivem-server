const $ = (id) => document.getElementById(id);
const { el } = UI;

const MESSAGES = {
    busy: 'Einen Moment noch.', timeout: 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_now: 'Das geht gerade nicht.', too_far: 'Du bist zu weit weg.',
    insufficient_funds: 'Dafür reicht dein Geld nicht. Bezahle anders oder nimm etwas heraus.', nothing_to_do: 'Wähle zuerst etwas aus.',
    price_changed: 'Der Zustand des Fahrzeugs hat sich geändert. Schließ das Fenster und öffne es noch einmal.', invalid_data: 'Diese Auswahl passt nicht zusammen. Nimm die letzte Änderung zurück.',
    mechanic_on_duty: 'Gerade hat ein Mechaniker seinen Dienst begonnen. Er macht das jetzt für dich.', not_yours: 'Du hast den Schlüssel nicht mehr dabei.',
    customer_gone: 'Der Kunde ist nicht mehr da.', customer_busy: 'Der Kunde ist gerade beschäftigt. Versuche es gleich noch einmal.', occupied: 'Im Fahrzeug sitzt noch jemand.', no_tools: 'Euer Werkstattwagen steht nicht mehr in der Nähe.',
    offer_declined: 'Der Kunde hat abgelehnt.', offer_expired: 'Das Angebot ist abgelaufen.', no_bay: 'Das Fahrzeug steht nicht mehr auf der Hebebühne.',
    has_vehicle: 'Du hast schon einen Firmenwagen draußen. Stell ihn zuerst ab.', rank_locked: 'Dafür ist dein Rang noch zu niedrig.', blocked: 'Der Parkplatz ist gerade voll. Versuche es gleich noch einmal.',
    spawn_failed: 'Der Firmenwagen konnte nicht bereitgestellt werden.', off_duty: 'Dafür musst du im Dienst sein.',
};
const GROUPS = [['power', 'Leistung'], ['body', 'Karosserie'], ['paint', 'Lack'], ['wheels', 'Räder'], ['light', 'Licht und Glas'], ['inside', 'Innenraum']];
const ME = 'me';

let kind = null;     // 'tune', 'locker', 'offer'
let data = null;
let changes = {};    // nur was anders ist als am Fahrzeug
let lines = [];
let total = 0;
let group = 'power';
let account = 'bank';
let payer = null;    // Kunde oder ME
let custom = {};     // Lack mit eigenen Reglern
let error = null;
let waiting = false;
let offered = false; // Angebot ist beim Kunden
let leaving = false;

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const copy = (value) => JSON.parse(JSON.stringify(value));
// Lua liefert die Schlüssel in beliebiger Reihenfolge.
const plain = (value) => JSON.stringify(value ?? null, (_, part) => (part && typeof part === 'object' && !Array.isArray(part) ? Object.fromEntries(Object.entries(part).sort()) : part));
const equal = (a, b) => plain(a) === plain(b);
const css = (rgb) => `rgb(${rgb.join(',')})`;
const text = (code) => MESSAGES[code] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.';
const errorNode = () => error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, text(error));
const button = (label, onclick, style = '', props = {}) => el('button', { class: `ui-btn ${style}`, type: 'button', onclick, disabled: waiting, ...props }, label);
const segment = (options, value, onpick, style = '') => el('div', { class: `ui-segment ${style}` },
    options.map(([key, label]) => el('button', { type: 'button', 'aria-pressed': String(key === value), onclick: () => onpick(key) }, label)));
const field = (label, note, ...nodes) => el('div', { class: 'ui-field' }, el('span', { class: 'ui-label label' }, label, note && el('span', { class: 'ui-muted' }, note)), ...nodes);
const closeButton = () => button([el('span', { class: 'key' }, 'ESC'), 'Schließen'], leave);

// Auswahl --------------------------------------------------------------------------------------------

const now = () => data.options.now;
const value = (key) => (key in changes ? changes[key] : now()[key]);

function change(key, next, redraw = true) {
    if (equal(next, now()[key])) delete changes[key]; else changes[key] = next;
    if (key === 'xenon' && !value('xenon')) delete changes.xenonColor;
    error = null;
    if (redraw) renderOptions();
    preview();
}
function changeMod(mod, next) {
    const mods = { ...changes.mods };
    if (next === (now().mods[mod] ?? -1)) delete mods[mod]; else mods[mod] = next;
    if (Object.keys(mods).length) changes.mods = mods; else delete changes.mods;
    error = null;
    preview(mod === 14 && next >= 0);
}
const modValue = (mod) => changes.mods?.[mod] ?? now().mods[mod] ?? -1;

// Es ist immer nur eine Vorschau unterwegs, danach zählt der neueste Stand.
let running = false;
let again = false;
let horn = false;
async function preview(withHorn = false) {
    horn = horn || withHorn;
    if (running) { again = true; return; }
    running = true;
    const mine = data;
    do {
        again = false;
        const playHorn = horn;
        horn = false;
        const res = await UI.post('preview', { changes, horn: playHorn });
        if (data !== mine) break;
        if (res.ok) { lines = list(res.data.lines); total = res.data.total; } else error = res.error;
    } while (again);
    running = false;
    if (data === mine) renderOrder();
}

// Links: was geht ------------------------------------------------------------------------------------------

const partSlider = (part, names, prices) => UI.slider({
    label: part.label, arrows: true, value: modValue(part.mod), values: [-1, ...names.map((_, index) => index)],
    format: (index) => (index < 0 ? 'Serie' : `${names[index]}, ${UI.money(prices(index))}`), onchange: (index) => changeMod(part.mod, index),
});
const parts = (name) => list(data.options.parts).filter((part) => part.group === name).map((part) => partSlider(part, list(part.names), () => part.price));
const money = (key) => UI.money(data.options.prices[key]);
const onOff = (label, key, price) => field(label, UI.money(price), segment([[false, 'Aus'], [true, 'An']], value(key), (next) => change(key, next)));
const choice = (label, key, options, style = 'grid-3') => field(label, money(key), segment(options.map((entry) => [entry.id, entry.label]), value(key), (next) => change(key, next), style));

const swatches = (isChosen, onpick) => el('div', { class: 'colours' }, data.options.colours.map((colour) => el('button', {
    class: 'colour', type: 'button', title: colour.label, 'aria-label': colour.label, 'aria-pressed': String(Boolean(isChosen(colour))), style: `background:${css(colour.rgb)}`, onclick: () => onpick(colour),
})));
const palette = (label, key) => field(label, money(key), swatches((colour) => colour.id === value(key), (colour) => change(key, colour.id)));
const glow = (label, key) => field(label, money(key), segment([[false, 'Aus'], [true, 'An']], Boolean(value(key)), (next) => change(key, next ? now()[key] || data.options.colours[4].rgb : false)),
    value(key) && swatches((colour) => equal(colour.rgb, value(key)), (colour) => change(key, colour.rgb)));

function toHsv([r, g, b]) {
    const high = Math.max(r, g, b);
    const span = high - Math.min(r, g, b);
    let hue = 0;
    if (span) hue = high === r ? ((g - b) / span + 6) % 6 : high === g ? (b - r) / span + 2 : (r - g) / span + 4;
    return [Math.round(hue * 60) % 360, high ? Math.round(span / high * 100) : 0, Math.round(high / 2.55)];
}
function toRgb([h, s, v]) {
    const part = (n) => {
        const k = (n + h / 60) % 6;
        return Math.round(255 * v / 100 * (1 - s / 100 * Math.max(0, Math.min(k, 4 - k, 1))));
    };
    return [part(5), part(3), part(1)];
}

function paintNodes(number, label) {
    const key = `paint${number}`;
    const { finishes, colours } = data.options;
    const paint = value(key);
    const finish = finishes.find((entry) => entry.id === paint.finish) || finishes[0];
    const known = colours.find((colour) => colour.id === paint.finish);
    const rgb = paint.rgb || known?.rgb || colours[0].rgb;
    const set = (next, redraw) => {
        const merged = { finish: finish.id, rgb, ...next };
        if (finishes.find((entry) => entry.id === merged.finish).plain) delete merged.rgb;
        change(key, merged, redraw);
    };
    const nodes = [segment(finishes.map((entry) => [entry.id, entry.label]), paint.rgb || paint.finish === finish.id && finish.plain ? finish.id : null, (id) => set({ finish: id }))];
    if (!finish.plain) {
        nodes.push(swatches((colour) => (paint.rgb ? equal(colour.rgb, paint.rgb) : colour.id === paint.finish), (colour) => { custom[number] = null; set({ rgb: colour.rgb }); }));
        if (custom[number]) {
            const hsv = custom[number];
            const slider = (index, name, max, unit) => UI.slider({ label: name, max, value: hsv[index], format: (amount) => `${amount}${unit}`, onchange: (amount) => { hsv[index] = amount; set({ rgb: toRgb(hsv) }, false); } });
            nodes.push(slider(0, 'Farbton', 359, '°'), slider(1, 'Sättigung', 100, ' %'), slider(2, 'Helligkeit', 100, ' %'));
        } else nodes.push(button('Eigene Farbe mischen', () => { custom[number] = toHsv(rgb); renderOptions(); }));
    }
    return field(label, money('paint'), ...nodes);
}

function wheelNodes() {
    const kinds = list(data.options.wheels);
    const wheels = value('wheels');
    const chosen = kinds.find((entry) => entry.type === wheels.type) || kinds[0];
    if (!chosen) return [];
    return [
        field('Felgen', money('wheels'), kinds.length > 1 && segment(kinds.map((entry) => [entry.type, entry.label]), chosen.type, (type) => change('wheels', { type, index: 0 }), 'grid-3'),
            UI.slider({ label: chosen.label, arrows: true, value: wheels.index, values: [-1, ...chosen.names.map((_, index) => index)], format: (index) => (index < 0 ? 'Serie' : chosen.names[index]),
                onchange: (index) => change('wheels', index < 0 ? { ...now().wheels, index } : { type: chosen.type, index }, false) })),
        palette('Felgenfarbe', 'wheelColor'),
        wheels.index >= 0 && onOff('Reifen mit Schriftzug', 'customTyres', data.options.prices.customTyres),
        glow('Reifenrauch', 'tyreSmoke'),
    ];
}

const PAGES = {
    power: () => [...list(data.options.levels).map((part) => partSlider(part, part.prices.map((_, index) => `Stufe ${index + 1}`), (index) => part.prices[index])), onOff('Turbolader', 'turbo', data.options.prices.turbo)],
    body: () => parts('body'),
    paint: () => [paintNodes(1, 'Hauptlack'), palette('Perleffekt', 'pearl'), paintNodes(2, 'Zweitlack'), ...parts('paint'),
        data.options.liveries > 1 && UI.slider({ label: 'Folierung', arrows: true, max: data.options.liveries - 1, value: value('livery'), format: (index) => `${index + 1} von ${data.options.liveries}, ${money('livery')}`, onchange: (index) => change('livery', index, false) })],
    wheels: wheelNodes,
    light: () => [onOff('Xenonlicht', 'xenon', data.options.prices.xenon), value('xenon') && choice('Farbe Xenonlicht', 'xenonColor', data.options.xenons), glow('Unterbodenlicht', 'neon'), choice('Scheibentönung', 'windowTint', data.options.tints, ''), choice('Kennzeichen', 'plateStyle', data.options.plates)],
    inside: () => [...parts('inside'), palette('Farbe Innenraum', 'interiorColor'), palette('Farbe Anzeigen', 'dashColor')],
};

const head = el('header', { class: 'ui-header' });
const tabs = el('div', { class: 'tabs' });
const body = el('div', { class: 'ui-body scroll sections' });
$('options').append(head, tabs, body);

function renderOptions() {
    if (kind !== 'tune' || !data.options) return;
    head.replaceChildren(el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, data.label), el('p', { class: 'ui-subtitle' }, data.plate)), closeButton());
    tabs.replaceChildren(segment(GROUPS, group, (next) => { group = next; renderOptions(); body.scrollTop = 0; }, 'grid-3'));
    const top = body.scrollTop;
    const nodes = PAGES[group]().filter(Boolean);
    body.replaceChildren(...(nodes.length ? nodes : [el('p', { class: 'ui-muted' }, 'Für dieses Fahrzeug gibt es hier nichts.')]));
    body.scrollTop = top;
}

// Rechts: Auftrag ------------------------------------------------------------------------------------------------

const linesNode = (entries) => el('dl', { class: 'lines' }, entries.map((line) => el('div', {}, el('dt', {}, line.label), el('dd', {}, line.price ? UI.money(line.price) : 'kostenlos'))));
const totalNode = (sum) => el('div', { class: 'total' }, el('span', {}, 'Gesamt'), el('span', { class: 'price' }, UI.money(sum)));
const accountNode = () => field('Bezahlen mit', null, segment([['cash', 'Bargeld'], ['bank', 'Bankkonto']], account, (next) => { account = next; error = null; render(); }));

function repairNode() {
    if (!data.repair) return null;
    const { engine, body: shell } = data.condition;
    const percent = (amount) => `${Math.max(0, Math.round(amount / 10))} %`;
    return el('button', { class: 'ui-item', type: 'button', disabled: offered, 'aria-pressed': String(Boolean(changes.repair)), onclick: () => { if (changes.repair) delete changes.repair; else changes.repair = true; error = null; preview(); } },
        el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, data.roadside ? 'Vor Ort reparieren' : 'Reparieren'), el('span', { class: 'ui-item__sub' }, `Motor ${percent(engine)}, Karosserie ${percent(shell)}`)),
        el('span', { class: 'price' }, UI.money(data.repair)));
}

function payerNode() {
    const people = [...data.customers.map((entry) => [entry.id, entry.name]), [ME, 'Ich selbst']];
    return field('Wer bezahlt?', null, el('div', { class: 'ui-list payers' }, people.map(([id, name]) => el('button', { class: 'ui-item', type: 'button', 'aria-pressed': String(id === payer), onclick: () => { payer = id; error = null; renderOrder(); } },
        el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, name))))),
    button('Kunden neu suchen', refreshCustomers));
}

async function refreshCustomers() {
    const res = await ask('customers');
    if (!data || !res) return;
    if (res.ok) data.customers = list(res.data);
    if (payer !== ME && !data.customers.some((entry) => entry.id === payer)) payer = data.customers[0]?.id ?? ME;
    renderOrder();
}

function orderFooter() {
    if (leaving) {
        return [el('p', { class: 'ui-notice' }, 'Deine Auswahl ist noch nicht eingebaut. Verwerfen?'),
            el('div', { class: 'actions__row' }, button('Zurück', () => { leaving = false; renderOrder(); }), button('Auswahl verwerfen', close, 'ui-btn--danger'))];
    }
    if (offered) return [el('p', { class: 'ui-notice' }, 'Das Angebot ist beim Kunden. Die Arbeit beginnt, sobald er zustimmt.'), button('Angebot zurückziehen', withdraw)];
    const mechanic = data.role === 'mechanic';
    const off = { disabled: waiting || !lines.length };
    return [errorNode(), mechanic && payer !== ME
        ? button('Angebot senden', () => order('offer', payer), 'ui-btn--confirm', off)
        : button(lines.length ? `Für ${UI.money(total)} ${data.options ? 'einbauen' : 'reparieren'}` : 'Einbauen', () => order('pay', account), 'ui-btn--confirm', off)];
}

function renderOrder() {
    if (kind !== 'tune') return;
    $('options').inert = offered; // das Angebot gilt so, wie es beim Kunden ist
    const mechanic = data.role === 'mechanic';
    const top = $('order').querySelector('.lines')?.scrollTop || 0;
    $('order').replaceChildren(
        el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h2', { class: 'ui-title' }, 'Auftrag'), el('p', { class: 'ui-subtitle' }, data.options ? 'Bezahlt wird, wenn alles fertig ist' : `${data.label}, ${data.plate}`)), !data.options && closeButton()),
        el('div', { class: 'ui-body scroll sections' }, repairNode(),
            lines.length ? linesNode(lines) : el('p', { class: 'ui-muted' }, data.options ? 'Wähle links aus, was eingebaut werden soll.' : 'Wähle die Reparatur aus.'), lines.length > 0 && totalNode(total),
            !offered && mechanic && payerNode(), !offered && (!mechanic || payer === ME) && accountNode()),
        el('footer', { class: 'ui-footer' }, el('div', { class: 'actions ui-btn--grow' }, orderFooter())));
    const node = $('order').querySelector('.lines');
    if (node) node.scrollTop = top;
}

async function ask(name, a, b, c) {
    if (waiting) return null;
    waiting = true;
    error = null;
    render();
    const mine = data;
    const res = await UI.post('ask', { name, a, b, c });
    waiting = false;
    if (data !== mine) return null; // Fenster ist schon zu
    if (!res.ok) error = res.error || 'internal_error';
    render();
    return res;
}
async function order(name, target) {
    if (running) return; // der Preis wird gerade neu berechnet
    const res = await ask(name, copy(changes), total, target);
    if (res?.ok && name === 'offer') { offered = true; render(); }
}
async function withdraw() {
    const res = await ask('withdraw');
    if (res?.ok) { offered = false; render(); }
}

// Umkleide und Angebot -------------------------------------------------------------------------------------------------

function dialog(title, subtitle, nodes, footer) {
    $('dialog').replaceChildren(el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, title), el('p', { class: 'ui-subtitle' }, subtitle)), kind === 'locker' && closeButton()),
        el('div', { class: 'ui-body scroll sections' }, nodes), footer && el('footer', { class: 'ui-footer' }, el('div', { class: 'actions ui-btn--grow' }, footer)));
}

function renderLocker() {
    const cars = list(data.vehicles).map((car) => el('li', {}, el('button', { class: 'ui-item', type: 'button', disabled: waiting || !data.duty || data.hasVehicle || data.grade < car.rank, onclick: () => take(car.model) },
        el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, car.label), el('span', { class: 'ui-item__sub' }, data.grade < car.rank ? `Ab Rang ${car.rank}` : 'Ausleihen')))));
    dialog('Werkstatt', `${data.gradeLabel}, ${UI.money(data.wage)} je Stunde`, [
        field('Firmenwagen', data.hasVehicle ? 'Deiner ist schon draußen' : !data.duty && 'Nur im Dienst', el('ul', { class: 'ui-list' }, cars)),
    ], [errorNode(), button(data.duty ? 'Dienst beenden' : 'Dienst beginnen', toggleDuty, data.duty ? '' : 'ui-btn--confirm')]);
}
async function toggleDuty() {
    const res = await ask('duty', !data.duty);
    if (res?.ok) { data.duty = !data.duty; render(); }
}
async function take(model) {
    waiting = true;
    error = null;
    render();
    const mine = data;
    const res = await UI.post('vehicle', { model });
    waiting = false;
    if (data !== mine) return;
    if (!res.ok) error = res.error;
    render();
}

function renderOffer() {
    dialog('Angebot der Werkstatt', `${data.from} für ${data.label}, ${data.plate}`, [linesNode(list(data.lines)), totalNode(data.total), accountNode(), el('p', { class: 'ui-muted' }, 'Bezahlt wird, wenn alles fertig ist. Bleib so lange in der Nähe.')],
        [errorNode(), el('div', { class: 'actions__row' }, button('Ablehnen', close), button('Auftrag geben', () => ask('accept', account), 'ui-btn--confirm'))]);
}

// Fenster --------------------------------------------------------------------------------------------------------------------

function render() {
    if (kind === 'tune') renderOrder();
    else if (kind === 'locker') renderLocker();
    else if (kind === 'offer') renderOffer();
}
function open(name, next) {
    kind = name;
    data = next;
    changes = {};
    lines = [];
    custom = {};
    total = 0;
    error = null;
    waiting = offered = leaving = running = again = false;
    $('stage').hidden = name !== 'tune';
    $('options').hidden = name !== 'tune' || !next.options;
    $('order').hidden = name !== 'tune';
    $('dialog').hidden = name === 'tune';
}
function close() { UI.post('close'); }
function leave() {
    if (kind === 'tune' && lines.length && !leaving) { leaving = true; renderOrder(); } else close();
}

UI.on('tune', (next) => {
    open('tune', { ...next, customers: list(next.customers) });
    if (data.options) data.options.now.mods = Array.isArray(data.options.now.mods) ? {} : data.options.now.mods;
    payer = data.customers[0]?.id ?? ME;
    group = 'power';
    body.scrollTop = 0;
    renderOptions();
    if (!data.options) { changes.repair = true; preview(); }
    renderOrder();
});
UI.on('locker', (next) => { open('locker', next); render(); });
UI.on('offer', (next) => { open('offer', next); render(); });
UI.on('declined', (reason) => {
    if (kind !== 'tune') return;
    offered = false;
    error = reason || 'offer_declined';
    renderOrder();
});
UI.on('close', () => {
    kind = data = null;
    for (const id of ['stage', 'options', 'order', 'dialog']) $(id).hidden = true;
});
UI.on('hint', (hint) => {
    $('hint').hidden = !hint;
    if (hint) $('hint').replaceChildren(el('span', { class: 'key' }, hint.key), hint.text);
});
UI.on('progress', (job) => {
    $('progress').hidden = !job;
    if (!job) return;
    const fill = el('div');
    $('progress').replaceChildren(el('span', {}, job.text), el('div', { class: 'bar' }, fill));
    fill.animate([{ width: '0%' }, { width: '100%' }], { duration: job.ms, fill: 'forwards' });
});

document.addEventListener('keydown', (event) => {
    if (event.key !== 'Escape' || !kind) return;
    if (leaving) { leaving = false; renderOrder(); } else leave();
});

// Ziehen dreht, Mausrad zoomt. Höchstens eine Nachricht je Bild.
const stage = $('stage');
let drag = null;
let turned = { x: 0, y: 0 };
let queued = false;
stage.addEventListener('pointerdown', (event) => { drag = { x: event.clientX, y: event.clientY }; stage.setPointerCapture(event.pointerId); });
stage.addEventListener('pointermove', (event) => {
    if (!drag) return;
    turned.x += (event.clientX - drag.x) * 0.35;
    turned.y += (event.clientY - drag.y) * 0.2;
    drag = { x: event.clientX, y: event.clientY };
    if (queued) return;
    queued = true;
    requestAnimationFrame(() => { queued = false; UI.post('turn', turned); turned = { x: 0, y: 0 }; });
});
const release = () => { drag = null; };
stage.addEventListener('pointerup', release);
stage.addEventListener('pointercancel', release);
stage.addEventListener('wheel', (event) => UI.post('zoom', { delta: event.deltaY > 0 ? 0.08 : -0.08 }), { passive: true });

UI.post('ready');
