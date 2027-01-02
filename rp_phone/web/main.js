// Startbildschirm, Sperre, Einrichtung, Anrufe und Hinweise

function tile(app) {
    const image = app.icon && /[/.]/.test(app.icon);
    return el('button', { class: 'tile', type: 'button', 'data-app': app.id, onclick: app.open },
        el('span', { class: `tile__icon fill-${app.color || 'grey'}` }, image ? el('img', { src: app.icon, alt: '' }) : glyph(app.icon), app.badge && badge(app.badge())),
        el('span', { class: 'tile__label' }, app.label));
}
const builtIn = (key) => tile({ ...APPS[key], id: key, open: () => Nav.launch(APPS[key].page, {}, key) });
const external = (app) => tile({ id: app.id, label: app.label, icon: app.id === 'home' ? 'home' : app.icon, color: app.color, badge: () => S.badges[app.id] || 0, open: () => Nav.launch('external', { id: app.id }, app.id) });

const weekday = new Intl.DateTimeFormat('de-DE', { weekday: 'long' });
const dayMonth = new Intl.DateTimeFormat('de-DE', { day: 'numeric', month: 'long' });
const bigClock = () => {
    const time = el('p', { class: 'clock__time' }), date = el('p', { class: 'clock__date' });
    const node = el('div', { class: 'clock' }, date, time);
    node.tick = () => { const now = new Date(); time.textContent = clock.format(now); date.textContent = longDate.format(now); };
    node.tick();
    return node;
};

const WEATHER = { clear: ['Sonnig', 'Klar'], clouds: ['Bewölkt', 'Bewölkt'], rain: ['Regen', 'Regen'], thunder: ['Gewitter', 'Gewitter'], fog: ['Neblig', 'Neblig'], snow: ['Schnee', 'Schnee'] };

function widgets() {
    const now = new Date(), news = unread(), lost = missed();
    const summary = [news > 0 && (news === 1 ? '1 Nachricht' : `${news} Nachrichten`), lost > 0 && (lost === 1 ? '1 Anruf verpasst' : `${lost} Anrufe verpasst`)].filter(Boolean);
    const { world } = S, kind = WEATHER[world?.weather] ? world.weather : 'clear';
    return el('div', { class: 'widgets' },
        el('button', { class: 'widget today', type: 'button', 'aria-label': 'Mitteilungen', onclick: openPanel }, el('span', { class: 'today__day' }, weekday.format(now)), el('strong', {}, clock.format(now)), el('span', { class: 'today__date' }, dayMonth.format(now)),
            el('span', { class: `today__news ${summary.length ? 'today__news--on' : ''}` }, summary.join('\n') || 'Nichts verpasst')),
        world ? el('div', { class: `widget weather weather--${world.night ? 'night' : kind}` }, el('span', { class: 'weather__place' }, world.place), weatherArt(kind, world.night), el('strong', {}, WEATHER[kind][world.night ? 1 : 0])) : el('div', { class: 'widget weather weather--clear' }));
}

PAGES.home = () => {
    let top = widgets();
    const refresh = () => { const next = widgets(); top.replaceWith(next); top = next; };
    return {
        plain: true, update: Nav.redraw, tick: refresh, world: refresh,
        body: el('div', { class: 'home' }, top, el('div', { class: 'tiles' }, builtIn('services'), builtIn('settings'), S.apps.map(external)),
            el('div', { class: 'dock' }, ['phone', 'messages', 'contacts', 'bank'].map(builtIn))),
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
        title: 'Neues Handy', large: true,
        body: el('div', { class: 'ui-form' },
            el('p', { class: 'lead' }, 'Übernimm eine von deinen Nummern mit Kontakten und Nachrichten. Das alte Handy ist danach gesperrt.'),
            group(null, ...list(numbers).map((number) => row({ left: symbol('call', 'green'), title: numberText(number), sub: 'Nummer übernehmen', right: icon('next'), onclick: () => start(number) }))),
            canAdd && button('Mit neuer Nummer starten', () => start(), 'ui-btn--confirm wide'), note),
    };
};

PAGES.dead = () => ({
    plain: true, body: el('div', { class: 'dead' }, el('span', { class: 'empty__icon' }, icon('lock')), el('h1', {}, 'Handy gesperrt'), el('p', {}, 'Die Nummer wurde auf ein anderes Handy übertragen. Dieses hier lässt sich nicht mehr benutzen.')),
});

// Hinweise --------------------------------------------------------------------------------
// Offenes Handy: Die schwarze Insel oben klappt auf. Sonst: am rechten Rand über dem Spiel.

let toastTimer;
const noteIcon = (name, color) => name && el('span', { class: `note__icon fill-${color || 'grey'}` }, glyph(name));
function banner({ name, color, left, title, text, onclick, stay, kind = '' }) {
    clearTimeout(toastTimer);
    toastTimer = null;
    const live = Boolean(onclick && S.open);
    const node = el(live ? 'button' : 'div', { class: `note ${kind}`, role: 'status', type: live ? 'button' : null, onclick: live ? () => { clearBanner(); onclick(); } : null },
        left || noteIcon(name, color), el('span', { class: 'note__text' }, title && el('strong', {}, title), text && el('span', {}, text)));
    clearBanner();
    if (S.open) { $('island').replaceChildren(node); $('island').className = 'note-open'; $('phone').classList.add('has-note'); } else $('outside').replaceChildren(node);
    if (!stay) toastTimer = setTimeout(() => { toastTimer = null; clearBanner(); renderCall(); }, 5000);
}
function clearBanner() {
    $('outside').replaceChildren();
    $('island').className = '';
    $('island').replaceChildren();
    $('phone').classList.remove('has-note');
    renderPill();
}
const toast = (text) => banner({ text, kind: 'note--plain' });

// Mitteilungszentrale: klappt von oben auf, mit Schnellzugriff und allem, was seit dem Einloggen ankam
function remember(note) {
    S.notes = [{ time: Math.floor(Date.now() / 1000), ...note }, ...S.notes].slice(0, 40);
    S.unseen++;
    if (S.open) renderBar();
    if ($('panel').classList.contains('in')) openPanel();
}
const ownNotes = () => S.notes.filter((note) => note.phone == null || note.phone === S.data?.number);
function openPanel() {
    if (!S.data) return;
    S.unseen = 0;
    renderBar();
    const { settings } = S;
    const flip = (name, label, key) => el('button', { class: 'flip', type: 'button', role: 'switch', 'aria-checked': String(Boolean(settings[key])), onclick: (event) => {
        const next = !S.settings[key];
        event.currentTarget.setAttribute('aria-checked', String(next));
        change({ [key]: next });
    } }, icon(name), el('span', {}, label));
    const notes = ownNotes();
    $('panel').replaceChildren(el('div', { class: 'panel__scroll', onclick: (event) => { if (event.target === event.currentTarget) closePanel(); } },
        el('div', { class: 'flips' }, flip('silent', 'Lautlos', 'silent'), flip('mask', 'Anonym anrufen', 'hideNumber')),
        thick({ name: 'volume', label: 'Lautstärke', value: settings.volume, onchange: (volume) => { change({ volume }); Sound.sample(S.settings); } }),
        el('div', { class: 'panel__head' }, el('h2', {}, 'Mitteilungen'), notes.length > 0 && el('button', { type: 'button', onclick: () => { S.notes = S.notes.filter((note) => !notes.includes(note)); openPanel(); } }, 'Alle löschen')),
        notes.length ? notes.map((note) => el(note.open ? 'button' : 'div', { class: 'note', type: note.open ? 'button' : null, onclick: note.open ? () => { closePanel(); note.open(); } : null },
            noteIcon(note.icon, note.color), el('span', { class: 'note__text' }, el('strong', {}, note.title), el('span', {}, note.text)), el('time', {}, whenText(note.time)))) : el('p', { class: 'panel__none' }, 'Nichts Neues.')));
    $('panel').classList.add('in');
}
function closePanel() { $('panel').classList.remove('in'); }
$('bar').addEventListener('click', () => { if ($('panel').classList.contains('in')) closePanel(); else openPanel(); });
const openThread = (partner) => () => { Nav.stack = [['threads', {}]]; Nav.key = 'messages'; Nav.go('thread', { partner }); };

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
    const hidden = !call || call.small && S.open;
    $('call').classList.toggle('in', !hidden);
    $('call').hidden = hidden;
    $('phone').classList.toggle('in-call', !hidden);
    if (!call) { if (!toastTimer) clearBanner(); return; }
    if (!S.open) {
        const name = callName();
        banner({ left: avatar(name, 'mid'), title: name, text: call.state === 'incoming' ? `${callState()}. ${S.key} zum Rangehen` : callState(), stay: true, kind: call.over ? '' : 'note--call' });
        return;
    }
    renderPill();
    if (call.small) return;
    const hangup = () => { ask('hangup'); };
    const accept = async () => {
        const res = await ask('accept', { id: call.id });
        if (!res.ok && S.call === call) endCall('Schon vorbei');
    };
    const name = callName(), waiting = call.state !== 'active' && !call.over;
    $('call').replaceChildren(el('div', { class: `incall backdrop-${toneOf(name)}` }, el('div', { class: `incall__face ${waiting ? 'incall__face--waiting' : ''}` }, S.data ? face(call.number, 'huge') : avatar(name, 'huge')), el('h2', {}, name),
        call.number != null && name !== numberText(call.number) && el('p', { class: 'incall__number' }, numberText(call.number)),
        el('p', { class: 'incall__state' }, callState()),
        !call.over && el('div', { class: 'incall__actions' },
            call.state === 'incoming' ? [round('hangup', 'Ablehnen', hangup, 'round__button--red'), round('call', 'Annehmen', accept, 'round__button--green round__button--ring')]
                : [call.state === 'active' && round(call.muted ? 'micoff' : 'mic', call.muted ? 'Stumm' : 'Mikrofon', () => { call.muted = !call.muted; UI.post('mute', { active: call.muted }); renderCall(); }, call.muted ? 'round__button--on' : ''),
                    S.data && round('keypad', 'Apps', () => { call.small = true; renderCall(); Nav.home(); }), round('hangup', 'Auflegen', hangup, 'round__button--red')]),
    ));
}
function startCall(call) {
    S.call = call;
    if (call.state === 'outgoing') Sound.dialing();
    closePanel();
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
        startCall({ id: data.id, state: 'incoming', number: data.number, name: data.name, service: data.service, phone: data.phone });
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
    } else if (data.state === 'ended') {
        const lost = S.call.state === 'incoming' && data.missed;
        if (lost) {
            const { number, phone } = S.call;
            remember({ phone, icon: 'phone', color: 'green', title: callName(), text: 'Verpasster Anruf', open: number != null ? () => { Nav.stack = [['recents', {}]]; Nav.key = 'phone'; Nav.go('person', { number }); } : null });
        }
        endCall(lost ? 'Verpasster Anruf' : REASONS[data.reason] || REASONS.ended);
    }
});
setInterval(() => {
    if (!S.call || S.call.state !== 'active' || S.call.over) return;
    if (S.open && !S.call.small) $('call').querySelector('.incall__state').textContent = callState();
    else if (!S.open) { const node = $('outside').querySelector('.note__text span'); if (node && !toastTimer) node.textContent = callState(); }
    if (S.open && S.call.small) renderPill();
}, 1000);

// Während man im Gespräch andere Apps benutzt, zeigt die Insel den Anruf und führt zurück.
function renderPill() {
    const island = $('island');
    if (island.className === 'note-open') return;
    if (!S.call?.small || !S.open) { if (island.className) { island.className = ''; island.replaceChildren(); } return; }
    island.className = 'call-open';
    const time = island.querySelector('.pill__time');
    if (time) { time.textContent = callState(); return; }
    island.replaceChildren(el('button', { class: 'pill', type: 'button', 'aria-label': 'Zurück zum Anruf', onclick: () => { S.call.small = false; renderCall(); } }, icon('call'), el('span', { class: 'pill__time' }, callState())));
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
    const title = readable ? name || numberText(message.from) : 'Neue Nachricht', text = readable ? preview(message) : 'Zum Lesen entsperren';
    const open = message && openThread(message.from);
    remember({ phone, icon: 'message', color: 'blue', title, text, open });
    if (S.call && !S.open) return; // das Gespräch bleibt sichtbar
    banner({ left: readable && avatar(title, 'mid'), name: 'message', color: 'blue', title, text, onclick: mine && open });
});

UI.on('notify', ({ phone, app, settings, title, text, money }) => {
    Sound.message(settings);
    const own = APPS[app], other = S.apps.find((entry) => entry.id === app);
    const known = own || other, name = known && !/[/.]/.test(known.icon || '') ? (app === 'home' ? 'home' : known.icon) : 'bell', color = known?.color || 'grey';
    const words = money ? `${UI.money(money)} erhalten` : text;
    const visible = S.open && Nav.current?.id === app;
    if (other && !visible) { S.badges[app] = (S.badges[app] || 0) + 1; if (S.open && Nav.current?.name === 'home') Nav.update(); }
    const open = known && (() => { if (other) { if (S.apps.includes(other)) Nav.launch('external', { id: app }, app); } else Nav.launch(own.page, {}, app); });
    if (!visible) remember({ phone, icon: name, color, title, text: words, open });
    if (S.call && !S.open) return;
    banner({ name, color, title, text: words, onclick: S.data && open });
    if (app === 'bank' && bank && S.open) ask('bankOverview').then((res) => { if (res.ok && bank) { bank = res.data; if (Nav.current?.name === 'bank') Nav.update(); } });
});

// Jemand in der Nähe teilt seine Nummer
UI.on('shared', ({ phone, settings, number, name }) => {
    Sound.message(settings);
    const open = () => { Nav.stack = [['contacts', {}]]; Nav.key = 'contacts'; if (contactOf(number)) Nav.go('person', { number }); else Nav.go('editContact', { name, number }); };
    remember({ phone, icon: 'contacts', color: 'sand', title: name, text: `teilt die Nummer ${numberText(number)}. Zum Speichern antippen`, open });
    if (S.call && !S.open) return;
    banner({ left: avatar(name, 'mid'), title: name, text: S.open ? `teilt die Nummer ${numberText(number)}. Zum Speichern antippen` : `teilt die Nummer ${numberText(number)}. ${S.key} zum Speichern`, onclick: S.data?.number === phone && open });
});

UI.on('world', (world) => { S.world = world; if (S.open) Nav.current?.world?.(); });

// Öffnen und schließen ----------------------------------------------------------------------------

UI.on('open', (data) => {
    clearTimeout(toastTimer);
    toastTimer = null;
    clearBanner();
    S.open = true;
    Nav.node?.remove?.();
    Nav.node = null;
    Nav.stack = [];
    closePanel();
    S.data = null;
    bank = null;
    $('phone').hidden = false;
    if (data.setup) { Nav.stack = []; Nav.go('setup', { ...data }); } else if (data.dead) Nav.show('dead');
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
    closePanel();
    clearBanner();
    clearTimeout(toastTimer);
    toastTimer = null;
    $('phone').classList.remove('up');
    setTimeout(() => { if (!S.open) { $('phone').hidden = true; $('view').replaceChildren(); $('over').replaceChildren(); Nav.current = Nav.node = null; } }, 420);
    for (const key in drafts) delete drafts[key];
    renderCall();
}
UI.on('close', shut);
UI.on('reset', () => { S.call = null; S.notes = []; S.badges = {}; S.unseen = 0; Sound.stop(); shut(); });
UI.on('apps', (apps) => { S.apps = list(apps); if (S.open && Nav.current?.name === 'home') Nav.update(); });

$('homebar').addEventListener('click', () => {
    if ($('panel').classList.contains('in')) return closePanel();
    if (S.data && Nav.current?.name !== 'home') Nav.home(); else UI.post('close');
});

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
    if (S.call && !S.call.small || $('panel').classList.contains('in') || $('over').firstChild) return;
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
