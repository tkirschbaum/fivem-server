const $ = (id) => document.getElementById(id);
const { el } = UI;

const MESSAGES = {
    payout_purpose: 'Wähle aus, wofür das Geld ist.',
    payout_note: 'Schreib dazu, was passiert ist. Mindestens 5 Zeichen.',
    not_highest: 'Auszahlen darf nur, wer im Dienst gerade den höchsten Rang hat.',
    insufficient_funds: 'Dafür hast du nicht genug Geld.',
    blocked: 'Am Depot ist gerade kein Platz frei. Versuche es gleich noch einmal.',
    spawn_failed: 'Das Fahrzeug konnte nicht bereitgestellt werden. Die Kaution hast du zurück.',
    not_ready: 'Die Fahrzeuge werden noch geladen. Versuche es gleich noch einmal.',
    vehicle_missing: 'Stell zuerst dein Arbeitsfahrzeug am Depot ab.',
    not_leader: 'Das kann nur die Person, die die Schicht begonnen hat.',
    group_gone: 'Diese Gruppe nimmt niemanden mehr auf.',
    group_full: 'Diese Gruppe ist schon voll.',
    on_shift: 'Beende zuerst deine Schicht.',
    not_done: 'Die Tour ist noch nicht fertig.',
    too_far: 'Du bist zu weit weg.',
    rank_locked: 'Dafür ist dein Rang noch zu niedrig.',
    offer_gone: 'Diese Fracht ist nicht mehr da. Such dir eine andere aus.',
    has_freight: 'Liefere zuerst deine Fracht ab.',
    no_right: 'Das darfst du mit deinem Rang nicht.',
    rank_too_high: 'Das geht nur bei Leuten unter deinem Rang.',
    not_employed: 'Diese Person arbeitet nicht mehr hier.',
    visitor_gone: 'Diese Person ist nicht mehr im Büro.',
    target_on_shift: 'Diese Person muss zuerst ihre laufende Schicht beenden.',
    offer_expired: 'Das Angebot ist abgelaufen.',
    invalid_amount: 'Gib einen gültigen Betrag ein.',
    busy: 'Einen Moment noch.',
    timeout: 'Der Server antwortet nicht. Versuche es gleich noch einmal.',
};

let kind = null;     // 'center', 'menu' oder 'bill'
let data = null;
let chosen = null;   // Job im Jobcenter oder Fracht
let vehicle = null;  // gewählte Zugmaschine
let account = 'bank';
let tab = 'staff';     // Chefbüro: 'staff', 'hire' oder 'funds'
let amount = '';
let payout = {};    // Auszahlung mit Begründung: purpose, note
let sent = null;       // wem gerade eine Stelle angeboten wurde
let confirming = null;
let error = null;
let waiting = false;

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const button = (label, onclick, style = '', props = {}) => el('button', { class: `ui-btn ${style}`, type: 'button', onclick, disabled: waiting, ...props }, label);
const header = (title, subtitle) => el('header', { class: 'ui-header' },
    el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, title), subtitle && el('p', { class: 'ui-subtitle' }, subtitle)),
    el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Schließen', onclick: close }, UI.icon('close')));
const facts = (rows) => el('dl', { class: 'ui-facts' }, rows.map(([key, value]) => el('div', {}, el('dt', {}, key), el('dd', {}, value))));
const footer = (...nodes) => el('footer', { class: 'ui-footer' }, ...nodes);
const errorNode = () => error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, MESSAGES[error] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.');
const hourly = (amount) => `${UI.money(amount)} pro Stunde`;

function duration(minutes) {
    if (minutes < 60) return `${minutes} Min.`;
    const hours = Math.floor(minutes / 60);
    return minutes % 60 ? `${hours} Std. ${minutes % 60} Min.` : `${hours} Std.`;
}

async function act(name, value, hide) {
    if (waiting) return;
    waiting = true;
    error = confirming = null;
    render();
    const result = await UI.post('act', { name, value, hide });
    waiting = false;
    if (!result.ok) error = result.error || 'internal_error';
    if (result.data && kind) data = result.data;
    render();
}

// Aktion mit Rückfrage: Der erste Klick zeigt, was passiert.
function confirmed(key, label, question, run) {
    if (confirming !== key) return button(label, () => { confirming = key; error = null; render(); }, 'ui-btn--danger', { 'data-id': key });
    return button(question, run, 'ui-btn--danger', { 'data-id': key });
}

const paySegment = () => el('div', { class: 'ui-segment' }, [['bank', 'Konto'], ['cash', 'Bargeld']].map(([key, label]) =>
    el('button', { type: 'button', 'data-id': key, 'aria-pressed': String(key === account), onclick: () => { if (waiting) return; account = key; error = null; render(); } }, label)));

function rankNode(entry) {
    return el('div', { class: 'rank' },
        el('div', { class: 'rank__top' }, el('span', {}, `Rang ${entry.rank} von ${entry.ranks}: ${entry.rankLabel}`), el('span', { class: 'ui-number' }, hourly(entry.wage))),
        el('div', { class: 'rank__track', role: 'progressbar', 'aria-label': 'Fortschritt zum nächsten Rang', 'aria-valuenow': entry.progress, 'aria-valuemin': 0, 'aria-valuemax': 100 }, el('div', { style: `width:${entry.progress}%` })),
        el('p', { class: 'ui-muted note' }, entry.nextLabel ? `Noch ${duration(entry.minutesLeft)} Arbeit bis ${entry.nextLabel} mit ${hourly(entry.nextWage)}.` : 'Du hast den höchsten Rang erreicht.'));
}

// Jobcenter ----------------------------------------------------------------------------------

function centerNodes() {
    const jobs = list(data.jobs);
    const current = data.current;
    if (!jobs.some((job) => job.name === chosen)) chosen = (jobs.find((job) => job.name === current.name) || jobs[0]).name;
    const job = jobs.find((entry) => entry.name === chosen);
    const mine = job.name === current.name;
    return [
        header('Jobcenter', current.name ? `Dein Beruf: ${current.label}` : 'Du hast gerade keinen Beruf.'),
        el('div', { class: 'columns' },
            el('div', { class: 'ui-list' }, jobs.map((entry) => el('button', {
                class: 'ui-item', type: 'button', 'data-id': entry.name, 'aria-pressed': String(entry.name === chosen),
                onclick: () => { if (waiting) return; chosen = entry.name; error = confirming = null; render(); },
            }, el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, entry.label),
                el('span', { class: 'ui-item__sub' }, entry.name === current.name ? 'Dein Beruf' : hourly(entry.wage)))))),
            el('div', { class: 'details' }, [
                el('p', {}, job.description),
                rankNode(job),
                facts([['Höchster Lohn', hourly(job.best)], ['Arbeiten', job.group ? 'Allein oder bis zu viert' : 'Allein'], ['Depot', job.depotLabel]]),
                current.kind === 'hired' && el('p', { class: 'ui-notice' }, `Du bist bei ${current.label} angestellt. Nimmst du hier einen Job an, kündigst du dort.`),
                errorNode(),
                button('Depot auf der Karte markieren', () => UI.post('mark', job.depot), '', { 'data-id': 'mark' }),
            ].filter(Boolean))),
        footer(mine
            ? confirmed('quit', 'Kündigen', 'Wirklich kündigen? Dein Rang bleibt erhalten.', () => act('quit'))
            : button('Job annehmen', () => act('take', job.name), 'ui-btn--confirm ui-btn--grow', { 'data-id': 'take' })),
    ];
}

// Schicht ----------------------------------------------------------------------------------------

function vehicleNode(entry) {
    const locked = entry.rank > data.rank;
    return el('button', {
        class: 'ui-item', type: 'button', 'data-id': entry.model, disabled: locked, 'aria-pressed': String(entry.model === vehicle),
        onclick: () => { if (waiting) return; vehicle = entry.model; error = null; render(); },
    }, el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, entry.label), el('span', { class: 'ui-item__sub' }, locked ? `Ab Rang ${entry.rank}` : entry.text)));
}

function startNodes() {
    const groups = list(data.groups);
    const vehicles = list(data.vehicles);
    if (vehicles.length && !vehicles.some((entry) => entry.model === vehicle && entry.rank <= data.rank)) vehicle = vehicles.filter((entry) => entry.rank <= data.rank).pop().model;
    return [
        header(data.depotLabel, data.label),
        el('div', { class: 'ui-body' }, [
            rankNode(data),
            groups.length > 0 && el('section', { class: 'section' }, el('h2', { class: 'ui-group' }, 'Bei Kollegen mitarbeiten'),
                groups.map((group) => el('div', { class: 'person' }, el('span', {}, `${group.name}, ${group.count} von ${group.max}`),
                    button('Mitarbeiten', () => act('join', group.id, true), 'ui-btn--primary', { 'data-id': `join-${group.id}` })))),
            vehicles.length > 0 && el('section', { class: 'section' }, el('h2', { class: 'ui-group' }, 'Zugmaschine'), el('div', { class: 'ui-list' }, vehicles.map(vehicleNode))),
            el('section', { class: 'section' }, el('h2', { class: 'ui-group' }, `Kaution fürs Fahrzeug: ${UI.money(data.deposit)}`), paySegment(),
                el('p', { class: 'ui-muted note' }, 'Du bekommst sie zurück, wenn du das Fahrzeug wieder herbringst.')),
            errorNode(),
        ].filter(Boolean)),
        footer(button(waiting ? 'Einen Moment' : 'Schicht beginnen', () => act('begin', vehicles.length ? { account, vehicle } : account, true), 'ui-btn--confirm ui-btn--grow', { 'data-id': 'begin' })),
    ];
}

function shiftNodes() {
    const { shift } = data;
    const members = list(shift.members);
    const { work } = shift;
    const returning = work.phase === 'return';
    const rows = [['Verdient in dieser Schicht', UI.money(shift.earned)], ['Kennzeichen', shift.plate]];
    if (work.total) rows.unshift(['Tour', returning ? 'Fertig, zurück zum Depot' : `Halt ${work.index} von ${work.total}`]);

    if (shift.job === 'truck') return truckNodes(shift);

    const actions = [];
    if (returning && data.atDepot) actions.push(button('Neue Tour', () => act('tour', null, true), 'ui-btn--confirm ui-btn--grow', { 'data-id': 'tour' }));
    if (shift.leader && work.total && !returning) {
        actions.push(confirmed('skip', 'Halt überspringen', 'Ohne Lohn überspringen', () => act('skip', null, true)));
    }
    if (!shift.leader) actions.push(confirmed('leave', 'Gruppe verlassen', 'Wirklich verlassen', () => act('leave')));
    else if (data.atDepot) actions.push(button('Schicht beenden', () => act('close', false, true), returning ? '' : 'ui-btn--grow', { 'data-id': 'close' }));
    else actions.push(confirmed('abort', 'Schicht abbrechen', `Abbrechen, ${UI.money(data.deposit)} Kaution sind weg`, () => act('close', true, true)));

    return [
        header(data.label, 'Laufende Schicht'),
        el('div', { class: 'ui-body' }, [
            facts(rows),
            rankNode(data),
            data.group && el('section', { class: 'section' }, el('h2', { class: 'ui-group' }, 'Gruppe'),
                members.length > 1 && members.map((person) => el('div', { class: 'person' }, el('span', {}, person.name, person.leader && el('span', { class: 'ui-muted' }, ' leitet die Schicht')),
                    shift.leader && !person.leader && button('Entfernen', () => act('kick', person.id), '', { 'data-id': `kick-${person.id}` }))),
                shift.leader && el('div', { class: 'ui-segment' }, [[false, 'Niemand kann dazukommen'], [true, 'Kollegen dürfen mitarbeiten']].map(([value, label]) =>
                    el('button', { type: 'button', 'data-id': `open-${value}`, 'aria-pressed': String(value === shift.open), onclick: () => { if (value !== shift.open) act('open', value); } }, label))),
                shift.leader && el('p', { class: 'ui-muted note' }, 'Kollegen steigen am Depot ein, höchstens vier zusammen.')),
            !returning && work.total && data.atDepot && el('p', { class: 'ui-muted note' }, 'Die Tour ist noch offen. Beendest du die Schicht jetzt, wird nur bezahlt, was schon erledigt ist.'),
            errorNode(),
        ].filter(Boolean)),
        footer(...actions),
    ];
}

// Trucker: Frachtbörse und laufende Fracht -------------------------------------------------------------

const km = (value) => `${value.toLocaleString('de-DE', { minimumFractionDigits: 1 })} km`;

function demands(offer) {
    return [
        offer.express && `Eilfracht: Ab dem Ankuppeln hast du etwa ${offer.due} Minuten. Zu spät gibt es ${offer.late} % weniger.`,
        offer.fragile && 'Empfindlich: Jeder Rempler drückt den Lohn.',
        offer.limit && `Höchstens ${offer.limit} km/h, sonst leidet die Ladung.`,
        offer.heavy && 'Schwer: Die Zugmaschine zieht langsamer an, am Berg merkst du es deutlich.',
        offer.supply === 'shops' && 'Versorgt die Läden am Ziel. Dort ist danach eine Stunde lang alles günstiger.',
        offer.supply === 'stations' && 'Versorgt die Tankstellen am Ziel. Dort ist danach eine Stunde lang der Sprit günstiger.',
    ].filter(Boolean);
}

function endButton(shift) {
    return data.atDepot ? button('Schicht beenden', () => act('close', false, true), '', { 'data-id': 'close' })
        : confirmed('abort', 'Schicht abbrechen', `Abbrechen, ${UI.money(data.deposit)} Kaution sind weg`, () => act('close', true, true));
}

function truckNodes(shift) {
    const { work } = shift;
    if (work.phase !== 'free') {
        return [
            header(work.good, `${work.type}, laufende Fracht`),
            el('div', { class: 'ui-body' }, [
                facts([['Von', work.from], ['Nach', work.to], ['Zustand der Ladung', `${work.condition} %`], ['Verdient in dieser Schicht', UI.money(shift.earned)]]),
                work.phase === 'couple' && el('section', { class: 'section' }, el('h2', { class: 'ui-group' }, 'Kommst du nicht an den Auflieger heran?'),
                    button('Auflieger umsetzen', () => act('truck:relocate', null, true), '', { 'data-id': 'relocate' }),
                    el('p', { class: 'ui-muted note' }, 'Er steht gleich darauf an einem anderen Platz in der Nähe. Das kostet nichts.')),
                rankNode(data),
                errorNode(),
            ].filter(Boolean)),
            footer(endButton(shift), confirmed('drop', 'Fracht zurückgeben', 'Ohne Lohn zurückgeben', () => act('truck:drop', null, true))),
        ];
    }
    const offers = list(data.board?.offers);
    const locked = list(data.board?.locked);
    if (!offers.some((entry) => entry.id === chosen)) chosen = offers[0]?.id ?? null;
    const offer = offers.find((entry) => entry.id === chosen);
    return [
        header('Frachtbörse', `Rang ${data.rank}: ${data.rankLabel}, in dieser Schicht ${UI.money(shift.earned)} verdient`),
        el('div', { class: 'columns columns--board' },
            el('div', { class: 'ui-list' }, offers.map((entry) => el('button', {
                class: 'ui-item', type: 'button', 'data-id': `offer-${entry.id}`, 'aria-pressed': String(entry.id === chosen),
                onclick: () => { if (waiting) return; chosen = entry.id; error = confirming = null; render(); },
            }, el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, entry.good), el('span', { class: 'ui-item__sub' }, entry.to)),
            el('span', { class: 'ui-number offer__pay' }, UI.money(entry.pay)))),
            locked.length > 0 && el('p', { class: 'ui-muted note locked' }, `Mit höherem Rang: ${locked.map((entry) => `${entry.label} (Rang ${entry.rank})`).join(', ')}.`)),
            el('div', { class: 'details' }, offer ? [
                el('div', {}, el('h2', { class: 'ui-title' }, offer.good), el('p', { class: 'ui-subtitle' }, offer.type)),
                errorNode(),
                facts([['Abholen', offer.from], ['Abliefern', offer.to], ['Anfahrt', km(offer.approach)], ['Strecke', km(offer.km)], ['Dauer', `etwa ${offer.minutes} Min.`], ['Lohn', UI.money(offer.pay)]]),
                demands(offer).length > 0 && el('ul', { class: 'demands' }, demands(offer).map((text) => el('li', {}, text))),
                el('p', { class: 'ui-muted note' }, `Davon sind ${offer.bonus} % der Bonus fürs saubere Abstellen an der Rampe.`),
            ].filter(Boolean) : el('p', { class: 'ui-muted' }, 'Gerade gibt es keine Fracht. Schau gleich noch einmal vorbei.'))),
        footer(endButton(shift), offer && button('Fracht annehmen', () => act('truck:accept', offer.id, true), 'ui-btn--confirm ui-btn--grow', { 'data-id': 'accept' })),
    ];
}

// Taxi bezahlen -----------------------------------------------------------------------------------------

async function pay() {
    if (waiting) return;
    waiting = true;
    error = null;
    render();
    const result = await UI.post('pay', { account });
    waiting = false;
    if (!result.ok) error = result.error || 'internal_error';
    render();
}

function billNodes() {
    return [
        header('Taxifahrt bezahlen', `${data.driver}, ${data.km.toLocaleString('de-DE')} km`),
        el('div', { class: 'ui-body' }, [el('p', { class: 'amount' }, UI.money(data.amount)), paySegment(), errorNode()].filter(Boolean)),
        footer(button('Nicht bezahlen', close, '', { 'data-id': 'refuse' }), button(waiting ? 'Einen Moment' : 'Bezahlen', pay, 'ui-btn--confirm ui-btn--grow', { 'data-id': 'pay' })),
    ];
}

// Chefbüro ------------------------------------------------------------------------------------------------

const tabs = (entries) => el('div', { class: 'ui-segment' }, entries.map(([key, label]) =>
    el('button', { type: 'button', 'data-id': `tab-${key}`, 'aria-pressed': String(key === tab), onclick: () => { if (waiting) return; tab = key; error = confirming = null; render(); } }, label)));

function staffNodes() {
    const people = list(data.employees);
    if (!people.some((person) => person.characterId === chosen)) chosen = people[0]?.characterId;
    const person = people.find((entry) => entry.characterId === chosen);
    const top = data.grades.length;
    const below = person && data.hire && person.characterId !== data.own && person.grade < data.ownGrade;
    return el('div', { class: 'columns' },
        el('div', { class: 'ui-list' }, people.map((entry) => el('button', {
            class: 'ui-item', type: 'button', 'data-id': `p${entry.characterId}`, 'aria-pressed': String(entry.characterId === chosen),
            onclick: () => { if (waiting) return; chosen = entry.characterId; error = confirming = null; render(); },
        }, el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, entry.name),
            el('span', { class: 'ui-item__sub' }, `${data.grades[entry.grade - 1].label}, ${entry.duty ? 'im Dienst' : entry.source ? 'nicht im Dienst' : 'nicht da'}`))))),
        el('div', { class: 'details' }, [
            facts([['Rang', data.grades[person.grade - 1].label], ['Gehalt', hourly(data.grades[person.grade - 1].wage)]]),
            below && el('div', { class: 'section' }, el('h2', { class: 'ui-group' }, 'Rang ändern'),
                data.grades.map((grade, index) => ({ grade, rank: index + 1 }))
                    .filter(({ rank }) => rank < data.ownGrade || (rank === top && data.ownGrade === top))
                    .map(({ grade, rank }) => button(grade.label, () => act('boss:grade', { id: chosen, grade: rank }), rank === person.grade ? 'ui-btn--primary' : '', { 'data-id': `g${rank}`, disabled: waiting || rank === person.grade }))),
            !below && data.hire && el('p', { class: 'ui-muted note' }, person.characterId === data.own ? 'Das bist du.' : 'Ändern kannst du nur Leute unter deinem Rang.'),
            errorNode(),
            below && confirmed('fire', 'Entlassen', `${person.name} wirklich entlassen`, () => act('boss:fire', chosen)),
        ].filter(Boolean)));
}

function hireNodes() {
    const people = list(data.visitors);
    return el('div', { class: 'ui-body' }, [
        el('p', { class: 'ui-muted' }, people.length ? 'Die Person bekommt ein Angebot und muss zustimmen.' : 'Hier ist gerade niemand, den du einstellen kannst. Hol die Person zu dir ins Büro und öffne das Fenster noch einmal.'),
        ...people.map((person) => el('div', { class: 'person' }, el('span', {}, person.name),
            button(sent === person.id ? 'Angebot gesendet' : 'Stelle anbieten', async () => { await act('boss:hire', person.id); if (!error) { sent = person.id; render(); } }, 'ui-btn--confirm', { 'data-id': `h${person.id}`, disabled: waiting || sent === person.id }))),
        errorNode(),
    ].filter(Boolean));
}

function fundsNodes() {
    const payouts = list(data.payouts);
    const book = async (name) => { await act(name, { account, amount: Number(amount), purpose: payout.purpose, note: payout.note }); if (!error) { amount = ''; payout = {}; render(); } };
    return el('div', { class: 'ui-body' }, [
        el('p', { class: 'amount' }, UI.money(data.balance)),
        !payouts.length && paySegment(),
        el('input', { class: 'ui-input', 'data-id': 'amount', inputmode: 'numeric', maxlength: 9, placeholder: 'Betrag in $', 'aria-label': 'Betrag in Dollar', value: amount, oninput: (event) => { amount = event.target.value = event.target.value.replace(/\D/g, ''); } }),
        payouts.length > 0 && data.payOut && el('div', { class: 'section' }, el('h2', { class: 'ui-group' }, 'Auszahlen nur mit Begründung'),
            el('div', { class: 'ui-segment' }, payouts.map((name) => el('button', { type: 'button', 'data-id': `why-${name}`, 'aria-pressed': String(name === payout.purpose), onclick: () => { payout.purpose = name; error = null; render(); } }, name))),
            el('input', { class: 'ui-input', 'data-id': 'note', maxlength: 60, placeholder: 'Was ist passiert?', 'aria-label': 'Begründung', value: payout.note || '', oninput: (event) => { payout.note = event.target.value; } }),
            el('p', { class: 'ui-muted note' }, 'Du bekommst das Geld bar. Alle Kollegen im Dienst werden benachrichtigt, und es steht dauerhaft im Kassenbuch.')),
        payouts.length > 0 && !data.payOut && el('p', { class: 'ui-notice' }, MESSAGES.not_highest),
        errorNode(),
        el('div', { class: 'pair' }, button(payouts.length ? 'Vom Konto einzahlen' : 'Einzahlen', () => book('boss:deposit'), '', { 'data-id': 'deposit' }), (!payouts.length || data.payOut) && button(payouts.length ? 'Bar auszahlen' : 'Abheben', () => book('boss:withdraw'), '', { 'data-id': 'withdraw' })),
        list(data.log).length > 0 && el('div', { class: 'section' }, el('h2', { class: 'ui-group' }, 'Letzte Buchungen'),
            facts(list(data.log).map((entry) => [entry.name && entry.delta < 0 ? `${entry.reason}, ${entry.name}` : entry.reason, `${entry.delta > 0 ? '+' : '−'}${UI.money(Math.abs(entry.delta))}`]))),
    ].filter(Boolean));
}

function bossNodes() {
    const entries = [['staff', 'Mitarbeiter'], data.hire && ['hire', 'Einstellen'], data.funds && ['funds', 'Kasse']].filter(Boolean);
    if (!entries.some(([key]) => key === tab)) tab = 'staff';
    return [header('Chefbüro', data.label), el('div', { class: 'tabs' }, tabs(entries)), tab === 'staff' ? staffNodes() : tab === 'hire' ? hireNodes() : fundsNodes()];
}

async function answer() {
    if (waiting) return;
    waiting = true;
    render();
    const result = await UI.post('answer');
    waiting = false;
    if (!result.ok) { error = result.error || 'internal_error'; render(); }
}

const offerNodes = () => [
    header('Stelle annehmen?', `${data.by} möchte dich einstellen`),
    el('div', { class: 'ui-body' }, [
        facts([['Beruf', data.label], ['Rang', data.grade], ['Gehalt', `${hourly(data.wage)} im Dienst`]]),
        data.current && el('p', { class: 'ui-notice' }, `Dein jetziger Beruf endet damit: ${data.current}.`), errorNode()].filter(Boolean)),
    footer(button('Ablehnen', close, '', { 'data-id': 'refuse' }), button('Stelle annehmen', answer, 'ui-btn--confirm ui-btn--grow', { 'data-id': 'accept' })),
];

// Fenster --------------------------------------------------------------------------------------------------

function render() {
    if (!kind) return;
    const window_ = $('window');
    const scroll = window_.querySelector('.ui-body')?.scrollTop || 0;
    const scrollList = window_.querySelector('.columns .ui-list')?.scrollTop || 0;
    const focus = document.activeElement?.dataset?.id;
    window_.className = `ui-window${kind === 'center' || kind === 'boss' || data.board ? ' wide' : kind === 'bill' || kind === 'offer' ? ' bill' : ''}`;
    window_.replaceChildren(...(kind === 'center' ? centerNodes() : kind === 'bill' ? billNodes() : kind === 'boss' ? bossNodes() : kind === 'offer' ? offerNodes() : data.shift ? shiftNodes() : startNodes()));
    window_.hidden = false;
    const body = window_.querySelector('.ui-body');
    if (body) body.scrollTop = scroll;
    if (scrollList) window_.querySelector('.columns .ui-list')?.scrollTo(0, scrollList);
    if (focus) window_.querySelector(`[data-id="${focus}"]`)?.focus({ preventScroll: true });
}

function close() { if (!waiting) UI.post('close'); }

function open(name) {
    return (value) => {
        kind = name;
        data = value;
        chosen = error = confirming = sent = null;
        amount = '';
        payout = {};
        if (list(data?.payouts).length) account = 'bank';
        waiting = false;
        render();
    };
}
UI.on('center', open('center'));
UI.on('menu', open('menu'));
UI.on('bill', open('bill'));
UI.on('boss', open('boss'));
UI.on('offer', open('offer'));
UI.on('close', () => { kind = null; $('window').hidden = true; });

UI.on('hint', (hint) => {
    $('hint').hidden = !hint;
    if (hint) $('hint').replaceChildren(el('span', { class: 'key' }, hint.key), hint.text);
});
UI.on('meter', (meter) => {
    $('meter').hidden = !meter;
    if (meter) $('meter').replaceChildren(el('span', { class: 'ui-muted' }, 'Taxameter'), el('strong', {}, UI.money(meter.amount)), el('span', { class: 'ui-muted' }, `${meter.km.toLocaleString('de-DE')} km`));
});
UI.on('panel', (panel) => {
    $('panel').hidden = !panel;
    if (!panel) return;
    $('panel').replaceChildren(...[
        el('div', { class: 'panel__row' }, el('span', { class: 'ui-muted' }, panel.title), panel.total && el('span', { class: 'ui-muted ui-number' }, `${panel.step} von ${panel.total}`)),
        el('div', {}, el('p', { class: 'panel__task' }, panel.task), el('p', { class: 'ui-muted note' }, panel.detail)),
        panel.stats && el('div', { class: 'panel__stats' }, list(panel.stats).map((stat) => el('div', { class: stat.bad ? 'bad' : '' }, el('span', { class: 'ui-muted' }, stat.label), el('strong', { class: 'ui-number' }, stat.value)))),
        panel.total && el('div', { class: 'panel__steps' }, Array.from({ length: panel.total }, (_, i) => el('span', { class: i < panel.step ? 'done' : '' }))),
        el('div', { class: 'panel__row' }, el('span', { class: 'ui-number' }, `Verdient: ${UI.money(panel.earned)}`), el('span', { class: 'ui-muted' }, el('span', { class: 'key' }, panel.key), ' Schicht')),
    ].filter(Boolean));
});

// Einparkhilfe von oben: Die Rampe steht fest, der Auflieger bewegt sich. 1 Einheit = 1 Meter
UI.on('guide', (guide) => {
    const box = $('guide');
    box.hidden = !guide;
    if (!guide) return;
    if (!box.firstChild) {
        box.innerHTML = '<svg viewBox="-9 -15 18 30" aria-hidden="true"><g class="bay"><rect/><path/></g><g class="trailer"><rect/><path/></g></svg><p></p>';
    }
    const { width: w, length: l } = guide;
    const shape = (group, grow) => {
        const rect = group.querySelector('rect');
        for (const [key, value] of Object.entries({ x: -w / 2 - grow, y: -l / 2 - grow, width: w + 2 * grow, height: l + 2 * grow, rx: 0.4 })) rect.setAttribute(key, value);
        group.querySelector('path').setAttribute('d', `M${-w / 4} ${-l / 2 + 2.2} L0 ${-l / 2 + 0.9} L${w / 4} ${-l / 2 + 2.2}`);
    };
    shape(box.querySelector('.bay'), 0.4);
    shape(box.querySelector('.trailer'), 0);
    box.querySelector('.trailer').setAttribute('transform', `translate(${guide.x} ${-guide.y}) rotate(${-guide.turn})`);
    box.classList.toggle('ok', guide.ok === true);
    const text = guide.ok ? 'Passt, anhalten' : 'Rückwärts einparken';
    const line = box.querySelector('p');
    if (line.textContent !== text) line.textContent = text;
});
document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && kind) close(); });

UI.post('ready');
