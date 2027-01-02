// Verwaltung: Orte ansehen, bei Bedarf versetzen
let adminTab = 'doors', adminPick = null; // bleibt nach dem Hinteleportieren erhalten

async function reloadAdmin() {
    const mine = state, room = mine.data.room, result = await ask('admin:list');
    if (state !== mine || !result.ok) return;
    mine.data = { ...result.data, room };
    drawAdmin();
}
const setPoint = (owner, kind, done) => act(drawAdmin, 'admin:point', owner, kind, done).then((ok) => { if (ok !== null) reloadAdmin(); });
const resetPoint = (owner, entry) => entry.moved && sureButton('reset', 'Auf Vorgabe zurücksetzen', 'Wirklich zurücksetzen', drawAdmin, () => act(drawAdmin, 'admin:reset', owner, null, 'Zurückgesetzt.').then((ok) => { if (ok !== null) reloadAdmin(); }));

function adminDoor(door) {
    return [
        ...notices(), el('div', { class: 'pair' }, button('Hinteleportieren', () => go('admin:goto', door.id), 'ui-btn--primary', { 'data-id': 'goto' }),
            sureButton('door', 'Tür hierher setzen', 'Wirklich hierher', drawAdmin, () => setPoint(`door:${door.id}`, 'door', 'Die Tür ist jetzt hier.'))),
        el('p', { class: 'ui-muted' }, 'Stell dich direkt vor die Haustür, mit dem Rücken zu ihr. So schaut man später beim Rausgehen auf die Straße.'),
        resetPoint(`door:${door.id}`, door),
        section('Bewohnt', list(door.taken).length ? el('div', { class: 'rows' }, list(door.taken).map((home) => row(home.label, home.owner,
            sureButton(`e-${home.place}`, 'Räumen', 'Wirklich räumen', drawAdmin, async () => { if (await act(drawAdmin, 'admin:evict', home.place, null, 'Geräumt. Die Sachen liegen noch 30 Tage bereit.') !== null) reloadAdmin(); }, 'ui-btn--danger')))) : el('p', { class: 'ui-muted' }, 'Hier wohnt niemand.')),
    ];
}
const POINTS = [['exit', 'Ausgang'], ['stash', 'Lager'], ['wardrobe', 'Kleiderschrank']];
function adminRoom(room) {
    const inside = state.data.room === room.id;
    return [
        ...notices(), !inside && button('Innenraum ansehen', () => go('admin:room', room.id), 'ui-btn--primary', { 'data-id': 'room' }),
        el('p', { class: 'ui-muted' }, inside ? 'Stell dich an die richtige Stelle und setz den Punkt.' : 'Geh zuerst hinein, dann lassen sich die Punkte setzen. Sie gelten für alle Wohnungen mit diesem Innenraum.'),
        section('Punkte', el('div', { class: 'rows' }, POINTS.map(([kind, label]) => row(label, null, sureButton(kind, 'Hierher setzen', 'Wirklich hierher', drawAdmin, () => setPoint(`room:${room.id}`, kind, `${label} ist jetzt hier.`)))))),
        resetPoint(`room:${room.id}`, room),
    ];
}

function drawAdmin() {
    const entries = list(state.data[adminTab]), chosen = entries.find((entry) => entry.id === adminPick) || entries[0];
    adminPick = chosen.id;
    const pick = (id) => { adminPick = id; state.error = state.done = state.sure = null; drawAdmin(); };
    swap(true, header('Immobilien', 'Verwaltung'), el('div', { class: 'main' },
        el('div', { class: 'side section' }, el('div', { class: 'ui-segment' }, [['doors', 'Häuser'], ['rooms', 'Innenräume']].map(([id, label]) => el('button', { type: 'button', 'data-id': `t-${id}`, 'aria-pressed': String(adminTab === id), onclick: () => { adminTab = id; pick(null); } }, label))),
            el('nav', { class: 'ui-list' }, entries.map((entry) => item(`a-${entry.id}`, entry.label, entry.units && (entry.units > 1 ? `${list(entry.taken).length} von ${entry.units} bewohnt` : list(entry.taken).length ? 'Verkauft' : 'Frei'), entry === chosen, () => pick(entry.id))))),
        el('div', { class: 'page' }, [el('h2', { class: 'ui-title' }, chosen.label), ...(adminTab === 'doors' ? adminDoor(chosen) : adminRoom(chosen))].filter(Boolean))));
}
UI.on('admin', (data) => {
    if (data.room) { adminTab = 'rooms'; adminPick = data.room; }
    state = { kind: 'admin', data };
    drawAdmin();
});
