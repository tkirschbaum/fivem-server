// Startbildschirm, Sperre, Einrichtung, Anrufe und Hinweise

function tile(app) {
    const image = app.icon && /[/.]/.test(app.icon);
    return el('button', { class: 'tile', type: 'button', onclick: app.open },
        el('span', { class: `tile__icon tile__icon--${app.color || 'grey'}` }, image ? el('img', { src: app.icon, alt: '' }) : icon(app.icon || 'plus'), app.badge && badge(app.badge())),
        el('span', { class: 'tile__label' }, app.label));
}
const builtIn = (key) => tile({ ...APPS[key], open: () => Nav.root(APPS[key].page) });

const bigClock = (seconds) => {
    const time = el('p', { class: 'clock__time' }), date = el('p', { class: 'clock__date' });
    const node = el('div', { class: 'clock' }, time, date);
    node.tick = () => { const now = new Date(); time.textContent = clock.format(now); date.textContent = longDate.format(now); };
    node.tick();
    return node;
};

PAGES.home = () => {
    const time = bigClock();
    return {
        plain: true, update: Nav.redraw, tick: time.tick,
        body: el('div', { class: 'home' }, time,
            el('div', { class: 'tiles' }, builtIn('bank'), builtIn('settings'),
                S.apps.map((app) => tile({ label: app.label, icon: app.icon, color: app.color, open: () => Nav.root('external', { id: app.id }) }))),
            el('div', { class: 'dock' }, ['phone', 'messages', 'contacts'].map(builtIn))),
    };
};

PAGES.lock = () => {
    const time = bigClock();
    const pad = pinPad({ title: 'Code eingeben', done: async (code) => {
        const res = await ask('unlock', { code });
        if (!res.ok) return res.error;
        if (!S.open) return null;
        setData(res.data);
        Nav.home();
        return null;
    } });
    return { plain: true, tick: time.tick, onkey: pad.onkey, body: el('div', { class: 'lock' }, icon('lock'), time, pad) };
};

PAGES.setup = ({ item, numbers, canAdd }) => {
    const note = el('p', { class: 'ui-notice ui-notice--error', role: 'alert', hidden: true });
    let waiting = false;
    const start = async (number) => {
        if (waiting) return;
        waiting = true;
        const res = await ask('setup', { item, number });
        waiting = false;
        if (!res.ok) { note.textContent = errorText(res.error); note.hidden = false; return; }
        if (!S.open) return;
        setData(res.data);
        Nav.home();
    };
    return {
        title: 'Neues Handy',
        body: el('div', { class: 'ui-form' },
            el('p', {}, 'Übernimm eine von deinen Nummern mit Kontakten und Nachrichten. Das alte Handy ist danach gesperrt.'),
            el('div', { class: 'ui-list' }, list(numbers).map((number) => el('button', { class: 'ui-item', type: 'button', onclick: () => start(number) }, icon('phone'), el('span', { class: 'ui-item__text' },
                el('span', { class: 'ui-item__title' }, numberText(number)), el('span', { class: 'ui-item__sub' }, 'Nummer übernehmen'))))),
            canAdd && button('Mit neuer Nummer starten', () => start(), 'wide'), note),
    };
};

PAGES.dead = () => ({
    plain: true, body: el('div', { class: 'dead' }, icon('lock'), el('h1', {}, 'Handy gesperrt'), el('p', {}, 'Die Nummer wurde auf ein anderes Handy übertragen. Dieses hier lässt sich nicht mehr benutzen.')),
});

// Hinweise --------------------------------------------------------------------------------
// Offenes Handy: oben im Bildschirm. Sonst: am rechten Rand über dem Spiel.

let toastTimer;
function banner({ name, title, text, onclick, stay }) {
    clearTimeout(toastTimer);
    toastTimer = null;
    const node = el(onclick && S.open ? 'button' : 'div', { class: 'banner', role: 'status', type: onclick && S.open ? 'button' : null, onclick: onclick && (() => { clearBanner(); onclick(); }) },
        name && el('span', { class: 'banner__icon' }, icon(name)), el('span', { class: 'banner__text' }, title && el('strong', {}, title), text && el('span', {}, text)));
    clearBanner();
    $(S.open ? 'inside' : 'outside').replaceChildren(node);
    if (!stay) toastTimer = setTimeout(() => { toastTimer = null; clearBanner(); renderCall(); }, 5000);
}
function clearBanner() { $('inside').replaceChildren(); $('outside').replaceChildren(); }
const toast = (text) => banner({ text });

// Anrufe ------------------------------------------------------------------------------------

const callName = () => (S.call.number == null ? S.call.name || 'Unbekannte Nummer' : S.call.name || (S.data ? nameOf(S.call.number) : numberText(S.call.number)));
const callState = () => {
    const { call } = S;
    if (call.over) return call.over;
    if (call.state === 'incoming') return call.service ? `Anruf für ${call.service}` : 'Ruft an';
    if (call.state === 'outgoing') return 'Es klingelt';
    return duration(Math.floor((Date.now() - call.startedAt) / 1000));
};

function renderCall() {
    const { call } = S;
    $('call').hidden = !call || call.small && S.open;
    if (!call) { if (!toastTimer) clearBanner(); return; }
    if (!S.open) {
        banner({ name: 'phone', title: callName(), text: call.state === 'incoming' ? `${callState()}. ${S.key} zum Rangehen` : callState(), stay: true });
        return;
    }
    if (call.small) return;
    const hangup = () => { ask('hangup'); };
    const accept = async () => {
        const res = await ask('accept', { id: call.id });
        if (!res.ok && S.call === call) endCall('Schon vorbei');
    };
    $('call').replaceChildren(el('div', { class: 'incall' }, avatar(callName(), true), el('h2', {}, callName()),
        call.number != null && callName() !== numberText(call.number) && el('p', { class: 'incall__number' }, numberText(call.number)),
        el('p', { class: 'incall__state' }, callState()),
        !call.over && el('div', { class: 'incall__actions' },
            call.state === 'incoming' ? [round('close', 'Ablehnen', hangup, 'round__button--red'), round('phone', 'Annehmen', accept, 'round__button--green')]
                : [call.state === 'active' && round(call.muted ? 'micoff' : 'mic', call.muted ? 'Stumm' : 'Mikrofon', () => { call.muted = !call.muted; UI.post('mute', { active: call.muted }); renderCall(); }, call.muted ? 'round__button--on' : ''),
                    S.data && round('keypad', 'Apps', () => { call.small = true; renderCall(); Nav.home(); }), round('close', 'Auflegen', hangup, 'round__button--red')]),
    ));
}
function startCall(call) {
    S.call = call;
    if (call.state === 'outgoing') Sound.dialing();
    clearBanner();
    renderCall();
}
function endCall(text) {
    const { call } = S;
    call.over = text;
    call.small = false;
    Sound.ended();
    renderCall();
    setTimeout(() => {
        if (S.call !== call) return;
        S.call = null;
        toastTimer = null;
        clearBanner();
        renderCall();
        reload();
    }, 1600);
}

const REASONS = { ended: 'Aufgelegt', no_answer: 'Keine Antwort', declined: 'Abgelehnt', unreachable: 'Verbindung verloren', taken: 'Jemand anderes ist rangegangen' };
UI.on('call', (data) => {
    if (data.state === 'incoming') {
        startCall({ id: data.id, state: 'incoming', number: data.number, name: data.name, service: data.service });
        Sound.ring(data.settings || S.settings);
        return;
    }
    if (!S.call || S.call.id !== data.id) return;
    if (data.state === 'active') {
        Sound.stop();
        S.call.state = 'active';
        S.call.startedAt = Date.now();
        clearBanner();
        renderCall();
    } else if (data.state === 'ended') endCall(S.call.state === 'incoming' && data.missed ? 'Verpasster Anruf' : REASONS[data.reason] || REASONS.ended);
});
setInterval(() => {
    if (!S.call || S.call.state !== 'active' || S.call.over) return;
    if (S.open && !S.call.small) $('call').querySelector('.incall__state').textContent = callState();
    else if (!S.open) { const node = $('outside').querySelector('.banner__text span'); if (node && !toastTimer) node.textContent = callState(); }
    if (S.open && S.call.small) renderPill();
}, 1000);

// Während man im Gespräch andere Apps benutzt, führt die Uhrzeit oben zurück zum Anruf.
function renderPill() {
    if (!S.call?.small) return;
    $('bar').firstChild.replaceWith(el('button', { class: 'bar__call', type: 'button', onclick: () => { S.call.small = false; renderBar(); renderCall(); } }, icon('phone'), callState()));
}

// Nachrichten und Hinweise ---------------------------------------------------------------------

UI.on('message', ({ phone, settings, readable, message, name }) => {
    Sound.message(settings);
    const mine = S.open && S.data && S.data.number === phone;
    if (mine && message) {
        if (Nav.current?.name === 'thread' && Nav.current.partner === message.from) return Nav.current.receive(message);
        const before = S.data.threads.find((thread) => thread.partner === message.from);
        S.data.threads = [{ partner: message.from, unread: (before?.unread || 0) + 1, last: message }, ...S.data.threads.filter((thread) => thread !== before)];
        Nav.update();
    }
    if (S.call && !S.open) return; // das Gespräch bleibt sichtbar
    banner({
        name: 'message', title: readable ? name || numberText(message.from) : 'Neue Nachricht', text: readable ? preview(message) : 'Zum Lesen entsperren',
        onclick: mine && message ? () => { Nav.stack = [['threads', {}]]; Nav.go('thread', { partner: message.from }); } : null,
    });
});

UI.on('notify', ({ app, settings, title, text, money }) => {
    Sound.message(settings);
    if (S.call && !S.open) return;
    const known = APPS[app] || S.apps.find((entry) => entry.id === app);
    banner({ name: known && !/[/.]/.test(known.icon || '') ? known.icon : 'bell', title, text: money ? `${UI.money(money)} erhalten` : text });
    if (app === 'bank' && bank && S.open) ask('bankOverview').then((res) => { if (res.ok && bank) { bank = res.data; if (Nav.current?.name === 'bank') Nav.update(); } });
});

// Öffnen und schließen ----------------------------------------------------------------------------

UI.on('open', (data) => {
    clearTimeout(toastTimer);
    toastTimer = null;
    clearBanner();
    S.open = true;
    S.data = null;
    bank = null;
    $('phone').hidden = false;
    if (data.setup) { Nav.stack = []; Nav.go('setup', data); } else if (data.dead) Nav.show('dead');
    else if (data.locked) { applySettings(data.settings); Nav.show('lock'); } else { setData(data); Nav.home(); }
    requestAnimationFrame(() => $('phone').classList.add('up'));
    if (S.call) S.call.small = false;
    renderCall();
});

function shut() {
    S.open = false;
    S.data = null;
    bank = null;
    document.activeElement?.blur();
    setAppTyping(false);
    clearBanner();
    clearTimeout(toastTimer);
    toastTimer = null;
    $('phone').classList.remove('up');
    setTimeout(() => { if (!S.open) { $('phone').hidden = true; $('view').replaceChildren(); Nav.current = null; } }, 220);
    for (const key in drafts) delete drafts[key];
    renderCall();
}
UI.on('close', shut);
UI.on('reset', () => { S.call = null; Sound.stop(); shut(); });
UI.on('apps', (apps) => { S.apps = list(apps); if (S.open && Nav.current?.name === 'home') Nav.update(); });

$('homebar').addEventListener('click', () => { if (S.data) Nav.home(); else UI.post('close'); });

const isField = (node) => node && (node.tagName === 'INPUT' && node.type === 'text' || node.tagName === 'TEXTAREA');
document.addEventListener('focusin', (event) => { if (isField(event.target)) UI.post('typing', { active: true }); });
document.addEventListener('focusout', (event) => { if (isField(event.target) && !isField(event.relatedTarget)) UI.post('typing', { active: false }); });

document.addEventListener('keydown', (event) => {
    if (!S.open) return;
    if (event.key === 'Escape') return UI.post('close');
    if (isField(event.target)) {
        // Beim Tippen kommt die Taste nicht im Spiel an, deshalb hier.
        if (event.key === S.key) { event.preventDefault(); return UI.post('close'); }
        if (event.key === 'Enter' && !event.repeat && Nav.current?.submit) Nav.current.submit();
        return;
    }
    if (/^(F\d+|Tab)$/.test(event.key)) event.preventDefault();
    if (S.call && !S.call.small) return;
    if (event.key === 'Enter' && event.target.tagName === 'BUTTON') event.preventDefault(); // Knöpfe nur mit der Maus, die Tasten steuern die Figur
    Nav.current?.onkey?.(event);
});
// Leertaste und Enter lösen sonst den zuletzt angeklickten Knopf aus, während man läuft.
document.addEventListener('keyup', (event) => { if (event.key === ' ' && event.target.tagName === 'BUTTON') event.preventDefault(); });
document.addEventListener('click', (event) => { const node = event.target.closest?.('button'); if (node) node.blur(); });

UI.post('ready').then((res) => {
    if (!res.ok) return;
    S.key = res.data.key;
    S.codeSeconds = res.data.codeSeconds;
    S.messageLength = res.data.messageLength;
});
