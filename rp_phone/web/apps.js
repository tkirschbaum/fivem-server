// Die Apps, die immer dabei sind
const APPS = {
    phone: { label: 'Telefon', icon: 'phone', color: 'green', page: 'recents', badge: missed },
    messages: { label: 'Nachrichten', icon: 'message', color: 'blue', page: 'threads', badge: unread },
    contacts: { label: 'Kontakte', icon: 'contacts', color: 'sand', page: 'contacts' },
    bank: { label: 'Bank', icon: 'bank', color: 'teal', page: 'bank' },
    services: { label: 'Dienste', icon: 'services', color: 'red', page: 'services' },
    settings: { label: 'Einstellungen', icon: 'settings', color: 'grey', page: 'settings' },
};

// Telefon -------------------------------------------------------------------------------

const phoneTabs = (active) => el('nav', { class: 'app__tabs' }, [['recents', 'clock', 'Anrufe'], ['phonebook', 'contacts', 'Kontakte'], ['dialer', 'keypad', 'Ziffern']].map(([page, name, label]) =>
    el('button', { class: 'tab', type: 'button', 'aria-pressed': String(page === active), onclick: () => { if (page !== active) Nav.root(page); } }, icon(name), el('span', {}, label))));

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

// Favoriten als Reihe zum direkten Antippen
function favorites(pick) {
    const stars = S.data.contacts.filter((contact) => contact.favorite);
    return stars.length > 0 && el('div', { class: 'stars' }, stars.map((contact) => el('button', { class: 'stars__one', type: 'button', onclick: () => pick(contact.number) }, avatar(contact.name, 'mid'), el('span', {}, contact.name.split(' ')[0]))));
}

PAGES.recents = ({ only }) => {
    const newest = Math.max(0, ...S.data.calls.map((entry) => entry.id));
    if (newest > S.data.seenCall) { S.data.seenCall = newest; ask('seenCalls', { id: newest }); }
    const isLost = (entry) => !entry.outgoing && !entry.answered;
    // Gleiche Anrufe hintereinander werden eine Zeile
    const shown = [];
    for (const entry of S.data.calls) {
        if (only && !isLost(entry)) continue;
        const last = shown.at(-1);
        if (last && entry.number != null && last.number === entry.number && last.outgoing === entry.outgoing && isLost(last) === isLost(entry)) last.times++; else shown.push({ ...entry, times: 1 });
    }
    const line = (entry) => {
        const lost = isLost(entry);
        const what = lost ? 'Verpasst' : !entry.answered ? 'Nicht erreicht' : `${entry.outgoing ? 'Ausgehend' : 'Eingehend'}, ${duration(entry.seconds)}`;
        return el('div', { class: 'line' }, row({
            left: face(entry.number), title: `${nameOf(entry.number)}${entry.times > 1 ? ` (${entry.times})` : ''}`, sub: [icon(entry.outgoing ? 'outgoing' : 'incoming'), what],
            right: whenText(entry.time), tone: lost && 'missed', onclick: entry.number != null ? () => Nav.go('person', { number: entry.number }) : null,
        }), entry.number != null && el('button', { class: 'line__call', type: 'button', 'aria-label': `${nameOf(entry.number)} anrufen`, title: 'Anrufen', onclick: () => dial(entry.number) }, icon('call')));
    };
    return {
        title: 'Anrufe', large: true, flush: true, tabs: phoneTabs('recents'), update: Nav.redraw,
        body: [
            S.data.calls.length > 0 && el('div', { class: 'filter' }, [['Alle', false], ['Verpasst', true]].map(([label, value]) => el('button', { type: 'button', 'aria-pressed': String(Boolean(only) === value), onclick: () => Nav.root('recents', { only: value }) }, label))),
            ...shown.map(line),
            !shown.length && empty('phone', only ? 'Nichts verpasst' : 'Noch keine Anrufe', only ? null : 'Unter Ziffern wählst du eine Nummer.'),
        ].filter(Boolean),
        action: S.data.calls.length ? action('trash', 'Anrufliste leeren', () => confirmSheet({
            title: 'Anrufliste leeren?', text: 'Alle Einträge verschwinden von deinem Handy.', label: 'Liste leeren', run: async () => {
                const res = await ask('clearCalls');
                if (!res.ok) return toast(errorText(res.error));
                S.data.calls = [];
                Nav.redraw();
            },
        })) : null,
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
        save.style.visibility = value && found === numberText(value) ? '' : 'hidden';
        erase.style.visibility = value ? '' : 'hidden';
    };
    const type = (digit) => { if (value.length < 6) { value += digit; show(); } };
    const back = () => { value = value.slice(0, -1); show(); };
    const start = () => value && dial(Number(value), show);
    const key = (digit) => el('button', { class: 'pad__key', type: 'button', onclick: () => type(digit) }, digit);
    const save = el('button', { class: 'pad__key pad__key--plain', type: 'button', 'aria-label': 'Als Kontakt speichern', title: 'Als Kontakt speichern', onclick: () => Nav.go('editContact', { number: value }) }, icon('plus'));
    const erase = el('button', { class: 'pad__key pad__key--plain', type: 'button', 'aria-label': 'Letzte Ziffer löschen', onclick: back }, icon('backspace'));
    show();
    return {
        title: 'Ziffern', large: true, tabs: phoneTabs('dialer'),
        body: el('div', { class: 'dialer' }, shown, name, el('div', { class: 'pad__keys' }, [...'123456789'].map(key), el('span'), key('0'), el('span')),
            el('div', { class: 'pad__keys dialer__last' }, save, el('button', { class: 'pad__key dialer__call', type: 'button', 'aria-label': 'Anrufen', onclick: start }, icon('call')), erase)),
        onkey: (event) => {
            if (/^\d$/.test(event.key)) type(event.key);
            else if (event.key === 'Backspace') back();
            else if (event.key === 'Enter') start();
        },
    };
};

// Dienste: Notruf, Taxi und was andere Skripte anmelden
PAGES.services = () => ({
    title: 'Dienste', large: true, update: Nav.redraw,
    body: S.data.services.length ? S.data.services.map((service) => el('section', { class: 'service' },
        el('div', { class: 'service__head' }, serviceIcon(service.number, 'mid'), el('span', {}, el('strong', {}, service.name), el('small', {}, `Nummer ${service.number}`))),
        el('div', { class: 'quicks' }, service.calls && quick('call', 'Anrufen', () => dial(service.number), 'quick--green'),
            service.messages && quick('message', 'Schreiben', () => Nav.go('thread', { partner: service.number })),
            service.messages && quick('pin', 'Standort', () => confirmSheet({
                title: `Standort an ${service.name} senden?`, text: 'Der Dienst sieht dann genau, wo du bist.', label: 'Standort senden', kind: 'ui-btn--confirm', run: () => Nav.go('thread', { partner: service.number, place: true }),
            }))))) : empty('bell', 'Keine Dienste', 'Gerade ist kein Dienst angemeldet.'),
});

// Kontakte ------------------------------------------------------------------------------

const searchField = (label, draw) => {
    const input = el('input', { class: 'ui-input', type: 'text', placeholder: label, 'aria-label': label, maxlength: 30, autocomplete: 'off', spellcheck: 'false' });
    input.addEventListener('input', draw);
    return { input, node: el('div', { class: 'search' }, icon('search'), input) };
};

PAGES.contacts = ({ pick, book }) => {
    const results = el('div');
    const open = (number) => (pick ? Nav.replace('thread', { partner: number }) : Nav.go('person', { number }));
    const draw = () => {
        const text = search.input.value.trim().toLowerCase(), wanted = digits(text);
        const match = (entry) => !text || entry.name.toLowerCase().includes(text) || wanted && String(entry.number).includes(wanted);
        const services = S.data.services.filter((entry) => match(entry) && (pick ? entry.messages : text));
        const contacts = S.data.contacts.filter(match);
        const free = pick && wanted.length > 0 && /^[\d ]+$/.test(text) && !contacts.length && !services.length;
        const line = (entry) => row({ left: face(entry.number), title: entry.name, sub: numberText(entry.number), onclick: () => open(entry.number) });
        const letters = new Map();
        for (const contact of contacts) {
            const first = contact.name.normalize('NFD')[0].toUpperCase(), letter = /[A-Z]/.test(first) ? first : '#';
            letters.set(letter, [...(letters.get(letter) || []), contact]);
        }
        results.replaceChildren(...[
            !text && favorites(open),
            free && group(null, row({ left: avatar(wanted), title: numberText(wanted), sub: 'An diese Nummer schreiben', onclick: () => open(Number(wanted)) })),
            services.length > 0 && group('Dienste', ...services.map(line)),
            ...[...letters].map(([letter, entries]) => group(letter, ...entries.map(line))),
            !free && !services.length && !contacts.length && (text ? empty('search', 'Nichts gefunden') : empty('contacts', 'Noch keine Kontakte', pick ? 'Tippe oben eine Nummer ein.' : 'Mit dem Plus legst du einen an.')),
        ].filter(Boolean));
    };
    const search = searchField(pick ? 'Name oder Nummer' : 'Suchen', draw);
    draw();
    return {
        title: pick ? 'Neue Nachricht' : 'Kontakte', large: !pick, update: draw, tabs: book && phoneTabs('phonebook'),
        body: [search.node, !pick && group(null, row({ left: avatar(S.data.owner || 'Ich'), title: 'Meine Nummer', sub: numberText(S.data.number), right: icon('share'), onclick: () => Nav.go('share') })), results].filter(Boolean),
        action: pick ? null : action('plus', 'Neuer Kontakt', () => Nav.go('editContact')),
        shown: () => pick && search.input.focus({ preventScroll: true }),
    };
};
PAGES.phonebook = () => PAGES.contacts({ book: true });

PAGES.person = ({ number }) => {
    const contact = contactOf(number), service = serviceOf(number);
    const history = S.data.calls.filter((entry) => entry.number === number).slice(0, 5);
    const star = contact && action('star', contact.favorite ? 'Kein Favorit mehr' : 'Zu den Favoriten', async () => {
        const res = await ask('favorite', { id: contact.id, favorite: !contact.favorite });
        if (!res.ok) return toast(errorText(res.error));
        S.data.contacts = sorted(res.data);
        Nav.redraw();
    }, contact.favorite ? 'app__action--starred' : '');
    return {
        title: '', update: Nav.redraw,
        action: service ? null : el('div', { class: 'app__actions' }, star, el('button', { class: 'app__action app__action--text', type: 'button', onclick: () => Nav.go('editContact', contact || { number }) }, contact ? 'Bearbeiten' : 'Speichern')),
        body: [
            el('div', { class: 'person' }, face(number, 'huge'), el('h2', {}, nameOf(number)), (contact || service) && el('p', {}, numberText(number))),
            el('div', { class: 'quicks' }, (!service || service.calls) && quick('call', 'Anrufen', () => dial(number), 'quick--green'),
                (!service || service.messages) && quick('message', 'Schreiben', () => Nav.go('thread', { partner: number })),
                (!service || service.messages) && quick('pin', 'Standort', () => confirmSheet({
                    title: `Standort an ${nameOf(number)} senden?`, text: 'Wo du gerade bist, steht danach in der Unterhaltung.', label: 'Standort senden', kind: 'ui-btn--confirm', run: () => Nav.go('thread', { partner: number, place: true }),
                }))),
            history.length > 0 && group('Letzte Anrufe', ...history.map((entry) => row({
                title: entry.outgoing ? 'Ausgehend' : entry.answered ? 'Eingehend' : 'Verpasst', tone: !entry.outgoing && !entry.answered && 'missed',
                sub: entry.answered ? duration(entry.seconds) : null, right: `${dayText(entry.time)}, ${clock.format(entry.time * 1000)}`,
            }))),
        ].filter(Boolean),
    };
};

// Die eigene Nummer an Handys in der Nähe schicken
PAGES.share = () => {
    const name = field('Name, den die anderen sehen', { max: 30, value: S.data.owner || '' });
    let waiting = false;
    const send = async () => {
        if (waiting) return;
        if (!name.value) return name.error(MESSAGES.invalid_name);
        waiting = true;
        const res = await ask('share', { name: name.value });
        waiting = false;
        if (!res.ok) return name.error(errorText(res.error));
        toast(res.data.count === 1 ? 'Deine Nummer ist bei 1 Handy angekommen.' : `Deine Nummer ist bei ${res.data.count} Handys angekommen.`);
        Nav.back();
    };
    return {
        title: 'Nummer teilen', submit: send,
        body: [el('div', { class: 'beacon' }, el('i'), el('i'), el('i'), avatar(S.data.owner || 'Ich', 'huge')), el('strong', { class: 'beacon__number' }, numberText(S.data.number)),
            el('p', { class: 'beacon__text' }, 'Alle mit Handy, die höchstens 5 Meter neben dir stehen, können dich mit einem Klick speichern.'), el('div', { class: 'ui-form' }, name.node)],
        footer: [button('An Leute in der Nähe senden', send, 'ui-btn--confirm ui-btn--grow')],
    };
};

PAGES.editContact = (contact = {}) => {
    const name = field('Name', { max: 30, value: contact.name || '' });
    const number = field('Nummer', { max: 7, numeric: true, value: contact.number || '', format: (text) => numberText(text.slice(0, 6)) });
    let face = avatar(contact.name || '0', 'big');
    name.input.addEventListener('input', () => { const next = avatar(name.value || '0', 'big'); face.replaceWith(next); face = next; });
    const remove = contact.id && button('Kontakt löschen', () => confirmSheet({
        title: `${contact.name} löschen?`, text: 'Nachrichten und Anrufe bleiben erhalten.', label: 'Kontakt löschen', run: async () => {
            const res = await ask('deleteContact', { id: contact.id });
            if (!res.ok) return toast(errorText(res.error));
            S.data.contacts = sorted(res.data);
            Nav.stack.pop();
            Nav.back();
        },
    }), 'ui-btn--danger wide');
    const save = async () => {
        if (!name.value) return name.error(MESSAGES.invalid_name);
        if (!number.value) return number.error(MESSAGES.invalid_number);
        const res = await ask('saveContact', { id: contact.id, name: name.value, number: Number(number.value) });
        if (!res.ok) return (res.error === 'invalid_name' ? name : number).error(errorText(res.error));
        S.data.contacts = sorted(res.data);
        Nav.stack.pop();
        const before = Nav.stack.at(-1);
        if (before && before[0] === 'person') before[1] = { number: Number(number.value) };
        if (before) Nav.show(...before, 'back'); else Nav.root('contacts');
    };
    return {
        title: contact.id ? 'Kontakt bearbeiten' : 'Neuer Kontakt', body: [el('div', { class: 'preview' }, face), el('div', { class: 'ui-form' }, name.node, number.node), remove].filter(Boolean),
        footer: [button('Speichern', save, 'ui-btn--confirm ui-btn--grow')],
        shown: () => name.input.focus({ preventScroll: true }), submit: save,
    };
};
const sorted = (contacts) => list(contacts).sort((a, b) => a.name.localeCompare(b.name, 'de'));

// Nachrichten -----------------------------------------------------------------------------

const preview = (message) => (message.x != null ? '📍 Standort' : message.text);

PAGES.threads = () => {
    const results = el('div');
    const draw = () => {
        const text = search.input.value.trim().toLowerCase();
        const threads = S.data.threads.filter(({ partner, last }) => !text || nameOf(partner).toLowerCase().includes(text) || String(partner).includes(digits(text) || '-') || last.text.toLowerCase().includes(text));
        results.replaceChildren(...(threads.length ? threads.map(({ partner, unread: count, last }) => row({
            left: face(partner, 'mid'), title: nameOf(partner), sub: `${last.from === S.data.number ? 'Du: ' : ''}${preview(last)}`,
            right: [el('span', {}, whenText(last.time)), badge(count)].filter(Boolean), tone: count && 'new', onclick: () => Nav.go('thread', { partner }),
        })) : [text ? empty('search', 'Nichts gefunden') : empty('message', 'Noch keine Nachrichten', 'Mit dem Plus schreibst du die erste.')]));
    };
    const search = searchField('Suchen', draw);
    draw();
    return {
        title: 'Nachrichten', large: true, flush: true, update: draw, body: [S.data.threads.length > 0 && search.node, results].filter(Boolean),
        action: action('plus', 'Neue Nachricht', () => Nav.go('contacts', { pick: true })),
    };
};

const EMOJIS = [...'😀😂🤣😊😍😘😎🤔😅😉😏😇🥳😴🤯😱😭😡🤬🥶🤡💀👀👍👎👏🙏💪👊🤝✌👋🖕❤💔🔥💯🎉🍻🍕🍔☕🌿💊💰💵💎🔫🔪💣🚗🏍🚁🚓🚑🚕🏠🔑📍📞⏰✅❌❓❗'];
const drafts = {}; // [Partner] = angefangener Text, bis das Handy zugeht

PAGES.thread = ({ partner, place }) => {
    let messages = null, sending = false;
    const area = el('div', { class: 'chat', role: 'log' });
    const note = el('p', { class: 'chat__note', role: 'alert', hidden: true });
    const input = el('textarea', { class: 'ui-input chat__input', rows: 1, maxlength: S.messageLength, placeholder: 'Nachricht', 'aria-label': 'Nachricht', spellcheck: 'false' });
    const sendButton = el('button', { class: 'compose__button compose__button--send', type: 'button', 'aria-label': 'Senden' }, icon('send'));
    const service = serviceOf(partner);
    const writable = !service || service.messages;
    input.value = drafts[partner] || '';
    const fit = () => { input.style.height = 'auto'; input.style.height = `${Math.min(input.scrollHeight + 2, 110)}px`; sendButton.classList.toggle('ready', input.value.trim() !== ''); };
    const fail = (text) => { note.textContent = text || ''; note.hidden = !text; };

    const bubble = (message, next) => {
        const own = message.from === S.data.number;
        // Mehrere Nachrichten hintereinander gehören zusammen, nur die letzte hat Zipfel und Uhrzeit.
        const last = !next || next.from !== message.from || next.time - message.time > 180;
        const big = message.x == null && /^(\p{Extended_Pictographic}|\ufe0f|\u200d|\s){1,8}$/u.test(message.text);
        const content = message.x != null
            ? el('button', { class: 'place', type: 'button', onclick: () => { UI.post('waypoint', { x: message.x, y: message.y }); toast('Der Ort ist auf deiner Karte markiert.'); } }, el('span', { class: 'place__map' }, icon('pin')), el('span', { class: 'place__text' }, el('strong', {}, own ? 'Dein Standort' : 'Standort'), el('small', {}, 'Auf der Karte markieren')))
            : message.text;
        return [el('div', { class: `bubble ${own ? 'bubble--own' : ''} ${last ? 'bubble--last' : ''} ${big ? 'bubble--big' : ''} ${message.x != null ? 'bubble--place' : ''}` }, content), last && el('time', { class: own ? 'own' : '' }, clock.format(message.time * 1000))];
    };
    const draw = () => {
        const nodes = [];
        let day = '';
        messages.forEach((message, i) => {
            const now = dayText(message.time);
            if (now !== day) nodes.push(el('p', { class: 'chat__day' }, day = now));
            nodes.push(...bubble(message, messages[i + 1]).filter(Boolean));
        });
        const last = messages.at(-1);
        if (last?.read && last.from === S.data.number && !service) nodes.at(-1).textContent += ', gelesen';
        area.replaceChildren(...(nodes.length ? nodes : [el('div', { class: 'empty' }, face(partner, 'big'), el('strong', {}, nameOf(partner)), el('p', {}, 'Noch keine Nachrichten.'))]));
        const body = area.closest('.app__body');
        if (body) body.scrollTop = body.scrollHeight;
    };
    const add = (message) => {
        if (!messages || messages.some((entry) => entry.id === message.id)) return;
        messages.push(message);
        draw();
        [...area.querySelectorAll('.bubble')].at(-1)?.classList.add('bubble--new');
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
    sendButton.addEventListener('click', sendText);
    input.addEventListener('input', () => { drafts[partner] = input.value; fail(); fit(); });
    input.addEventListener('keydown', (event) => { if (event.key === 'Enter' && !event.shiftKey) { event.preventDefault(); if (!event.repeat) sendText(); } });
    const write = (emoji) => {
        const at = input.selectionEnd;
        if (input.value.length + emoji.length > S.messageLength) return;
        input.setRangeText(emoji, input.selectionStart, at, 'end');
        drafts[partner] = input.value;
        fit();
    };
    const emojis = el('div', { class: 'emojis', hidden: true }, EMOJIS.map((emoji) => el('button', { type: 'button', onclick: () => write(emoji) }, emoji)));

    ask('thread', { partner }).then((res) => {
        if (!res.ok) return fail(errorText(res.error));
        messages = list(res.data);
        const thread = S.data?.threads.find((entry) => entry.partner === partner);
        if (thread) thread.unread = 0;
        draw();
        renderBar();
        if (place) { place = false; send({ location: true }); }
    });
    if (place) Nav.stack.at(-1)[1] = { partner }; // beim Zurückkommen nicht noch einmal senden
    return {
        title: el('button', { class: 'app__person', type: 'button', onclick: () => Nav.go('person', { number: partner }) }, face(partner, 'small'), el('span', {}, nameOf(partner))), partner, body: area,
        action: action('trash', 'Unterhaltung löschen', () => confirmSheet({
            title: 'Unterhaltung löschen?', text: 'Sie verschwindet nur von deinem Handy.', label: 'Unterhaltung löschen', run: async () => {
                const res = await ask('deleteThread', { partner });
                if (!res.ok) return fail(errorText(res.error));
                S.data.threads = S.data.threads.filter((thread) => thread.partner !== partner);
                Nav.back();
            },
        })),
        footer: writable ? [note, el('div', { class: 'compose' },
            el('button', { class: 'compose__button', type: 'button', 'aria-label': 'Standort senden', title: 'Standort senden', onclick: () => send({ location: true }) }, icon('pin')),
            el('div', { class: 'compose__field' }, input, el('button', { class: 'compose__emoji', type: 'button', 'aria-label': 'Emojis', title: 'Emojis', onclick: () => { emojis.hidden = !emojis.hidden; draw(); input.focus(); } }, icon('smile'))), sendButton), emojis] : [note],
        shown: () => { fit(); }, update: () => {},
        receive(message) { remember(message); add(message); ask('read', { partner }); },
        seen() { if (messages) { messages.forEach((message) => { if (message.from === S.data.number) message.read = true; }); draw(); } },
    };
};
// Der andere hat die Unterhaltung geöffnet
UI.on('read', ({ phone, partner }) => { if (S.data?.number === phone && Nav.current?.partner === partner) Nav.current.seen?.(); });

// Bank ------------------------------------------------------------------------------------

let bank = null;
function endBank() { if (bank) ask('bankLogout'); bank = null; }

// Passendes Symbol aus dem Text der Buchung
const KINDS = [[/tank|benzin/i, 'fuel', 'orange'], [/miete|wohnung|haus/i, 'key', 'green'], [/lohn|gehalt|tour|schicht/i, 'cash', 'green'], [/kauf|laden|24\/7/i, 'bag', 'purple'], [/strafe|strafzettel/i, 'shield', 'blue'], [/werkstatt|reparatur|tuning/i, 'wrench', 'orange'], [/automat|abhebung|einzahlung/i, 'cash', 'teal'], [/rechnung|behandlung|medic/i, 'heart', 'red']];
const bookingIcon = (entry) => { const kind = KINDS.find(([pattern]) => pattern.test(entry.text)); return kind ? symbol(kind[1], kind[2]) : symbol(entry.delta > 0 ? 'incoming' : 'outgoing', entry.delta > 0 ? 'green' : 'grey'); };

PAGES.bank = () => {
    if (!bank) {
        const pad = pinPad({ title: 'PIN der Bankkarte', done: async (pin) => {
            const res = await ask('bankLogin', { pin });
            if (!res.ok) return res.error;
            if (!S.open || Nav.current?.name !== 'bank') return null; // inzwischen weggeklickt
            bank = res.data;
            Nav.redraw();
            return null;
        } });
        return { title: 'Bank', large: true, body: pad, onkey: pad.onkey };
    }
    const days = new Map();
    for (const entry of list(bank.history)) { const day = dayText(entry.time); days.set(day, [...(days.get(day) || []), entry]); }
    return {
        title: 'Bank', large: true, update: Nav.redraw,
        action: el('button', { class: 'app__action app__action--text', type: 'button', onclick: () => { endBank(); Nav.redraw(); } }, 'Abmelden'),
        body: [
            el('div', { class: 'bankcard' }, el('span', {}, 'Kontostand'), el('strong', {}, UI.money(bank.balance)), el('div', { class: 'bankcard__foot' }, el('span', {}, bank.name), el('span', {}, `IBAN ${accountText(bank.number)}`))),
            button([icon('send'), 'Überweisen'], () => Nav.go('transfer'), 'ui-btn--confirm wide'),
            ...(days.size ? [...days].map(([day, entries]) => group(day, ...entries.map((entry) => el('div', { class: 'row booking' }, bookingIcon(entry),
                el('span', { class: 'row__text' }, el('span', { class: 'booking__title' }, entry.text), el('span', { class: 'row__sub' }, `${clock.format(entry.time * 1000)}${entry.purpose ? `, ${entry.purpose}` : ''}`)),
                el('span', { class: `booking__sum ${entry.delta > 0 ? 'booking__sum--in' : ''}` }, `${entry.delta > 0 ? '+' : ''}${UI.money(entry.delta)}`))))) : [empty('bank', 'Noch keine Buchungen')]),
        ],
    };
};

const thousands = (text) => (text ? Number(text).toLocaleString('de-DE') : '');

PAGES.transfer = (entered = {}) => {
    const target = field('IBAN', { max: 9, numeric: true, value: entered.number || '', format: (text) => text.slice(0, 8).replace(/^(\d{4})(\d)/, '$1 $2') });
    const amount = field('Betrag in Dollar', { max: 12, numeric: true, value: entered.amount || '', format: thousands, hint: `Verfügbar: ${UI.money(bank.balance)}` });
    const purpose = field('Verwendungszweck', { max: 30, value: entered.purpose || '', placeholder: 'freiwillig' });
    amount.node.classList.add('amount');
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
        title: 'Überweisen', body: el('div', { class: 'ui-form' }, amount.node, target.node, purpose.node),
        footer: [button('Weiter: Prüfen', check, 'ui-btn--confirm ui-btn--grow')], shown: () => amount.input.focus({ preventScroll: true }), submit: check,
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
        body: [el('div', { class: 'total' }, avatar(name, 'big'), el('strong', {}, UI.money(amount)), el('span', {}, `an ${name}`)),
            el('dl', { class: 'card ui-facts' }, [['IBAN', accountText(number)], ['Zweck', purpose || 'Keiner'], ['Danach auf dem Konto', UI.money(bank.balance - amount)]]
            .map(([label, value]) => el('div', {}, el('dt', {}, label), el('dd', {}, value)))), note],
    };
};

// Einstellungen ---------------------------------------------------------------------------

async function change(changes) {
    const before = S.settings;
    applySettings({ ...before, ...changes });
    const res = await ask('settings', changes);
    if (res.ok || !S.data) return;
    applySettings(before);
    Nav.redraw();
    toast(errorText(res.error));
}

const toggle = (left, label, sub, value, onchange) => {
    const node = el('button', { class: 'row', type: 'button', role: 'switch', 'aria-checked': String(value), onclick: () => {
        const next = node.getAttribute('aria-checked') !== 'true';
        node.setAttribute('aria-checked', String(next));
        onchange(next);
    } }, left, el('span', { class: 'row__text' }, el('span', { class: 'row__title' }, label), sub && el('span', { class: 'row__sub' }, sub)), el('span', { class: 'switch', 'aria-hidden': 'true' }));
    return node;
};

const RINGTONES = ['Klassisch', 'Digital', 'Sanft', 'Marimba', 'Retro', 'Nachtclub'];
const WALLPAPERS = ['Vespucci', 'Downtown', 'Mount Chiliad', 'Nachtfahrt', 'Sandy Shores', 'Wellen', 'Polarlicht', 'Graphit', 'Pastell'];
const CASES = ['Titan', 'Schwarz', 'Gold', 'Blau', 'Rosé'];
const pressOnly = (node) => [...node.parentNode.children].forEach((other) => other.setAttribute('aria-pressed', String(other === node)));

PAGES.settings = () => {
    const { settings } = S.data;
    return {
        title: 'Einstellungen', large: true, update: () => {},
        body: [
            group(null, row({ left: avatar(S.data.owner || 'Ich', 'mid'), title: S.data.owner || 'Mein Handy', sub: numberText(S.data.number), right: icon('share'), onclick: () => Nav.go('share') })),
            group('Töne',
                toggle(symbol('silent', 'red'), 'Lautlos', 'Ohne Klingeln', settings.silent, (silent) => change({ silent })),
                row({ left: symbol('note', 'pink'), title: 'Klingelton', right: [RINGTONES[settings.ringtone - 1], icon('next')], onclick: () => Nav.go('ringtones') })),
            thick({ name: 'volume', label: 'Lautstärke', value: settings.volume, onchange: (volume) => { change({ volume }); Sound.sample(S.settings); } }),
            group('Aussehen',
                row({ left: symbol('image', 'blue'), title: 'Hintergrund', right: [WALLPAPERS[settings.wallpaper - 1], icon('next')], onclick: () => Nav.go('wallpapers') }),
                el('div', { class: 'row' }, symbol('frame', 'grey'), el('span', { class: 'row__text' }, el('span', { class: 'row__title' }, 'Gehäuse')), el('div', { class: 'cases' }, CASES.map((label, i) => el('button', { type: 'button', 'data-case': i + 1, title: label, 'aria-label': label, 'aria-pressed': String((settings.case || 1) === i + 1), onclick: (event) => { pressOnly(event.target); change({ case: i + 1 }); } }))))),
            thick({ name: 'size', label: 'Größe', min: 80, max: 115, value: settings.size || 100, onchange: (size) => change({ size }) }),
            group('Sicherheit',
                row({ left: symbol('lock', 'green'), title: S.data.hasCode ? 'Code ändern' : 'Code einrichten', sub: S.data.hasCode ? 'Dein Handy ist geschützt' : 'Ohne Code kann jeder alles lesen', right: icon('next'), onclick: () => Nav.go('code') }),
                S.data.hasCode && row({ left: symbol('key', 'grey'), title: 'Code ausschalten', right: icon('next'), onclick: () => Nav.go('code', { off: true }) }),
                toggle(symbol('mask', 'purple'), 'Anonym anrufen', 'Andere sehen deine Nummer nicht', settings.hideNumber, (hideNumber) => change({ hideNumber }))),
        ],
    };
};

PAGES.ringtones = () => ({
    title: 'Klingelton', update: () => {},
    body: group(null, ...RINGTONES.map((label, i) => el('button', { class: 'row choice', type: 'button', 'aria-pressed': String(S.settings.ringtone === i + 1), onclick: (event) => {
        pressOnly(event.currentTarget);
        change({ ringtone: i + 1 });
        Sound.sample(S.settings);
    } }, el('span', { class: 'row__text' }, el('span', { class: 'row__title' }, label)), icon('check')))),
});

PAGES.wallpapers = () => ({
    title: 'Hintergrund', update: () => {},
    body: el('div', { class: 'walls' }, WALLPAPERS.map((label, i) => el('button', { class: 'wall', type: 'button', 'aria-pressed': String(S.settings.wallpaper === i + 1), onclick: (event) => {
        pressOnly(event.currentTarget);
        change({ wallpaper: i + 1 });
    } }, el('img', { src: `wallpapers/${i + 1}.webp`, alt: '' }), el('span', {}, label)))),
});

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
    delete S.badges[id];
    const frame = el('iframe', { class: 'external', name: 'rp_phone_app', src: app.url, title: app.label });
    return { title: app.label, body: frame, large: true, flush: true, frame, id };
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
