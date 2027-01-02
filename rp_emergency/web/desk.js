// Rahmen des Computers (Seitenleiste, Suche, Panikknopf), Übersicht mit Funk und die Autobahnschilder auf der Karte
const PICTURES = {
    home: '<rect x="4" y="4" width="7" height="7" rx="1"/><rect x="13" y="4" width="7" height="7" rx="1"/><rect x="4" y="13" width="7" height="7" rx="1"/><rect x="13" y="13" width="7" height="7" rx="1"/>',
    calls: '<path d="M6 16.5V11a6 6 0 0 1 12 0v5.5l1.500 1.500h-15zM10 20.500h4"/>',
    map: '<path d="m4 6.500 5-2 6 2 5-2v13l-5 2-6-2-5 2zM9 4.500v13M15 6.500v13"/>',
    wanted: '<circle cx="12" cy="12" r="7"/><path d="M12 2.500V7M12 17v4.500M2.500 12H7M17 12h4.500"/>',
    people: '<circle cx="12" cy="8" r="4"/><path d="M4.500 20c.8-3.600 3.800-5.500 7.500-5.500s6.700 1.900 7.500 5.500"/>',
    vehicles: '<path d="M4 16.500v-4l2-5.500h12l2 5.500v4zM4 12.500h16M6 16.500V19M18 16.500V19M7.500 14.500h.01M16.500 14.500h.01"/>',
    homes: '<path d="M4 11.500 12 4.500l8 7M6 10v9.500h12V10M10 19.500v-5h4v5"/>',
    weapons: '<path d="M3.500 7.500h17v4h-8l-1.500 3H8.500l-1.500 5h-4l2-8.500-1.500-1z"/>',
    evidence: '<path d="M4 8 12 4l8 4v8.500L12 20.500 4 16.500zM4 8l8 4 8-4M12 12v8.500"/>',
    reports: '<path d="M6 3.500h8.500L18 7v13.500H6zM9 10h6M9 13.500h6M9 17h3.500"/>',
    tickets: '<path d="M5 3.500h14v17l-2.300-1.500-2.400 1.500-2.300-1.500-2.300 1.500-2.400-1.500L5 20.500zM8.500 8.500h7M8.500 12.500h7"/>',
    laws: '<path d="M12 4v16M8 20h8M5 7h14M5 7l-2.500 6h5zM19 7l-2.500 6h5z"/>',
    payments: '<rect x="3" y="6.500" width="18" height="11" rx="1.500"/><circle cx="12" cy="12" r="2.500"/>',
    funds: '<path d="M5 4.500h12.500V19.500H5zM5 8H3.500M5 12H3.500M5 16H3.500M9 9h5M9 12.500h5"/>',
    badge: '<path d="M12 3 4.500 5.500V11c0 5 3.200 8.300 7.500 10 4.300-1.700 7.500-5 7.500-10V5.500z"/><path d="m12 8 1.200 2.500 2.800.3-2.100 1.900.6 2.800L12 14.100 9.500 15.500l.6-2.800L8 10.800l2.800-.3z"/>',
    cross: '<path d="M9.500 4h5v5.500H20v5h-5.500V20h-5v-5.500H4v-5h5.500z"/>',
};
function picture(name) {
    const svg = UI.icon('');
    svg.innerHTML = PICTURES[name] || ''; // nur die festen Bilder von oben
    return svg;
}

const GROUPS = ['Zentrale', 'Register', 'Fälle', 'Verwaltung'];
function sidebar() {
    const entries = Object.entries(areas()), me = homeData?.name;
    return el('nav', { class: 'mdt-nav' },
        el('div', { class: 'mdt-brand' }, el('span', { class: 'mdt-logo' }, picture(w('badge', 'cross'))), text(w('Los Santos Police', 'Rettungsdienst'), w('Polizeicomputer', 'Medic-Computer'))),
        el('div', { class: 'mdt-areas mdt-scroll', 'data-scroll': 'nav' }, GROUPS.map((group) => [group, entries.filter(([, entry]) => entry.group === group)]).filter(([, found]) => found.length).map(([group, found]) => el('div', { class: 'mdt-group' }, el('h2', { class: 'ui-group' }, group),
            found.map(([key, entry]) => el('button', { class: 'mdt-link', type: 'button', 'data-id': `nav-${key}`, 'aria-pressed': String(key === mdt.tab), onclick: () => openTab(key) }, el('span', { class: 'mdt-tile' }, picture(key)), entry.title))))),
        me && el('div', { class: 'mdt-me' }, el('span', { class: 'mdt-tile' }, picture('people')), text(me, homeData.rank)));
}

// Suche über alles, nur bei der Polizei -----------------------------------------------------------------------

let quick = { value: '', rows: null }, quickTimer = null, quickRun = 0;
const KINDS = {
    person: ['Person', (id) => jump(id)], vehicle: ['Fahrzeug', (id) => jumpVehicle(id)], evidence: ['Beweismittel', (id) => jumpEvidence(id)],
    report: ['Bericht', async (id) => { await openTab('reports'); openReport(id); }],
};
function quickHits() {
    const box = document.querySelector('.mdt-hits');
    if (!box) return;
    box.hidden = quick.rows === null;
    if (quick.rows === null) return box.replaceChildren();
    box.replaceChildren(...(quick.rows.length ? quick.rows.map((hit) => el('button', { class: 'ui-item', type: 'button', 'data-id': `q-${hit.kind}-${hit.id}`, onclick: () => { quick = { value: '', rows: null }; KINDS[hit.kind][1](hit.id); } },
        text(hit.title, hit.kind === 'person' ? `Geboren ${UI.date(hit.info)}` : hit.info), el('span', { class: 'ui-muted' }, KINDS[hit.kind][0]))) : [empty('Nichts gefunden.')]));
}
async function quickFind() {
    const mine = ++quickRun;
    if (quick.value.trim().length < 2) { quick.rows = null; return quickHits(); }
    const result = await query('mdt:search', quick.value);
    if (mine !== quickRun) return;
    quick.rows = list(result.data);
    quickHits();
}
async function pressPanic() {
    const result = await act('panic');
    if (result === null) return;
    mdt.panic = result.on;
    drawMdt();
    const old = $('mdt').querySelector('[data-id=panic]'); // die Karte wird nicht neu gezeichnet
    if (old) old.replaceWith(panicButton());
}
const panicButton = () => mBtn(mdt.panic ? 'Panikruf beenden' : 'Panikknopf', pressPanic, `ui-btn--danger ${mdt.panic ? 'panic--on' : ''}`, 'panic');
function topbar(area) {
    const bar = el('header', { class: 'mdt-top' },
        el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, area.title), el('p', { class: 'ui-subtitle' }, area.info)),
        !isMedic() && el('div', { class: 'mdt-quick' }, el('input', { class: 'ui-input', 'data-id': 'quick', placeholder: 'Person, Kennzeichen, Beweisnummer oder Bericht suchen', 'aria-label': 'Alles durchsuchen', maxlength: 60, value: quick.value, oninput: (event) => { quick.value = event.target.value; clearTimeout(quickTimer); quickTimer = setTimeout(quickFind, 300); } }), el('div', { class: 'ui-panel mdt-hits', hidden: true })),
        panicButton(), el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Schließen', onclick: close }, UI.icon('close')));
    queueMicrotask(quickHits);
    return bar;
}

// Übersicht -----------------------------------------------------------------------------------------------------

let homeData = null, radio = '';
const streets = {}; // Straße je Kollege
const unitState = (unit) => (unit.panic ? 'Panikruf' : unit.down ? 'Bewusstlos' : unit.call ? 'Im Einsatz' : unit.info);

async function loadHome() {
    const result = await query('mdt:overview');
    if (!mdt.open || mdt.tab !== 'home') { if (result.ok) homeData = result.data; return; }
    if (!result.ok || !result.data) { mdt.error = result.error || 'internal_error'; return drawMdt(); }
    homeData = result.data;
    mdt.panic = list(homeData.units).some((unit) => unit.me && unit.panic);
    await Promise.all(list(homeData.units).map(async (unit) => { streets[unit.name] = (await UI.post('street', { x: unit.x, y: unit.y, z: unit.z })).data?.name || ''; }));
    if (mdt.open && mdt.tab === 'home') drawMdt();
}

const pill = (label, style = '') => el('span', { class: `pill ${style}` }, label);
const card = (title, tab, body, style = '') => el('section', { class: `desk-card ${style}` },
    el('div', { class: 'desk-head' }, el('h2', { class: 'ui-group' }, title), tab && el('button', { class: 'desk-more', type: 'button', 'data-id': `more-${tab}`, onclick: () => openTab(tab) }, 'Alle anzeigen')), ...body);
const cardList = (id, nodes, none) => el('div', { class: 'desk-list mdt-scroll', 'data-scroll': id }, nodes.length ? nodes : empty(none));
const entry = (id, title, info, badge, onclick) => el('button', { class: 'ui-item', type: 'button', 'data-id': id, onclick }, text(title, info), badge);

async function sendRadio() {
    const message = radio.trim();
    if (!message) return;
    radio = '';
    if (await act('mdt:chat:send', message) === null) { radio = message; return drawMdt(); }
    const field_ = $('mdt').querySelector('[data-id=radio]');
    if (field_) field_.value = '';
}
const message = (line) => el('div', { class: 'radio-line' }, el('div', {}, el('strong', {}, line.name), el('span', { class: 'ui-muted' }, ` ${line.time}`)), el('p', {}, line.text));

function homePane() {
    if (!homeData) return el('div', { class: 'desk' }, ...mNotices(), empty('Einen Moment …'));
    const calls = cardList('h-calls', list(homeData.calls).map((call) => entry(`hc-${call.id}`, call.title, [call.text, ago(call.minutes)].filter(Boolean).join(', '), call.takenBy ? pill('Übernommen') : pill('Offen', 'pill--red'), async () => { await openTab('calls'); const found = list(mdt.rows).find((row) => row.id === call.id); if (found) select(found); })), 'Keine Notrufe.');
    const reports = cardList('h-reports', list(homeData.reports).map((report) => entry(`hr-${report.id}`, report.title, `${report.officer}, ${report.day}`, pill(`Nr. ${report.id}`), async () => { await openTab('reports'); openReport(report.id); })), 'Noch keine Berichte.');
    const wanted = () => cardList('h-wanted', list(homeData.wanted).map((hit) => entry(`hw-${hit.kind || 'p'}-${hit.id}`, hit.kind === 'vehicle' ? `${hit.name}, ${hit.label}` : hit.name, list(hit.reasons).join(', '), pill('Gesucht', 'pill--red'), () => (hit.kind === 'vehicle' ? jumpVehicle(hit.id) : jump(hit.id)))), 'Im Moment wird niemand gesucht.');
    const chat = [el('div', { class: 'desk-list mdt-scroll radio', id: 'radio' }, list(homeData.chat).length ? list(homeData.chat).map(message) : empty('Noch nichts gefunkt.')),
        el('form', { class: 'search', onsubmit: (event) => { event.preventDefault(); sendRadio(); } }, el('input', { class: 'ui-input', 'data-id': 'radio', placeholder: 'Nachricht an alle im Dienst', 'aria-label': 'Nachricht an alle im Dienst', maxlength: 180, value: radio, oninput: (event) => { radio = event.target.value; } }), el('button', { class: 'ui-btn ui-btn--primary', type: 'submit' }, 'Senden'))];
    const units_ = el('div', { class: 'desk-list mdt-scroll', 'data-scroll': 'h-units' }, el('table', { class: 'units' },
        el('thead', {}, el('tr', {}, ['Name', 'Rang', 'Ort', 'Unterwegs mit', 'Stand'].map((title) => el('th', {}, title)))),
        el('tbody', {}, list(homeData.units).map((unit) => el('tr', { onclick: async () => { await openTab('map'); centre(unit.x, unit.y); } }, el('td', {}, unit.me ? `${unit.name} (Du)` : unit.name), el('td', {}, unit.rank || ''), el('td', {}, streets[unit.name] || ''), el('td', {}, unit.info),
            el('td', {}, unit.panic ? pill('Panikruf', 'pill--red') : unit.down ? pill('Bewusstlos', 'pill--red') : unit.call ? pill('Im Einsatz', 'pill--blue') : pill('Frei', 'pill--green')))))));
    queueMicrotask(() => { const box = $('radio'); if (box) box.scrollTop = box.scrollHeight; });
    return el('div', { class: 'desk' }, mdt.error && el('div', { class: 'desk-note' }, ...mNotices()),
        card('Funk', null, chat), ...(isMedic() ? [card('Neueste Berichte', 'reports', [reports]), card('Notrufe', 'calls', [calls])] : [card('Neueste Berichte', 'reports', [reports]), card('Fahndungen', 'wanted', [wanted()])]),
        card(`Kollegen im Dienst (${list(homeData.units).length})`, 'map', [units_], isMedic() ? 'desk-card--3' : 'desk-card--2'), !isMedic() && card('Notrufe', 'calls', [calls]));
}
UI.on('chat', (line) => {
    if (!homeData) return;
    homeData.chat = [...list(homeData.chat).filter((old) => old.id !== line.id), line].slice(-40);
    if (mdt.open && mdt.tab === 'home') drawMdt();
});

// Autobahnschilder auf der Karte ------------------------------------------------------------------------------------------

let signed_ = null; // der angeklickte Ort: { place, side: 'both' | 1 | 2, symbol, text }
let board = {};
const PRESETS = [['Unfall', 'warn', 'UNFALL\nLANGSAM FAHREN'], ['Stau', 'warn', 'STAU\nVORAUS'], ['Gesperrt', 'closed', 'STRASSE\nGESPERRT'], ['Umleitung', 'none', 'UMLEITUNG\nFOLGEN'], ['Tempo 80', '80', 'TEMPOLIMIT'], ['Kontrolle', 'warn', 'POLIZEI-\nKONTROLLE'], ['Großeinsatz', 'warn', 'POLIZEIEINSATZ\nBEREICH MEIDEN'], ['Tempo 60', '60', 'TEMPOLIMIT']];
const SYMBOLS = [['none', 'Kein Zeichen'], ['warn', 'Achtung'], ['closed', 'Einfahrt verboten'], ['30', 'Tempo 30'], ['60', 'Tempo 60'], ['80', 'Tempo 80'], ['100', 'Tempo 100']];

async function loadSigns() {
    if (isMedic()) return;
    const result = await query('mdt:signs');
    board = (result.ok && result.data.board) || {};
    if (Array.isArray(board)) board = {};
    if (mdt.open && mdt.tab === 'map') drawMarkers();
}
function signMarks(mark, place) {
    if (isMedic()) return [];
    return list(mdtData.signs?.places).map((spot) => {
        const on = board[`${spot.id}:1`] || board[`${spot.id}:2`];
        const node = mark(`mark--sign ${on ? 'mark--on' : ''} ${signed_?.place === spot ? 'mark--chosen' : ''}`, ...place(spot.x, spot.y), el('b', { title: spot.label }));
        node.firstChild.dataset.id = `sign-${spot.id}`;
        node.addEventListener('pointerdown', (event) => { event.stopPropagation(); openSign(spot); });
        return node;
    });
}
function openSign(spot, side = 'both') {
    const shown = board[`${spot.id}:${side === 'both' ? 1 : side}`] || (side === 'both' && board[`${spot.id}:2`]) || {};
    signed_ = { place: spot, side, symbol: shown.symbol || 'none', text: shown.text || '', by: shown.by };
    mdt.error = null;
    drawMarkers();
    drawSignPanel();
}
function drawSignPanel() {
    const panel = document.querySelector('.map-sign');
    if (!panel) return;
    panel.hidden = !signed_;
    if (!signed_) return panel.replaceChildren();
    const { place, side } = signed_, limits = mdtData.signs, canvas = el('canvas', { width: 640, height: 200, class: 'sign-preview' });
    const paint = () => drawSign(canvas, signed_);
    const send = async (everywhere, off) => {
        const ids = everywhere ? limits.places.flatMap((spot) => [`${spot.id}:1`, `${spot.id}:2`]) : (side === 'both' ? [1, 2] : [side]).map((n) => `${place.id}:${n}`);
        const result = await query('mdt:sign:set', { ids, symbol: off ? 'none' : signed_.symbol, text: off ? '' : signed_.text });
        if (!result.ok) { mdt.error = result.error || 'internal_error'; return drawSignPanel(); }
        board = Array.isArray(result.data.board) ? {} : result.data.board || {};
        openSign(place, side);
    };
    const words = el('textarea', { class: 'ui-input body-input', 'data-id': 'sign-text', rows: 3, maxlength: limits.lines * (limits.letters + 1), 'aria-label': 'Text auf dem Schild', placeholder: `Bis ${limits.lines} Zeilen mit ${limits.letters} Zeichen`, oninput: (event) => {
        const fitted = event.target.value.split('\n').slice(0, limits.lines).map((line) => line.slice(0, limits.letters)).join('\n');
        if (fitted !== event.target.value) event.target.value = fitted;
        signed_.text = fitted;
        paint();
    } });
    words.value = signed_.text;
    const choose = el('select', { class: 'ui-input', 'aria-label': 'Zeichen', 'data-id': 'sign-symbol', onchange: (event) => { signed_.symbol = event.target.value; paint(); } }, SYMBOLS.map(([value, label]) => el('option', { value, selected: value === signed_.symbol }, label)));
    panel.replaceChildren(...[
        el('div', { class: 'desk-head' }, el('h2', { class: 'ui-group' }, place.label), el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Schild schließen', onclick: () => { signed_ = null; drawSignPanel(); drawMarkers(); } }, UI.icon('close'))),
        el('div', { class: 'ui-segment' }, [['both', 'Beide'], [1, place.names[0].replace('Richtung ', '')], [2, place.names[1].replace('Richtung ', '')]].map(([value, label]) => el('button', { type: 'button', 'data-id': `side-${value}`, 'aria-pressed': String(value === side), onclick: () => openSign(place, value) }, label))),
        canvas, signed_.by && el('p', { class: 'ui-muted note' }, `Zuletzt geändert von ${signed_.by}`),
        el('div', { class: 'presets' }, PRESETS.map(([label, symbol, value]) => el('button', { class: 'ui-btn', type: 'button', 'data-id': `preset-${label}`, onclick: () => { Object.assign(signed_, { symbol, text: value }); drawSignPanel(); } }, label))),
        choose, words, ...mNotices().filter(Boolean),
        mBtn('Auf das Schild schreiben', () => send(false), 'ui-btn--confirm', 'sign-save'),
        el('div', { class: 'pair' }, mBtn('Ausschalten', () => send(false, true), '', 'sign-off'), mBtn('Alle Schilder', () => send(true), '', 'sign-all')),
        mBtn('Route setzen', () => UI.post('route', { x: place.x, y: place.y }), '', 'sign-route'),
    ].filter(Boolean));
    paint();
}
