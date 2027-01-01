const $ = (id) => document.getElementById(id);
const { el } = UI;

const MESSAGES = {
    busy: 'Einen Moment noch.', timeout: 'Der Server antwortet nicht. Versuche es gleich noch einmal.', too_far: 'Du bist zu weit weg.', off_duty: 'Dafür musst du im Dienst sein.',
    not_now: 'Das geht gerade nicht.', rank_locked: 'Dafür ist dein Rang noch zu niedrig.', have_enough: 'Davon hast du schon genug dabei.', restock: 'Das hast du gerade erst bekommen. Warte ein paar Minuten.',
    no_space: 'Du hast keinen Platz dafür.', too_heavy: 'Das wird dir zu schwer.', too_big_pockets: 'Dafür brauchst du einen Rucksack oder eine Dufflebag.', too_long: 'Dafür brauchst du eine Dufflebag.',
    no_bag_in_bag: 'Du trägst schon so etwas.', one_handgun: 'In die Hosentaschen passt nur eine Handfeuerwaffe. Hol dir zuerst einen Waffengurt.', hands_full: 'Du trägst schon etwas in den Händen.',
    has_vehicle: 'Du hast schon einen Dienstwagen draußen. Stell ihn zuerst ab.', blocked: 'Der Parkplatz ist gerade voll. Versuche es gleich noch einmal.', spawn_failed: 'Der Dienstwagen konnte nicht bereitgestellt werden.',
    nobody_near: 'Die Person ist nicht mehr neben dir.', no_handcuffs: 'Du hast keine Handschellen dabei. Die gibt es am Spind.', not_cuffed: 'Die Person trägt keine Handschellen.', in_vehicle: 'Das geht nur zu Fuß.',
    person_down: 'Die Person ist bewusstlos.', item_gone: 'Das hat die Person nicht mehr.', has_license: 'Die Person hat schon einen Waffenschein dabei.', invalid_amount: 'Gib einen gültigen Betrag ein.',
    invalid_reason: 'Gib einen Grund an, 3 bis 75 Zeichen.', invalid_minutes: 'Gib eine gültige Haftzeit ein.', not_at_station: 'Bring die Person zuerst zur Wache.', already_jailed: 'Die Person sitzt schon in Haft.',
    not_jailed: 'Die Person sitzt nicht in Haft.', no_vehicle: 'Hier steht kein Fahrzeug mehr.', not_registered: 'Dieses Fahrzeug ist nicht gemeldet.', occupied: 'Im Fahrzeug sitzt noch jemand.',
    is_service: 'Dienst- und Firmenfahrzeuge kannst du nicht beschlagnahmen.', search_short: 'Gib mindestens 3 Buchstaben ein.', nobody_found: 'Diese Person gibt es nicht.',
    call_taken: 'Den Einsatz hat schon jemand übernommen.', call_gone: 'Diesen Notruf gibt es nicht mehr.',
};
const REASON = '__eigener Grund';

let kind = null;  // 'locker' oder 'tools'
let data = null;
let tab = null;
let error = null;
let done = null;
let waiting = false;
let confirming = null;
let near = { person: false, vehicle: false };
let view = null;  // Inhalt des Reiters
let sub = null;   // Unterseite: 'penalty', 'search', 'record'
let extra = null; // Daten der Unterseite
let uniform = false;
let form = {};

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const button = (label, onclick, style = '', props = {}) => el('button', { class: `ui-btn ${style}`, type: 'button', onclick, ...props, disabled: waiting || props.disabled }, label);
const facts = (rows) => el('dl', { class: 'ui-facts' }, rows.map(([key, value]) => el('div', {}, el('dt', {}, key), el('dd', {}, value))));
const section = (title, ...nodes) => el('div', { class: 'section' }, el('h2', { class: 'ui-group' }, title), ...nodes);
const text = (title, subtitle) => el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, title), subtitle && el('span', { class: 'ui-item__sub' }, subtitle));
const rows = (nodes) => el('div', { class: 'rows' }, nodes);
const empty = (message) => el('p', { class: 'ui-muted' }, message);
const notices = () => [
    error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, MESSAGES[error] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.'),
    done && el('p', { class: 'ui-notice', role: 'status' }, done),
];

async function ask(name, a, b) {
    waiting = true;
    error = done = confirming = null;
    render();
    const result = await UI.post('ask', { name, a, b });
    waiting = false;
    if (!result.ok) error = result.error || 'internal_error';
    return result.ok ? result.data ?? true : null;
}

function confirmed(key, label, question, run, props = {}) {
    if (confirming !== key) return button(label, () => { confirming = key; error = done = null; render(); }, 'ui-btn--danger', { 'data-id': key, ...props });
    return button(question, run, 'ui-btn--danger', { 'data-id': key, ...props });
}

const input = (key, label, props = {}) => el('input', {
    class: 'ui-input', 'data-id': key, 'aria-label': label, placeholder: label, value: form[key] ?? '',
    oninput: (event) => { if (props.inputmode === 'numeric') event.target.value = event.target.value.replace(/\D/g, ''); form[key] = event.target.value; }, ...props,
});

// Spind ------------------------------------------------------------------------------------------------

async function lockerAct(name, value) {
    if (waiting) return;
    const ok = await ask(name, value);
    const failed = error;
    const fresh = await UI.post('ask', { name: 'locker' });
    if (fresh.ok) data = fresh.data;
    uniform = (await UI.post('uniformState')).data?.on === true;
    if (ok === null) error = failed;
    render();
}

async function takeVehicle(model) {
    if (waiting) return;
    waiting = true; error = null; render();
    const result = await UI.post('vehicle', { model });
    waiting = false;
    if (!result.ok) { error = result.error; render(); }
}

function lockerBody() {
    if (tab === 'duty') {
        return [
            facts([['Rang', data.gradeLabel], ['Gehalt', `${UI.money(data.wage)} pro Stunde`], ['Dienst', data.duty ? 'Du bist im Dienst' : 'Nicht im Dienst']]),
            ...notices(),
            data.duty ? button('Dienst beenden', () => lockerAct('duty', false), '', { 'data-id': 'duty' }) : button('Dienst beginnen', () => lockerAct('duty', true), 'ui-btn--confirm', { 'data-id': 'duty' }),
            data.duty && button(uniform ? 'Uniform ausziehen' : 'Uniform anziehen', async () => { uniform = (await UI.post('uniform')).data?.on === true; render(); }, '', { 'data-id': 'uniform' }),
            data.duty && data.store && button(`${data.store} öffnen`, () => UI.post('ask', { name: 'store' }), '', { 'data-id': 'store' }),
            el('p', { class: 'ui-muted note' }, data.duty ? 'Geliehene Ausrüstung geht bei Dienstende von selbst zurück. Im Dienst öffnet F5 das Einsatzmenü.' : 'Ausrüstung und Dienstwagen gibt es im Dienst.'),
        ];
    }
    if (!data.duty) return [empty('Beginne zuerst deinen Dienst.')];
    if (tab === 'equip') {
        return [...notices(), rows(list(data.equipment).map((entry) => {
            const locked = entry.rank > data.grade;
            return el('div', { class: 'row' }, ItemIcons.get(entry.item),
                text(entry.count > 1 ? `${entry.count} × ${entry.label}` : entry.label, locked ? `Ab Rang ${entry.rank}` : entry.loan ? 'Geliehen' : 'Zum Verbrauchen'),
                button(entry.full ? 'Dabei' : 'Nehmen', () => lockerAct('equip', entry.item), '', { 'data-id': `e-${entry.item}`, disabled: locked || entry.full }));
        }))];
    }
    return [...notices(), data.hasVehicle && el('p', { class: 'ui-notice' }, 'Dein Dienstwagen ist draußen. Zum Abstellen fahr ihn auf den Parkplatz und drück E.'),
        rows(list(data.vehicles).map((entry) => el('div', { class: 'row' }, text(entry.label, entry.rank > data.grade ? `Ab Rang ${entry.rank}` : 'Alle Kollegen im Dienst können ihn fahren'),
            button('Bereitstellen', () => takeVehicle(entry.model), '', { 'data-id': `v-${entry.model}`, disabled: entry.rank > data.grade || data.hasVehicle }))))];
}

// Einsatzmenü ------------------------------------------------------------------------------------------

async function load() {
    view = sub = extra = null;
    const at = tab;
    near = (await UI.post('nearest')).data || near;
    let result = null;
    if (at === 'person' && near.person) result = await ask('person', near.person);
    if (at === 'vehicle' && near.vehicle) result = await ask('vehicle:check', near.vehicle);
    if (at === 'calls') {
        result = await ask('calls');
        for (const call of list(result)) call.street = (await UI.post('street', call)).data?.name || '';
    }
    if (tab !== at || kind !== 'tools') return;
    if (error === 'nobody_near' || error === 'no_vehicle') error = null;
    view = result;
    render();
}

async function personAct(name, value, message) {
    if (waiting) return null;
    const result = await ask(name, view.id, value);
    if (result !== null) {
        const fresh = await UI.post('ask', { name: 'person', a: view.id });
        if (fresh.ok) view = fresh.data;
        done = typeof message === 'function' ? message(result) : message;
    }
    render();
    return result;
}

const leave = (name, value) => { if (!waiting) UI.post('ask', { name, a: view.id, b: value }); }; // schließt das Fenster
const back = () => button('Zurück', () => { sub = extra = null; error = done = confirming = null; render(); }, '', { 'data-id': 'back' });

function recordNodes(record) {
    return [
        facts([['Name', record.name], ['Geboren', UI.date(record.birthdate)], ['Waffenschein dabei', record.license ? 'Ja' : 'Nein'], ['Offene Bußgelder', UI.money(record.open)]]),
        section('Einträge', list(record.entries).length ? rows(list(record.entries).map((entry) => el('div', { class: 'row' }, text(entry.reason, entry.day),
            el('span', { class: `amount ${entry.kind === 'fine' && !entry.paid ? 'amount--open' : ''}` }, entry.kind === 'jail' ? `${entry.amount} Min. Haft` : `${UI.money(entry.amount)}${entry.paid ? '' : ' offen'}`)))) : empty('Keine Einträge.')),
    ];
}

function penaltyNodes() {
    const offences = list(data.offences);
    const pick = (label, fine, minutes) => { form = { ...form, offence: label, reason: label === REASON ? '' : label, amount: fine || '', minutes: minutes || '' }; error = null; render(); };
    const finish = async (name, value, message) => { if (await personAct(name, value, message) !== null) { sub = null; form = {}; render(); } };
    return [
        section('Grund', el('div', { class: 'ui-list' }, [...offences.map((o) => [o.label, `${UI.money(o.fine)}${o.minutes ? `, ${o.minutes} Min. Haft` : ''}`, o.fine, o.minutes]), [REASON, 'Betrag und Zeit selbst festlegen', 0, 0]]
            .filter(([label]) => !form.offence || form.offence === label)
            .map(([label, info, fine, minutes]) => el('button', { class: 'ui-item', type: 'button', 'data-id': `o-${label}`, 'aria-pressed': String(form.offence === label), onclick: () => (form.offence ? pick(null, 0, 0) : pick(label, fine, minutes)) },
                text(label === REASON ? 'Anderer Grund' : label, form.offence ? 'Klicken, um etwas anderes zu wählen' : info))))),
        form.offence === REASON && input('reason', 'Grund', { maxlength: 60 }),
        form.offence && el('div', { class: 'pair' }, el('label', { class: 'ui-field' }, el('span', { class: 'ui-label' }, 'Bußgeld in $'), input('amount', 'Betrag', { inputmode: 'numeric', maxlength: 6 })),
            el('label', { class: 'ui-field' }, el('span', { class: 'ui-label' }, 'Haft in Minuten'), input('minutes', 'Minuten', { inputmode: 'numeric', maxlength: 2 }))),
        ...notices(),
        form.offence && el('div', { class: 'pair' },
            button('Bußgeld ausstellen', () => finish('fine', { amount: Number(form.amount), reason: form.reason }, (r) => (r.paid ? 'Bußgeld ausgestellt und bezahlt.' : 'Bußgeld ausgestellt. Das Konto reicht nicht, es bleibt offen.')), 'ui-btn--confirm', { 'data-id': 'fine' }),
            button('Einsperren', () => finish('jail', { minutes: Number(form.minutes), reason: form.reason }, 'Die Person sitzt jetzt in Haft.'), 'ui-btn--danger', { 'data-id': 'jail', disabled: !view.cuffed || !view.atStation || view.jailed })),
        form.offence && !view.jailed && (!view.cuffed || !view.atStation) && el('p', { class: 'ui-muted note' }, 'Einsperren geht nur an der Wache und mit Handschellen.'),
        back(),
    ];
}

function searchNodes() {
    const items = list(extra.items);
    return [facts([['Bargeld im Portemonnaie', UI.money(extra.cash)]]), ...notices(),
        items.length ? rows(items.map((item) => el('div', { class: 'row' }, ItemIcons.get(item.name),
            text(item.count > 1 ? `${item.count} × ${item.label}` : item.label, item.serial || item.owner),
            button('Abnehmen', async () => {
                if (await personAct('take', item.id, `${item.label} abgenommen.`) !== null) { extra.items = items.filter((other) => other !== item); render(); }
            }, '', { 'data-id': `t-${item.id}` })))) : empty('Die Person hat nichts weiter dabei.'), back()];
}

function policePerson() {
    if (sub === 'penalty') return penaltyNodes();
    if (sub === 'search') return searchNodes();
    if (sub === 'record') return [...recordNodes(extra), back()];
    const open = (name, target) => async () => { const result = await personAct(name); if (result !== null) { sub = target; extra = result; render(); } };
    const cuffed = view.cuffed;
    return [
        facts([['Zustand', view.down ? 'Bewusstlos' : cuffed ? 'In Handschellen' : 'Nicht gefesselt'], view.jailed && ['In Haft', `noch ${view.jailed} Min.`]].filter(Boolean)),
        ...notices(),
        el('div', { class: 'pair' },
            button(cuffed ? 'Handschellen abnehmen' : 'Handschellen anlegen', () => personAct('cuff'), 'ui-btn--primary', { 'data-id': 'cuff', disabled: !cuffed && (view.inVehicle || view.down) }),
            button('Strafe', () => { sub = 'penalty'; form = {}; error = done = null; render(); }, '', { 'data-id': 'penalty' }),
            button(view.escorted ? 'Loslassen' : 'Abführen', () => leave('escort'), '', { 'data-id': 'escort', disabled: !cuffed || view.inVehicle || view.down }),
            button(view.inVehicle ? 'Aus dem Fahrzeug holen' : 'Ins Fahrzeug setzen', () => leave('seat', near.vehicle), '', { 'data-id': 'seat', disabled: !cuffed || (!view.inVehicle && !near.vehicle) }),
            button('Durchsuchen', open('search', 'search'), '', { 'data-id': 'search', disabled: !cuffed }),
            button('Personalien prüfen', open('identify', 'record'), '', { 'data-id': 'identify', disabled: !cuffed }),
            view.license && button('Waffenschein ausstellen', () => personAct('license', null, 'Waffenschein ausgestellt.'), '', { 'data-id': 'license' }),
            view.jailed && confirmed('free', 'Aus der Haft entlassen', 'Wirklich entlassen', () => personAct('free', null, 'Die Person ist frei.'))),
        !cuffed && el('p', { class: 'ui-muted note' }, 'Abführen, Durchsuchen und Personalien gehen nur mit Handschellen. Hat die Person ihren Ausweis gezeigt, findest du sie unter „Akte“.'),
    ];
}

const medicPerson = () => [
    facts([['Zustand', view.down ? 'Bewusstlos' : view.health >= 100 ? 'Nicht verletzt' : `Verletzt, ${view.health} % Leben`]]),
    ...notices(),
    button('Wiederbeleben', () => leave('revive'), 'ui-btn--confirm', { 'data-id': 'revive', disabled: !view.down }),
    button('Verletzungen versorgen', () => leave('heal'), '', { 'data-id': 'heal', disabled: view.down || view.health >= 100 }),
    el('p', { class: 'ui-muted note' }, 'Wiederbeleben verbraucht einen Verbandskasten, Versorgen einen Verband.'),
];

function vehicleNodes() {
    const fees = list(view.fees);
    if (!fees.includes(form.fee)) form.fee = fees[0];
    const run = (name, value, message) => async () => {
        if (waiting) return;
        if (await ask(name, near.vehicle, value) === null) return render();
        if (name === 'vehicle:impound') view = null; else view.locked = false;
        done = message;
        render();
    };
    return [
        facts([['Kennzeichen', view.plate], ['Fahrzeug', view.label || 'Unbekannt'], ['Halter', view.unknown ? 'Nicht gemeldet' : view.owner], !view.unknown && ['Schloss', view.locked ? 'Abgeschlossen' : 'Offen']].filter(Boolean)),
        ...notices(),
        view.locked && button('Aufschließen', run('vehicle:unlock', null, 'Das Fahrzeug ist offen.'), '', { 'data-id': 'unlock' }),
        !view.service && section('Beschlagnahmen', !view.unknown && el('div', { class: 'ui-segment' }, fees.map((fee) => el('button', { type: 'button', 'data-id': `f-${fee}`, 'aria-pressed': String(fee === form.fee), onclick: () => { form.fee = fee; render(); } }, UI.money(fee)))),
            confirmed('impound', view.unknown ? 'Abschleppen lassen' : 'Zum Abschlepphof bringen', 'Wirklich abschleppen', run('vehicle:impound', { fee: form.fee }, 'Das Fahrzeug wurde abgeschleppt.'))),
        !view.service && !view.unknown && el('p', { class: 'ui-muted note' }, 'So viel zahlt der Halter am Abschlepphof, um es zurückzubekommen.'),
    ];
}

function recordSearch() {
    if (sub === 'record') return [...recordNodes(extra), back()];
    const search = async () => { if (waiting) return; const result = await ask('records:search', form.name); if (result !== null) view = list(result); render(); };
    return [
        el('div', { class: 'search' }, input('name', 'Vor- oder Nachname', { maxlength: 60, onkeydown: (event) => { if (event.key === 'Enter') search(); } }), button('Suchen', search, 'ui-btn--primary', { 'data-id': 'find' })),
        ...notices(),
        view && (view.length ? el('div', { class: 'ui-list' }, view.map((person) => el('button', {
            class: 'ui-item', type: 'button', 'data-id': `r-${person.id}`, onclick: async () => { if (waiting) return; const result = await ask('records:view', person.id); if (result !== null) { sub = 'record'; extra = result; } render(); },
        }, text(person.name, `Geboren ${UI.date(person.birthdate)}`)))) : empty('Niemand mit diesem Namen.')),
    ];
}

function callNodes() {
    const calls = list(view);
    if (!calls.length) return [...notices(), empty('Keine Notrufe.')];
    return [...notices(), rows(calls.map((call) => el('div', { class: 'row' },
        text(call.title, [call.text, call.street, call.minutes < 1 ? 'gerade eben' : `vor ${call.minutes} Min.`, call.takenBy && `übernommen von ${call.takenBy}`].filter(Boolean).join(', ')),
        !call.takenBy && button('Übernehmen', async () => { if (waiting) return; if (await ask('calls:take', call.id) !== null) UI.post('route', { x: call.x, y: call.y }); else render(); }, 'ui-btn--confirm', { 'data-id': `c-${call.id}` }),
        button('Route', () => UI.post('route', { x: call.x, y: call.y }), '', { 'data-id': `m-${call.id}` }))))];
}

function toolsBody() {
    if (tab === 'records') return recordSearch();
    if (waiting && !view) return [empty('Einen Moment …')];
    if (tab === 'calls') return callNodes();
    if (!view) return [...notices(), empty(tab === 'vehicle' ? 'Stell dich direkt neben ein Fahrzeug.' : 'Stell dich direkt neben die Person.'), button('Noch einmal schauen', load, '', { 'data-id': 'again' })];
    return tab === 'vehicle' ? vehicleNodes() : data.job === 'police' ? policePerson() : medicPerson();
}

// Fenster ------------------------------------------------------------------------------------------------

const TABS = {
    locker: () => [['duty', 'Dienst'], ['equip', 'Ausrüstung'], ['cars', 'Dienstwagen']],
    tools: () => (data.job === 'police' ? [['person', 'Person'], ['vehicle', 'Fahrzeug'], ['records', 'Akte'], ['calls', 'Notrufe']] : [['person', 'Person'], ['calls', 'Notrufe']]),
};

function choose(key) {
    if (waiting) return;
    tab = key;
    view = sub = extra = error = done = confirming = null;
    form = {};
    render();
    if (kind === 'tools' && key !== 'records') load();
}

function render() {
    if (!kind) return;
    const node = $('window');
    const scroll = node.querySelector('.ui-body')?.scrollTop || 0;
    const same = node.dataset.page === `${tab}${sub}`;
    const active = document.activeElement?.dataset?.id;
    const body = kind === 'locker' ? lockerBody() : toolsBody();
    node.replaceChildren(
        el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, data.label), el('p', { class: 'ui-subtitle' }, kind === 'locker' ? 'Spind' : 'Einsatzmenü')),
            el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Schließen', onclick: close }, UI.icon('close'))),
        el('div', { class: 'tabs' }, el('div', { class: 'ui-segment' }, TABS[kind]().map(([key, label]) => el('button', { type: 'button', 'data-id': `tab-${key}`, 'aria-pressed': String(key === tab), onclick: () => choose(key) }, label)))),
        el('div', { class: 'ui-body' }, body.filter(Boolean)));
    node.dataset.page = `${tab}${sub}`;
    node.hidden = false;
    if (same) node.querySelector('.ui-body').scrollTop = scroll;
    if (active) {
        const field = [...node.querySelectorAll('[data-id]')].find((entry) => entry.dataset.id === active);
        field?.focus({ preventScroll: true });
    }
}

function close() { UI.post('close'); }
async function open(name, value) {
    kind = name;
    data = value;
    waiting = false;
    if (name === 'locker') uniform = (await UI.post('uniformState')).data?.on === true;
    choose(TABS[name]()[0][0]);
}
UI.on('locker', (value) => open('locker', value));
UI.on('tools', (value) => open('tools', value));
UI.on('close', () => { kind = null; $('window').hidden = true; });
document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && kind) close(); });

// Anzeigen über dem Spiel -----------------------------------------------------------------------------------

const key = (name) => el('span', { class: 'key' }, name);
const clock = (seconds) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`;

UI.on('hint', (hint) => {
    $('hint').hidden = !hint;
    if (hint) $('hint').replaceChildren(key(hint.key), hint.text);
});
UI.on('call', (call) => {
    $('call').hidden = !call;
    if (call) $('call').replaceChildren(el('strong', {}, call.title), ...(call.text ? [el('p', {}, call.text)] : []), el('p', { class: 'ui-muted note' }, call.street), el('p', { class: 'ui-muted note' }, key(call.key), ' Auf der Karte markieren'));
});

let jailTimer = null;
UI.on('jail', (jail) => {
    clearInterval(jailTimer);
    $('jail').hidden = !jail;
    if (!jail) return;
    const end = Date.now() + jail.seconds * 1000;
    const time = el('strong');
    const tick = () => { time.textContent = clock(Math.max(0, (end - Date.now()) / 1000)); };
    $('jail').replaceChildren(el('span', { class: 'ui-muted' }, 'In Haft'), time, el('span', { class: 'ui-muted' }, jail.reason));
    tick();
    jailTimer = setInterval(tick, 500);
});

UI.on('down', (down) => {
    $('down').hidden = !down;
    if (!down) return;
    $('down').replaceChildren(...[
        el('h1', {}, 'Du bist bewusstlos'),
        el('p', { class: 'ui-muted' }, down.medics === 0 ? 'Im Moment ist kein Rettungsdienst da.' : down.called ? 'Der Rettungsdienst weiß Bescheid.' : 'Der Rettungsdienst ist im Dienst.'),
        down.medics > 0 && !down.called && el('p', {}, key('G'), ' Rettungsdienst rufen'),
        el('p', {}, ...(down.left > 0 ? [`Im Krankenhaus aufwachen in ${clock(down.left)}`] : [key('E'), ' gedrückt halten: im Krankenhaus aufwachen'])),
        down.left > 0 ? null : el('div', { class: 'bar' }, el('div', { style: `width:${down.held}%` })),
        el('p', { class: 'ui-muted note' }, 'Was du in Taschen und Rucksack hast, bleibt dann hier liegen.'),
    ].filter(Boolean));
});

UI.on('progress', ({ time, text: label }) => {
    const fill = el('div');
    $('progress').replaceChildren(el('span', {}, label), el('div', { class: 'bar' }, fill));
    $('progress').hidden = false;
    fill.animate([{ width: '0%' }, { width: '100%' }], { duration: time, fill: 'forwards' });
    setTimeout(() => { if (fill.isConnected) $('progress').hidden = true; }, time);
});

UI.post('ready');
