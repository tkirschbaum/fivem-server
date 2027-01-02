const $ = (id) => document.getElementById(id);
const { el } = UI;

const MESSAGES = {
    insufficient_funds: () => (method === 'cash' ? 'Im Portemonnaie ist nicht genug Bargeld. Loses Geld steckst du vorher im Inventar ein.' : 'Die Karte wurde abgelehnt. Auf dem Konto ist nicht genug Geld.'),
    no_card: 'Du hast diese Karte nicht mehr bei dir.',
    card_invalid: 'Diese Karte gilt nicht mehr.',
    card_blocked: 'Diese Karte ist gesperrt. Der Besitzer kann sie in jeder Bankfiliale freischalten.',
    wrong_pin: 'Die PIN ist falsch.',
    needs_license: 'Das gibt es nur mit deinem eigenen Waffenschein. Du musst ihn bei dir haben.',
    has_license: 'Du hast schon einen Waffenschein.',
    license_revoked: 'Die Polizei hat dir den Waffenschein entzogen. Einen neuen gibt es nur dort.',
    no_space: (item) => `Für ${item} ist kein Platz mehr. Räum im Inventar etwas weg oder nimm weniger.`,
    too_heavy: 'Das wird dir zu schwer. Nimm weniger oder leg etwas ab.',
    too_big_pockets: (item) => `${item} passt nicht in die Hosentasche. Dafür brauchst du einen Rucksack oder eine Dufflebag.`,
    too_long: (item) => `${item} passt nur in eine Dufflebag.`,
    no_bag_in_bag: (item) => `${item}: Du trägst schon eine Tasche. Leg sie zuerst ab, du kannst nur eine tragen.`,
    hands_full: 'Du trägst schon etwas in den Händen, zum Beispiel einen Kübel oder ein Paket. Mehr als eines geht nicht.',
    one_handgun: 'In die Hosentaschen passt nur eine Handfeuerwaffe. Für mehr brauchst du eine Tasche oder einen Waffengurt.',
    payment_unclear: 'Die Zahlung hat nicht geklappt. Wurde doch etwas abgebucht, bekommst du es in ein paar Minuten zurück.',
    refund_pending: 'Der Einkauf hat nicht geklappt. Du bekommst dein Geld in ein paar Minuten zurück.',
    timeout: 'Der Server antwortet nicht. Sieh im Inventar nach, bevor du es noch einmal versuchst.',
    closed: 'Der Laden hat gerade geschlossen.',
    too_far: 'Du bist zu weit weg.',
    busy: 'Einen Moment noch.',
};

let shop = null;
let cart = new Map(); // name -> Anzahl
let method = 'cash';
let card = null;      // id der Karte
let pin = null;       // null: keine PIN-Eingabe offen
let error = null;
let success = null;
let waiting = false;

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const numberText = (number) => String(number).replace(/(\d{4})(\d{4})/, '$1 $2');
const button = (label, onclick, kind = '', props = {}) => el('button', { class: `ui-btn ${kind}`, type: 'button', onclick, disabled: waiting, ...props }, label);
const product = (name) => shop.goods.find((entry) => entry.name === name);
const title = (entry) => (entry.pack ? `${entry.label} (${entry.pack} Stück)` : entry.label);
const total = () => [...cart].reduce((sum, [name, count]) => sum + product(name).price * count, 0);

function setup(data) {
    shop = { ...data, goods: list(data.goods), cards: list(data.cards) };
    for (const [name] of cart) if (!product(name) || product(name).locked) cart.delete(name);
    if (!shop.cards.some((entry) => entry.id === card)) card = shop.cards.length ? shop.cards[0].id : null;
    if (!card) method = 'cash';
}

function change(name, delta) {
    if (waiting || pin !== null) return;
    const next = Math.min(product(name).max, (cart.get(name) || 0) + delta);
    if (next > 0) cart.set(name, next); else cart.delete(name);
    error = success = null;
    render();
}

// Waren -----------------------------------------------------------------------------------

function productNode(entry) {
    const count = cart.get(entry.name);
    return el('button', {
        class: 'product', type: 'button', title: entry.description, disabled: entry.locked, 'data-id': `add-${entry.name}`,
        'aria-pressed': String(Boolean(count)), 'aria-label': `${title(entry)}, ${UI.money(entry.price)}${entry.locked ? ', nur mit Waffenschein' : ''}`,
        onclick: () => change(entry.name, 1),
    }, ItemIcons.get(entry.name), el('span', { class: 'product__name' }, entry.label),
    el('span', { class: 'product__row' }, el('span', { class: 'price' }, UI.money(entry.price)),
        el('span', { class: 'ui-muted' }, entry.locked ? 'Schein nötig' : entry.pack ? `${entry.pack} Stück` : '')));
}

// Warenkorb ---------------------------------------------------------------------------------

function lineNode([name, count]) {
    const entry = product(name);
    const step = (sign, delta, label, off) => button(sign, () => change(name, delta), 'ui-btn--icon', { 'aria-label': `${entry.label}: ${label}`, 'data-id': `${label}-${name}`, disabled: waiting || off });
    return el('li', { class: 'line' }, ItemIcons.get(name),
        el('span', { class: 'line__text' }, el('span', { class: 'line__name' }, title(entry)), el('span', { class: 'ui-muted ui-number note' }, UI.money(entry.price * count))),
        el('span', { class: 'steps' }, step('−', -1, 'weniger'), el('span', {}, count), step('+', 1, 'mehr', count >= entry.max)));
}

function errorText() {
    const text = MESSAGES[error.code];
    const entry = error.item && product(error.item);
    return typeof text === 'function' ? text(entry ? entry.label : 'Das') : text || 'Das hat nicht geklappt. Versuche es gleich noch einmal.';
}
const status = () => (error ? el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, errorText())
    : success ? el('p', { class: 'ui-notice', role: 'status' }, success) : null);

function paymentNodes() {
    const pick = (value) => { if (waiting) return; method = value; error = success = null; render(); };
    const nodes = [el('div', { class: 'ui-segment' }, [['cash', 'Bargeld'], ['card', 'Bankkarte']].map(([key, label]) =>
        el('button', { type: 'button', 'data-id': key, disabled: key === 'card' && !card, 'aria-pressed': String(key === method), onclick: () => pick(key) }, label)))];
    if (method === 'cash') {
        nodes.push(el('p', { class: 'ui-muted note ui-number' }, `${UI.money(shop.cash)} im Portemonnaie${card ? '' : ', keine Karte dabei'}`));
    } else if (shop.cards.length > 1) {
        nodes.push(el('div', { class: 'ui-list cards' }, shop.cards.map((entry) => el('button', {
            class: 'ui-item', type: 'button', 'aria-pressed': String(entry.id === card), onclick: () => { if (waiting) return; card = entry.id; error = null; render(); },
        }, el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, entry.name), el('span', { class: 'ui-item__sub ui-number' }, numberText(entry.number)))))));
    } else {
        nodes.push(el('p', { class: 'ui-muted note ui-number' }, `Karte von ${shop.cards[0].name}. ${total() > shop.contactless ? 'Mit PIN' : `Bis ${UI.money(shop.contactless)} ohne PIN`}`));
    }
    return nodes;
}

function basketNodes() {
    const lines = [...cart];
    return [
        el('div', { class: 'basket__head' }, 'Warenkorb', lines.length > 0 && el('button', { type: 'button', onclick: () => { if (waiting) return; cart.clear(); error = success = null; render(); } }, 'Leeren')),
        lines.length ? el('ul', { class: 'basket__list' }, lines.map(lineNode))
            : el('div', { class: 'basket__list' }, el('p', { class: 'empty ui-muted' }, 'Klick links auf eine Ware, um sie in den Warenkorb zu legen.')),
        el('div', { class: 'pay' }, [
            el('div', { class: 'total' }, el('span', { class: 'ui-muted' }, 'Summe'), el('strong', {}, UI.money(total()))),
            ...paymentNodes(), status(),
            button(waiting ? 'Einen Moment' : 'Bezahlen', pay, 'ui-btn--confirm', { disabled: waiting || !lines.length, 'data-id': 'pay' }),
        ].filter(Boolean)),
    ];
}

// PIN -----------------------------------------------------------------------------------------

function type(digit) {
    if (waiting || pin.length >= 4) return;
    pin += digit;
    error = null;
    if (pin.length === 4) send(pin); else render();
}
function erase() { if (!waiting) { pin = pin.slice(0, -1); render(); } }
function leavePin() { if (!waiting) { pin = null; error = null; render(); } }

function pinNodes() {
    return [el('div', { class: 'pinpad' }, [
        el('div', {}, el('p', { class: 'ui-muted' }, waiting ? 'Zahlung läuft' : 'Gib die PIN ein'), el('div', { class: 'total', style: 'justify-content:center' }, el('strong', {}, UI.money(total())))),
        el('div', { class: 'pin', role: 'img', 'aria-label': `${pin.length} von 4 Ziffern` }, [0, 1, 2, 3].map((i) => el('span', { class: i < pin.length ? 'filled' : '' }))),
        status(),
        el('div', { class: 'keypad' }, [1, 2, 3, 4, 5, 6, 7, 8, 9].map((digit) => button(String(digit), () => type(String(digit)))),
            button('Zurück', leavePin, 'small'), button('0', () => type('0')), button(UI.icon('back'), erase, '', { 'aria-label': 'Letzte Ziffer löschen' })),
    ].filter(Boolean))];
}

// Bezahlen ---------------------------------------------------------------------------------------

function pay() {
    if (waiting || !cart.size) return;
    error = success = null;
    if (method === 'cash' && total() > shop.cash) { error = { code: 'insufficient_funds' }; return render(); }
    if (method === 'card' && total() > shop.contactless) { pin = ''; return render(); }
    send(null);
}

async function send(code) {
    const opened = shop;
    const sum = total();
    waiting = true;
    render();
    const res = await UI.post('buy', {
        cart: [...cart].map(([name, count]) => ({ name, count })),
        payment: method === 'card' ? { method, card, pin: code ?? undefined } : { method },
    });
    if (!shop || shop !== opened) return; // inzwischen geschlossen
    waiting = false;
    if (res.ok) {
        cart.clear();
        pin = null;
        success = `${UI.money(sum)} bezahlt. Alles ist in deinem Inventar.`;
        if (res.data) setup(res.data);
    } else {
        error = { code: res.error, item: res.item };
        pin = res.error === 'wrong_pin' || (res.error === 'pin_required') ? '' : null; // bei falscher PIN gleich noch einmal
    }
    render();
}

function render() {
    if (!shop) return;
    const window_ = $('window');
    const scroll = ['.goods', '.basket__list', '.cards'].map((name) => [name, window_.querySelector(name)?.scrollTop || 0]);
    const focus = document.activeElement?.dataset?.id;
    const subtitle = [shop.branch && `Filiale ${shop.branch}`, shop.discount > 0 && `Frisch beliefert: alles ${shop.discount} % günstiger`].filter(Boolean).join(' · ');
    window_.replaceChildren(
        el('header', { class: 'ui-header' }, shop.logo && el('img', { class: 'logo', src: `logos/${shop.logo}.webp`, alt: '' }), el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, shop.label),
            subtitle && el('p', { class: 'ui-subtitle' }, subtitle)),
            button([el('span', { class: 'key' }, 'ESC'), 'Verlassen'], close)),
        el('div', { class: 'shop' }, el('div', { class: 'goods' }, shop.goods.map(productNode)), el('section', { class: 'basket' }, pin === null ? basketNodes() : pinNodes())));
    for (const [name, top] of scroll) if (top && window_.querySelector(name)) window_.querySelector(name).scrollTop = top;
    if (focus) window_.querySelector(`[data-id="${focus}"]`)?.focus({ preventScroll: true });
}

function close() { if (!waiting) UI.post('close'); }

UI.on('open', (data) => {
    cart = new Map();
    method = 'cash';
    pin = error = success = card = null;
    waiting = false;
    setup(data);
    $('window').hidden = false;
    render();
});
UI.on('close', () => { shop = pin = null; waiting = false; $('window').hidden = true; $('window').replaceChildren(); });
UI.on('cash', (balance) => { if (shop) { shop.cash = balance; if (!waiting) render(); } });
UI.on('hint', (data) => {
    $('hint').hidden = !data;
    if (data) $('hint').replaceChildren(el('span', { class: 'key' }, data.key), data.text);
});

document.addEventListener('keydown', (event) => {
    if (!shop) return;
    if (event.key === 'Escape') return pin === null ? close() : leavePin();
    if (pin === null) return;
    if (/^\d$/.test(event.key)) type(event.key);
    if (event.key === 'Backspace') erase();
});

UI.post('ready');
