const $ = (id) => document.getElementById(id);
const { el } = UI;

const MESSAGES = {
    insufficient_funds: 'So viel Geld ist nicht da. Wähle einen kleineren Betrag.',
    invalid_amount: 'Gib einen Betrag in ganzen Dollar ein.',
    balance_limit: 'Auf dieses Konto passt nicht so viel Geld.',
    account_not_found: 'Diese IBAN gibt es nicht. Prüfe die acht Ziffern.',
    same_character: 'Das ist deine eigene IBAN.',
    company_unreachable: 'Der Empfänger nimmt gerade kein Geld an. Dein Geld ist wieder auf dem Konto.',
    invalid_purpose: 'Der Verwendungszweck ist zu lang.',
    invalid_pin: 'Die PIN braucht genau vier Ziffern.',
    wrong_pin: 'Die PIN ist falsch.',
    card_blocked: 'Diese Karte ist gesperrt. Der Besitzer kann sie in jeder Bankfiliale freischalten.',
    card_invalid: 'Diese Karte gilt nicht mehr.',
    no_card: 'Du hast diese Karte nicht mehr bei dir.',
    over_limit: 'Das ist mehr, als du heute am Automaten noch abheben kannst. In der Filiale gibt es kein Limit.',
    logged_out: 'Der Automat hat dich abgemeldet. Gib deine PIN noch einmal ein.',
    no_space: 'Für die Karte ist kein Platz. Mach im Portemonnaie oder in den Hosentaschen etwas frei.',
    too_heavy: 'Du trägst zu viel. Leg etwas ab und versuche es noch einmal.',
    too_far: 'Du bist zu weit weg.',
    busy: 'Einen Moment noch.',
    timeout: 'Der Server antwortet nicht. Sieh bei den Buchungen nach, bevor du es noch einmal versuchst.',
};
const TABS = [['overview', 'Buchungen'], ['withdraw', 'Abheben'], ['deposit', 'Einzahlen'], ['transfer', 'Überweisen'], ['card', 'Karte']];
const QUICK = [100, 500, 1000, 5000];

let mode = null;       // 'branch' oder 'atm'
let bank = null;       // Stand in der Filiale oder nach der Anmeldung am Automaten
let tab = 'overview';
let error = null;
let success = null;
let waiting = false;
let recipient = null;  // geprüfter Empfänger, dann fragt die Seite noch einmal nach
let cards = [];
let card = null;
let pin = '';

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const numberText = (number) => String(number).replace(/(\d{4})(\d{4})/, '$1 $2');
const digits = (text) => text.replace(/\D/g, '');
const button = (label, onclick, kind = '', props = {}) => el('button', { class: `ui-btn ${kind}`, type: 'button', onclick, disabled: waiting, ...props }, label);
const closeButton = () => button([el('span', { class: 'key' }, 'ESC'), 'Schließen'], close);

// Felder bleiben bestehen, damit beim Neuzeichnen keine Eingabe verloren geht.
function field(label, { max, hint, numeric = true, format } = {}) {
    const input = el('input', { class: 'ui-input', type: 'text', maxlength: max, inputmode: numeric ? 'numeric' : 'text', autocomplete: 'off', spellcheck: 'false' });
    const node = el('label', { class: 'ui-field' }, el('span', { class: 'ui-label' }, label), input, hint && el('span', { class: 'ui-hint' }, hint));
    input.addEventListener('input', () => {
        if (numeric) input.value = format ? format(digits(input.value)) : digits(input.value);
        if (error || success) { error = success = null; renderFooter(); }
    });
    return { node, input, get value() { return numeric ? digits(input.value) : input.value.trim(); }, clear() { input.value = ''; } };
}
const thousands = (text) => (text ? Number(text).toLocaleString('de-DE') : '');
const amount = field('Betrag in Dollar', { max: 15, format: thousands });
const target = field('IBAN des Empfängers', { max: 9, format: (text) => text.slice(0, 8).replace(/^(\d{4})(\d)/, '$1 $2') });
const purpose = field('Verwendungszweck', { max: 30, numeric: false, hint: 'Bei Rechnungen und Strafzetteln genau so eintragen, wie er darauf steht.' });
const newPin = field('Neue PIN', { max: 4, hint: 'Vier Ziffern. Wer deine Karte und die PIN hat, kommt an dein Geld.' });

function reset() {
    error = success = recipient = null;
    for (const item of [amount, target, purpose, newPin]) item.clear();
}

async function send(name, data, done) {
    if (waiting) return;
    waiting = true;
    error = success = null;
    render();
    const opened = mode;
    const res = await UI.post(name, data);
    waiting = false;
    if (!mode || mode !== opened) return; // inzwischen geschlossen
    if (!res.ok) error = res.error || 'internal_error';
    done(res);
    render();
}

const book = (name, data, text) => send(name, data, (res) => {
    if (!res.ok) return;
    reset();
    success = text;
    if (res.data) bank = res.data;
});

function quick(most) {
    const pick = (sum) => { amount.input.value = thousands(sum); error = success = null; renderFooter(); amount.input.focus(); };
    return el('div', { class: 'quick' }, QUICK.map((sum) => button(UI.money(sum), () => pick(sum), '', { disabled: waiting || sum > most })));
}

const errorText = () => MESSAGES[error] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.';
const status = () => (error ? el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, errorText())
    : success ? el('p', { class: 'ui-notice', role: 'status' }, success) : null);

// Filiale ------------------------------------------------------------------------------

const date = new Intl.DateTimeFormat('de-DE', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });

function bookingNode(entry) {
    const incoming = entry.delta > 0;
    return el('li', { class: 'booking' },
        el('span', { class: 'booking__time' }, date.format(entry.time * 1000)),
        el('span', { class: 'booking__text' }, entry.text, entry.purpose && el('span', { class: 'ui-item__sub' }, entry.purpose)),
        el('span', { class: `booking__sum ${incoming ? 'booking__sum--in' : ''}` }, `${incoming ? '+' : ''}${UI.money(entry.delta)}`));
}

const PAGES = {
    overview: {
        body: () => (list(bank.history).length ? el('ul', { class: 'bookings' }, bank.history.map(bookingNode)) : el('p', { class: 'empty ui-muted' }, 'Noch keine Buchungen.')),
    },
    withdraw: {
        body: () => el('div', { class: 'ui-form' }, amount.node, quick(bank.bank)),
        label: 'Abheben',
        submit: () => withAmount((sum) => book('withdraw', { amount: sum }, `${UI.money(sum)} abgehoben. Das Geld ist im Portemonnaie.`)),
    },
    deposit: {
        body: () => el('div', { class: 'ui-form' }, amount.node, quick(bank.cash),
            el('p', { class: 'ui-muted' }, 'Eingezahlt wird Bargeld aus dem Portemonnaie. Loses Geld aus den Taschen steckst du vorher im Inventar ein.')),
        label: 'Einzahlen',
        submit: () => withAmount((sum) => book('deposit', { amount: sum }, `${UI.money(sum)} eingezahlt.`)),
    },
    transfer: {
        body: () => (recipient
            ? el('dl', { class: 'ui-facts' }, [['Empfänger', recipient.name], ['IBAN', numberText(recipient.number)], ['Betrag', UI.money(recipient.amount)], ['Verwendungszweck', recipient.purpose || 'Keiner']]
                .map(([name, value]) => el('div', {}, el('dt', {}, name), el('dd', {}, value))))
            : el('div', { class: 'ui-form' }, target.node, amount.node, purpose.node)),
        get label() { return recipient ? 'Jetzt überweisen' : 'Weiter: Prüfen'; },
        submit: () => {
            if (recipient) {
                const { name, number, amount: sum, purpose: text } = recipient;
                return send('transfer', { number, amount: sum, purpose: text }, (res) => {
                    if (!res.ok) return;
                    reset();
                    success = `${UI.money(sum)} an ${name} überwiesen.`;
                    if (res.data) bank = res.data;
                });
            }
            withAmount((sum) => {
                if (target.value.length !== 8) return fail('account_not_found');
                if (sum > bank.bank) return fail('insufficient_funds');
                const text = purpose.value;
                send('recipient', { number: Number(target.value) }, (res) => { if (res.ok) recipient = { ...res.data, amount: sum, purpose: text }; });
            });
        },
        back: () => { recipient = error = null; render(); },
    },
    card: {
        body: () => el('div', { class: 'ui-form' }, el('p', { class: 'ui-notice' }, cardText()),
            newPin.node, bank.card.exists && el('p', { class: 'ui-muted' }, `Eine neue Karte kostet ${UI.money(bank.card.price)} vom Konto. Die alte gilt dann sofort nicht mehr.`)),
        get label() { return !bank.card.exists ? 'Karte ausstellen' : bank.card.blocked ? 'Karte freischalten' : 'PIN ändern'; },
        submit: () => withPin((value) => (bank.card.exists
            ? book('pin', { pin: value }, bank.card.blocked ? 'Deine Karte ist wieder frei, die neue PIN gilt.' : 'Deine neue PIN gilt ab sofort.')
            : book('card', { pin: value }, 'Deine Bankkarte ist im Inventar. Sie funktioniert an jedem Geldautomaten.'))),
        extra: () => bank.card.exists && button(`Neue Karte (${UI.money(bank.card.price)})`, () => withPin((value) => book('card', { pin: value }, 'Deine neue Karte ist im Inventar. Die alte ist gesperrt.'))),
    },
};

function cardText() {
    if (!bank.card.exists) return bank.card.price ? `Du hast keine gültige Karte. Eine neue kostet ${UI.money(bank.card.price)}.` : 'Du hast noch keine Bankkarte. Die erste ist kostenlos, du brauchst sie am Geldautomaten.';
    if (bank.card.blocked) return 'Deine Karte ist gesperrt, weil die PIN zu oft falsch war. Leg eine neue PIN fest, um sie freizuschalten.';
    if (!bank.card.held) return 'Deine Karte ist aktiv, aber du hast sie nicht bei dir. Ist sie weg, lass dir eine neue ausstellen.';
    return 'Deine Karte ist aktiv.';
}

function fail(code) { success = null; error = code; renderFooter(); }
function withAmount(fn) { const sum = Number(amount.value); return sum > 0 ? fn(sum) : fail('invalid_amount'); }
function withPin(fn) { return newPin.value.length === 4 ? fn(newPin.value) : fail('invalid_pin'); }

const figure = (name, value) => el('div', { class: 'figure' }, el('dt', {}, name), el('dd', {}, UI.money(value)));

function renderBranch() {
    const page = PAGES[tab];
    const scroll = $('window').querySelector('.content')?.scrollTop || 0;
    $('window').replaceChildren(
        el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, bank.label),
            el('p', { class: 'ui-subtitle ui-number' }, `${bank.name}, IBAN ${numberText(bank.number)}`)), closeButton()),
        el('div', { class: 'top' },
            el('dl', { class: 'figures' }, figure('Kontostand', bank.bank), figure('Im Portemonnaie', bank.cash)),
            el('div', { class: 'ui-segment' }, TABS.map(([key, label]) => el('button', { type: 'button', 'aria-pressed': String(key === tab), onclick: () => { if (waiting || key === tab) return; tab = key; reset(); render(); focusFirst(); } }, label)))),
        el('div', { class: 'ui-body content' }, page.body()),
        el('footer', { class: 'ui-footer' }));
    if (tab === 'overview') $('window').querySelector('.content').scrollTop = scroll;
    renderFooter();
}

// Automat ------------------------------------------------------------------------------

function type(digit) {
    if (waiting || pin.length >= 4) return;
    pin += digit;
    error = null;
    if (pin.length < 4) return render();
    const entered = pin;
    pin = '';
    send('login', { id: card.id, pin: entered }, (res) => { if (res.ok) { bank = res.data; amount.clear(); } }).then(focusFirst);
}
function erase() { if (!waiting) { pin = pin.slice(0, -1); render(); } }

const atmHeader = (subtitle) => el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, 'Geldautomat'), el('p', { class: 'ui-subtitle ui-number' }, subtitle)), closeButton());

function atmPage() {
    if (!card) {
        return [atmHeader('Wähle eine Karte'), el('div', { class: 'ui-body' }, el('ul', { class: 'ui-list' }, cards.map((item) => el('li', {},
            el('button', { class: 'ui-item', type: 'button', onclick: () => { card = item; render(); } }, el('span', { class: 'ui-item__text' },
                el('span', { class: 'ui-item__title' }, item.name), el('span', { class: 'ui-item__sub ui-number' }, numberText(item.number))))))))];
    }
    if (!bank) {
        return [atmHeader(`Karte von ${card.name}`), el('div', { class: 'ui-body ui-form' },
            el('p', { style: 'text-align:center' }, waiting ? 'PIN wird geprüft' : 'Gib deine PIN ein'),
            el('div', { class: 'pin', role: 'img', 'aria-label': `${pin.length} von 4 Ziffern` }, [0, 1, 2, 3].map((i) => el('span', { class: waiting || i < pin.length ? 'filled' : '' }))),
            status(),
            el('div', { class: 'keypad' }, [1, 2, 3, 4, 5, 6, 7, 8, 9].map((digit) => button(String(digit), () => type(String(digit)))),
                cards.length > 1 ? button('Karte', () => { card = null; pin = ''; error = null; render(); }) : el('span'),
                button('0', () => type('0')), button(UI.icon('back'), erase, '', { 'aria-label': 'Letzte Ziffer löschen' })))];
    }
    return [atmHeader(`${bank.name}, ${numberText(bank.number)}`),
        el('div', { class: 'ui-body ui-form' },
            el('dl', {}, figure('Kontostand', bank.bank)),
            amount.node, quick(Math.min(bank.bank, bank.left)),
            el('dl', { class: 'ui-facts' }, el('div', {}, el('dt', {}, 'Heute noch verfügbar'), el('dd', {}, `${UI.money(bank.left)} von ${UI.money(bank.limit)}`)))),
        el('footer', { class: 'ui-footer' })];
}

function atmSubmit() {
    withAmount((sum) => send('atmWithdraw', { amount: sum }, (res) => {
        if (res.ok) {
            amount.clear();
            success = `${UI.money(sum)} abgehoben. Das Geld ist im Portemonnaie.`;
            if (res.data) bank = res.data;
        } else if (['logged_out', 'card_blocked', 'card_invalid', 'no_card'].includes(error)) bank = null;
    }));
}

// Gemeinsam ------------------------------------------------------------------------------

// Nur der Fuß ändert sich beim Tippen. So behält das Eingabefeld den Fokus.
function renderFooter() {
    const footer = $('window').querySelector('.ui-footer');
    if (!footer) return;
    const page = mode === 'branch' ? PAGES[tab] : { label: 'Abheben', submit: atmSubmit };
    footer.hidden = !page.submit;
    if (!page.submit) return;
    const second = page.back && recipient ? button('Zurück', page.back) : page.extra && page.extra();
    const main = button(waiting ? 'Einen Moment' : page.label, page.submit, 'ui-btn--confirm');
    footer.replaceChildren(el('div', { class: 'actions ui-btn--grow' }, ...[status(), second ? el('div', { class: 'actions__row' }, second, main) : main].filter(Boolean)));
}

function render() {
    if (!mode) return;
    const active = document.activeElement;
    $('window').className = `ui-window ${mode}`;
    if (mode === 'branch') renderBranch();
    else { $('window').replaceChildren(...atmPage()); renderFooter(); }
    if (active && active.tagName === 'INPUT' && active.isConnected) active.focus();
}

function focusFirst() { $('window').querySelector('.ui-input')?.focus(); }
function close() { if (!waiting) UI.post('close'); }

function start(next, data) {
    mode = next;
    waiting = false;
    tab = 'overview';
    pin = '';
    reset();
    bank = next === 'branch' ? data : null;
    cards = next === 'atm' ? list(data.cards) : [];
    card = cards.length === 1 ? cards[0] : null;
    $('window').hidden = false;
    render();
}
UI.on('branch', (data) => start('branch', data));
UI.on('atm', (data) => start('atm', data));
UI.on('close', () => { mode = bank = card = null; pin = ''; waiting = false; reset(); $('window').hidden = true; $('window').replaceChildren(); });
UI.on('money', (data) => {
    if (mode !== 'branch' || !bank) return;
    bank[data.account] = data.balance;
    if (!waiting) render();
});
UI.on('hint', (data) => {
    $('hint').hidden = !data;
    if (data) $('hint').replaceChildren(el('span', { class: 'key' }, data.key), data.text);
});

document.addEventListener('keydown', (event) => {
    if (!mode) return;
    if (event.key === 'Escape') return recipient && !waiting ? PAGES.transfer.back() : close();
    if (mode === 'atm' && card && !bank) {
        if (/^\d$/.test(event.key)) type(event.key);
        if (event.key === 'Backspace') erase();
        return;
    }
    if (event.key === 'Enter' && !event.repeat && event.target.tagName !== 'BUTTON' && !waiting) {
        const page = mode === 'branch' ? PAGES[tab] : bank && { submit: atmSubmit };
        if (page && page.submit) page.submit();
    }
});

UI.post('ready');
