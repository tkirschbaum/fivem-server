// Zustand, Seitenwechsel und Helfer für alle Apps
const $ = (id) => document.getElementById(id);
const { el } = UI;

const S = {
    data: null,     // Inhalt des entsperrten Handys: number, owner, hasCode, settings, contacts, threads, calls, services, seenCall
    settings: { wallpaper: 1, ringtone: 1, volume: 60, silent: false, hideNumber: false, size: 100, case: 1 },
    open: false,
    call: null,     // { id, state, number, name, service, startedAt, muted }
    apps: [],       // Apps aus anderen Skripten
    notes: [],      // Mitteilungen seit dem Einloggen, neueste zuerst: { phone, app, icon, title, text, time, open }
    badges: {},     // [App-ID] = ungelesene Hinweise von Apps aus anderen Skripten
    unseen: 0,      // davon noch nicht gesehen
    world: null,    // Ort und Wetter aus dem Spiel: { place, weather, night }
    key: 'F1', codeSeconds: 300, messageLength: 500,
};

const MESSAGES = {
    number_unknown: 'Diese Nummer ist nicht vergeben.',
    own_number: 'Das ist deine eigene Nummer.',
    unreachable: 'Gerade nicht erreichbar.',
    line_busy: 'Gerade besetzt.',
    nobody_there: 'Hier ist gerade niemand im Dienst.',
    no_calls: 'Dieser Dienst nimmt keine Anrufe an. Schreib eine Nachricht.',
    no_messages: 'Dieser Dienst liest keine Nachrichten. Ruf dort an.',
    in_call: 'Du telefonierst schon.',
    call_over: 'Der Anruf ist schon vorbei.',
    too_fast: 'Nicht so schnell. Versuche es gleich noch einmal.',
    invalid_text: 'Diese Nachricht lässt sich so nicht senden.',
    invalid_name: 'Gib einen Namen mit höchstens 30 Zeichen ein.',
    invalid_number: 'Gib eine gültige Nummer ein.',
    contact_exists: 'Diese Nummer ist schon in deinen Kontakten.',
    too_many_contacts: 'Dein Telefonbuch ist voll. Lösche zuerst einen Kontakt.',
    too_many_numbers: 'Mehr Nummern gehen nicht. Übernimm eine von deinen alten.',
    wrong_code: 'Der Code ist falsch.',
    get code_locked() { return `Zu oft falsch. Warte ${Math.ceil(S.codeSeconds / 60)} Minuten.`; },
    invalid_code: 'Der Code braucht genau vier Ziffern.',
    no_phone: 'Du hast dieses Handy nicht mehr bei dir.',
    locked: 'Das Handy ist gesperrt.',
    no_card: 'Dieses Konto hat keine gültige Bankkarte. Karte und PIN gibt es in jeder Filiale.',
    wrong_pin: 'Die PIN ist falsch.',
    invalid_pin: 'Die PIN hat vier Ziffern.',
    card_blocked: 'Die Bankkarte ist gesperrt. Eine neue PIN gibt es in jeder Filiale.',
    bank_locked: 'Bitte melde dich neu an.',
    insufficient_funds: 'So viel Geld ist nicht auf dem Konto.',
    invalid_amount: 'Gib einen Betrag in ganzen Dollar ein.',
    account_not_found: 'Diese IBAN gibt es nicht. Prüfe die acht Ziffern.',
    company_unreachable: 'Der Empfänger nimmt gerade kein Geld an. Dein Geld ist wieder auf dem Konto.',
    same_character: 'Das ist dein eigenes Konto.',
    invalid_purpose: 'Der Verwendungszweck ist zu lang.',
    balance_limit: 'Auf dieses Konto passt nicht so viel Geld.',
    nobody_near: 'Niemand mit Handy steht nah genug bei dir.',
    busy: 'Einen Moment noch.',
    timeout: 'Keine Antwort. Sieh nach, ob es geklappt hat, bevor du es noch einmal versuchst.',
};
const errorText = (code) => MESSAGES[code] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.';

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const digits = (text) => text.replace(/\D/g, '');
const ask = (name, data) => UI.post('ask', { name, data });

const numberText = (number) => (String(number).length === 6 ? String(number).replace(/(\d{3})(\d{3})/, '$1 $2') : String(number));
const accountText = (number) => String(number).replace(/(\d{4})(\d{4})/, '$1 $2');
const serviceOf = (number) => S.data?.services.find((service) => service.number === number);
const contactOf = (number) => S.data?.contacts.find((contact) => contact.number === number);
const nameOf = (number) => (number == null ? 'Unbekannte Nummer' : serviceOf(number)?.name || contactOf(number)?.name || numberText(number));

const clock = new Intl.DateTimeFormat('de-DE', { hour: '2-digit', minute: '2-digit' });
const shortDate = new Intl.DateTimeFormat('de-DE', { day: '2-digit', month: '2-digit', year: '2-digit' });
const longDate = new Intl.DateTimeFormat('de-DE', { weekday: 'long', day: 'numeric', month: 'long' });
const sameDay = (a, b) => a.toDateString() === b.toDateString();
function dayText(seconds) {
    const date = new Date(seconds * 1000), today = new Date(), yesterday = new Date();
    yesterday.setDate(today.getDate() - 1);
    return sameDay(date, today) ? 'Heute' : sameDay(date, yesterday) ? 'Gestern' : shortDate.format(date);
}
const whenText = (seconds) => (dayText(seconds) === 'Heute' ? clock.format(seconds * 1000) : dayText(seconds));
const duration = (seconds) => `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`;

const unread = () => (S.data ? S.data.threads.reduce((sum, thread) => sum + thread.unread, 0) : 0);
const missed = () => (S.data ? S.data.calls.filter((entry) => !entry.outgoing && !entry.answered && entry.id > S.data.seenCall).length : 0);

function setData(data) {
    for (const key of ['contacts', 'threads', 'calls', 'services']) data[key] = list(data[key]);
    data.contacts.sort((a, b) => a.name.localeCompare(b.name, 'de'));
    S.data = data;
    applySettings(data.settings);
}
function applySettings(settings) {
    S.settings = settings;
    if (S.data) S.data.settings = settings;
    const zoom = (settings.size || 100) / 100;
    document.documentElement.style.setProperty('--size', zoom);
    document.documentElement.style.setProperty('--zoom', parseFloat(getComputedStyle(document.documentElement).fontSize) / 16);
    $('wallpaper').style.backgroundImage = `url(wallpapers/${settings.wallpaper}.webp)`;
    $('phone').dataset.case = settings.case || 1;
    renderBar();
}
async function reload() {
    if (!S.data) return;
    const res = await ask('refresh');
    if (res.ok && S.data) { setData(res.data); Nav.update(); }
}

// Bausteine ---------------------------------------------------------------------------

// Jeder Name hat immer dieselbe Farbe
const toneOf = (name) => [...name].reduce((sum, letter) => (sum * 31 + letter.codePointAt(0)) % 9973, 7) % 8;
function avatar(name, size) {
    const unknown = /^[\d ]+$/.test(name) || name === 'Unbekannte Nummer';
    const letters = name.split(/\s+/).filter(Boolean).slice(0, 2).map((word) => [...word][0].toUpperCase()).join('');
    return el('span', { class: `avatar ${size ? `avatar--${size}` : ''} ${unknown ? '' : `tone-${toneOf(name)}`}`, 'aria-hidden': 'true' }, unknown ? glyph('contacts') : letters);
}
// Dienste haben eigene Symbole
const SERVICES = { 911: ['shield', 'blue'], 912: ['heart', 'red'], 8294: ['taxi', 'yellow'], 4242: ['wrench', 'orange'] };
const serviceIcon = (number, size) => { const [name, color] = SERVICES[number] || ['bell', 'grey']; return el('span', { class: `avatar ${size ? `avatar--${size}` : ''} fill-${color}`, 'aria-hidden': 'true' }, icon(name)); };
const face = (number, size) => (number != null && serviceOf(number) ? serviceIcon(number, size) : avatar(nameOf(number), size));

const badge = (count) => count > 0 && el('span', { class: 'badge', 'aria-label': `${count} neu` }, count > 99 ? '99+' : String(count));
const button = (label, onclick, kind = '', props = {}) => el('button', { class: `ui-btn ${kind}`, type: 'button', onclick, ...props }, label);
const action = (name, label, onclick, kind = '') => el('button', { class: `app__action ${kind}`, type: 'button', 'aria-label': label, title: label, onclick }, icon(name));
const round = (name, label, onclick, kind = '') => el('div', { class: 'round' }, el('button', { class: `round__button ${kind}`, type: 'button', 'aria-label': label, onclick }, icon(name)), el('span', {}, label));
const quick = (name, label, onclick, kind = '') => el('button', { class: `quick ${kind}`, type: 'button', onclick }, icon(name), el('span', {}, label));
const empty = (name, title, text) => el('div', { class: 'empty' }, el('span', { class: 'empty__icon' }, icon(name)), el('strong', {}, title), text && el('p', {}, text));
const row = ({ left, title, sub, right, onclick, tone }) => el(onclick ? 'button' : 'div', { class: `row ${tone ? `row--${tone}` : ''}`, type: onclick ? 'button' : null, onclick },
    left, el('span', { class: 'row__text' }, el('span', { class: 'row__title' }, title), sub && el('span', { class: 'row__sub' }, sub)), right && el('span', { class: 'row__right' }, right));
const group = (title, ...rows) => el('section', { class: 'group' }, title && el('h2', {}, title), el('div', { class: 'group__list' }, rows));
const symbol = (name, color) => el('span', { class: `symbol fill-${color}`, 'aria-hidden': 'true' }, icon(name));

// Dicker Regler ohne Zahlenfeld. onchange läuft erst, wenn die Hand still hält.
function thick({ name, label, min = 0, max = 100, step = 5, value, text, onchange }) {
    let timer;
    const shown = el('span', { class: 'thick__value' });
    const input = el('input', { type: 'range', min, max, step, value, 'aria-label': label });
    const draw = () => { node.style.setProperty('--fill', (input.value - min) / (max - min)); shown.textContent = text ? text(Number(input.value)) : `${input.value} %`; };
    const node = el('div', { class: 'thick' }, icon(name), el('span', { class: 'thick__label' }, label), shown, input);
    input.addEventListener('input', () => { draw(); clearTimeout(timer); timer = setTimeout(() => S.data && onchange(Number(input.value)), 300); });
    draw();
    return node;
}

// Rückfrage von unten. run() läuft nur nach dem Klick auf den farbigen Knopf.
function confirmSheet({ title, text, label, run, kind = 'ui-btn--danger' }) {
    const close = () => { node.classList.remove('in'); setTimeout(() => node.remove(), 250); };
    const node = el('div', { class: 'sheet', onclick: (event) => { if (event.target === node) close(); } },
        el('div', { class: 'sheet__box', role: 'dialog', 'aria-label': title }, el('strong', {}, title), text && el('p', {}, text),
            button(label, () => { close(); run(); }, kind), button('Abbrechen', close)));
    $('over').replaceChildren(node);
    requestAnimationFrame(() => requestAnimationFrame(() => node.classList.add('in')));
}

// Eingabefeld mit eigener Fehlerzeile
function field(label, { max = 60, numeric, format, hint, value = '', placeholder } = {}) {
    const input = el('input', { class: 'ui-input', type: 'text', maxlength: max, inputmode: numeric ? 'numeric' : 'text', autocomplete: 'off', spellcheck: 'false', placeholder });
    const note = el('span', { class: 'ui-hint' }, hint || '');
    const show = (text) => { input.value = numeric ? (format ? format(digits(text)) : digits(text)) : text; };
    show(String(value));
    const node = el('label', { class: 'ui-field' }, el('span', { class: 'ui-label' }, label), input, note);
    const api = {
        node, input,
        get value() { return numeric ? digits(input.value) : input.value.trim(); },
        error(text) { note.textContent = text || hint || ''; note.classList.toggle('ui-hint--error', Boolean(text)); input.setAttribute('aria-invalid', String(Boolean(text))); if (text) input.focus(); },
    };
    input.addEventListener('input', () => { if (numeric) show(input.value); api.error(); });
    return api;
}

// Vier Ziffern, für Code und PIN. done(ziffern) liefert einen Fehlercode oder nichts.
function pinPad({ title, sub, done, cancel }) {
    let value = '', waiting = false;
    const dots = el('div', { class: 'dots' }, [0, 1, 2, 3].map(() => el('span')));
    const note = el('p', { class: 'pad__note', role: 'alert' }, sub || '');
    const show = () => [...dots.children].forEach((dot, i) => dot.classList.toggle('filled', i < value.length));
    async function type(digit) {
        if (waiting || value.length >= 4) return;
        value += digit;
        note.textContent = sub || '';
        note.classList.remove('pad__note--error');
        show();
        if (value.length < 4) return;
        waiting = true;
        const error = await done(value);
        waiting = false;
        value = '';
        show();
        if (!error) return;
        note.textContent = errorText(error);
        note.classList.add('pad__note--error');
        dots.animate([0, -9, 8, -6, 4, 0].map((x) => ({ transform: `translateX(${x}px)` })), 380);
    }
    const erase = () => { if (!waiting) { value = value.slice(0, -1); show(); } };
    const key = (digit) => el('button', { class: 'pad__key', type: 'button', onclick: () => type(digit) }, digit);
    const node = el('div', { class: 'pad' }, el('p', { class: 'pad__title' }, title), dots, note,
        el('div', { class: 'pad__keys' }, [...'123456789'].map(key),
            cancel ? el('button', { class: 'pad__key pad__key--plain', type: 'button', onclick: cancel }, 'Zurück') : el('span'),
            key('0'), el('button', { class: 'pad__key pad__key--plain', type: 'button', 'aria-label': 'Letzte Ziffer löschen', onclick: erase }, icon('backspace'))));
    node.onkey = (event) => {
        if (/^\d$/.test(event.key)) type(event.key);
        else if (event.key === 'Backspace') erase();
    };
    return node;
}

// Seiten --------------------------------------------------------------------------------
// PAGES[name] = (params) => ({ title, large, action, body, footer, tabs, plain, tint, update, onkey })
// update() läuft, wenn sich Daten geändert haben. Seiten mit Eingaben zeichnen dabei nur ihren Listenteil neu.
const PAGES = {};
const EASE = 'cubic-bezier(.22, .9, .28, 1)';
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;

// Bewegung zwischen zwei Seiten: open wächst aus der App-Kachel, close zurück, push und back schieben zur Seite.
function move(kind, next, old, origin) {
    const done = () => old?.remove();
    if (!old || !kind || calm || !S.open) return done();
    old.style.pointerEvents = 'none';
    const play = (node, frames, duration) => node.animate(frames, { duration, easing: EASE });
    if (kind === 'push' || kind === 'back') {
        const way = kind === 'push' ? 1 : -1;
        if (way < 0) next.after(old); else old.after(next);
        play(next, [{ transform: `translateX(${way > 0 ? 100 : -28}%)`, filter: way > 0 ? 'none' : 'brightness(.5)' }, { transform: 'none', filter: 'none' }], 320);
        play(old, [{ transform: 'none', filter: 'none' }, { transform: `translateX(${way > 0 ? -28 : 100}%)`, filter: way > 0 ? 'brightness(.5)' : 'none' }], 320).onfinish = done;
        return;
    }
    const app = kind === 'open' ? next : old, home = kind === 'open' ? old : next;
    const screen = $('screen').getBoundingClientRect(), from = origin?.isConnected ? origin.getBoundingClientRect() : null;
    const x = from ? from.left + from.width / 2 - screen.left - screen.width / 2 : 0, y = from ? from.top + from.height / 2 - screen.top - screen.height / 2 : screen.height * .3;
    const small = { transform: `translate(${x}px, ${y}px) scale(${from ? from.width / screen.width : .2})`, opacity: 0, clipPath: `inset(${from ? 27 : 0}% 0 round 5rem)` };
    const full = { transform: 'none', opacity: 1, clipPath: 'inset(0 0 round 2.5rem)' };
    const mid = { ...small, opacity: 1 };
    const far = { transform: 'scale(.9)', opacity: .2 }, near = { transform: 'none', opacity: 1 };
    home.after(app);
    if (kind === 'open') { play(home, [near, far], 340); play(app, [small, { ...mid, offset: .04 }, full], 380).onfinish = done; } else { play(home, [far, near], 340); play(app, [full, { ...mid, offset: .85 }, small], 320).onfinish = done; }
}

const Nav = {
    stack: [], current: null, node: null, origin: null,
    show(name, params = {}, kind) {
        const page = PAGES[name](params);
        page.name = name;
        page.params = params;
        Nav.current = page;
        document.activeElement?.blur();
        setAppTyping(false);
        $('over').replaceChildren();
        const old = Nav.node;
        [...$('view').children].forEach((node) => node !== old && node.remove());
        let node = page.body;
        if (!page.plain) {
            const body = el('div', { class: `app__body ${page.flush ? 'app__body--flush' : ''} ${page.frame ? 'app__body--frame' : ''}` }, page.body);
            const header = el('header', { class: `app__header ${page.large ? 'app__header--large' : ''}` },
                Nav.stack.length > 1 ? el('button', { class: 'app__action app__back', type: 'button', 'aria-label': 'Zurück', onclick: Nav.back }, icon('back')) : page.large ? null : el('span', { class: 'app__gap' }),
                el('h1', { class: 'app__title' }, page.title), page.action || (page.large ? null : el('span', { class: 'app__gap' })));
            body.addEventListener('scroll', () => header.classList.toggle('scrolled', body.scrollTop > 6));
            node = el('section', { class: `app ${page.tabs ? 'app--tabs' : ''}` }, header, body, page.footer && el('footer', { class: 'app__footer' }, page.footer), page.tabs);
        }
        Nav.node = node;
        $('view').append(node);
        $('phone').classList.toggle('in-app', !page.plain);
        if (kind === 'close') Nav.origin = Nav.key && node.querySelector(`[data-app="${CSS.escape(Nav.key)}"] .tile__icon`);
        move(kind, node, old, Nav.origin);
        renderBar();
        page.shown?.();
    },
    go(name, params) { Nav.stack.push([name, params]); Nav.show(name, params, Nav.stack.length > 1 ? 'push' : null); },
    replace(name, params) { Nav.stack.pop(); Nav.stack.push([name, params]); Nav.show(name, params); },
    back() {
        if (Nav.stack.length > 1) { Nav.stack.pop(); Nav.show(...Nav.stack.at(-1), 'back'); } else Nav.home();
    },
    root(name, params) { Nav.stack = [[name, params]]; Nav.show(name, params); },
    // Vom Startbildschirm aus, wächst aus der angeklickten Kachel
    launch(name, params, key) {
        Nav.stack = [[name, params]];
        Nav.origin = document.querySelector(`[data-app="${CSS.escape(key)}"] .tile__icon`);
        Nav.key = key;
        Nav.show(name, params, 'open');
    },
    home() {
        if (!S.data) return;
        const leaving = Nav.stack.length > 0;
        Nav.stack = [];
        endBank();
        if (!leaving) return Nav.show('home');
        Nav.show('home', {}, 'close');
    },
    update() { Nav.current?.update?.(); renderBar(); },
    // Baut die aktuelle Seite neu auf, für Seiten ohne Eingaben
    redraw() {
        const scroll = Nav.body()?.scrollTop || 0;
        Nav.show(Nav.current.name, Nav.current.params);
        const body = Nav.body();
        if (body) body.scrollTop = scroll;
    },
    body() { return Nav.node?.querySelector?.('.app__body'); },
};

function renderBar() {
    $('bar').replaceChildren(el('span', { class: 'bar__time' }, clock.format(new Date())),
        el('span', { class: 'bar__right' }, S.unseen > 0 && S.data && el('i', { class: 'bar__dot', title: 'Neue Mitteilungen' }), S.settings.silent && icon('silent'),
            el('span', { class: 'signal', 'aria-hidden': 'true' }, [1, 2, 3, 4].map(() => el('i'))), el('span', { class: 'bar__net', 'aria-hidden': 'true' }, '5G')));
}
setInterval(() => { if (S.open) { renderBar(); Nav.current?.tick?.(); } }, 5000);
