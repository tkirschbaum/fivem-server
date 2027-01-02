// Computer von Polizei und Rettungsdienst. Links der Bereich, in der Mitte die Liste, rechts der ausgewählte Eintrag.
const mdt = { open: false, tab: 'calls', query: '', rows: null, view: null, error: null, done: null, form: null, sure: null, run: 0 };
const mdtData = { offences: [], map: null };
const MDT_MESSAGES = {
    ticket_person: 'Wähle aus, für wen der Strafzettel ist.', ticket_days: 'Gib eine Frist zwischen 1 und 14 Tagen an.', no_printer: 'Der Drucker steht im Dienstwagen. Setz dich in einen Streifenwagen.',
    report_title: 'Gib dem Bericht einen Titel mit mindestens 3 Zeichen.', report_body: 'Schreib mindestens einen Satz zum Einsatz.', report_gone: 'Diesen Bericht gibt es nicht mehr.',
    payment_gone: 'Diese Zahlung gibt es nicht mehr.', payment_assigned: 'Diese Zahlung ist schon zugeordnet.',
    not_yours: 'Den Bericht kann nur ändern, wer ihn geschrieben hat, oder die Leitung.', database_error: 'Die Datenbank antwortet nicht. Versuche es gleich noch einmal.',
};
const MEDIC_MESSAGES = {
    ticket_person: 'Wähle aus, für wen die Rechnung ist.', no_printer: 'Drucken kannst du im Krankenwagen oder im Materialraum.', ticket_closed: 'Diese Rechnung ist schon bezahlt oder storniert.',
    ticket_gone: 'Diese Rechnung gibt es nicht mehr.', invalid_amount: 'Gib einen Betrag zwischen 1 und 5.000 $ ein.', note_short: 'Schreib mindestens 3 Zeichen.',
};
const isMedic = () => mdtData.job === 'medic';
const w = (police, medic) => (isMedic() ? medic : police); // Wortlaut je Beruf
const mdtText = (code) => (isMedic() && MEDIC_MESSAGES[code]) || MDT_MESSAGES[code] || MESSAGES[code] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.';

// Der Server bearbeitet je Spieler eine Anfrage nach der anderen, also hier anstellen.
let queue = Promise.resolve();
const query = (name, a, b) => { queue = queue.then(() => UI.post('ask', { name, a, b })); return queue; };

async function act(name, a, b) {
    mdt.error = mdt.done = null;
    const result = await query(name, a, b);
    if (result.ok) return result.data ?? true;
    mdt.error = result.error || 'internal_error';
    drawMdt();
    return null;
}

const mBtn = (label, onclick, style = '', id) => el('button', { class: `ui-btn ${style}`, type: 'button', 'data-id': id, onclick }, label);
const mItem = (id, title, info, selected, onclick) => el('button', { class: 'ui-item', type: 'button', 'data-id': id, 'aria-pressed': String(Boolean(selected)), onclick }, text(title, info));
const mLine = (title, info, ...right) => el('div', { class: 'row' }, text(title, info), ...right);
const mList = (title, entries, none) => section(title, entries.length ? rows(entries) : empty(none));
const mNotices = () => [mdt.error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, mdtText(mdt.error)), mdt.done && el('p', { class: 'ui-notice', role: 'status' }, mdt.done)];
const ago = (minutes) => (minutes < 1 ? 'gerade eben' : `vor ${minutes} Min.`);

// Bereiche: title, load (Anfrage für die Liste), search (Platzhalter), item (Zeile), detail (rechts)
const POLICE_AREAS = {
    calls: {
        title: 'Notrufe', load: 'calls', none: 'Keine Notrufe.',
        item: (call) => mItem(`c-${call.id}`, call.title, [call.text, ago(call.minutes)].filter(Boolean).join(', '), mdt.view?.id === call.id, () => select(call)),
        detail: (call) => [
            facts([['Gemeldet', ago(call.minutes)], ['Ort', call.street || 'Unbekannt'], ['Übernommen von', call.takenBy || 'Noch niemandem']]),
            call.text && el('p', { class: 'body-text' }, call.text), ...mNotices(),
            el('div', { class: 'pair' },
                !call.takenBy && mBtn('Einsatz übernehmen', async () => { if (await act('calls:take', call.id) !== null) UI.post('route', { x: call.x, y: call.y }); }, 'ui-btn--confirm', 'take'),
                mBtn('Auf der Karte zeigen', () => { openTab('map'); shownCall = call; centre(call.x, call.y); }, '', 'show'),
                mBtn('Route setzen', () => UI.post('route', { x: call.x, y: call.y }), '', 'route')),
        ],
    },
    map: { title: 'Karte' },
    people: {
        title: 'Personen', load: 'mdt:people', search: 'Vor- oder Nachname', none: 'Niemand mit diesem Namen.', recent: 'Zuletzt gemeldet',
        item: (person) => mItem(`p-${person.id}`, person.name, `Geboren ${UI.date(person.birthdate)}`, mdt.view?.id === person.id, () => openPerson(person.id)),
        detail: (person) => personNodes(person),
    },
    wanted: {
        title: 'Fahndung', load: 'mdt:wanted', none: 'Im Moment wird niemand gesucht.',
        item: (person) => mItem(`f-${person.id}`, person.name, list(person.reasons).join(', '), mdt.view?.id === person.id, () => select(person)),
        detail: (person) => [facts([['Geboren', UI.date(person.birthdate)]]), section('Gesucht wegen', rows(list(person.reasons).map((reason) => mLine(reason)))), mBtn('Akte öffnen', () => jump(person.id), '', 'owner')],
    },
    tickets: {
        title: 'Strafzettel', load: 'mdt:tickets', search: 'Name, Grund oder Nummer', none: 'Kein Strafzettel gefunden.', recent: 'Zuletzt ausgestellt', create: ['Strafzettel schreiben', () => editTicket()],
        item: (ticket) => mItem(`t-${ticket.id}`, ticket.name, `Nr. ${ticket.id}, ${UI.money(ticket.amount)}, ${STATUS[ticket.status].toLowerCase()}`, mdt.view?.id === ticket.id, () => loadView('mdt:ticket', ticket.id)),
        detail: (ticket) => [
            facts([['Verwendungszweck', ticket.purpose], [w('Grund', 'Behandlung'), ticket.reason], ['Betrag', UI.money(ticket.amount)], ticket.paid > 0 && ticket.left > 0 && ['Noch offen', UI.money(ticket.left)], ['Zahlen bis', ticket.due], ['Stand', el('span', { class: late(ticket) }, STATUS[ticket.status])], ['Ausgestellt von', ticket.officer], ['Am', ticket.day]].filter(Boolean)),
            ticket.note && el('p', { class: 'body-text' }, ticket.note), ...mNotices(),
            el('div', { class: 'pair' }, mBtn('Akte öffnen', () => jump(ticket.characterId), '', 'owner'),
                ['open', 'overdue'].includes(ticket.status) && mBtn('Noch einmal drucken', async () => { if (await act('mdt:ticket:reprint', ticket.id) !== null) { mdt.done = w('Der Strafzettel liegt bei deinen Sachen.', 'Die Rechnung liegt bei deinen Sachen.'); drawMdt(); } }, '', 'reprint'),
                ticket.edit && mBtn(mdt.sure ? 'Wirklich stornieren' : 'Stornieren', async () => {
                    if (!mdt.sure) { mdt.sure = true; return drawMdt(); }
                    if (await act('mdt:ticket:void', ticket.id) !== null) { await refresh(); await loadView('mdt:ticket', ticket.id); }
                }, 'ui-btn--danger', 'void')),
        ],
    },
    payments: {
        title: 'Zahlungen', load: 'mdt:payments', search: 'Name oder Verwendungszweck', none: 'Keine Zahlung gefunden.', recent: 'Eingegangen, nicht zugeordnete zuerst',
        item: (entry) => mItem(`z-${entry.id}`, entry.name, el('span', { class: entry.ticket ? '' : 'amount--open' }, `${UI.money(entry.amount)}, ${entry.ticket ? `${w('Strafzettel', 'Rechnung')} Nr. ${entry.ticket}` : 'nicht zugeordnet'}`), mdt.view?.id === entry.id, () => loadView('mdt:payment', entry.id)),
        detail: (entry) => [
            facts([['Betrag', UI.money(entry.amount)], ['Verwendungszweck', entry.purpose || 'Keiner'], ['Eingegangen', entry.day], [w('Strafzettel', 'Rechnung'), entry.ticket ? `Nr. ${entry.ticket}` : 'Nicht zugeordnet'], entry.officer && ['Zugeordnet von', entry.officer]].filter(Boolean)),
            ...mNotices(),
            entry.ticket ? mBtn(w('Strafzettel öffnen', 'Rechnung öffnen'), async () => { await openTab('tickets'); loadView('mdt:ticket', entry.ticket); }, '', 'open-ticket') : assignNodes(entry),
        ],
    },
    funds: {
        title: 'Kassenbuch', load: 'mdt:funds', search: 'Grund oder Name', none: 'Keine Buchung gefunden.', recent: 'Letzte Buchungen',
        item: (entry) => mItem(`k-${entry.id}`, signed(entry.amount), entry.reason, mdt.view?.id === entry.id, () => select({ ...entry, title: signed(entry.amount) })),
        detail: (entry) => [facts([['Grund', entry.reason], [entry.amount < 0 ? 'Genommen von' : 'Von', entry.name || 'Unbekannt'], ['Wann', entry.day], ['Danach in der Kasse', UI.money(entry.balance)]])],
    },
    vehicles: {
        title: 'Fahrzeuge', load: 'mdt:vehicles', search: 'Kennzeichen, Modell oder Halter', none: 'Kein Fahrzeug gefunden.', recent: 'Zuletzt zugelassen',
        item: (car) => mItem(`v-${car.id}`, car.plate, `${car.label}, ${car.owner}`, mdt.view?.id === car.id, () => select(car)),
        detail: (car) => [facts([['Kennzeichen', car.plate], ['Modell', car.label], ['Halter', car.owner], ['Standort', car.state]]), mBtn('Akte des Halters öffnen', () => jump(car.characterId), '', 'owner')],
    },
    homes: {
        title: 'Häuser', load: 'mdt:homes', search: 'Adresse oder Name', none: 'Keine bewohnte Adresse gefunden.', recent: 'Bewohnte Adressen',
        item: (home) => mItem(`h-${home.place}`, home.label, home.sealed ? `${home.owner}, versiegelt` : home.owner, mdt.view?.place === home.place, () => select(home)),
        detail: (home) => [
            facts([[home.rent ? 'Mieter' : 'Besitzer', home.owner], list(home.members).length > 0 && ['Mitbewohner', list(home.members).join(', ')], ['Alarmanlage', home.alarm ? 'Ja' : 'Nein'], home.sealed && ['Versiegelt', home.sealed]].filter(Boolean)),
            el('div', { class: 'pair' }, mBtn('Akte öffnen', () => jump(home.characterId), '', 'owner'), mBtn('Route setzen', () => UI.post('route', { x: home.x, y: home.y }), '', 'route')),
            mList('Verlauf', list(home.events).map((entry) => mLine({ search: 'Durchsuchung', seal: 'Versiegelt', unseal: 'Freigegeben', break: 'Einbruch, Alarm ausgelöst' }[entry.kind], [entry.day, entry.name, entry.text].filter(Boolean).join(', '))), 'Keine Einträge.'),
        ],
    },
    weapons: {
        title: 'Waffen', load: 'mdt:weapons', search: 'Seriennummer, Waffe oder Käufer', none: 'Keine Waffe gefunden.', recent: 'Zuletzt verkauft',
        item: (weapon) => mItem(`w-${weapon.serial}`, weapon.serial, `${weapon.label}, ${weapon.owner}`, mdt.view?.serial === weapon.serial, () => select(weapon)),
        detail: (weapon) => [facts([['Seriennummer', weapon.serial], ['Waffe', weapon.label], ['Gekauft von', weapon.owner], ['Gekauft am', weapon.day]]), mBtn('Akte des Käufers öffnen', () => jump(weapon.characterId), '', 'owner')],
    },
    reports: {
        title: 'Einsatzberichte', load: 'mdt:reports', search: 'Titel, Nummer oder Name', none: 'Kein Bericht gefunden.', recent: 'Neueste Berichte', create: ['Bericht schreiben', () => editReport()],
        item: (entry) => mItem(`r-${entry.id}`, entry.title, `Nr. ${entry.id}, ${entry.day}, ${entry.officer}`, mdt.view?.id === entry.id, () => openReport(entry.id)),
        detail: (entry) => [
            facts([['Nummer', entry.id], ['Geschrieben von', entry.officer], ['Am', entry.day]]), el('p', { class: 'body-text' }, entry.body),
            list(entry.people).length > 0 && section('Beteiligte', rows(list(entry.people).map((person) => mItem(`rp-${person.id}`, person.name, null, false, () => jump(person.id))))),
            ...mNotices(),
            entry.edit && el('div', { class: 'pair' }, mBtn('Bericht ändern', () => editReport(entry), '', 'edit'),
                mBtn(mdt.sure ? 'Wirklich löschen' : 'Bericht löschen', async () => {
                    if (!mdt.sure) { mdt.sure = true; return drawMdt(); }
                    if (await act('mdt:report:delete', entry.id) !== null) { mdt.view = null; refresh(); }
                }, 'ui-btn--danger', 'delete')),
        ],
    },
};

// Der Rettungsdienst hat weniger Bereiche und andere Worte. Patientenakten sieht nur er.
const MEDIC_AREAS = {
    calls: POLICE_AREAS.calls, map: POLICE_AREAS.map,
    people: { ...POLICE_AREAS.people, title: 'Patienten', recent: 'Zuletzt dazugekommen', detail: (person) => patientNodes(person) },
    tickets: { ...POLICE_AREAS.tickets, title: 'Rechnungen', search: 'Name, Behandlung oder Nummer', none: 'Keine Rechnung gefunden.', create: ['Rechnung schreiben', () => editTicket()] },
    payments: POLICE_AREAS.payments, funds: POLICE_AREAS.funds, reports: POLICE_AREAS.reports,
};
const areas = () => (isMedic() ? MEDIC_AREAS : POLICE_AREAS);

const signed = (amount) => `${amount > 0 ? '+' : '−'}${UI.money(Math.abs(amount))}`;

// Zahlung ohne passenden Verwendungszweck: Ein Kollege sucht den Strafzettel oder die Rechnung dazu aus.
function assignNodes(entry) {
    const pick = (ticket) => mItem(`a-${ticket.id}`, `${ticket.purpose}, ${ticket.name}`, `${ticket.reason}, offen: ${UI.money(ticket.left)}`, mdt.sure === ticket.id, () => { mdt.sure = ticket.id; mdt.error = null; chosenTicket = ticket; drawMdt(); });
    const others = el('div', { class: 'ui-list hits' });
    let timer = null, run = 0;
    const find = async (value) => {
        const mine = ++run;
        if (!value.trim()) return others.replaceChildren();
        const result = await query('mdt:tickets', value);
        const tickets = list(result.data).filter((ticket) => ticket.left > 0).slice(0, 5);
        if (mine === run) others.replaceChildren(...(tickets.length ? tickets.map(pick) : [empty(w('Kein offener Strafzettel gefunden.', 'Keine offene Rechnung gefunden.'))]));
    };
    return section(w('Zu welchem Strafzettel gehört das?', 'Zu welcher Rechnung gehört das?'),
        list(entry.tickets).length ? el('div', { class: 'ui-list' }, list(entry.tickets).map(pick)) : empty(w('Diese Person hat keinen offenen Strafzettel.', 'Diese Person hat keine offene Rechnung.')),
        el('input', { class: 'ui-input', 'data-id': 'other-ticket', placeholder: w('Anderen suchen: Name oder Nummer', 'Andere suchen: Name oder Nummer'), 'aria-label': w('Anderen Strafzettel suchen', 'Andere Rechnung suchen'), maxlength: 60, oninput: (event) => { clearTimeout(timer); const { value } = event.target; timer = setTimeout(() => find(value), 300); } }), others,
        mdt.sure && mBtn(`${UI.money(entry.amount)} auf ${chosenTicket.purpose} buchen`, async () => {
            if (await act('mdt:payment:assign', entry.id, mdt.sure) === null) return;
            await refresh();
            await loadView('mdt:payment', entry.id);
            mdt.done = 'Zugeordnet. Die Person bekommt Bescheid.';
            drawMdt();
        }, 'ui-btn--confirm', 'assign'));
}
let chosenTicket = null;

function personNodes(person) {
    return [
        facts([['Geboren', UI.date(person.birthdate)], ['Waffenschein', person.license ? 'Hat ihn dabei' : 'Nicht dabei'], ['Offene Strafzettel', UI.money(person.open)]]),
        ...wantedNodes(person), ...mNotices(),
        el('div', { class: 'pair' }, mBtn('Strafzettel schreiben', async () => { await openTab('tickets'); editTicket(person); }, '', 'fine'),
            person.wantedManual ? mBtn('Fahndung beenden', async () => { if (await act('mdt:wanted:clear', person.id) !== null) openPerson(person.id); }, '', 'unwant')
                : mBtn('Zur Fahndung ausschreiben', () => { mdt.form = { kind: 'wanted', id: person.id, name: person.name, reason: '' }; mdt.error = null; drawMdt(true); }, '', 'want')),
        mList('Strafzettel', list(person.tickets).map((ticket) => mItem(`pt-${ticket.id}`, ticket.reason, `Nr. ${ticket.id}, ${UI.money(ticket.amount)}, ${STATUS[ticket.status].toLowerCase()}`, false, async () => { await openTab('tickets'); loadView('mdt:ticket', ticket.id); })), 'Keine Strafzettel.'),
        mList('Einträge', list(person.entries).map((entry) => mLine(entry.reason, entry.day, el('span', { class: `amount ${entry.kind === 'fine' && !entry.paid ? 'amount--open' : ''}` }, entry.kind === 'jail' ? `${entry.amount} Min. Haft` : `${UI.money(entry.amount)}${entry.paid ? '' : ' offen'}`))), 'Keine Einträge.'),
        mList('Fahrzeuge', list(person.vehicles).map((car) => mLine(car.plate, `${car.label}, ${car.state}`)), 'Keine Fahrzeuge zugelassen.'),
        mList('Waffen', list(person.weapons).map((weapon) => mLine(weapon.label, `${weapon.serial}, gekauft am ${weapon.day}`)), 'Keine Waffen registriert.'),
        mList('Einsatzberichte', list(person.reports).map((entry) => mItem(`pr-${entry.id}`, entry.title, `Nr. ${entry.id}, ${entry.day}`, false, async () => { await openTab('reports'); openReport(entry.id); })), 'Kommt in keinem Bericht vor.'),
    ];
}

function patientNodes(person) {
    return [
        facts([['Geboren', UI.date(person.birthdate)], ['Offene Rechnungen', UI.money(person.open)]]), ...mNotices(),
        el('div', { class: 'pair' }, mBtn('Eintrag schreiben', () => { mdt.form = { kind: 'note', id: person.id, name: person.name, text: '' }; mdt.error = null; drawMdt(true); }, '', 'note'),
            mBtn('Rechnung schreiben', async () => { await openTab('tickets'); editTicket(person); }, '', 'fine')),
        mList('Krankengeschichte', list(person.entries).map((entry) => mLine(entry.text, `${entry.day}, ${entry.medic}`)), 'Noch keine Einträge.'),
        mList('Rechnungen', list(person.tickets).map((ticket) => mItem(`pt-${ticket.id}`, ticket.reason, `Nr. ${ticket.id}, ${UI.money(ticket.amount)}, ${STATUS[ticket.status].toLowerCase()}`, false, async () => { await openTab('tickets'); loadView('mdt:ticket', ticket.id); })), 'Keine Rechnungen.'),
        mList('Einsatzberichte', list(person.reports).map((entry) => mItem(`pr-${entry.id}`, entry.title, `Nr. ${entry.id}, ${entry.day}`, false, async () => { await openTab('reports'); openReport(entry.id); })), 'Kommt in keinem Bericht vor.'),
    ];
}
const noteForm = () => [
    el('p', { class: 'ui-muted' }, `Für die Akte von ${mdt.form.name}. Ein Eintrag lässt sich nicht mehr ändern.`),
    field('Eintrag', bound('text', { maxlength: 200, rows: 4, class: 'ui-input body-input', placeholder: 'Zum Beispiel: Allergisch gegen Penicillin' }, 'textarea')), ...mNotices(),
    el('div', { class: 'pair' }, mBtn('Abbrechen', () => { mdt.form = mdt.error = null; drawMdt(); }, '', 'cancel'),
        mBtn('Eintrag speichern', async () => { const { id, text: value } = mdt.form; if (await act('medic:note', id, value) !== null) { mdt.form = null; openPerson(id); } }, 'ui-btn--confirm', 'save')),
];

const select = (entry) => { keepDraft(); mdt.view = entry; mdt.form = mdt.error = mdt.done = mdt.sure = null; drawMdt(true); };
async function loadView(name, id) {
    const run = ++mdt.run;
    const result = await act(name, id);
    if (result !== null && run === mdt.run && mdt.open) select(result);
}
const openPerson = (id) => loadView(w('mdt:person', 'medic:patient'), id);
const openReport = (id) => loadView('mdt:report', id);
async function jump(id) { await openTab('people'); openPerson(id); }

async function refresh() {
    const area = areas()[mdt.tab], tabNow = mdt.tab, run = ++mdt.run;
    if (!area.load) return drawMdt();
    const result = await query(area.load, mdt.query);
    if (run !== mdt.run || tabNow !== mdt.tab || !mdt.open) return;
    mdt.rows = result.ok ? list(result.data) : [];
    if (!result.ok) mdt.error = result.error;
    if (mdt.tab === 'calls') for (const call of mdt.rows) call.street = (await UI.post('street', call)).data?.name || '';
    drawMdt();
}
const drafts = {}; // Angefangenes bleibt liegen, wenn man nachschaut oder das Fenster schließt
const keepDraft = () => { if (mdt.form && !mdt.form.id) drafts[mdt.form.kind] = mdt.form; };

function openTab(name) {
    keepDraft();
    shownCall = null;
    Object.assign(mdt, { tab: name, query: '', rows: null, view: null, form: null, error: null, done: null, sure: null });
    clearInterval(mapTimer);
    drawMdt(true);
    if (name === 'map') { follow = true; view2.scale = 0.12; loadUnits(); mapTimer = setInterval(loadUnits, 2000); }
    return refresh();
}

// Bericht schreiben --------------------------------------------------------------------------------------

function editReport(entry) {
    mdt.form = (!entry && drafts.report) || { kind: 'report', id: entry?.id, title: entry?.title || '', body: entry?.body || '', people: list(entry?.people).slice() };
    mdt.error = mdt.done = mdt.sure = null;
    drawMdt(true);
}

// Feld zum Suchen und Auswählen einer Person
function personPicker(onpick) {
    const hits = el('div', { class: 'ui-list hits' });
    let timer = null, run = 0;
    const find = async (value) => {
        const mine = ++run;
        if (value.trim().length < 2) return hits.replaceChildren();
        const result = await query('mdt:people', value);
        if (mine !== run) return;
        const people = list(result.data).slice(0, 5);
        hits.replaceChildren(...(people.length ? people.map((person) => mItem(`h-${person.id}`, person.name, `Geboren ${UI.date(person.birthdate)}`, false, () => onpick(person))) : [empty('Niemand mit diesem Namen.')]));
    };
    return [el('input', { class: 'ui-input', 'data-id': 'picker', placeholder: 'Name suchen', 'aria-label': 'Person suchen', maxlength: 60, oninput: (event) => { clearTimeout(timer); const { value } = event.target; timer = setTimeout(() => find(value), 300); } }), hits];
}
const field = (label, node) => el('label', { class: 'ui-field' }, el('span', { class: 'ui-label' }, label), node);
const bound = (key, props = {}, tag = 'input') => { const node = el(tag, { class: 'ui-input', 'data-id': `in-${key}`, oninput: (event) => { mdt.form[key] = event.target.value; }, ...props }); node.value = mdt.form[key] ?? ''; return node; };

function reportForm() {
    const form = mdt.form;
    return [
        field('Titel', bound('title', { maxlength: 80, placeholder: w('Zum Beispiel: Überfall auf den Laden in Sandy Shores', 'Zum Beispiel: Verkehrsunfall am Flughafen') })),
        field('Was ist passiert?', bound('body', { maxlength: 5000, rows: 11, class: 'ui-input body-input' }, 'textarea')),
        section('Beteiligte', form.people.length > 0 && rows(form.people.map((person) => mLine(person.name, null, mBtn('Entfernen', () => { form.people = form.people.filter((other) => other !== person); drawMdt(); }, '', `x-${person.id}`)))),
            form.people.length < 10 && el('div', { class: 'section' }, ...personPicker((person) => { if (!form.people.some((other) => other.id === person.id)) form.people.push({ id: person.id, name: person.name }); drawMdt(); }))),
        ...mNotices(),
        el('div', { class: 'pair' }, mBtn('Abbrechen', () => { delete drafts.report; mdt.form = mdt.error = null; drawMdt(); }, '', 'cancel'),
            mBtn('Bericht speichern', async () => {
                const saved = await act('mdt:report:save', { id: form.id, title: form.title, body: form.body, people: form.people.map((person) => person.id) });
                if (saved === null) return;
                delete drafts.report;
                mdt.form = null;
                await refresh();
                await openReport(saved.id);
                mdt.done = 'Der Bericht ist gespeichert.';
                drawMdt();
            }, 'ui-btn--confirm', 'save')),
    ];
}

// Strafzettel oder Rechnung schreiben und im Auto drucken
function editTicket(person) {
    mdt.form = (!person && drafts.ticket) || { kind: 'ticket', person: person ? { id: person.id, name: person.name } : null, offence: null, reason: '', amount: '', days: 3, note: '' };
    mdt.error = mdt.done = mdt.sure = null;
    drawMdt(true);
}
const other = () => w('Anderer Grund', 'Andere Behandlung');
function ticketForm() {
    const form = mdt.form, set = (values) => { Object.assign(form, values); mdt.error = null; drawMdt(); };
    const digits = (key, max) => bound(key, { inputmode: 'numeric', maxlength: max, oninput: (event) => { event.target.value = event.target.value.replace(/\D/g, ''); form[key] = event.target.value; } });
    return [
        section('Für wen?', form.person ? rows([mLine(form.person.name, null, mBtn('Ändern', () => set({ person: null }), '', 'person'))]) : el('div', { class: 'section' }, ...personPicker((person) => set({ person: { id: person.id, name: person.name } })))),
        section(w('Grund', 'Behandlung'), form.offence ? rows([mLine(form.offence === REASON ? other() : form.offence, null, mBtn('Ändern', () => set({ offence: null, reason: '', amount: '' }), '', 'offence'))])
            : el('div', { class: 'pair' }, [...list(mdtData.offences), { label: REASON }].map((offence) => mItem(`o-${offence.label}`, offence.label === REASON ? other() : offence.label, offence.fine ? UI.money(offence.fine) : 'Selbst schreiben', false,
                () => set({ offence: offence.label, reason: offence.label === REASON ? '' : offence.label, amount: offence.fine || '' }))))),
        form.offence === REASON && field(other(), bound('reason', { maxlength: 70 })),
        form.offence && el('div', { class: 'pair' }, field('Betrag in $', digits('amount', 5)), field(`Zahlen innerhalb von Tagen (1 bis ${mdtData.maxDays || 14})`, digits('days', 2))),
        form.offence && field('Bemerkung (freiwillig)', bound('note', { maxlength: 250, rows: 3, class: 'ui-input body-input' }, 'textarea')),
        ...mNotices(),
        el('div', { class: 'pair' }, mBtn('Abbrechen', () => { delete drafts.ticket; mdt.form = mdt.error = null; drawMdt(); }, '', 'cancel'),
            form.offence && mBtn(w('Strafzettel drucken', 'Rechnung drucken'), async () => {
                const printed = await act('mdt:ticket:print', { person: form.person?.id, reason: form.reason, amount: form.amount, days: form.days, note: form.note });
                if (printed === null) return;
                delete drafts.ticket;
                mdt.form = null;
                await refresh();
                await loadView('mdt:ticket', printed.id);
                mdt.done = w('Gedruckt. Der Strafzettel liegt bei deinen Sachen, gib ihn der Person über das Inventar.', 'Gedruckt. Die Rechnung liegt bei deinen Sachen, gib sie der Person über das Inventar.');
                drawMdt();
            }, 'ui-btn--confirm', 'print')),
    ];
}

const wantedForm = () => [
    el('p', { class: 'ui-muted' }, `${mdt.form.name} wird dann allen Polizisten als gesucht angezeigt.`),
    field('Grund', bound('reason', { maxlength: 70 })), ...mNotices(),
    el('div', { class: 'pair' }, mBtn('Abbrechen', () => { mdt.form = mdt.error = null; drawMdt(); }, '', 'cancel'),
        mBtn('Zur Fahndung ausschreiben', async () => { const { id, reason } = mdt.form; if (await act('mdt:wanted:set', id, reason) !== null) { mdt.form = null; openPerson(id); } }, 'ui-btn--confirm', 'save')),
];

// Karte ------------------------------------------------------------------------------------------------------

// Nur zur Orientierung, falls die Kacheln des Spiels nicht laden. Sonst stehen die Namen schon auf der Karte.
const TOWNS = [['Los Santos', 100, -900], ['Flughafen', -1100, -2900], ['Vinewood', 300, 300], ['Hafen', 900, -3000], ['Del Perro', -1700, -700], ['Sandy Shores', 1850, 3700], ['Grapeseed', 2100, 4900], ['Paleto Bay', -200, 6300], ['Mount Chiliad', 500, 5550], ['Fort Zancudo', -2200, 3200]];
const view2 = { x: 300, y: 0, scale: 0.12 }; // Weltpunkt in der Mitte, Pixel je Meter
let mapTimer = null, units = [], unitError = false, shownCall = null, follow = false;

async function loadUnits() {
    const result = await query('mdt:units');
    unitError = !result.ok && result.error;
    if (result.ok) units = list(result.data);
    const self = units.find((unit) => unit.me);
    if (follow && self) { follow = false; Object.assign(view2, { x: self.x, y: self.y }); placeMap(); }
    if (mdt.open && mdt.tab === 'map') drawMarkers();
}
function centre(x, y) { follow = false; Object.assign(view2, { x, y, scale: Math.max(view2.scale, 0.3) }); placeMap(); }

function mapArea() {
    const { map } = mdtData;
    const world = el('div', { class: 'map-world' }, list(map?.tiles).map((tile) => el('img', { src: tile.url, alt: '', draggable: 'false', 'data-row': tile.row, 'data-column': tile.column, onload: (event) => event.target.closest('.map')?.classList.add('map--tiles'), onerror: (event) => event.target.remove() })));
    const area = el('div', { class: 'map', id: 'map' }, world, el('div', { class: 'map-marks' }), el('div', { class: 'ui-panel map-info', onpointerdown: (event) => event.stopPropagation(), onwheel: (event) => event.stopPropagation() }));
    let drag = null;
    area.addEventListener('pointerdown', (event) => { follow = false; drag = { x: event.clientX, y: event.clientY }; area.setPointerCapture(event.pointerId); });
    area.addEventListener('pointerup', () => { drag = null; });
    area.addEventListener('pointermove', (event) => {
        if (!drag) return;
        view2.x -= (event.clientX - drag.x) / view2.scale;
        view2.y += (event.clientY - drag.y) / view2.scale;
        drag = { x: event.clientX, y: event.clientY };
        placeMap();
    });
    area.addEventListener('wheel', (event) => {
        event.preventDefault();
        const box = area.getBoundingClientRect(), dx = event.clientX - box.left - box.width / 2, dy = event.clientY - box.top - box.height / 2;
        const next = Math.min(1.2, Math.max(0.04, view2.scale * (event.deltaY < 0 ? 1.25 : 0.8)));
        // Der Punkt unter der Maus bleibt, wo er ist.
        view2.x += dx / view2.scale - dx / next;
        view2.y -= dy / view2.scale - dy / next;
        view2.scale = next;
        placeMap();
    }, { passive: false });
    return area;
}
function placeMap() {
    const area = $('map'), { map } = mdtData;
    if (!area || !map) return;
    view2.x = Math.min(map.left + map.columns * map.tile, Math.max(map.left, view2.x));
    view2.y = Math.min(map.top, Math.max(map.top - map.rows * map.tile, view2.y));
    const size = map.tile * view2.scale;
    for (const image of area.querySelectorAll('img')) {
        Object.assign(image.style, { width: `${size + 1}px`, height: `${size + 1}px`, left: `${area.clientWidth / 2 + (map.left + Number(image.dataset.column) * map.tile - view2.x) * view2.scale}px`, top: `${area.clientHeight / 2 - (map.top - Number(image.dataset.row) * map.tile - view2.y) * view2.scale}px` });
    }
    drawMarkers();
}
const initials = (name) => name.split(' ').filter(Boolean).map((part) => part[0]).slice(0, 2).join('').toUpperCase();

// Wer fast am selben Punkt steht, teilt sich einen Punkt auf der Karte.
function groups(area) {
    const reach = parseFloat(getComputedStyle(document.documentElement).fontSize) * 1.75, result = [];
    for (const unit of [...units].sort((a, b) => Number(b.me) - Number(a.me))) {
        const x = area.clientWidth / 2 + (unit.x - view2.x) * view2.scale, y = area.clientHeight / 2 - (unit.y - view2.y) * view2.scale;
        const near = result.find((group) => Math.hypot(group.x - x, group.y - y) < reach);
        if (near) near.units.push(unit); else result.push({ x, y, units: [unit] });
    }
    return result;
}

function drawMarkers() {
    const area = $('map');
    if (!area) return;
    const marks = area.querySelector('.map-marks');
    const mark = (style, left, top, ...inner) => el('div', { class: `mark ${style}`, style: `left:${left}px;top:${top}px` }, ...inner);
    const place = (x, y) => [area.clientWidth / 2 + (x - view2.x) * view2.scale, area.clientHeight / 2 - (y - view2.y) * view2.scale];
    const pins = groups(area).map((group) => {
        const first = group.units[0], name = group.units.map((unit) => (unit.me ? 'Du' : unit.name)).slice(0, 2).join(', ') + (group.units.length > 2 ? ` und ${group.units.length - 2} weitere` : '');
        const style = group.units.some((unit) => unit.down) ? 'mark--down' : first.me ? 'mark--me' : '';
        return mark(style, group.x, group.y, el('i', {}, group.units.length > 1 ? group.units.length : first.me ? '' : initials(first.name)), el('span', {}, name));
    });
    marks.replaceChildren(...TOWNS.map(([name, x, y]) => mark('mark--town', ...place(x, y), name)), ...pins,
        ...(shownCall ? [mark('mark--call', ...place(shownCall.x, shownCall.y), el('i', {}, '!'), el('span', {}, shownCall.title))] : []));
    // Namen stehen unter dem Punkt, sonst darüber. Ist beides belegt, bleibt nur der Punkt, die Liste zeigt ihn trotzdem.
    const taken = [...marks.querySelectorAll('.mark i')].map((node) => [node, node.getBoundingClientRect()]);
    for (const label of [...marks.querySelectorAll('.mark span')].reverse()) {
        const hits = () => { const box = label.getBoundingClientRect(); return taken.some(([node, other]) => node.parentNode !== label.parentNode && box.left < other.right + 2 && box.right > other.left - 2 && box.top < other.bottom + 2 && box.bottom > other.top - 2); };
        if (hits()) label.classList.add('above');
        if (hits()) label.remove(); else taken.push([label, label.getBoundingClientRect()]);
    }
    const info = area.querySelector('.map-info'), scroll = info.scrollTop;
    info.replaceChildren(el('h2', { class: 'ui-group' }, unitError ? mdtText(unitError) : `${units.length} im Dienst`),
        ...units.map((unit) => el('button', { class: 'unit', type: 'button', onclick: () => centre(unit.x, unit.y) }, el('i', { class: unit.down ? 'unit--down' : unit.me ? 'unit--me' : '' }), text(unit.me ? `${unit.name} (Du)` : unit.name, unit.down ? 'Bewusstlos' : unit.info))));
    info.scrollTop = scroll;
}

// Fenster ------------------------------------------------------------------------------------------------------

let searchTimer = null;
function listPane(area) {
    return el('div', { class: 'mdt-list' },
        area.search && el('input', { class: 'ui-input', 'data-id': 'search', placeholder: area.search, 'aria-label': area.search, maxlength: 60, value: mdt.query, oninput: (event) => { mdt.query = event.target.value; clearTimeout(searchTimer); searchTimer = setTimeout(refresh, 300); } }),
        area.create && mBtn(area.create[0], area.create[1], 'ui-btn--primary', 'create'),
        el('div', { class: 'mdt-scroll', 'data-scroll': 'list' }, mdt.rows === null ? empty('Einen Moment …') : mdt.rows.length === 0 ? empty(mdt.query || !area.recent ? area.none : 'Noch keine Einträge.')
            : section(mdt.query || !area.recent ? `${mdt.rows.length} gefunden` : area.recent, el('div', { class: 'ui-list' }, mdt.rows.map(area.item)))));
}
const FORMS = { report: ['Einsatzbericht', reportForm], ticket: [() => w('Strafzettel', 'Rechnung'), ticketForm], note: ['Eintrag', noteForm], wanted: ['Fahndung', wantedForm] };
function detailPane(area) {
    const nodes = mdt.form ? [el('h2', { class: 'mdt-title' }, [FORMS[mdt.form.kind][0]].map((title) => (typeof title === 'function' ? title() : title))[0]), ...FORMS[mdt.form.kind][1]()]
        : mdt.view ? [el('h2', { class: 'mdt-title' }, mdt.view.name || mdt.view.title || mdt.view.plate || mdt.view.label), ...area.detail(mdt.view)] : [...mNotices(), empty('Wähle links einen Eintrag aus.')];
    return el('div', { class: 'mdt-detail mdt-scroll', 'data-scroll': 'detail' }, nodes.filter(Boolean));
}

function drawMdt(top) {
    if (!mdt.open) return;
    const node = $('mdt'), area = areas()[mdt.tab];
    const nav = el('nav', { class: 'mdt-nav' }, Object.entries(areas()).map(([key, entry]) => el('button', { class: 'ui-item', type: 'button', 'data-id': `nav-${key}`, 'aria-pressed': String(key === mdt.tab), onclick: () => openTab(key) }, entry.title)));
    if (mdt.tab === 'map' && $('map')) { node.querySelector('.mdt-nav').replaceWith(nav); return placeMap(); }
    const scrolls = {};
    for (const pane of node.querySelectorAll('[data-scroll]')) scrolls[pane.dataset.scroll] = pane.scrollTop;
    const focused = document.activeElement?.dataset?.id, caret = document.activeElement?.selectionStart;
    node.replaceChildren(
        el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, w('Polizeicomputer', 'Medic-Computer')), el('p', { class: 'ui-subtitle' }, area.title)),
            el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Schließen', onclick: close }, UI.icon('close'))),
        el('div', { class: 'mdt-main' }, nav, ...(mdt.tab === 'map' ? [mapArea()] : [listPane(area), detailPane(area)])));
    node.hidden = false;
    for (const pane of node.querySelectorAll('[data-scroll]')) if (pane.dataset.scroll === 'list' || !top) pane.scrollTop = scrolls[pane.dataset.scroll] || 0;
    if (mdt.tab === 'map') placeMap();
    if (focused) {
        const again = [...node.querySelectorAll('[data-id]')].find((entry) => entry.dataset.id === focused);
        again?.focus({ preventScroll: true });
        if (again?.setSelectionRange && caret != null) again.setSelectionRange(caret, caret);
    }
}

UI.on('mdt', (data) => {
    if (data.job !== mdtData.job) for (const key of Object.keys(drafts)) delete drafts[key];
    Object.assign(mdtData, data);
    mdt.open = true;
    openTab(data.tab || 'calls');
});
function closeMdt() {
    keepDraft();
    mdt.form = null;
    mdt.open = false;
    clearInterval(mapTimer);
    $('mdt').hidden = true;
}
document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && mdt.open) close(); });
