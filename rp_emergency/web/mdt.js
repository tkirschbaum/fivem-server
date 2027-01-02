// Computer von Polizei und Rettungsdienst. Links der Bereich, in der Mitte die Liste, rechts der ausgewählte Eintrag.
const mdt = { open: false, tab: 'home', query: '', rows: null, view: null, error: null, done: null, form: null, sure: null, run: 0 };
const mdtData = { offences: [], map: null };
const MDT_MESSAGES = {
    ticket_person: 'Wähle aus, für wen der Strafzettel ist.', ticket_days: 'Gib eine Frist zwischen 1 und 14 Tagen an.', no_printer: 'Der Drucker steht im Dienstwagen. Setz dich in einen Streifenwagen.',
    report_title: 'Gib dem Bericht einen Titel mit mindestens 3 Zeichen.', report_body: 'Schreib mindestens einen Satz zum Einsatz.', report_gone: 'Diesen Bericht gibt es nicht mehr.',
    payment_gone: 'Diese Zahlung gibt es nicht mehr.', payment_assigned: 'Diese Zahlung ist schon zugeordnet.',
    evidence_gone: 'Dieses Beweismittel gibt es nicht.', note_short: 'Schreib mindestens 3 Zeichen.', no_license: 'Die Person hat keinen Waffenschein.',
    not_yours: 'Das kann nur ändern, wer es geschrieben hat, oder die Leitung.', database_error: 'Die Datenbank antwortet nicht. Versuche es gleich noch einmal.',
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
    home: { title: 'Übersicht', group: 'Zentrale', info: 'Alles Wichtige auf einen Blick' },
    calls: {
        group: 'Zentrale', info: 'Einsätze annehmen und finden', title: 'Notrufe', load: 'calls', none: 'Keine Notrufe.',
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
    map: { group: 'Zentrale', info: 'Kollegen und Autobahnschilder', title: 'Karte' },
    people: {
        group: 'Register', info: 'Akten aller Bürger', title: 'Personen', load: 'mdt:people', search: 'Vor- oder Nachname', none: 'Niemand mit diesem Namen.', recent: 'Zuletzt gemeldet',
        item: (person) => mItem(`p-${person.id}`, person.name, `Geboren ${UI.date(person.birthdate)}`, mdt.view?.id === person.id, () => openPerson(person.id)),
        detail: (person) => personNodes(person),
    },
    wanted: {
        group: 'Zentrale', info: 'Gesuchte Personen und Fahrzeuge', title: 'Fahndungen', load: 'mdt:wanted',
        none: 'Im Moment wird niemand gesucht.',
        item: (entry) => mItem(`${entry.kind === 'vehicle' ? 'fv' : 'f'}-${entry.id}`, entry.kind === 'vehicle' ? `${entry.name}, ${entry.label}` : entry.name, list(entry.reasons).join(', '), mdt.view?.id === entry.id && mdt.view?.kind === entry.kind, () => select(entry)),
        detail: (entry) => [
            facts(entry.kind === 'vehicle' ? [['Kennzeichen', entry.name], ['Modell', entry.label], ['Gesucht seit', entry.day]] : [['Geboren', UI.date(entry.birthdate)]]),
            section('Gesucht wegen', rows(list(entry.reasons).map((reason) => mLine(reason)))), mBtn('Akte öffnen', () => (entry.kind === 'vehicle' ? jumpVehicle(entry.id) : jump(entry.id)), '', 'owner')],
    },
    tickets: {
        group: 'Fälle', info: 'Ausstellen, drucken, stornieren', title: 'Strafzettel', load: 'mdt:tickets', search: 'Name, Grund oder Nummer', none: 'Kein Strafzettel gefunden.', recent: 'Zuletzt ausgestellt', create: ['Strafzettel schreiben', () => editTicket()],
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
        group: 'Verwaltung', info: 'Eingänge auf dem Konto', title: 'Zahlungen', load: 'mdt:payments', search: 'Name oder Verwendungszweck', none: 'Keine Zahlung gefunden.', recent: 'Eingegangen, nicht zugeordnete zuerst',
        item: (entry) => mItem(`z-${entry.id}`, entry.name, el('span', { class: entry.ticket ? '' : 'amount--open' }, `${UI.money(entry.amount)}, ${entry.ticket ? `${w('Strafzettel', 'Rechnung')} Nr. ${entry.ticket}` : 'nicht zugeordnet'}`), mdt.view?.id === entry.id, () => loadView('mdt:payment', entry.id)),
        detail: (entry) => [
            facts([['Betrag', UI.money(entry.amount)], ['Verwendungszweck', entry.purpose || 'Keiner'], ['Eingegangen', entry.day], [w('Strafzettel', 'Rechnung'), entry.ticket ? `Nr. ${entry.ticket}` : 'Nicht zugeordnet'], entry.officer && ['Zugeordnet von', entry.officer]].filter(Boolean)),
            ...mNotices(),
            entry.ticket ? mBtn(w('Strafzettel öffnen', 'Rechnung öffnen'), async () => { await openTab('tickets'); loadView('mdt:ticket', entry.ticket); }, '', 'open-ticket') : assignNodes(entry),
        ],
    },
    funds: {
        group: 'Verwaltung', info: 'Jede Buchung der Kasse', title: 'Kassenbuch', load: 'mdt:funds', search: 'Grund oder Name', none: 'Keine Buchung gefunden.', recent: 'Letzte Buchungen',
        item: (entry) => mItem(`k-${entry.id}`, signed(entry.amount), entry.reason, mdt.view?.id === entry.id, () => select({ ...entry, title: signed(entry.amount) })),
        detail: (entry) => [facts([['Grund', entry.reason], [entry.amount < 0 ? 'Genommen von' : 'Von', entry.name || 'Unbekannt'], ['Wann', entry.day], ['Danach in der Kasse', UI.money(entry.balance)]])],
    },
    vehicles: {
        group: 'Register', info: 'Alle zugelassenen Fahrzeuge', title: 'Fahrzeuge', load: 'mdt:vehicles', search: 'Kennzeichen, Modell oder Halter', none: 'Kein Fahrzeug gefunden.', recent: 'Zuletzt zugelassen',
        item: (car) => mItem(`v-${car.id}`, car.plate, `${car.label}, ${car.owner}`, mdt.view?.id === car.id, () => openVehicle(car.id)),
        detail: (car) => vehicleNodes(car),
    },
    homes: {
        group: 'Register', info: 'Wohnungen und Häuser', title: 'Häuser', load: 'mdt:homes', search: 'Adresse oder Name', none: 'Keine bewohnte Adresse gefunden.', recent: 'Bewohnte Adressen',
        item: (home) => mItem(`h-${home.place}`, home.label, home.sealed ? `${home.owner}, versiegelt` : home.owner, mdt.view?.place === home.place, () => select(home)),
        detail: (home) => [
            facts([[home.rent ? 'Mieter' : 'Besitzer', home.owner], list(home.members).length > 0 && ['Mitbewohner', list(home.members).join(', ')], ['Alarmanlage', home.alarm ? 'Ja' : 'Nein'], home.sealed && ['Versiegelt', home.sealed]].filter(Boolean)),
            el('div', { class: 'pair' }, mBtn('Akte öffnen', () => jump(home.characterId), '', 'owner'), mBtn('Route setzen', () => UI.post('route', { x: home.x, y: home.y }), '', 'route')),
            mList('Verlauf', list(home.events).map((entry) => mLine({ search: 'Durchsuchung', seal: 'Versiegelt', unseal: 'Freigegeben', break: 'Einbruch, Alarm ausgelöst' }[entry.kind], [entry.day, entry.name, entry.text].filter(Boolean).join(', '))), 'Keine Einträge.'),
        ],
    },
    weapons: {
        group: 'Register', info: 'Gekaufte Waffen und ihre Besitzer', title: 'Waffen', load: 'mdt:weapons', search: 'Seriennummer, Waffe oder Käufer', none: 'Keine Waffe gefunden.', recent: 'Zuletzt verkauft',
        item: (weapon) => mItem(`w-${weapon.serial}`, weapon.serial, `${weapon.label}, ${weapon.owner}`, mdt.view?.serial === weapon.serial, () => select(weapon)),
        detail: (weapon) => [facts([['Seriennummer', weapon.serial], ['Waffe', weapon.label], ['Gekauft von', weapon.owner], ['Gekauft am', weapon.day]]), mBtn('Akte des Käufers öffnen', () => jump(weapon.characterId), '', 'owner')],
    },
    reports: {
        group: 'Fälle', info: 'Was bei Einsätzen passiert ist', title: 'Berichte', load: 'mdt:reports', search: 'Titel, Nummer oder Name', none: 'Kein Bericht gefunden.', recent: 'Neueste Berichte', create: ['Bericht schreiben', () => editReport()],
        item: (entry) => mItem(`r-${entry.id}`, entry.title, `Nr. ${entry.id}, ${entry.day}, ${entry.officer}`, mdt.view?.id === entry.id, () => openReport(entry.id)),
        detail: (entry) => [
            facts([['Nummer', entry.id], ['Geschrieben von', entry.officer], ['Am', entry.day]]), el('p', { class: 'body-text' }, entry.body),
            list(entry.people).length > 0 && section('Beteiligte', rows(list(entry.people).map((person) => mItem(`rp-${person.id}`, person.name, null, false, () => jump(person.id))))),
            list(entry.evidence).length > 0 && section('Beweismittel', rows(list(entry.evidence).map((item) => mItem(`re-${item.id}`, `${item.number}, ${amountOf(item)}`, item.info || (item.stored ? 'In der Asservatenkammer' : 'Entnommen'), false, () => jumpEvidence(item.id))))),
            ...mNotices(),
            entry.edit && el('div', { class: 'pair' }, mBtn('Bericht ändern', () => editReport(entry), '', 'edit'),
                mBtn(mdt.sure ? 'Wirklich löschen' : 'Bericht löschen', async () => {
                    if (!mdt.sure) { mdt.sure = true; return drawMdt(); }
                    if (await act('mdt:report:delete', entry.id) !== null) { mdt.view = null; refresh(); }
                }, 'ui-btn--danger', 'delete')),
        ],
    },
};

Object.assign(POLICE_AREAS, {
    evidence: {
        group: 'Fälle', info: 'Was in der Asservatenkammer liegt', title: 'Beweismittel', load: 'mdt:evidence', search: 'Nummer, Gegenstand oder Notiz', none: 'Kein Beweismittel gefunden.', recent: 'Zuletzt eingelagert',
        item: (entry) => mItem(`b-${entry.id}`, `${entry.number}, ${amountOf(entry)}`, [entry.stored ? 'In der Kammer' : 'Entnommen', entry.info || entry.note].filter(Boolean).join(', '), mdt.view?.id === entry.id, () => openEvidence(entry.id)),
        detail: (entry) => evidenceNodes(entry),
    },
    laws: {
        group: 'Fälle', info: 'Bußgelder und Haftzeiten', title: 'Strafkatalog', local: () => list(mdtData.offences).filter((law) => matches(law, mdt.query)), search: 'Delikt oder Paragraf', none: 'Kein Delikt gefunden.',
        item: (law) => mItem(`l-${law.label}`, law.label, [law.law, UI.money(law.fine), law.minutes > 0 && `${law.minutes} Min. Haft`].filter(Boolean).join(', '), mdt.view?.label === law.label, () => select(law)),
        detail: (law) => [
            facts([['Paragraf', law.law], ['Bereich', law.group], ['Bußgeld', UI.money(law.fine)], ['Haft', law.minutes > 0 ? `${law.minutes} Minuten` : 'Keine'], ['Beschlagnahmt wird', law.seize || 'Nichts']]),
            mBtn('Strafzettel damit schreiben', async () => { const offence = list(mdtData.offences).find((entry) => entry.label === law.label); await openTab('tickets'); editTicket(null, offence); }, '', 'fine')],
    },
});

// Der Rettungsdienst hat weniger Bereiche und andere Worte. Patientenakten sieht nur er.
const MEDIC_AREAS = {
    home: POLICE_AREAS.home, calls: POLICE_AREAS.calls, map: { ...POLICE_AREAS.map, info: 'Wo die Kollegen sind' },
    people: { ...POLICE_AREAS.people, title: 'Patienten', info: 'Patientenakten', recent: 'Zuletzt dazugekommen', detail: (person) => patientNodes(person) },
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

const PERSON_TABS = [['main', 'Übersicht'], ['papers', 'Lizenzen und Waffen'], ['things', 'Fahrzeuge und Wohnungen'], ['cases', 'Strafen und Berichte']];
const permitText = (person) => (!person.permit ? 'Keiner' : person.permit.revoked ? 'Entzogen' : 'Gültig');
function noteNodes(kind, entry, reload) {
    return [section('Notizen', list(entry.notes).length > 0 && rows(list(entry.notes).map((note) => mLine(note.text, `${note.day}, ${note.officer}`, note.edit && mBtn('Löschen', async () => { if (await act('mdt:note:delete', note.id) !== null) reload(); }, '', `nd-${note.id}`)))),
        mBtn('Notiz schreiben', () => { mdt.form = { kind: 'remark', target: kind, id: entry.id, name: entry.name || entry.plate, text: '' }; mdt.error = null; drawMdt(true); }, '', 'remark'))];
}
function personNodes(person) {
    const part = mdt.part || 'main';
    const tickets = list(person.tickets).map((ticket) => mItem(`pt-${ticket.id}`, ticket.reason, `Nr. ${ticket.id}, ${UI.money(ticket.amount)}, ${STATUS[ticket.status].toLowerCase()}`, false, async () => { await openTab('tickets'); loadView('mdt:ticket', ticket.id); }));
    const PARTS = {
        main: () => [
            facts([['Geboren', UI.date(person.birthdate)], ['Waffenschein', permitText(person)], ['Offene Strafzettel', UI.money(person.open)], ['Fahrzeuge', list(person.vehicles).length], ['Waffen', list(person.weapons).length], ['Wohnungen', list(person.homes).length]]),
            el('div', { class: 'pair' }, mBtn('Strafzettel schreiben', async () => { await openTab('tickets'); editTicket(person); }, '', 'fine'),
                person.wantedManual ? mBtn('Fahndung beenden', async () => { if (await act('mdt:wanted:clear', person.id) !== null) openPerson(person.id); }, '', 'unwant')
                    : mBtn('Zur Fahndung ausschreiben', () => { mdt.form = { kind: 'wanted', id: person.id, name: person.name, reason: '' }; mdt.error = null; drawMdt(true); }, '', 'want')),
            ...noteNodes('person', person, () => openPerson(person.id)),
        ],
        papers: () => [
            section('Waffenschein', person.permit ? rows([mLine(permitText(person), [`Seit ${person.permit.day}`, person.permit.officer].filter(Boolean).join(', '),
                person.mayLicense && mBtn(person.permit.revoked ? 'Zurückgeben' : 'Entziehen', async () => { if (await act('mdt:license', person.id, !person.permit.revoked) !== null) openPerson(person.id); }, person.permit.revoked ? '' : 'ui-btn--danger', 'license'))]) : empty('Kein Waffenschein ausgestellt.')),
            mList('Waffenregister', list(person.weapons).map((weapon) => mLine(weapon.label, `${weapon.serial}, gekauft am ${weapon.day}`)), 'Keine Waffen registriert.'),
        ],
        things: () => [
            mList('Fahrzeuge', list(person.vehicles).map((car) => mItem(`pv-${car.id}`, car.plate, `${car.label}, ${car.state}`, false, () => jumpVehicle(car.id))), 'Keine Fahrzeuge zugelassen.'),
            mList('Wohnungen und Häuser', list(person.homes).map((home) => mItem(`ph-${home.place}`, home.label, [home.owner ? (home.rent ? 'Mieter' : 'Besitzer') : 'Mitbewohner', home.sealed && 'versiegelt'].filter(Boolean).join(', '), false, async () => { await openTab('homes'); const found = list(mdt.rows).find((entry) => entry.place === home.place) || list((await query('mdt:homes', home.label)).data).find((entry) => entry.place === home.place); if (found) select(found); })), 'Keine Adresse gemeldet.'),
        ],
        cases: () => [
            mList('Strafzettel', tickets, 'Keine Strafzettel.'),
            mList('Haft und Bußgelder', list(person.entries).map((entry) => mLine(entry.reason, entry.day, el('span', { class: `amount ${entry.kind === 'fine' && !entry.paid ? 'amount--open' : ''}` }, entry.kind === 'jail' ? `${entry.amount} Min. Haft` : `${UI.money(entry.amount)}${entry.paid ? '' : ' offen'}`))), 'Keine Einträge.'),
            mList('Berichte', list(person.reports).map((entry) => mItem(`pr-${entry.id}`, entry.title, `Nr. ${entry.id}, ${entry.day}`, false, async () => { await openTab('reports'); openReport(entry.id); })), 'Kommt in keinem Bericht vor.'),
        ],
    };
    return [...wantedNodes(person), el('div', { class: 'ui-segment' }, PERSON_TABS.map(([key, label]) => el('button', { type: 'button', 'data-id': `part-${key}`, 'aria-pressed': String(key === part), onclick: () => { mdt.part = key; mdt.error = null; drawMdt(true); } }, label))), ...mNotices(), ...PARTS[part]()];
}

function vehicleNodes(car) {
    return [
        car.reason && el('p', { class: 'ui-notice ui-notice--error' }, `Gesuchtes Fahrzeug: ${car.reason}`), car.ownerWanted && el('p', { class: 'ui-notice ui-notice--error' }, 'Der Halter wird gesucht.'),
        facts([['Kennzeichen', car.plate], ['Modell', car.label], ['Halter', car.owner], ['Standort', car.state]]), ...mNotices(),
        el('div', { class: 'pair' }, mBtn('Akte des Halters öffnen', () => jump(car.characterId), '', 'owner'),
            car.reason ? mBtn('Fahndung beenden', async () => { if (await act('mdt:vehicle:wanted', car.id) !== null) openVehicle(car.id); }, '', 'unwant')
                : mBtn('Zur Fahndung ausschreiben', () => { mdt.form = { kind: 'wanted', id: car.id, vehicle: true, name: `${car.plate}, ${car.label}`, reason: '' }; mdt.error = null; drawMdt(true); }, '', 'want')),
        ...noteNodes('vehicle', car, () => openVehicle(car.id)),
    ];
}

const amountOf = (item) => (item.count > 1 ? `${item.count} × ${item.label}` : item.label);
function evidenceNodes(entry) {
    return [
        el('div', { class: 'evidence' }, ItemIcons.get(entry.item), facts([['Gegenstand', amountOf(entry)], ['Nummer', entry.number], entry.info && ['Merkmal', entry.info], ['Stand', entry.stored ? 'In der Asservatenkammer' : 'Entnommen'], ['Eingelagert', entry.day]].filter(Boolean))),
        entry.note && el('p', { class: 'body-text' }, entry.note), ...mNotices(),
        mBtn(entry.note ? 'Notiz ändern' : 'Notiz schreiben', () => { mdt.form = { kind: 'remark', target: 'evidence', id: entry.id, name: entry.number, text: entry.note }; mdt.error = null; drawMdt(true); }, '', 'remark'),
        mList('Kommt vor in', list(entry.reports).map((report) => mItem(`er-${report.id}`, report.title, `Nr. ${report.id}, ${report.day}`, false, async () => { await openTab('reports'); openReport(report.id); })), 'Noch in keinem Bericht.'),
        mList('Verlauf', list(entry.log).map((line) => mLine(line.count > 0 ? `${line.count} eingelagert` : `${-line.count} entnommen`, [line.day, line.name].filter(Boolean).join(', '))), 'Keine Einträge.'),
    ];
}
function remarkForm() {
    const { target, id, name } = mdt.form;
    const back = () => ({ person: openPerson, vehicle: openVehicle, evidence: openEvidence }[target])(id);
    return [
        el('p', { class: 'ui-muted' }, target === 'evidence' ? `Zu ${name}, zum Beispiel Fundort oder Besitzer.` : `Für die Akte von ${name}.`),
        field('Notiz', bound('text', { maxlength: 250, rows: 4, class: 'ui-input body-input' }, 'textarea')), ...mNotices(),
        el('div', { class: 'pair' }, mBtn('Abbrechen', () => { mdt.form = mdt.error = null; drawMdt(); }, '', 'cancel'),
            mBtn('Notiz speichern', async () => {
                const { text: value } = mdt.form;
                if (await (target === 'evidence' ? act('mdt:evidence:note', id, value) : act('mdt:note:add', { kind: target, id, text: value })) === null) return;
                mdt.form = null;
                back();
            }, 'ui-btn--confirm', 'save')),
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
const openVehicle = (id) => loadView('mdt:vehicle', id);
const openEvidence = (id) => loadView('mdt:evidence:view', id);
async function jumpVehicle(id) { await openTab('vehicles'); openVehicle(id); }
async function jumpEvidence(id) { await openTab('evidence'); openEvidence(id); }
const openPerson = (id) => loadView(w('mdt:person', 'medic:patient'), id);
const openReport = (id) => loadView('mdt:report', id);
async function jump(id) { await openTab('people'); openPerson(id); }

async function refresh() {
    const area = areas()[mdt.tab], tabNow = mdt.tab, run = ++mdt.run;
    if (area.local) { mdt.rows = area.local(); return drawMdt(); }
    if (mdt.tab === 'home') return loadHome();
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
    Object.assign(mdt, { tab: name, query: '', rows: null, view: null, form: null, error: null, done: null, sure: null, part: null });
    clearInterval(mapTimer);
    drawMdt(true);
    if (name === 'map') { follow = true; view2.scale = 0.12; signed_ = null; loadSigns(); loadUnits(); mapTimer = setInterval(loadUnits, 2000); }
    if (name === 'home') mapTimer = setInterval(loadHome, 5000);
    return refresh();
}

// Bericht schreiben --------------------------------------------------------------------------------------

function editReport(entry) {
    mdt.form = (!entry && drafts.report) || { kind: 'report', id: entry?.id, title: entry?.title || '', body: entry?.body || '', people: list(entry?.people).slice(), evidence: list(entry?.evidence).slice() };
    mdt.error = mdt.done = mdt.sure = null;
    drawMdt(true);
}

// Feld zum Suchen und Auswählen
function finder(id, label, name, item, none) {
    const hits = el('div', { class: 'ui-list hits' });
    let timer = null, run = 0;
    const find = async (value) => {
        const mine = ++run;
        if (value.trim().length < 2) return hits.replaceChildren();
        const result = await query(name, value);
        if (mine !== run) return;
        const found = list(result.data).slice(0, 5);
        hits.replaceChildren(...(found.length ? found.map(item) : [empty(none)]));
    };
    return [el('input', { class: 'ui-input', 'data-id': id, placeholder: label, 'aria-label': label, maxlength: 60, oninput: (event) => { clearTimeout(timer); const { value } = event.target; timer = setTimeout(() => find(value), 300); } }), hits];
}
const personPicker = (onpick) => finder('picker', 'Name suchen', 'mdt:people', (person) => mItem(`h-${person.id}`, person.name, `Geboren ${UI.date(person.birthdate)}`, false, () => onpick(person)), 'Niemand mit diesem Namen.');
const field = (label, node) => el('label', { class: 'ui-field' }, el('span', { class: 'ui-label' }, label), node);
const bound = (key, props = {}, tag = 'input') => { const node = el(tag, { class: 'ui-input', 'data-id': `in-${key}`, oninput: (event) => { mdt.form[key] = event.target.value; }, ...props }); node.value = mdt.form[key] ?? ''; return node; };

function reportForm() {
    const form = mdt.form;
    return [
        field('Titel', bound('title', { maxlength: 80, placeholder: w('Zum Beispiel: Überfall auf den Laden in Sandy Shores', 'Zum Beispiel: Verkehrsunfall am Flughafen') })),
        field('Was ist passiert?', bound('body', { maxlength: 5000, rows: 11, class: 'ui-input body-input' }, 'textarea')),
        section('Beteiligte', form.people.length > 0 && rows(form.people.map((person) => mLine(person.name, null, mBtn('Entfernen', () => { form.people = form.people.filter((other) => other !== person); drawMdt(); }, '', `x-${person.id}`)))),
            form.people.length < 10 && el('div', { class: 'section' }, ...personPicker((person) => { if (!form.people.some((other) => other.id === person.id)) form.people.push({ id: person.id, name: person.name }); drawMdt(); }))),
        !isMedic() && section('Beweismittel', list(form.evidence).length > 0 && rows(form.evidence.map((item) => mLine(`${item.number}, ${amountOf(item)}`, item.info, mBtn('Entfernen', () => { form.evidence = form.evidence.filter((entry) => entry !== item); drawMdt(); }, '', `xe-${item.id}`)))),
            el('div', { class: 'section' }, ...finder('evidence-picker', 'Beweisnummer oder Gegenstand suchen', 'mdt:evidence', (item) => mItem(`he-${item.id}`, `${item.number}, ${amountOf(item)}`, item.info || (item.stored ? 'In der Asservatenkammer' : 'Entnommen'), false, () => { if (!form.evidence.some((entry) => entry.id === item.id)) form.evidence.push(item); drawMdt(); }), 'Kein Beweismittel gefunden.'))),
        ...mNotices(),
        el('div', { class: 'pair' }, mBtn('Abbrechen', () => { delete drafts.report; mdt.form = mdt.error = null; drawMdt(); }, '', 'cancel'),
            mBtn('Bericht speichern', async () => {
                const saved = await act('mdt:report:save', { id: form.id, title: form.title, body: form.body, people: form.people.map((person) => person.id), evidence: list(form.evidence).map((item) => item.id) });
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
function editTicket(person, offence) {
    mdt.form = (!person && drafts.ticket) || { kind: 'ticket', person: person ? { id: person.id, name: person.name } : null, chosen: [], own: false, find: '', reason: '', amount: '', days: 3, note: '' };
    if (offence && !mdt.form.own && !mdt.form.chosen.includes(offence)) pickOffences([...mdt.form.chosen, offence]);
    mdt.error = mdt.done = mdt.sure = null;
    drawMdt(true);
}
const pickOffences = (chosen) => Object.assign(mdt.form, { chosen, find: '', reason: joined(chosen), amount: sumOf(chosen, 'fine', mdtData.maxFine || 25000) || '' });
const other = () => w('Anderer Grund', 'Andere Behandlung');
function ticketForm() {
    const form = mdt.form, set = (values) => { Object.assign(form, values); mdt.error = null; drawMdt(); };
    const digits = (key, max) => bound(key, { inputmode: 'numeric', maxlength: max, oninput: (event) => { event.target.value = event.target.value.replace(/\D/g, ''); form[key] = event.target.value; } });
    const hits = list(mdtData.offences).filter((offence) => !form.chosen.includes(offence) && matches(offence, form.find));
    const ready = form.own || form.chosen.length > 0;
    return [
        section('Für wen?', form.person ? rows([mLine(form.person.name, null, mBtn('Ändern', () => set({ person: null }), '', 'person'))]) : el('div', { class: 'section' }, ...personPicker((person) => set({ person: { id: person.id, name: person.name } })))),
        section(w('Grund', 'Behandlung'),
            form.own ? bound('reason', { maxlength: 70, 'aria-label': other(), placeholder: other() }) : form.chosen.length > 0 && rows(form.chosen.map((offence) => mLine(offence.label, [offence.law, UI.money(offence.fine), offence.minutes > 0 && `${offence.minutes} Min. Haft`].filter(Boolean).join(', '), mBtn('Entfernen', () => { pickOffences(form.chosen.filter((entry) => entry !== offence)); set({}); }, '', `xo-${offence.label}`)))),
            !form.own && el('input', { class: 'ui-input', 'data-id': 'offence-find', placeholder: w('Delikt oder Paragraf suchen', 'Behandlung suchen'), 'aria-label': w('Delikt suchen', 'Behandlung suchen'), value: form.find, oninput: (event) => set({ find: event.target.value }) }),
            !form.own && el('div', { class: 'pair law-list', 'data-scroll': 'laws' }, hits.length ? hits.map((offence) => mItem(`o-${offence.label}`, offence.label, [offence.law, UI.money(offence.fine)].filter(Boolean).join(', '), false, () => { pickOffences([...form.chosen, offence]); set({}); })) : empty('Nichts gefunden.')),
            !form.chosen.length && mBtn(form.own ? 'Aus der Liste wählen' : other(), () => set({ own: !form.own, reason: '', amount: '' }), '', 'own')),
        ready && el('div', { class: 'pair' }, field('Betrag in $', digits('amount', 5)), field(`Zahlen innerhalb von Tagen (1 bis ${mdtData.maxDays || 14})`, digits('days', 2))),
        ready && field('Bemerkung (freiwillig)', bound('note', { maxlength: 250, rows: 3, class: 'ui-input body-input' }, 'textarea')),
        ...mNotices(),
        el('div', { class: 'pair' }, mBtn('Abbrechen', () => { delete drafts.ticket; mdt.form = mdt.error = null; drawMdt(); }, '', 'cancel'),
            ready && mBtn(w('Strafzettel drucken', 'Rechnung drucken'), async () => {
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
    el('p', { class: 'ui-muted' }, `Alle Polizisten sehen dann: ${mdt.form.name} wird gesucht.`),
    field('Grund', bound('reason', { maxlength: 70 })), ...mNotices(),
    el('div', { class: 'pair' }, mBtn('Abbrechen', () => { mdt.form = mdt.error = null; drawMdt(); }, '', 'cancel'),
        mBtn('Zur Fahndung ausschreiben', async () => { const { id, reason, vehicle } = mdt.form; if (await act(vehicle ? 'mdt:vehicle:wanted' : 'mdt:wanted:set', id, reason) !== null) { mdt.form = null; (vehicle ? openVehicle : openPerson)(id); } }, 'ui-btn--confirm', 'save')),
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
    const area = el('div', { class: 'map', id: 'map' }, world, el('div', { class: 'map-marks' }), el('div', { class: 'ui-panel map-sign', hidden: true, onpointerdown: (event) => event.stopPropagation(), onwheel: (event) => event.stopPropagation() }), el('div', { class: 'ui-panel map-info', onpointerdown: (event) => event.stopPropagation(), onwheel: (event) => event.stopPropagation() }));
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
        const style = group.units.some((unit) => unit.panic || unit.down) ? 'mark--down' : first.me ? 'mark--me' : '';
        return mark(style, group.x, group.y, el('i', {}, group.units.length > 1 ? group.units.length : first.me ? '' : initials(first.name)), el('span', {}, name));
    });
    marks.replaceChildren(...TOWNS.map(([name, x, y]) => mark('mark--town', ...place(x, y), name)), ...pins,
        ...signMarks(mark, place),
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
        ...units.map((unit) => el('button', { class: 'unit', type: 'button', onclick: () => centre(unit.x, unit.y) }, el('i', { class: unit.down ? 'unit--down' : unit.me ? 'unit--me' : '' }), text(unit.me ? `${unit.name} (Du)` : unit.name, unitState(unit)))));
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
const FORMS = { report: ['Einsatzbericht', reportForm], ticket: [() => w('Strafzettel', 'Rechnung'), ticketForm], note: ['Eintrag', noteForm], remark: ['Notiz', remarkForm], wanted: ['Fahndung', wantedForm] };
function detailPane(area) {
    const nodes = mdt.form ? [el('h2', { class: 'mdt-title' }, [FORMS[mdt.form.kind][0]].map((title) => (typeof title === 'function' ? title() : title))[0]), ...FORMS[mdt.form.kind][1]()]
        : mdt.view ? [el('h2', { class: 'mdt-title' }, mdt.view.name || mdt.view.title || mdt.view.plate || mdt.view.label), ...area.detail(mdt.view)] : [...mNotices(), empty('Wähle links einen Eintrag aus.')];
    return el('div', { class: 'mdt-detail mdt-scroll', 'data-scroll': 'detail' }, nodes.filter(Boolean));
}

function drawMdt(top) {
    if (!mdt.open) return;
    const node = $('mdt'), area = areas()[mdt.tab];
    if (mdt.tab === 'map' && $('map') && node.contains($('map'))) return placeMap();
    const scrolls = {};
    for (const pane of node.querySelectorAll('[data-scroll]')) scrolls[pane.dataset.scroll] = pane.scrollTop;
    const focused = document.activeElement?.dataset?.id, caret = document.activeElement?.selectionStart;
    const content = mdt.tab === 'map' ? [mapArea()] : mdt.tab === 'home' ? [homePane()] : [listPane(area), detailPane(area)];
    node.replaceChildren(sidebar(), el('div', { class: 'mdt-page' }, topbar(area), el('div', { class: 'mdt-main' }, ...content)));
    node.hidden = false;
    for (const pane of node.querySelectorAll('[data-scroll]')) if (pane.dataset.scroll !== 'detail' || !top) pane.scrollTop = scrolls[pane.dataset.scroll] || 0;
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
    homeData = null;
    openTab(data.tab || 'home');
});
function closeMdt() {
    keepDraft();
    mdt.form = null;
    mdt.open = false;
    clearInterval(mapTimer);
    $('mdt').hidden = true;
}
document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && mdt.open) close(); });
