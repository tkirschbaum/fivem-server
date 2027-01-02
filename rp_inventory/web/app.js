const $ = (id) => document.getElementById(id);
const { el, icon } = UI;

// Texte zu den Fehler- und Hinweiscodes des Servers
const MESSAGES = {
    too_big_pockets: 'Das ist zu groß für die Hosentasche.',
    no_bag: 'Dafür brauchst du einen Rucksack oder eine Dufflebag mit freiem Platz.',
    too_long: 'Langwaffen passen nur in eine Dufflebag.',
    one_handgun: 'In die Hosentaschen passt nur eine Handfeuerwaffe.',
    not_allowed: 'Dein Rang darf das hier nicht herausnehmen.',
    hands_full: 'Du trägst schon etwas in den Händen.',
    only_hands: 'Das trägst du in den Händen, es passt in keine Tasche.',
    no_bag_in_bag: 'Eine Tasche passt nicht in eine Tasche. Du kannst nur eine tragen.',
    not_for_belt: 'Das passt nicht in den Waffengurt.',
    not_for_wallet: 'Ins Portemonnaie passen nur Bargeld, Papiere und Karten.',
    not_for_keys: 'An den Schlüsselbund passen nur Schlüssel.',
    not_for_bucket: 'In den Kübel passen nur Kohle, Erze und Edelsteine.',
    wrong_place: 'Das gehört an eine andere Stelle.',
    wrong_body: 'Das passt dir nicht.',
    fixed: 'Dein Portemonnaie bleibt bei dir. Bargeld und Papiere kannst du herausnehmen.',
    no_space: 'Hier ist kein Platz mehr frei.',
    stack_full: 'Dieser Stapel ist voll.',
    slot_taken: 'Dieser Platz ist belegt.',
    too_heavy: 'Das ist dir zu schwer.',
    other_too_heavy: 'Dort ist kein Gewicht mehr frei.',
    other_full: 'Dort ist kein Platz mehr frei.',
    nobody_near: 'Es steht niemand direkt neben dir.',
    target_full: 'Die Person hat dafür keinen Platz.',
    take_first: 'Nimm es zuerst zu dir.',
    take_off_drop: 'Zieh die Tasche auf den Boden, um sie abzulegen.',
    in_vehicle: 'Steig dafür erst aus.',
    healthy: 'Du bist nicht verletzt.',
    needs_lighter: 'Du brauchst ein Feuerzeug.',
    not_usable: 'Das lässt sich nicht benutzen.',
    not_found: 'Das ist nicht mehr da.',
    no_belt: 'Du trägst keinen Waffengurt.',
    insufficient_funds: 'So viel Bargeld hast du nicht dabei.',
    invalid_amount: 'Gib einen gültigen Betrag ein.',
    busy: 'Einen Moment, du bist noch beschäftigt.',
    dead: 'Das geht gerade nicht.',
    restrained: 'Deine Hände sind gefesselt.',
    not_loaded: 'Dein Inventar wird noch geladen.',
    timeout: 'Der Server antwortet nicht. Versuche es gleich noch einmal.',
    load_failed: 'Dein Inventar konnte nicht geladen werden. Bitte verbinde dich neu.',
    no_ammo: 'Du hast keine passende Munition dabei.',
    some_left: 'Der Rest passt nicht hinein.',
    lost_items: 'Deine Taschen liegen noch dort, wo du gestorben bist.',
};
const ZONES = ['pockets', 'wallet', 'keys', 'bag', 'bucket', 'inner', 'belt', 'other'];
const LEFT = [['hat', 'Kopf'], ['glasses', 'Brille'], ['top', 'Oberkörper'], ['legs', 'Beine'], ['shoes', 'Schuhe']];
const RIGHT = [['vest', 'Weste'], ['bag', 'Tasche'], ['belt', 'Waffengurt']];
const FIGURE = 'M50 4c7 0 11 5 11 12.5 0 6-2.5 11-6 14V37c1 3 6 4.5 12 6.5 7 2.300 10.5 7 11.5 15l3 26 5 25c.8 4 1.5 7 1 11-.4 4-2 8-4 9.5-2.5 1.5-5-1-5.5-4l-1-9-8-27-5.5-22-1.5 17c-.5 8 2.5 16 3 26l-1 33-2 26 .5 29c0 3 6 5 6.5 9 .3 2.5-1.5 3.5-4 3.5h-9c-2.5 0-4-1.5-4-4l-.5-37-2-28-1-25-1 25-2 28-.5 37c0 2.5-1.5 4-4 4h-9c-2.5 0-4.300-1-4-3.5.5-4 6.5-6 6.5-9l.5-29-2-26-1-33c.5-10 3.5-18 3-26l-1.5-17-5.5 22-8 27-1 9c-.5 3-3 5.5-5.5 4-2-1.5-3.600-5.5-4-9.5-.5-4 .2-7 1-11l5-25 3-26c1-8 4.5-12.700 11.5-15 6-2 11-3.5 12-6.5v-6.5c-3.5-3-6-8-6-14C39 9 43 4 50 4z';

let config = { items: {}, maxWeight: 1, quickSlots: 6 };
let state = null;
let selected = null; // { id } oder { cash: true }
let amount = null;   // null = alles
let waiting = false;
let drag = null;
let openedAt = 0;

const isMoney = (name) => name === 'cash' || name === 'dirty_money';
const defOf = (name) => config.items[name] || { label: 'Unbekannt', description: 'Dieses Item gibt es nicht mehr.' };
const kilo = (grams) => `${(grams / 1000).toLocaleString('de-DE', { minimumFractionDigits: 1, maximumFractionDigits: grams < 100 && grams > 0 ? 2 : 1 })} kg`;

// Hinweise ------------------------------------------------------------------------

function toast(text, { item, error } = {}) {
    const node = el('div', { class: `toast${error ? ' toast--error' : ''}` }, item && ItemIcons.get(item), text);
    $('toasts').append(node);
    while ($('toasts').children.length > 3) $('toasts').firstChild.remove();
    setTimeout(() => node.remove(), 4000);
}

UI.on('notice', ({ code, item, count, text, error }) => {
    if (text) return toast(text, { error }); // fertiger Text aus einem anderen Skript
    const label = item && defOf(item).label;
    const what = isMoney(item) ? UI.money(count) : count > 1 ? `${count}x ${label}` : label;
    if (code === 'received') toast(`${what} erhalten`, { item });
    else if (code === 'given') toast(`${what} übergeben`, { item });
    else if (code === 'removed') toast(`${what} abgegeben`, { item });
    else if (code === 'not_with_you') toast(`${label} hast du nicht mehr dabei.`, { item });
    else toast(MESSAGES[code] || 'Das hat nicht geklappt.', { error: code !== 'lost_items' && code !== 'some_left' });
});

// Anfragen -------------------------------------------------------------------------

async function act(action, data) {
    if (waiting) return;
    waiting = true;
    const res = await UI.post('act', { action, data });
    waiting = false;
    if (!res.ok) toast(MESSAGES[res.error] || 'Das hat nicht geklappt.', { error: true });
}

// Eine leere Lua-Liste kann als {} statt [] ankommen.
function receive(data) {
    const list = (value) => (Array.isArray(value) ? value : []);
    data.equip = list(data.equip);
    data.quick = list(data.quick);
    for (const zone of ZONES) if (data[zone]) data[zone].items = list(data[zone].items);
    return data;
}

const place = (entry) => ({ zone: entry.zone, slot: entry.item.slot, id: entry.item.id, bag: entry.zone === 'inner' ? state.inner.id : null });
const FOREIGN = ['other', 'inner']; // liegt am Boden oder im Lager, nicht beim Spieler

function entries() {
    const list = [];
    const add = (zone, items) => items.forEach((item) => list.push({ zone, item }));
    add('equip', state.equip);
    for (const zone of ZONES) if (state[zone]) add(zone, state[zone].items);
    return list;
}
const byId = (id) => entries().find((entry) => entry.item.id === id);

function select(next) {
    selected = next;
    amount = null;
    render();
}

// Plätze ---------------------------------------------------------------------------

const countText = (item) => (item.meta?.plate ? item.meta.plate : isMoney(item.name) ? UI.money(item.count) : (item.count > 1 ? `${item.count}x` : ''));

function slotNode(zone, slot, item, extra = {}) {
    const isSelected = item && selected && selected.id === item.id && zone !== 'quick';
    const def = item && defOf(item.name);
    const node = el('button', {
        class: `slot${item ? ' slot--filled' : ''}`, type: 'button', 'data-zone': zone, 'data-slot': slot, tabindex: item ? 0 : -1,
        'aria-pressed': item && zone !== 'quick' ? String(Boolean(isSelected)) : null,
        'aria-label': item ? `${def.label}${countText(item) && `, ${countText(item)}`}` : 'Freier Platz', title: item ? def.label : null,
    }, extra.number && el('span', { class: 'slot__number' }, extra.number),
    item && ItemIcons.get(item.name),
    item && !extra.number && zone !== 'equip' && el('span', { class: `slot__count${isMoney(item.name) || item.meta?.plate ? ' slot__count--wide' : ''}` }, countText(item)),
    item && zone === 'other' && state.inner && state.inner.id === item.id && el('span', { class: 'slot__open' }, 'offen'),
    item && !extra.number && state.hand === item.id && el('span', { class: 'slot__hand' }));
    if (item) node.entry = { zone, item, quick: extra.number };
    return node;
}

function cashNode() {
    const node = el('button', {
        class: 'slot slot--filled', type: 'button', 'data-zone': 'wallet', 'data-slot': 0,
        'aria-pressed': String(Boolean(selected && selected.cash)), title: 'Bargeld', 'aria-label': `Bargeld, ${UI.money(state.wallet.cash)}`,
    }, ItemIcons.get('cash'), el('span', { class: 'slot__count slot__count--wide' }, UI.money(state.wallet.cash)));
    node.entry = { zone: 'wallet', cash: true, item: { name: 'cash' } };
    return node;
}

// visible: nur so viele Plätze zeigen
function gridNode(name, columns, { first, visible } = {}) {
    const zone = state[name];
    const taken = new Map(zone.items.map((item) => [item.slot, item]));
    const slots = [];
    for (let slot = 1; slot <= (visible || zone.slots); slot++) slots.push(slotNode(name, slot, taken.get(slot)));
    return el('div', { class: 'zone__grid', style: `--columns:${columns}` }, first, slots);
}

function zoneNode(name, title, iconName, columns, { tools, count, visible } = {}) {
    const zone = state[name];
    const text = count ?? (name === 'other' && zone.kind === 'drop' ? ''
        : `${zone.items.length} / ${zone.slots}${zone.maxWeight ? ` · ${kilo(zone.weight)} / ${kilo(zone.maxWeight)}` : ''}`);
    return el('section', { class: 'zone' },
        el('h2', { class: 'zone__head' }, icon(iconName), title, tools, el('span', { class: 'zone__count' }, text)),
        gridNode(name, columns, { visible }));
}

// Belegte Reihen und mindestens ein freier Platz, damit immer noch etwas dazupasst
function shownSlots({ items, slots }, columns) {
    const taken = new Set(items.map((item) => item.slot));
    let free = 1;
    while (taken.has(free)) free++;
    return Math.min(slots, Math.ceil(Math.max(free, ...taken) / columns) * columns);
}

const keysNode = () => zoneNode('keys', 'Schlüsselbund', 'key', 4, { count: state.keys.items.length || '', visible: shownSlots(state.keys, 4) });

// Steht links am Fenster heraus
function renderWallet() {
    const node = $('wallet');
    node.hidden = !state.wallet;
    if (state.wallet) node.replaceChildren(el('h2', { class: 'wallet__title' }, 'Portemonnaie'), gridNode('wallet', 1, { first: cashNode() }));
}

function bodyNode() {
    const worn = new Map(state.equip.map((item) => [item.slot, item]));
    const side = (list) => el('div', { class: 'body__side' }, list.map(([slot, label]) =>
        el('div', {}, el('span', { class: 'body__label' }, label), slotNode('equip', slot, worn.get(slot)))));
    const figure = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    figure.setAttribute('viewBox', '8 0 84 228');
    figure.setAttribute('class', 'body__figure');
    figure.setAttribute('aria-hidden', 'true');
    figure.innerHTML = `<path d="${FIGURE}"/>`;
    return el('div', { class: 'column' }, el('div', { class: 'body' }, side(LEFT), figure, side(RIGHT)));
}

function zonesNode() {
    const other = state.other;
    if (!other) state.other = { kind: 'drop', items: [], slots: 10 }; // leerer Boden als Ablageziel
    const inner = state.inner;
    const all = (label, take) => el('button', { class: 'zone__tool', type: 'button', onclick: () => act('repack', { bag: inner.id, take }) }, label);
    const tools = inner && state.bag && el('span', { class: 'zone__tools' }, all('Alles herausnehmen', true), all('Alles hineinlegen', false));
    const nodes = [
        el('div', { class: 'zones__row' },
            zoneNode('pockets', 'Hosentaschen', 'pocket', 6), keysNode()),
        state.bag ? zoneNode('bag', defOf(state.bag.name).label, 'bag', 10)
            : el('section', { class: 'zone' }, el('h2', { class: 'zone__head' }, icon('bag'), 'Keine Tasche'),
                el('p', { class: 'zone__empty' }, 'Größeres passt nur in einen Rucksack, Langwaffen nur in eine Dufflebag.')),
        state.bucket && zoneNode('bucket', 'Kübel', 'bucket', 10),
        inner && zoneNode('inner', `${defOf(inner.name).label} ${state.other.kind === 'stash' ? 'im Lager' : 'am Boden'}`, inner.name === 'bucket' ? 'bucket' : defOf(inner.name).equip === 'belt' ? 'belt' : 'bag', 10, { tools }),
        state.belt && zoneNode('belt', 'Waffengurt', 'belt', 10),
        state.other.kind === 'stash' ? zoneNode('other', state.other.label, 'chest', 10) : zoneNode('other', 'Am Boden', 'ground', 10, { visible: shownSlots(state.other, 10) }),
    ];
    return el('div', { class: 'column zones' }, nodes.filter(Boolean));
}

// Details --------------------------------------------------------------------------

function facts(item, def) {
    const meta = item.meta || {};
    const list = [['Gewicht', kilo(item.weight)]];
    if (item.count > 1) list.push(['Anzahl', item.name === 'cash' ? UI.money(item.count) : item.count]);
    if (def.stack > 1 && item.name !== 'cash') list.push(['Stapelbar', `bis ${def.stack}`]);
    if (def.clip) list.push(['Magazin', `${meta.ammo || 0} / ${def.clip}`]);
    if (def.ammo) list.push(['Munition', defOf(def.ammo).label]);
    if (meta.evidence) list.push(['Beweisnummer', meta.evidence]);
    if (meta.serial) list.push(['Seriennummer', meta.serial]);
    if (meta.armour != null) list.push(['Schutz', `${meta.armour} %`]);
    if (def.use && def.use.uses) list.push(['Übrig', `${meta.left || def.use.uses} / ${def.use.uses}`]);
    if (item.filled != null && item.name !== 'wallet') list.push(['Inhalt', `${item.filled} / ${def.slots} Plätze`]);
    if (def.graded && meta.quality) list.push(['Güte', ['Gestreckt', 'Gut', 'Rein'][meta.quality - 1]]);
    if (meta.model) list.push(['Fahrzeug', meta.model]);
    if (meta.home) list.push(['Passt zu', meta.label]);
    if (meta.plate) list.push(['Kennzeichen', meta.plate]);
    if (item.name === 'phone' && meta.number) list.push(['Nummer', String(meta.number).replace(/(\d{3})(\d{3})/, '$1 $2')]);
    if (meta.name) list.push(['Name', meta.name]);
    if (meta.account) list.push(['IBAN', String(meta.account).replace(/(\d{4})(\d{4})/, '$1 $2')]);
    if (def.clothing) list.push(['Modell', `${meta.style}, Farbe ${meta.texture + 1}`]);
    return el('dl', { class: 'ui-facts' }, list.map(([name, value]) => el('div', {}, el('dt', {}, name), el('dd', {}, String(value)))));
}

function amountNode(max) {
    const input = el('input', { class: 'ui-input', type: 'text', inputmode: 'numeric', 'aria-label': 'Menge', placeholder: 'Alles', value: amount ?? '' });
    const set = (value) => {
        amount = Number.isFinite(value) && value >= 1 ? Math.min(max, Math.floor(value)) : null;
        input.value = amount ?? '';
    };
    input.addEventListener('input', () => set(parseInt(input.value.replace(/\D/g, ''), 10)));
    const step = (delta) => set(amount == null ? (delta > 0 ? 1 : max - 1) : amount + delta);
    return el('div', { class: 'ui-field' }, el('span', { class: 'ui-label' }, 'Menge'),
        el('div', { class: 'details__amount' },
            el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Weniger', onclick: () => step(-1) }, '−'), input,
            el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Mehr', onclick: () => step(1) }, '+')));
}

const button = (label, iconName, onclick, kind = '') => el('button', { class: `ui-btn ${kind}`, type: 'button', onclick }, iconName && icon(iconName), label);

function useLabel(entry, def) {
    if (def.weapon) return state.hand === entry.item.id ? 'Wegstecken' : 'In die Hand nehmen';
    if (def.equip) return entry.zone === 'equip' ? (def.slots ? null : 'Ausziehen') : def.slots || def.equip === 'vest' ? 'Anlegen' : 'Anziehen';
    return def.use ? def.use.label : null;
}

function detailsNode() {
    const wrap = (...content) => el('div', { class: 'column' }, el('div', { class: 'details' }, ...content));
    if (selected && selected.cash) {
        const cash = state.wallet ? state.wallet.cash : 0;
        const send = (mode) => act('cash', { mode, amount: amount ?? cash });
        return wrap(el('div', { class: 'details__picture' }, ItemIcons.get('cash')),
            el('div', {}, el('h2', { class: 'ui-title' }, 'Bargeld'), el('p', { class: 'ui-muted details__text' }, 'Sicher in deinem Portemonnaie. Damit bezahlst du.')),
            el('dl', { class: 'ui-facts' }, el('div', {}, el('dt', {}, 'Betrag'), el('dd', {}, UI.money(cash)))),
            amountNode(cash),
            el('div', { class: 'details__actions' },
                button('Herausnehmen', 'wallet', () => send('out'), 'ui-btn--primary'),
                button('Geben', 'give', () => send('give')),
                button('Ablegen', 'ground', () => send('drop'))));
    }
    const entry = selected && byId(selected.id);
    if (!entry) {
        selected = null;
        return wrap(el('p', { class: 'details__none' }, 'Wähle ein Item aus, um mehr darüber zu sehen. Mit der Maus kannst du alles verschieben.'));
    }

    const { item, zone } = entry;
    const def = defOf(item.name);
    const from = place(entry);
    const stash = state.other && state.other.kind === 'stash';
    const actions = [];
    if (FOREIGN.includes(zone)) {
        const swap = def.slots && def.equip && state.equip.some((worn) => worn.slot === def.equip);
        actions.push(button(swap ? 'Mit deiner tauschen' : stash || zone === 'inner' ? 'Herausnehmen' : 'Aufheben', 'hand', () => act('take', { from, count: amount }), 'ui-btn--primary'));
        if (zone === 'other' && item.filled != null && state.inner?.id !== item.id) actions.push(button('Inhalt zeigen', 'bag', () => act('open', { from })));
    } else {
        const label = useLabel(entry, def);
        if (label) actions.push(button(label, null, () => act('use', { from }), 'ui-btn--primary'));
        if (!def.fixed) {
            actions.push(button('Geben', 'give', () => act('give', { from, count: amount })));
            actions.push(button(stash ? 'Hineinlegen' : 'Ablegen', stash ? 'chest' : 'ground', () => act('store', { from, count: amount })));
        }
    }
    if (item.count > 1) actions.push(button('Teilen', 'split', () => act('split', { from, count: amount ?? Math.floor(item.count / 2) })));
    return wrap(el('div', { class: 'details__picture' }, ItemIcons.get(item.name)),
        el('div', {}, el('h2', { class: 'ui-title' }, def.label), el('p', { class: 'ui-muted details__text' }, def.description)),
        facts(item, def), item.count > 1 && amountNode(item.count), el('div', { class: 'details__actions' }, actions));
}

// Fenster --------------------------------------------------------------------------

function footNode() {
    const share = Math.min(100, (state.weight / config.maxWeight) * 100);
    const meter = el('div', { class: `ui-meter${share >= 90 ? ' ui-meter--critical' : ''}` },
        el('div', { class: 'ui-meter__track' }, el('div', { class: 'ui-meter__fill', style: `width:${share}%` })));
    const all = entries();
    const quick = new Map(state.quick.map((entry) => [entry.slot, entry]));
    const slots = [];
    for (let slot = 1; slot <= config.quickSlots; slot++) {
        const entry = quick.get(slot);
        const owned = entry && all.some(({ zone, item }) => !FOREIGN.includes(zone) && (item.id === entry.id || item.name === entry.name));
        const node = slotNode('quick', slot, entry && { id: entry.id, name: entry.name, count: 1, slot }, { number: String(slot) });
        if (entry && !owned) node.style.opacity = '.45';
        slots.push(node);
    }
    return el('footer', { class: 'foot' },
        el('div', { class: 'weight' },
            el('div', { class: 'weight__text' }, icon('weight'), el('strong', { class: 'ui-number' }, kilo(state.weight)), el('span', { class: 'ui-muted' }, `von ${kilo(config.maxWeight)}`)), meter),
        el('div', { class: 'quick' },
            el('div', { class: 'quick__label' }, 'Schnellzugriff', el('p', { class: 'ui-subtitle' }, 'Items hierher ziehen, Rechtsklick entfernt sie')),
            el('div', { class: 'quick__slots' }, slots)),
        el('div', {}, button('Inventar sortieren', 'sort', () => act('sort', {}), 'ui-btn--confirm')));
}

function render() {
    if (!state) return;
    const window_ = $('window');
    const scroll = window_.querySelector('.zones')?.scrollTop || 0;
    const focus = document.activeElement?.dataset?.zone && { ...document.activeElement.dataset };
    window_.replaceChildren(
        el('header', { class: 'ui-header' },
            el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, 'Inventar')),
            el('button', { class: 'ui-btn', type: 'button', onclick: close }, el('span', { class: 'key' }, 'ESC'), 'Schließen')),
        el('div', { class: 'columns' }, bodyNode(), zonesNode(), detailsNode()),
        footNode());
    renderWallet();
    window_.querySelector('.zones').scrollTop = scroll;
    if (focus) document.querySelector(`[data-zone="${focus.zone}"][data-slot="${focus.slot}"]`)?.focus({ preventScroll: true });
}

function close() { UI.post('close'); }

UI.on('open', (data) => {
    state = receive(data);
    selected = null;
    amount = null;
    waiting = false;
    openedAt = performance.now();
    $('window').hidden = false;
    render();
});
UI.on('update', (data) => {
    if ($('window').hidden) return;
    state = receive(data);
    const entry = selected && selected.id && byId(selected.id);
    if (entry && amount && amount > entry.item.count) amount = null;
    if (!$('window').contains(document.activeElement) || document.activeElement.tagName !== 'INPUT') return render();
    const { value } = document.activeElement; // beim Tippen nicht aus dem Feld werfen
    render();
    const input = $('window').querySelector('.details__amount .ui-input');
    if (input) { input.value = value; input.focus(); }
});
UI.on('close', () => {
    endDrag();
    state = null;
    $('window').hidden = $('wallet').hidden = true;
});

// Maus ----------------------------------------------------------------------------

const slotAt = (x, y) => document.elementFromPoint(x, y)?.closest('.slot');

function endDrag() {
    if (!drag) return;
    drag.ghost?.remove();
    document.querySelectorAll('.slot--target, .slot--dragged').forEach((node) => node.classList.remove('slot--target', 'slot--dragged'));
    drag = null;
}

function dropOn(entry, target) {
    const zone = target?.dataset.zone;
    if (entry.quick) { // Belegung verschieben oder entfernen
        const from = byId(entry.item.id);
        if (zone === 'quick' && from) return act('quick', { slot: Number(target.dataset.slot), from: place(from) });
        if (zone !== 'quick') return act('quick', { slot: Number(entry.quick) });
        return;
    }
    if (!zone) return;
    if (entry.cash) {
        if (zone === 'wallet' || zone === 'quick' || zone === 'equip') return;
        const value = (selected && selected.cash && amount) || state.wallet.cash;
        if (zone === 'inner' || (zone === 'other' && state.other.kind === 'stash')) return toast('Nimm das Geld zuerst aus dem Portemonnaie.', { error: true });
        return act('cash', { mode: zone === 'other' ? 'drop' : 'out', amount: value });
    }
    if (zone === 'quick') return act('quick', { slot: Number(target.dataset.slot), from: place(entry) });
    const slot = zone === 'equip' ? target.dataset.slot : Number(target.dataset.slot);
    if (zone === entry.zone && slot === entry.item.slot) return;
    const count = selected && selected.id === entry.item.id && amount ? amount : null;
    act('move', { from: place(entry), to: { zone, slot, bag: zone === 'inner' ? state.inner.id : null }, count });
}

document.addEventListener('pointerdown', (event) => {
    const node = event.button === 0 && event.target.closest('.slot');
    if (node && node.entry) drag = { entry: node.entry, x: event.clientX, y: event.clientY };
});

document.addEventListener('pointermove', (event) => {
    if (!drag) return;
    if (!drag.ghost) {
        if (Math.hypot(event.clientX - drag.x, event.clientY - drag.y) < 6) return;
        drag.ghost = el('div', { class: 'ghost' }, ItemIcons.get(drag.entry.item.name));
        document.body.append(drag.ghost);
        document.querySelector(`.slot[data-zone="${drag.entry.zone}"][data-slot="${drag.entry.cash ? 0 : drag.entry.item.slot}"]`)?.classList.add('slot--dragged');
    }
    drag.ghost.style.left = `${event.clientX}px`;
    drag.ghost.style.top = `${event.clientY}px`;
    document.querySelectorAll('.slot--target').forEach((node) => node.classList.remove('slot--target'));
    slotAt(event.clientX, event.clientY)?.classList.add('slot--target');
});

document.addEventListener('pointerup', (event) => {
    if (!drag) return;
    const { entry, ghost } = drag;
    const target = slotAt(event.clientX, event.clientY);
    endDrag();
    if (ghost) dropOn(entry, target);
});

document.addEventListener('click', (event) => {
    const entry = event.target.closest('.slot')?.entry;
    if (!entry || !state) return;
    if (entry.quick) {
        const item = byId(entry.item.id);
        return item && select({ id: item.item.id });
    }
    if (event.shiftKey && !entry.cash) {
        const from = place(entry);
        if (FOREIGN.includes(entry.zone)) return act('take', { from });
        return state.inner && entry.zone !== 'equip' ? act('repack', { bag: state.inner.id, from }) : act('store', { from });
    }
    if (entry.cash ? selected?.cash : selected?.id === entry.item.id) return;
    select(entry.cash ? { cash: true } : { id: entry.item.id });
});

// Doppelklick benutzt bzw. hebt auf. Gezählt über die ID, weil das Auswählen neu zeichnet.
document.addEventListener('dblclick', (event) => {
    const entry = event.target.closest('.slot')?.entry;
    if (!entry || entry.cash || entry.quick) return;
    if (FOREIGN.includes(entry.zone)) act('take', { from: place(entry) });
    else if (useLabel(entry, defOf(entry.item.name))) act('use', { from: place(entry) });
});

document.addEventListener('contextmenu', (event) => {
    event.preventDefault();
    const entry = event.target.closest('.slot')?.entry;
    if (entry && entry.quick) act('quick', { slot: Number(entry.quick) });
});

document.addEventListener('keydown', (event) => {
    if ($('window').hidden) return;
    if (event.key !== 'Escape' && event.key !== 'Tab') return;
    event.preventDefault();
    // Die Taste vom Öffnen kann noch gedrückt sein.
    if (!event.repeat && performance.now() - openedAt > 300) close();
});

// Im Spiel ---------------------------------------------------------------------------

UI.on('hint', (data) => {
    $('hint').hidden = !data;
    if (data) $('hint').replaceChildren(el('span', { class: 'key' }, data.key), 'Aufheben');
});

UI.on('progress', (data) => {
    $('progress').hidden = !data;
    if (!data) return;
    const fill = el('div', { class: 'progress__fill', style: `animation-duration:${data.time}ms` });
    $('progress').replaceChildren(
        el('div', { class: 'progress__top' }, el('span', {}, defOf(data.item).label), el('span', { class: 'ui-muted' }, el('span', { class: 'key' }, 'X'), ' Abbrechen')),
        el('div', { class: 'ui-meter' }, el('div', { class: 'ui-meter__track' }, fill)));
});

const GENDERS = { male: 'Männlich', female: 'Weiblich', diverse: 'Divers' };
let documentTimer;
UI.on('document', (data) => {
    const rows = [['Name', data.name], ['Geburtsdatum', data.birthdate && UI.date(data.birthdate)], ['Geschlecht', GENDERS[data.gender]], ['Nummer', data.number]];
    $('document').replaceChildren(
        el('div', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h2', { class: 'ui-title' }, data.title), el('p', { class: 'ui-subtitle' }, 'State of San Andreas'))),
        el('div', { class: 'ui-body' }, el('dl', { class: 'ui-facts' }, rows.filter(([, value]) => value).map(([name, value]) => el('div', {}, el('dt', {}, name), el('dd', {}, value))))));
    $('document').hidden = false;
    clearTimeout(documentTimer);
    documentTimer = setTimeout(() => { $('document').hidden = true; }, 8000);
});

UI.post('ready').then((res) => { if (res.ok) config = res.data; });
