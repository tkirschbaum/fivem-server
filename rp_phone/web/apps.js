// Die Apps, die immer dabei sind
const APPS = {
    phone: { label: 'Telefon', icon: 'phone', color: 'green', page: 'recents', badge: missed },
    messages: { label: 'Nachrichten', icon: 'message', color: 'blue', page: 'threads', badge: unread },
    contacts: { label: 'Kontakte', icon: 'contacts', color: 'sand', page: 'contacts' },
    bank: { label: 'Bank', icon: 'bank', color: 'teal', page: 'bank' },
    settings: { label: 'Einstellungen', icon: 'settings', color: 'grey', page: 'settings' },
};

// Telefon -------------------------------------------------------------------------------

const phoneTabs = (active) => el('nav', { class: 'tabs' }, [['recents', 'clock', 'Anrufe'], ['dialer', 'keypad', 'Wählen']].map(([page, name, label]) =>
    el('button', { class: 'tab', type: 'button', 'aria-pressed': String(page === active), onclick: () => { if (page !== active) Nav.root(page); } }, icon(name), label)));

async function dial(number, onerror) {
    const res = await UI.post('dial', { number });
    if (res.ok) {
        startCall({ id: res.data.id, state: 'outgoing', number, name: nameOf(number) });
        return;
    }
    if (['unreachable', 'line_busy', 'nobody_there'].includes(res.error)) Sound.ended();
    if (onerror) onerror(errorText(res.error)); else toast(errorText(res.error));
    if (['unreachable', 'line_busy'].includes(res.error)) reload();
}

PAGES.recents = () => {
    const newest = Math.max(0, ...S.data.calls.map((entry) => entry.id));
    const seen = S.data.seenCall;
    if (newest > seen) { S.data.seenCall = newest; ask('seenCalls', { id: newest }); }
    const body = S.data.calls.length ? S.data.calls.map((entry) => {
        const lost = !entry.outgoing && !entry.answered;
        const what = lost ? 'Verpasst' : !entry.answered ? 'Nicht erreicht' : `${entry.outgoing ? 'Ausgehend' : 'Eingehend'}, ${duration(entry.seconds)}`;
        return row({
            left: el('span', { class: `call-kind ${lost ? 'call-kind--missed' : ''}` }, icon(entry.outgoing ? 'outgoing' : 'incoming')),
            title: nameOf(entry.number), sub: what, right: whenText(entry.time), tone: lost && 'missed',
            onclick: entry.number != null ? () => Nav.go('person', { number: entry.number }) : null,
        });
    }) : empty('phone', 'Noch keine Anrufe.');
    return {
        title: 'Anrufe', body, flush: true, footer: phoneTabs('recents'), update: Nav.redraw,
        action: S.data.calls.length ? el('button', { class: 'app__action', type: 'button', onclick: async () => {
            const res = await ask('clearCalls');
            if (!res.ok) return toast(errorText(res.error));
            S.data.calls = [];
            Nav.redraw();
        } }, 'Leeren') : null,
    };
};

PAGES.dialer = ({ number = '' }) => {
    let value = String(number);
    const shown = el('output', { class: 'dialer__number' });
    const name = el('p', { class: 'dialer__name' });
    const show = (error) => {
        shown.textContent = numberText(value) || '\u00a0';
        const found = value && nameOf(Number(value));
        name.textContent = error || (found && found !== numberText(value) ? found : '\u00a0');
        name.classList.toggle('dialer__name--error', Boolean(error));
    };
    const type = (digit) => { if (value.length < 6) { value += digit; show(); } };
    const erase = () => { value = value.slice(0, -1); show(); };
    const start = () => value && dial(Number(value), show);
    const key = (digit) => el('button', { class: 'pad__key', type: 'button', onclick: () => type(digit) }, digit);
    show();
    return {
        title: 'Wählen', footer: phoneTabs('dialer'),
        body: el('div', { class: 'dialer' }, shown, name, el('div', { class: 'pad__keys' }, [...'123456789'].map(key),
            el('button', { class: 'pad__key pad__key--plain', type: 'button', 'aria-label': 'Als Kontakt speichern', onclick: () => value && Nav.go('editContact', { number: value }) }, icon('plus')), key('0'),
            el('button', { class: 'pad__key pad__key--plain', type: 'button', 'aria-label': 'Letzte Ziffer löschen', onclick: erase }, icon('backspace'))),
        el('button', { class: 'round__button round__button--green dialer__call', type: 'button', 'aria-label': 'Anrufen', onclick: start }, icon('phone'))),
        onkey: (event) => {
            if (/^\d$/.test(event.key)) type(event.key);
            else if (event.key === 'Backspace') erase();
            else if (event.key === 'Enter') start();
        },
    };
};

// Kontakte ------------------------------------------------------------------------------

PAGES.contacts = ({ pick }) => {
    const results = el('div');
    const search = el('input', { class: 'ui-input', type: 'text', placeholder: 'Suchen', 'aria-label': 'Suchen', maxlength: 30, autocomplete: 'off', spellcheck: 'false' });
    const open = (number) => (pick ? Nav.replace('thread', { partner: number }) : Nav.go('person', { number }));
    const draw = () => {
        const text = search.value.trim().toLowerCase(), wanted = digits(text);
        const match = (entry) => !text || entry.name.toLowerCase().includes(text) || wanted && String(entry.number).includes(wanted);
        const services = S.data.services.filter((entry) => match(entry) && (!pick || entry.messages));
        const contacts = S.data.contacts.filter(match);
        const free = pick && wanted.length > 0 && /^[\d ]+$/.test(text) && !contacts.length && !services.length;
        results.replaceChildren(...[
            free && row({ left: avatar(wanted), title: numberText(wanted), sub: 'An diese Nummer schreiben', onclick: () => open(Number(wanted)) }),
            services.length && el('h2', { class: 'group' }, 'Dienste'), ...services.map((entry) => row({ left: avatar(entry.name), title: entry.name, sub: numberText(entry.number), onclick: () => open(entry.number) })),
            services.length && contacts.length && el('h2', { class: 'group' }, 'Kontakte'), ...contacts.map((entry) => row({ left: avatar(entry.name), title: entry.name, sub: numberText(entry.number), onclick: () => open(entry.number) })),
            !free && !services.length && !contacts.length && empty('contacts', text ? 'Nichts gefunden.' : pick ? 'Tippe oben eine Nummer ein.' : 'Noch keine Kontakte. Mit dem Plus legst du einen an.'),
        ].filter(Boolean));
    };
    search.addEventListener('input', draw);
    draw();
    return {
        title: pick ? 'Neue Nachricht' : 'Kontakte', flush: true, update: draw,
        body: [!pick && el('div', { class: 'own' }, 'Deine Nummer', el('strong', {}, numberText(S.data.number))), el('div', { class: 'search' }, search), results].filter(Boolean),
        action: pick ? null : el('button', { class: 'app__action', type: 'button', 'aria-label': 'Neuer Kontakt', onclick: () => Nav.go('editContact') }, icon('plus')),
    };
};

PAGES.person = ({ number }) => {
    const contact = contactOf(number), service = serviceOf(number);
    const history = S.data.calls.filter((entry) => entry.number === number).slice(0, 5);
    return {
        title: '', update: Nav.redraw,
        action: service ? null : el('button', { class: 'app__action', type: 'button', onclick: () => Nav.go('editContact', contact || { number }) }, contact ? 'Bearbeiten' : 'Speichern'),
        body: [
            el('div', { class: 'person' }, avatar(nameOf(number), true), el('h2', {}, nameOf(number)), (contact || service) && el('p', {}, numberText(number)),
                el('div', { class: 'person__actions' }, (!service || service.calls) && round('phone', 'Anrufen', () => dial(number), 'round__button--green'),
                    (!service || service.messages) && round('message', 'Schreiben', () => Nav.go('thread', { partner: number }), 'round__button--blue'))),
            history.length > 0 && el('div', { class: 'card' }, history.map((entry) => el('div', { class: 'fact' }, el('span', {}, entry.outgoing ? 'Ausgehend' : entry.answered ? 'Eingehend' : 'Verpasst'),
                el('span', {}, `${dayText(entry.time)}, ${clock.format(entry.time * 1000)}`)))),
        ].filter(Boolean),
    };
};

PAGES.editContact = (contact = {}) => {
    const name = field('Name', { max: 30, value: contact.name || '' });
    const number = field('Nummer', { max: 7, numeric: true, value: contact.number || '', format: (text) => numberText(text.slice(0, 6)) });
    let sure = false;
    const remove = contact.id && button('Kontakt löschen', async () => {
        if (!sure) { sure = true; remove.textContent = 'Wirklich löschen?'; return; }
        const res = await ask('deleteContact', { id: contact.id });
        if (!res.ok) return toast(errorText(res.error));
        S.data.contacts = sorted(res.data);
        Nav.stack.pop();
        Nav.back();
    }, 'ui-btn--danger ui-btn--grow');
    const save = async () => {
        if (!name.value) return name.error(MESSAGES.invalid_name);
        if (!number.value) return number.error(MESSAGES.invalid_number);
        const res = await ask('saveContact', { id: contact.id, name: name.value, number: Number(number.value) });
        if (!res.ok) return (res.error === 'invalid_name' ? name : number).error(errorText(res.error));
        S.data.contacts = sorted(res.data);
        Nav.stack.pop();
        const before = Nav.stack.at(-1);
        if (before && before[0] === 'person') before[1] = { number: Number(number.value) };
        if (before) Nav.show(...before); else Nav.root('contacts');
    };
    return {
        title: contact.id ? 'Kontakt bearbeiten' : 'Neuer Kontakt', body: el('div', { class: 'ui-form' }, name.node, number.node),
        footer: [remove, button('Speichern', save, 'ui-btn--confirm ui-btn--grow')].filter(Boolean),
        shown: () => (contact.number && !contact.id ? name : name).input.focus(), submit: save,
    };
};
const sorted = (contacts) => list(contacts).sort((a, b) => a.name.localeCompare(b.name, 'de'));

// Nachrichten -----------------------------------------------------------------------------

const preview = (message) => (message.x != null ? 'Standort' : message.text);

PAGES.threads = () => ({
    title: 'Nachrichten', flush: true, update: Nav.redraw,
    action: el('button', { class: 'app__action', type: 'button', 'aria-label': 'Neue Nachricht', onclick: () => Nav.go('contacts', { pick: true }) }, icon('plus')),
    body: S.data.threads.length ? S.data.threads.map(({ partner, unread: count, last }) => row({
        left: avatar(nameOf(partner)), title: nameOf(partner), sub: `${last.from === S.data.number ? 'Du: ' : ''}${preview(last)}`,
        right: [el('span', {}, whenText(last.time)), badge(count)].filter(Boolean), tone: count && 'new', onclick: () => Nav.go('thread', { partner }),
    })) : empty('message', 'Noch keine Nachrichten. Mit dem Plus schreibst du die erste.'),
});

const drafts = {}; // [Partner] = angefangener Text, bis das Handy zugeht

PAGES.thread = ({ partner }) => {
    let messages = null, sending = false, sure = false;
    const area = el('div', { class: 'chat', role: 'log' });
    const note = el('p', { class: 'chat__note', role: 'alert', hidden: true });
    const input = el('textarea', { class: 'ui-input chat__input', rows: 1, maxlength: S.messageLength, placeholder: 'Nachricht', 'aria-label': 'Nachricht', spellcheck: 'false' });
    const service = serviceOf(partner);
    const writable = !service || service.messages;
    input.value = drafts[partner] || '';
    const fit = () => { input.style.height = 'auto'; input.style.height = `${Math.min(input.scrollHeight + 2, 110)}px`; };
    const fail = (text) => { note.textContent = text || ''; note.hidden = !text; };

    const bubble = (message) => {
        const own = message.from === S.data.number;
        const content = message.x != null
            ? el('button', { class: 'place', type: 'button', onclick: () => { UI.post('waypoint', { x: message.x, y: message.y }); toast('Auf der Karte markiert.'); } }, icon('pin'), el('span', {}, own ? 'Dein Standort' : 'Standort', el('small', {}, 'Auf der Karte markieren')))
            : message.text;
        return el('div', { class: `bubble ${own ? 'bubble--own' : ''}` }, content, el('time', {}, clock.format(message.time * 1000)));
    };
    const draw = () => {
        const nodes = [];
        let day = '';
        for (const message of messages) {
            const now = dayText(message.time);
            if (now !== day) nodes.push(el('p', { class: 'chat__day' }, day = now));
            nodes.push(bubble(message));
        }
        area.replaceChildren(...(nodes.length ? nodes : [empty('message', 'Noch keine Nachrichten.')]));
        const body = area.closest('.app__body');
        if (body) body.scrollTop = body.scrollHeight;
    };
    const add = (message) => {
        if (messages && !messages.some((entry) => entry.id === message.id)) { messages.push(message); draw(); }
    };
    const remember = (message) => {
        S.data.threads = [{ partner, unread: 0, last: message }, ...S.data.threads.filter((thread) => thread.partner !== partner)];
    };
    const send = async (data) => {
        if (sending) return;
        sending = true;
        const res = await ask('send', { to: partner, ...data });
        sending = false;
        if (!res.ok) return fail(errorText(res.error));
        fail();
        if (S.data) { remember(res.data); add(res.data); }
        if (data.text) { drafts[partner] = input.value = ''; fit(); }
    };
    const sendText = () => { if (input.value.trim()) send({ text: input.value }); };
    input.addEventListener('input', () => { drafts[partner] = input.value; fail(); fit(); });
    input.addEventListener('keydown', (event) => { if (event.key === 'Enter' && !event.shiftKey) { event.preventDefault(); if (!event.repeat) sendText(); } });

    ask('thread', { partner }).then((res) => {
        if (!res.ok) return fail(errorText(res.error));
        messages = list(res.data);
        const thread = S.data?.threads.find((entry) => entry.partner === partner);
        if (thread) thread.unread = 0;
        draw();
        renderBar();
    });
    const remove = el('button', { class: 'app__action', type: 'button', 'aria-label': 'Unterhaltung löschen', onclick: async () => {
        if (!sure) { sure = true; remove.replaceChildren('Löschen?'); setTimeout(() => { sure = false; remove.replaceChildren(icon('trash')); }, 3000); return; }
        const res = await ask('deleteThread', { partner });
        if (!res.ok) return fail(errorText(res.error));
        S.data.threads = S.data.threads.filter((thread) => thread.partner !== partner);
        Nav.back();
    } }, icon('trash'));
    return {
        title: el('button', { class: 'app__person', type: 'button', onclick: () => Nav.go('person', { number: partner }) }, nameOf(partner)), partner, action: remove, body: area,
        footer: writable ? [note, el('div', { class: 'compose' },
            el('button', { class: 'compose__button', type: 'button', 'aria-label': 'Standort senden', title: 'Standort senden', onclick: () => send({ location: true }) }, icon('pin')), input,
            el('button', { class: 'compose__button compose__button--send', type: 'button', 'aria-label': 'Senden', onclick: sendText }, icon('send')))] : [note],
        shown: () => { fit(); }, update: () => {},
        receive(message) { remember(message); add(message); ask('read', { partner }); },
    };
};

// Bank ------------------------------------------------------------------------------------

let bank = null;
function endBank() { if (bank) ask('bankLogout'); bank = null; }

PAGES.bank = () => (bank ? {
    title: 'Bank', update: Nav.redraw,
    action: el('button', { class: 'app__action', type: 'button', onclick: () => { endBank(); Nav.redraw(); } }, 'Abmelden'),
    body: [
        el('div', { class: 'balance' }, el('span', {}, 'Kontostand'), el('strong', {}, UI.money(bank.balance)), el('span', {}, `${bank.name}, ${accountText(bank.number)}`)),
        button('Überweisen', () => Nav.go('transfer'), 'ui-btn--primary wide'),
        el('h2', { class: 'group' }, 'Buchungen'),
        list(bank.history).length ? el('div', { class: 'card' }, list(bank.history).map((entry) => el('div', { class: 'booking' },
            el('span', { class: 'booking__text' }, entry.text, el('small', {}, `${whenText(entry.time)}${entry.purpose ? `, ${entry.purpose}` : ''}`)),
            el('span', { class: `booking__sum ${entry.delta > 0 ? 'booking__sum--in' : ''}` }, `${entry.delta > 0 ? '+' : ''}${UI.money(entry.delta)}`)))) : empty('bank', 'Noch keine Buchungen.'),
    ],
} : (() => {
    const pad = pinPad({ title: 'PIN der Bankkarte', done: async (pin) => {
        const res = await ask('bankLogin', { pin });
        if (!res.ok) return res.error;
        if (!S.open || Nav.current?.name !== 'bank') return null; // inzwischen weggeklickt
        bank = res.data;
        Nav.redraw();
        return null;
    } });
    return { title: 'Bank', body: pad, onkey: pad.onkey };
})());

const thousands = (text) => (text ? Number(text).toLocaleString('de-DE') : '');

PAGES.transfer = (entered = {}) => {
    const target = field('Kontonummer', { max: 9, numeric: true, value: entered.number || '', format: (text) => text.slice(0, 8).replace(/^(\d{4})(\d)/, '$1 $2') });
    const amount = field('Betrag in Dollar', { max: 12, numeric: true, value: entered.amount || '', format: thousands, hint: `Verfügbar: ${UI.money(bank.balance)}` });
    const purpose = field('Verwendungszweck', { max: 30, value: entered.purpose || '', placeholder: 'freiwillig' });
    let waiting = false;
    const check = async () => {
        if (waiting) return;
        if (target.value.length !== 8) return target.error(MESSAGES.account_not_found);
        const sum = Number(amount.value);
        if (!sum) return amount.error(MESSAGES.invalid_amount);
        if (sum > bank.balance) return amount.error(MESSAGES.insufficient_funds);
        waiting = true;
        const res = await ask('bankRecipient', { number: Number(target.value) });
        waiting = false;
        if (!res.ok) return target.error(errorText(res.error));
        const values = { number: Number(target.value), amount: sum, purpose: purpose.value };
        Nav.stack.at(-1)[1] = values; // damit beim Zurückgehen alles stehen bleibt
        Nav.go('confirmTransfer', { ...values, name: res.data.name });
    };
    return {
        title: 'Überweisen', body: el('div', { class: 'ui-form' }, target.node, amount.node, purpose.node),
        footer: [button('Weiter: Prüfen', check, 'ui-btn--confirm ui-btn--grow')], shown: () => target.input.focus(), submit: check,
    };
};

PAGES.confirmTransfer = ({ number, amount, purpose, name }) => {
    const note = el('p', { class: 'ui-notice ui-notice--error', role: 'alert', hidden: true });
    const go = button('Jetzt überweisen', async () => {
        go.disabled = true;
        const res = await ask('bankTransfer', { number, amount, purpose });
        go.disabled = false;
        if (!res.ok) { note.textContent = errorText(res.error); note.hidden = false; return; }
        if (typeof res.data === 'object') bank = res.data;
        toast(`${UI.money(amount)} an ${name} überwiesen.`);
        Nav.root('bank');
    }, 'ui-btn--confirm ui-btn--grow');
    return {
        title: 'Prüfen', footer: [go],
        body: [el('dl', { class: 'card ui-facts' }, [['Empfänger', name], ['Kontonummer', accountText(number)], ['Betrag', UI.money(amount)], ['Zweck', purpose || 'Keiner']]
            .map(([label, value]) => el('div', {}, el('dt', {}, label), el('dd', {}, value)))), note],
    };
};

// Einstellungen ---------------------------------------------------------------------------

async function change(changes) {
    const before = S.settings;
    applySettings({ ...before, ...changes });
    const res = await ask('settings', changes);
    if (res.ok) return;
    applySettings(before);
    Nav.redraw();
    toast(errorText(res.error));
}

const toggle = (label, sub, value, onchange) => {
    const node = el('button', { class: 'row', type: 'button', role: 'switch', 'aria-checked': String(value), onclick: () => {
        const next = node.getAttribute('aria-checked') !== 'true';
        node.setAttribute('aria-checked', String(next));
        onchange(next);
    } }, el('span', { class: 'row__text' }, el('span', { class: 'row__title' }, label), sub && el('span', { class: 'row__sub' }, sub)), el('span', { class: 'switch', 'aria-hidden': 'true' }));
    return node;
};

let volumeTimer;
PAGES.settings = () => {
    const { settings } = S.data;
    return {
        title: 'Einstellungen', flush: true, update: () => {},
        body: [
            el('div', { class: 'own' }, 'Deine Nummer', el('strong', {}, numberText(S.data.number))),
            el('h2', { class: 'group' }, 'Töne'),
            toggle('Lautlos', 'Kein Klingeln, nur Anzeige', settings.silent, (silent) => change({ silent })),
            el('div', { class: 'pad-x' },
                el('div', { class: 'ui-segment', role: 'group', 'aria-label': 'Klingelton' }, ['Klassisch', 'Digital', 'Sanft'].map((label, i) => el('button', { type: 'button', 'aria-pressed': String(settings.ringtone === i + 1), onclick: (event) => {
                    [...event.target.parentNode.children].forEach((node) => node.setAttribute('aria-pressed', String(node === event.target)));
                    change({ ringtone: i + 1 });
                    Sound.sample(S.settings);
                } }, label))),
                UI.slider({ label: 'Lautstärke', min: 0, max: 100, step: 5, value: settings.volume, format: (value) => `${value} %`, onchange: (value) => {
                    clearTimeout(volumeTimer);
                    volumeTimer = setTimeout(() => { if (S.data) { change({ volume: value }); Sound.sample(S.settings); } }, 400);
                } })),
            el('h2', { class: 'group' }, 'Sicherheit'),
            row({ title: S.data.hasCode ? 'Code ändern' : 'Code einrichten', sub: S.data.hasCode ? 'Dein Handy ist geschützt' : 'Ohne Code kann jeder alles lesen', right: icon('next'), onclick: () => Nav.go('code') }),
            S.data.hasCode && row({ title: 'Code ausschalten', right: icon('next'), onclick: () => Nav.go('code', { off: true }) }),
            toggle('Nummer unterdrücken', 'Du rufst anonym an', settings.hideNumber, (hideNumber) => change({ hideNumber })),
            el('h2', { class: 'group' }, 'Hintergrund'),
            el('div', { class: 'walls' }, [1, 2, 3, 4, 5, 6].map((id) => el('button', { class: `wall wallpaper-${id}`, type: 'button', 'aria-label': `Hintergrund ${id}`, 'aria-pressed': String(settings.wallpaper === id), onclick: (event) => {
                [...event.target.parentNode.children].forEach((node) => node.setAttribute('aria-pressed', String(node === event.target)));
                change({ wallpaper: id });
            } }))),
        ].filter(Boolean),
    };
};

// Erst den alten Code (nur wenn der Server ihn verlangt), dann den neuen, dann zur Sicherheit noch einmal.
PAGES.code = ({ off, old, first }) => {
    const save = async (code) => {
        const res = await ask('code', { code: code || false, old });
        if (res.ok) {
            S.data.hasCode = Boolean(code);
            toast(code ? 'Dein Code gilt ab sofort.' : 'Der Code ist ausgeschaltet.');
            Nav.back();
            return null;
        }
        if (res.error === 'wrong_code' && old === undefined) { Nav.replace('code', { off, old: null }); return null; }
        if (res.error === 'wrong_code') { toast(MESSAGES.wrong_code); Nav.replace('code', { off, old: null }); return null; }
        return res.error;
    };
    let pad;
    if (old === null) pad = pinPad({ title: 'Bisheriger Code', done: async (code) => { Nav.replace('code', { off, old: code }); return null; } });
    else if (off) pad = el('div', { class: 'ui-form' }, el('p', {}, 'Ohne Code kann jeder, der dein Handy in die Hand bekommt, Nachrichten und Kontakte lesen.'), button('Code ausschalten', () => save(null).then((error) => error && toast(errorText(error))), 'ui-btn--danger wide'));
    else if (!first) pad = pinPad({ title: 'Neuer Code', sub: 'Vier Ziffern', done: async (code) => { Nav.replace('code', { old, first: code }); return null; } });
    else pad = pinPad({ title: 'Code wiederholen', done: async (code) => (code === first ? save(code) : 'code_mismatch') });
    return { title: off ? 'Code ausschalten' : 'Code', body: pad, onkey: pad.onkey };
};
MESSAGES.code_mismatch = 'Das war nicht derselbe Code. Versuche es noch einmal.';

// Apps aus anderen Skripten -----------------------------------------------------------------

PAGES.external = ({ id }) => {
    const app = S.apps.find((entry) => entry.id === id);
    const frame = el('iframe', { class: 'external', name: 'rp_phone_app', src: app.url, title: app.label });
    return { title: app.label, body: frame, flush: true, frame, id };
};
UI.on('appMessage', ({ id, action, data }) => {
    if (Nav.current?.id === id) Nav.current.frame.contentWindow.postMessage({ action, data }, '*');
});
// Meldet ui.js aus der App heraus
let appTyping = false;
const setAppTyping = (active) => {
    if (active === appTyping) return;
    appTyping = active;
    UI.post('typing', { active });
};
UI.on('appTyping', (active) => setAppTyping(active === true && Nav.current?.name === 'external'));
UI.on('appEscape', () => { if (S.open && Nav.current?.name === 'external') UI.post('close'); });
