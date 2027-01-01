const { el, icon } = UI;
const root = document.getElementById('window');
const stage = document.getElementById('stage');

const FATHERS = {
    0: 'Benjamin', 1: 'Daniel', 2: 'Joshua', 3: 'Noah', 4: 'Andrew', 5: 'Juan', 6: 'Alex', 7: 'Isaac', 8: 'Evan', 9: 'Ethan',
    10: 'Vincent', 11: 'Angel', 12: 'Diego', 13: 'Adrian', 14: 'Gabriel', 15: 'Michael', 16: 'Santiago', 17: 'Kevin', 18: 'Louis',
    19: 'Samuel', 20: 'Anthony', 42: 'Claude', 43: 'Niko', 44: 'John',
};
const MOTHERS = {
    21: 'Hannah', 22: 'Aubrey', 23: 'Jasmine', 24: 'Gisele', 25: 'Amelia', 26: 'Isabella', 27: 'Zoe', 28: 'Ava', 29: 'Camila',
    30: 'Violet', 31: 'Sophia', 32: 'Evelyn', 33: 'Nicole', 34: 'Ashley', 35: 'Gracie', 36: 'Brianna', 37: 'Natalie', 38: 'Olivia',
    39: 'Elizabeth', 40: 'Charlotte', 41: 'Emma', 45: 'Misty',
};
// Nummer = Position in look.features (ab 0)
const FEATURES = [
    ['Nase', [[0, 'Breite'], [1, 'Höhe der Spitze'], [2, 'Länge'], [3, 'Nasenrücken'], [4, 'Spitze senken'], [5, 'Krümmung']]],
    ['Augen und Brauen', [[11, 'Augenöffnung'], [6, 'Höhe der Brauen'], [7, 'Tiefe der Brauen']]],
    ['Wangen und Mund', [[8, 'Höhe der Wangenknochen'], [9, 'Breite der Wangenknochen'], [10, 'Breite der Wangen'], [12, 'Lippen']]],
    ['Kiefer, Kinn und Hals', [[13, 'Kieferbreite'], [14, 'Kieferlänge'], [15, 'Höhe des Kinns'], [16, 'Länge des Kinns'], [17, 'Breite des Kinns'], [18, 'Kinngrübchen'], [19, 'Halsdicke']]],
];
const SKIN = [
    ['Haut', [['ageing', 'Falten'], ['complexion', 'Teint'], ['sundamage', 'Sonnenschäden'], ['blemishes', 'Unreinheiten'], ['moles', 'Muttermale und Sommersprossen']]],
    ['Make-up', [['makeup', 'Augen'], ['blush', 'Rouge', 'makeup'], ['lipstick', 'Lippenstift', 'makeup']]],
];
const SECTIONS = {
    parents: { label: 'Eltern', zone: 'head', build: buildParents },
    face: { label: 'Gesicht', zone: 'head', build: buildFace },
    skin: { label: 'Haut', zone: 'head', build: buildSkin },
    hair: { label: 'Haare', zone: 'head', build: buildHair },
    clothes: { label: 'Kleidung', zone: 'full', build: buildClothes },
};
const ERRORS = {
    database_error: 'Die Datenbank antwortet nicht. Versuche es gleich noch einmal.',
    timeout: 'Der Server antwortet nicht. Versuche es gleich noch einmal.',
    busy: 'Die letzte Eingabe läuft noch. Warte einen Moment.',
    no_character: 'Dein Charakter ist nicht mehr geladen. Verbinde dich neu.',
    insufficient_funds: 'Dafür reicht dein Geld nicht.',
    no_card: 'Du hast diese Karte nicht mehr bei dir.',
    card_invalid: 'Diese Karte gilt nicht mehr.',
    card_blocked: 'Diese Karte ist gesperrt. Der Besitzer kann sie in jeder Bankfiliale freischalten.',
    wrong_pin: 'Die PIN ist falsch.',
    no_space: 'Für deine alte Kleidung ist kein Platz mehr. Räum zuerst im Inventar etwas weg.',
    too_big_pockets: 'Deine alte Kleidung passt nicht in die Hosentaschen. Dafür brauchst du einen Rucksack oder eine Dufflebag.',
    too_heavy: 'Mit deiner alten Kleidung wird dir das zu schwer. Leg zuerst etwas ab.',
    payment_unclear: 'Die Zahlung hat nicht geklappt. Wurde doch etwas abgebucht, bekommst du es in ein paar Minuten zurück.',
    refund_pending: 'Der Einkauf hat nicht geklappt. Du bekommst dein Geld in ein paar Minuten zurück.',
    closed: 'Der Laden hat gerade geschlossen.',
    too_far: 'Du bist zu weit weg.',
    price_changed: 'Der Preis stimmt nicht mehr. Schließ den Laden und öffne ihn noch einmal.',
    model_not_loaded: 'Der Körper konnte nicht geladen werden. Versuche es noch einmal.',
};
const errorText = (code) => ERRORS[code] || `Das hat nicht geklappt (${code}). Versuche es noch einmal.`;

let state = null;
let section = null;
let pending = false;

// Änderungen an das Spiel ----------------------------------------------------
// Beim Ziehen zählt je Regler nur der neueste Wert, und es läuft immer nur eine Anfrage.

const queue = new Map();
let sending = null;

function send(name, data, key, done) {
    queue.delete(key);
    queue.set(key, { name, data, done });
    if (!sending) sending = drain();
}

async function drain() {
    while (queue.size) {
        const [key, item] = queue.entries().next().value;
        queue.delete(key);
        const result = await UI.post(item.name, item.data);
        if (item.done && result.ok && !queue.has(key)) item.done(result.data);
    }
    sending = null;
}

// Pfad nach JavaScript-Zählung, Listen in Lua beginnen bei 1.
function change(path, value, done) {
    const target = path.slice(0, -1).reduce((node, key) => node[key], state.look);
    target[path[path.length - 1]] = value;
    updateCart();
    send('change', { path: path.map((key) => (typeof key === 'number' ? key + 1 : key)), value }, path.join('.'), done);
}

const showZone = (zone) => send('camera', { zone }, 'zone');

// Regler -----------------------------------------------------------------------

const range = (from, to) => Array.from({ length: Math.max(0, to - from) }, (_, i) => from + i);
const percent = (value) => `${Math.round(value * 100)} %`;
const signed = (value) => `${value > 0 ? '+' : ''}${Math.round(value * 100)}`;
const counter = (value, position, count) => `${position} von ${count}`;

const group = (title, controls) => el('section', { class: 'group' }, title && el('h2', { class: 'ui-group' }, title), el('div', { class: 'controls' }, controls.flat()));
const read = (path) => path.reduce((node, key) => node[key], state.look);
const amount = (label, path, format = percent, min = 0) => UI.slider({
    label, min, max: 1, step: 0.01, value: read(path), format, onchange: (value) => change(path, value),
});
const color = (label, path, palette) => UI.slider({
    label, values: range(0, state.colors[palette].length), value: read(path), colors: state.colors[palette], format: counter, onchange: (value) => change(path, value),
});
const choice = (label, path, values, format, onchange) => UI.slider({
    label, values, value: read(path), arrows: true, format, onchange: onchange || ((value) => change(path, value)),
});

// Bart, Make-up, Falten usw.: Deckkraft und Farbe nur, wenn etwas gewählt ist
function overlay(name, label, palette) {
    const path = ['overlays', name];
    const extra = el('div', { class: 'controls' });
    const update = () => extra.replaceChildren(...(read(path).style < 0 ? [] : [
        amount(`${label}: Stärke`, [...path, 'opacity']),
        ...(palette ? [color(`${label}: Farbe`, [...path, 'color'], palette)] : []),
    ]));
    const visible = () => { extra.hidden = !extra.childElementCount; };
    update();
    visible();
    const count = state.overlays[name];
    return [
        choice(label, [...path, 'style'], [-1, ...range(0, count)], (value) => (value < 0 ? 'Keine' : `${value + 1} von ${count}`), (value) => {
            const before = read(path).style;
            change([...path, 'style'], value);
            if ((before < 0) !== (value < 0)) { update(); visible(); }
        }),
        extra,
    ];
}

// Was das Spiel nach einem neuen Teil meldet: Farben, beim Oberteil auch das passende Unterhemd
function applyClothing(name, data) {
    state.clothes[name] = data.info;
    if (data.item) state.look.clothes[name] = data.item;
    if (data.undershirt) {
        state.clothes.undershirt = data.undershirt.info;
        state.look.clothes.undershirt = data.undershirt.item;
    }
    updateCart();
}

// Ein Kleidungsteil mit Farbe. Liefert das Element und refresh(), wenn sich das Angebot geändert hat.
function clothing(name, label, zone, onresult) {
    const path = ['clothes', name];
    const box = el('div', { class: 'controls' });
    const extra = el('div');

    const updateColors = () => {
        const { textures } = state.clothes[name];
        extra.hidden = textures < 2;
        extra.replaceChildren(...(extra.hidden ? [] : [
            choice(`${label}: Farbe`, [...path, 'texture'], range(0, textures), counter, (value) => {
                showZone(zone);
                change([...path, 'texture'], value);
            }),
        ]));
    };
    const refresh = () => {
        const { styles } = state.clothes[name];
        const optional = styles[0] === -1;
        const count = styles.length - (optional ? 1 : 0);
        const worn = state.shop && state.original.clothes[name].style;
        const format = (value, position) => (value < 0 ? 'Keine' : value === worn ? 'Wie jetzt' : `${position - (optional ? 1 : 0)} von ${count}`);
        box.hidden = !styles.length;
        updateColors();
        box.replaceChildren(...(box.hidden ? [] : [
            choice(label, [...path, 'style'], styles, format, (value) => {
                showZone(zone);
                read(path).texture = 0;
                change([...path, 'style'], value, (data) => {
                    applyClothing(name, data);
                    updateColors();
                    if (onresult) onresult();
                });
            }),
            extra,
        ]));
    };
    refresh();
    return { box, refresh };
}

// Bereiche ----------------------------------------------------------------------

function buildParents() {
    const names = (list) => [Object.keys(list).map(Number), (value) => list[value]];
    const parents = group(null, [
        choice('Mutter', ['parents', 'mother'], ...names(MOTHERS)),
        choice('Vater', ['parents', 'father'], ...names(FATHERS)),
        amount('Gesicht vom Vater', ['parents', 'shape']),
        amount('Hautfarbe vom Vater', ['parents', 'skin']),
    ]);
    if (!state.chooseBody) return [parents];
    const body = el('div', { class: 'ui-segment', role: 'group', 'aria-label': 'Körper' },
        [['male', 'Männlich'], ['female', 'Weiblich']].map(([value, label]) => el('button', {
            type: 'button', 'aria-pressed': String(state.look.body === value), onclick: () => setBody(value),
        }, label)));
    return [group('Körper', [body]), parents];
}

function buildFace() {
    return [
        ...FEATURES.map(([title, items]) => group(title, [
            ...items.map(([index, label]) => amount(label, ['features', index], signed, -1)),
            title.startsWith('Augen') && choice('Augenfarbe', ['eyes'], range(0, 32), counter),
        ])),
    ];
}

function buildSkin() {
    return SKIN.map(([title, items]) => group(title, items.map((item) => overlay(...item))));
}

function buildHair() {
    return [
        group('Haare', [
            choice('Frisur', ['hair', 'style'], state.hair, counter),
            color('Haarfarbe', ['hair', 'color'], 'hair'),
            color('Strähnen', ['hair', 'highlight'], 'hair'),
        ]),
        group('Augenbrauen', overlay('eyebrows', 'Form', 'hair')),
        state.look.body === 'male' && group('Bart', overlay('beard', 'Bart', 'hair')),
    ].filter(Boolean);
}

function buildClothes() {
    const undershirt = clothing('undershirt', 'Darunter', 'body');
    const top = clothing('top', 'Oberteil', 'body', () => undershirt.refresh());
    const items = (list) => list.map((item) => clothing(...item).box);
    return [
        group('Oberkörper', [top.box, undershirt.box]),
        group('Unterkörper', items([['legs', 'Hose', 'legs'], ['shoes', 'Schuhe', 'feet']])),
        group('Accessoires', items([
            ['hat', 'Hut', 'head'], ['glasses', 'Brille', 'head'], ['ears', 'Ohrschmuck', 'head'], ['watch', 'Uhr', 'body'], ['bracelet', 'Armband', 'body'],
        ])),
    ];
}

// Laden ---------------------------------------------------------------------------
// Anprobieren kostet nichts, bezahlt wird nur, was sich geändert hat. Den Preis rechnet der Server nach.

const PARTS = {
    top: 'Oberteil', undershirt: 'Darunter', legs: 'Hose', shoes: 'Schuhe', hat: 'Hut', glasses: 'Brille', ears: 'Ohrschmuck', watch: 'Uhr', bracelet: 'Armband',
};
let paying = false;
let method = 'cash';
let card = null;
let pin = null; // null: keine PIN-Eingabe offen

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const differs = (a, b, ...keys) => keys.some((key) => Math.abs(a[key] - b[key]) > 0.001);

// Posten: { key, label, price, paths }
function cartLines() {
    const { look, original, shop } = state;
    const lines = [];
    const add = (key, label, price, paths) => lines.push({ key, label, price, paths });
    if (state.sections.includes('clothes')) {
        for (const [name, label] of Object.entries(PARTS)) {
            const now = look.clothes[name];
            if (!differs(now, original.clothes[name], 'style', 'texture')) continue;
            if (name === 'undershirt' && lines.some((line) => line.key === 'top')) continue; // gehört zum Oberteil
            add(name, now.style < 0 ? `${label} ausziehen` : label, now.style < 0 ? 0 : shop.prices[name]);
        }
    }
    if (state.sections.includes('hair')) {
        if (differs(look.hair, original.hair, 'style')) add('hair', 'Frisur', shop.prices.hair, [['hair', 'style']]);
        if (differs(look.hair, original.hair, 'color', 'highlight')) add('color', 'Haarfarbe', shop.prices.color, [['hair', 'color'], ['hair', 'highlight']]);
        for (const [name, label] of [['beard', 'Bart'], ['eyebrows', 'Augenbrauen']]) {
            const now = look.overlays[name];
            const before = original.overlays[name];
            if (!differs(now, before, 'style') && (now.style < 0 || !differs(now, before, 'opacity', 'color'))) continue;
            add(name, now.style < 0 ? `${label} abrasieren` : label, shop.prices[name], ['style', 'opacity', 'color'].map((key) => ['overlays', name, key]));
        }
    }
    return lines;
}
const cartTotal = () => cartLines().reduce((sum, line) => sum + line.price, 0);

function putBack(line) {
    if (pending) return;
    if (!line.paths) {
        const path = ['clothes', line.key, 'style'];
        return change(path, state.original.clothes[line.key].style, (data) => { applyClothing(line.key, data); render(true); });
    }
    line.paths.forEach((path) => change(path, path.reduce((node, key) => node[key], state.original)));
    render(true);
}

function lineNodes() {
    return cartLines().map((line) => el('li', {}, el('span', {}, line.label), el('span', { class: 'ui-number' }, line.price ? UI.money(line.price) : 'kostenlos'),
        el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': `${line.label} zurücklegen`, title: 'Zurücklegen', onclick: () => putBack(line) }, icon('close'))));
}

function updateCart() {
    if (!state.shop || paying) return;
    const box = root.querySelector('.cart');
    if (!box) return;
    const nodes = lineNodes();
    box.replaceChildren(nodes.length ? el('ul', {}, nodes) : el('p', { class: 'ui-muted' }, 'Probier an, was du willst. Du zahlst nur, was du mitnimmst.'));
    const pay = root.querySelector('.checkout');
    pay.disabled = !nodes.length;
    pay.replaceChildren(nodes.length ? `Zur Kasse: ${UI.money(cartTotal())}` : 'Zur Kasse');
}

function checkout(open) {
    if (pending) return;
    paying = open;
    pin = null;
    render(true);
}

function paymentNodes() {
    const { shop } = state;
    const cards = list(shop.cards);
    if (!cards.some((entry) => entry.id === card)) card = cards.length ? cards[0].id : null;
    if (!card) method = 'cash';
    const pick = (apply) => () => { if (!pending) { apply(); render(true); } };
    const nodes = [el('div', { class: 'ui-segment' }, [['cash', 'Bargeld'], ['card', 'Bankkarte']].map(([key, label]) => el('button', {
        type: 'button', disabled: key === 'card' && !card, 'aria-pressed': String(key === method), onclick: pick(() => { method = key; }),
    }, label)))];
    if (method === 'cash') nodes.push(el('p', { class: 'ui-muted' }, `${UI.money(shop.cash)} Bargeld dabei${card ? '' : ', keine Karte'}`));
    else if (cards.length > 1) {
        nodes.push(el('div', { class: 'ui-list' }, cards.map((entry) => el('button', { class: 'ui-item', type: 'button', 'aria-pressed': String(entry.id === card), onclick: pick(() => { card = entry.id; }) },
            el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, entry.name), el('span', { class: 'ui-item__sub ui-number' }, String(entry.number)))))));
    } else nodes.push(el('p', { class: 'ui-muted' }, `Karte von ${cards[0].name}. ${cartTotal() > shop.contactless ? 'Mit PIN' : `Bis ${UI.money(shop.contactless)} ohne PIN`}`));
    return nodes;
}

function pinNodes() {
    const key = (label, onclick, props = {}) => el('button', { class: 'ui-btn', type: 'button', onclick, ...props }, label);
    return [
        el('p', { class: 'ui-muted' }, 'Gib die PIN ein'),
        el('div', { class: 'pin', role: 'img', 'aria-label': `${pin.length} von 4 Ziffern` }, [0, 1, 2, 3].map((i) => el('span', { class: i < pin.length ? 'filled' : '' }))),
        el('div', { class: 'keypad' }, [1, 2, 3, 4, 5, 6, 7, 8, 9].map((digit) => key(String(digit), () => type(String(digit)))),
            key('Zurück', () => checkout(true), { class: 'ui-btn small' }), key('0', () => type('0')), key(icon('back'), erase, { 'aria-label': 'Letzte Ziffer löschen' })),
    ];
}

function type(digit) {
    if (pending || pin.length >= 4) return;
    pin += digit;
    render(true);
    if (pin.length === 4) buy();
}
function erase() { if (!pending) { pin = pin.slice(0, -1); render(true); } }

function pay() {
    if (pending) return;
    const total = cartTotal();
    if (total > 0 && method === 'cash' && total > state.shop.cash) return showError('insufficient_funds');
    if (total > 0 && method === 'card' && total > state.shop.contactless) { pin = ''; return render(true); }
    buy();
}

async function buy() {
    const opened = state;
    const result = await request('buy', { total: cartTotal(), payment: method === 'card' ? { method, card, pin: pin ?? undefined } : { method } });
    if (!result || state !== opened || result.ok) return;
    pin = result.error === 'wrong_pin' || result.error === 'pin_required' ? '' : null; // bei falscher PIN gleich noch einmal
    render(true);
    showError(result.error);
}

document.addEventListener('keydown', (event) => {
    if (pin === null || !state) return;
    if (/^\d$/.test(event.key)) type(event.key);
    if (event.key === 'Backspace') erase();
    if (event.key === 'Escape') checkout(true);
});

function renderCheckout() {
    root.replaceChildren(
        el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, 'Kasse'), el('p', { class: 'ui-subtitle' }, state.shop.note))),
        el('div', { class: 'ui-body checkout-body' }, pin === null && el('ul', { class: 'bill' }, cartLines().map((line) => el('li', {}, el('span', {}, line.label), el('span', { class: 'ui-number' }, line.price ? UI.money(line.price) : 'kostenlos')))),
            el('div', { class: 'total' }, el('span', { class: 'ui-muted' }, 'Summe'), el('strong', { class: 'ui-number' }, UI.money(cartTotal()))),
            pin === null ? cartTotal() > 0 && paymentNodes() : pinNodes()),
        el('div', { class: 'error', hidden: true }),
        pin === null ? el('footer', { class: 'ui-footer' }, el('button', { class: 'ui-btn', type: 'button', onclick: () => checkout(false) }, 'Zurück'),
            el('button', { class: 'ui-btn ui-btn--confirm ui-btn--grow', type: 'button', onclick: (event) => event.detail < 2 && pay() }, icon('check'), cartTotal() > 0 ? 'Bezahlen' : 'Übernehmen')) : '');
}

// Fenster -----------------------------------------------------------------------

function render(keepScroll) {
    if (state.shop && paying) return renderCheckout();
    const top = keepScroll && root.querySelector('.ui-body') ? root.querySelector('.ui-body').scrollTop : 0;
    // Grün führt Seite für Seite weiter. Erst auf der letzten wird gespeichert und geschlossen.
    const following = state.sections[state.sections.indexOf(section) + 1];
    const scroll = el('div', { class: 'ui-body' }, SECTIONS[section].build());
    const tabs = state.sections.length > 1 && el('div', { class: 'tabs' },
        el('div', { class: 'ui-segment', role: 'group', 'aria-label': 'Bereich' }, state.sections.map((name) => el('button', {
            type: 'button', 'aria-pressed': String(name === section), onclick: () => openSection(name),
        }, SECTIONS[name].label))));
    root.replaceChildren(...[
        el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' },
            el('h1', { class: 'ui-title' }, state.shop ? state.shop.label : 'Aussehen'),
            el('p', { class: 'ui-subtitle' }, 'Ziehen dreht die Figur, das Mausrad zoomt.'))),
        tabs,
        scroll,
        state.shop && el('div', { class: 'cart' }),
        el('div', { class: 'error', hidden: true }),
        el('footer', { class: 'ui-footer' },
            state.canCancel && el('button', { class: 'ui-btn', type: 'button', onclick: cancel }, 'Abbrechen'),
            state.shop ? el('button', { class: 'ui-btn ui-btn--confirm ui-btn--grow checkout', type: 'button', onclick: () => checkout(true) }, 'Zur Kasse') : following
                ? el('button', { class: 'ui-btn ui-btn--confirm ui-btn--grow', type: 'button', onclick: () => openSection(following) }, `Weiter: ${SECTIONS[following].label}`, icon('next'))
                // Der zweite Klick eines Doppelklicks auf "Weiter" darf nicht speichern.
                : el('button', { class: 'ui-btn ui-btn--confirm ui-btn--grow', type: 'button', onclick: (event) => event.detail < 2 && save() }, icon('check'), 'Fertig und speichern')),
    ].filter(Boolean));
    updateCart();
    scroll.scrollTop = top;
}

function openSection(name) {
    if (pending || name === section) return;
    section = name;
    render();
    send('section', { section: name }, 'section');
    showZone(SECTIONS[name].zone);
}

function showError(code) {
    const box = root.querySelector('.error');
    if (!box) return;
    box.replaceChildren(el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, errorText(code)));
    box.hidden = false;
}

// Wartet auf offene Änderungen und sperrt das Fenster, solange das Spiel arbeitet.
async function request(name, data) {
    if (pending) return null;
    pending = true;
    const controls = [...root.querySelectorAll('button:not(:disabled), input:not(:disabled)')];
    controls.forEach((node) => { node.disabled = true; });
    while (sending) await sending;
    const result = await UI.post(name, data);
    pending = false;
    controls.forEach((node) => { node.disabled = false; });
    return result;
}

async function setBody(body) {
    if (state.look.body === body) return;
    const result = await request('body', { body });
    if (!result) return;
    if (!result.ok) return showError(result.error);
    state = result.data;
    render();
    send('section', { section }, 'section');
}

async function save() {
    const result = await request('save');
    if (result && !result.ok) showError(result.error);
}

async function cancel() {
    const result = await request('cancel');
    if (result && !result.ok) showError(result.error);
}

// Drehen und Zoomen ---------------------------------------------------------------

let dragX = null;
let turn = 0;
stage.addEventListener('pointerdown', (event) => {
    dragX = event.clientX;
    stage.setPointerCapture(event.pointerId);
});
stage.addEventListener('pointermove', (event) => {
    if (dragX === null || pending) return;
    turn += (event.clientX - dragX) * 0.4;
    dragX = event.clientX;
    // Wird beim Senden zusammengefasst, damit keine Drehung verloren geht.
    send('camera', { get turn() { const value = turn; turn = 0; return value; } }, 'turn');
});
const release = () => { dragX = null; };
stage.addEventListener('pointerup', release);
stage.addEventListener('pointercancel', release);
stage.addEventListener('wheel', (event) => {
    if (!pending) UI.post('camera', { zoom: Math.sign(event.deltaY) * 0.1 });
}, { passive: true });

UI.on('open', (data) => {
    state = data;
    section = data.sections[0];
    pending = paying = false;
    method = 'cash';
    card = pin = null;
    queue.clear();
    turn = 0;
    root.hidden = stage.hidden = false;
    render();
    send('section', { section }, 'section');
    showZone(SECTIONS[section].zone);
});
UI.on('close', () => {
    root.hidden = stage.hidden = true;
    root.replaceChildren();
    queue.clear();
    state = pin = null;
    pending = false;
});
UI.post('ready');
