// An der Tür: mieten, kaufen, hineingehen, klingeln, verwalten, einbrechen, durchsuchen
const kilo = (gram) => `${gram / 1000} kg`;
const shown = () => list(state.data.homes).find((home) => home.place === state.place);

async function reloadDoor() {
    const mine = state, result = await ask('door', mine.data.id);
    if (state !== mine) return;
    if (!result.ok) return close();
    mine.data = result.data;
    drawDoor();
}
// Aktion an der Tür, danach den neuen Stand holen
const doorAct = async (name, a, b, done) => { const result = await act(drawDoor, name, a, b, done); if (result !== null) reloadDoor(); return result; };
const field = (id, placeholder, props = {}) => el('input', { class: 'ui-input', 'data-id': id, placeholder, 'aria-label': placeholder, value: state.fields[id] || '', autocomplete: 'off', oninput: (event) => { state.fields[id] = event.target.value; }, ...props });

const homeFacts = (home) => facts([['Größe', home.size], ['Lager', `bis ${kilo(home.stash)}`], ['Tresor', `bis ${kilo(home.safe)}`], ['Kleiderschrank', `${home.outfits} Outfits`], home.garage && ['Garage', 'Ja']]);

function freeNodes(home) {
    const rent = home.kind === 'rent', price = UI.money(home.price);
    return [
        homeFacts(home), facts([[rent ? 'Miete je Woche' : 'Preis', price]]), ...notices(),
        el('p', { class: 'ui-muted' }, rent ? 'Die Miete geht jede Woche von deinem Konto ab, die erste sofort.' : 'Der Preis geht sofort von deinem Konto ab.'),
        el('div', { class: 'pair' }, button('Besichtigen', () => go('visit', home.place), '', { 'data-id': 'visit' }),
            sureButton('take', rent ? 'Mieten' : 'Kaufen', `Für ${price} ${rent ? 'mieten' : 'kaufen'}`, drawDoor, () => doorAct('take', home.place, null, 'Willkommen zu Hause! Den Schlüssel hast du bei deinen Sachen.'), 'ui-btn--confirm')),
    ];
}

function ownNodes(home) {
    const event = home.event;
    return [
        home.sealed && el('p', { class: 'ui-notice ui-notice--error' }, `Die Polizei hat hier versiegelt. Grund: ${home.sealed}`),
        home.overdue && el('p', { class: 'ui-notice ui-notice--error' }, `Die Miete ist offen. Ohne Zahlung bist du am ${home.last} draußen.`),
        event && el('p', { class: 'ui-notice text' }, event.kind === 'break' ? `Hier wurde eingebrochen, ${event.day} Uhr.` : `Die Polizei hat durchsucht, ${event.day} Uhr. Grund: ${event.text}`),
        facts([home.role === 'member' && ['Gehört', home.owner], home.due && ['Nächste Miete', `${home.due}, ${UI.money(home.price)}`], ['Schlüssel', home.key ? 'Hast du dabei' : 'Nicht dabei'], home.alarm && ['Alarmanlage', 'Ja']]), ...notices(),
        el('div', { class: 'buttons' },
            button('Reingehen', () => go('enter', home.place), 'ui-btn--primary', { 'data-id': 'enter', disabled: !home.enter }),
            home.overdue && button(`Miete bezahlen, ${UI.money(home.price)}`, () => doorAct('rent', home.place, null, 'Die Miete ist bezahlt.'), 'ui-btn--confirm', { 'data-id': 'rent' }),
            home.garage && !home.sealed && button('Garage öffnen', () => go('garage', home.place), '', { 'data-id': 'garage' }),
            !home.key && !home.sealed && button(`Ersatzschlüssel, ${UI.money(state.data.keyPrice)}`, () => doorAct('key', home.place, null, 'Der Schlüssel ist bei deinen Sachen.'), '', { 'data-id': 'key' }),
            !home.sealed && button('Verwalten', () => { state.manage = true; state.error = state.done = null; drawDoor(); }, '', { 'data-id': 'manage' })),
    ];
}

function manageNodes(home) {
    if (home.role === 'member') {
        return [...notices(), sureButton('leave', 'Ausziehen', 'Wirklich ausziehen', drawDoor, async () => { if (await doorAct('member:remove', home.place, null, 'Du bist ausgezogen.') !== null) state.manage = false; }, 'ui-btn--danger')];
    }
    const members = list(home.members), sell = async () => {
        const price = Number((state.fields.price || '').replace(/[^\d]/g, ''));
        await act(drawDoor, 'sell', home.place, price, 'Die Person neben dir hat dein Angebot bekommen.');
        drawDoor();
    };
    return [
        ...notices(),
        section('Schlüssel',
            row('Ersatzschlüssel', 'Zum Weitergeben oder als Reserve', button(UI.money(state.data.keyPrice), () => doorAct('key', home.place, null, 'Der Schlüssel ist bei deinen Sachen.'), '', { 'data-id': 'key' })),
            row('Neues Schloss', 'Alle alten Schlüssel passen dann nicht mehr', sureButton('lock', UI.money(state.data.lockPrice), 'Schloss tauschen', drawDoor, () => doorAct('lock', home.place, null, 'Das neue Schloss ist drin, ein Schlüssel ist bei deinen Sachen.'))),
            home.alarmPrice && row('Alarmanlage', 'Meldet Einbrüche dir und der Polizei, mit Kamera im Handy', sureButton('alarm', UI.money(home.alarmPrice), 'Einbauen lassen', drawDoor, () => doorAct('alarm', home.place, null, 'Die Alarmanlage läuft.')))),
        section('Mitbewohner', el('div', { class: 'rows' }, members.map((member) => row(member.name, null, sureButton(`m-${member.id}`, 'Rauswerfen', 'Wirklich rauswerfen', drawDoor, () => doorAct('member:remove', home.place, member.id, `${member.name} wohnt nicht mehr hier. Tausch das Schloss, wenn der Schlüssel nicht zurückkommt.`), 'ui-btn--danger'))),
            button('Person neben dir aufnehmen', async () => { await act(drawDoor, 'member:add', home.place, null, 'Die Person neben dir wurde gefragt.'); drawDoor(); }, '', { 'data-id': 'add' }))),
        home.kind === 'own' && section('An eine Person neben dir verkaufen', el('div', { class: 'line' }, field('price', 'Preis in $', { inputmode: 'numeric', maxlength: 12 }), button('Anbieten', sell, '', { 'data-id': 'sell' }))),
        section(home.kind === 'own' ? 'An den Staat zurückgeben' : 'Kündigen', el('p', { class: 'ui-muted' }, home.kind === 'own' ? `Du bekommst ${UI.money(home.payout)}. Lager und Tresor müssen leer sein.` : 'Lager und Tresor müssen leer sein. Schon bezahlte Miete gibt es nicht zurück.'),
            sureButton('end', home.kind === 'own' ? 'Haus zurückgeben' : 'Wohnung kündigen', home.kind === 'own' ? `Wirklich für ${UI.money(home.payout)} zurückgeben` : 'Wirklich kündigen', drawDoor, async () => { if (await doorAct('end', home.place, null, home.kind === 'own' ? 'Das Haus ist zurückgegeben.' : 'Die Wohnung ist gekündigt.') !== null) state.manage = false; }, 'ui-btn--danger')),
    ];
}

function strangerNodes(home) {
    const ring = async () => { if (await act(drawDoor, 'bell', home.place, state.fields.say || '', 'Du hast geklingelt.') !== null) drawDoor(); };
    return [
        home.sealed && el('p', { class: 'ui-notice ui-notice--error' }, 'Diese Tür hat die Polizei versiegelt.'),
        el('p', { class: 'ui-muted' }, home.open ? 'Die Tür ist aufgebrochen.' : 'Hier wohnt jemand.'), ...notices(),
        home.enter && button('Reingehen', () => go('enter', home.place), 'ui-btn--primary', { 'data-id': 'enter' }),
        !home.sealed && section('Klingeln', el('div', { class: 'line' }, field('say', 'Was sagst du? (freiwillig)', { maxlength: 60, onkeydown: (event) => { if (event.key === 'Enter') ring(); } }), button('Klingeln', ring, '', { 'data-id': 'bell' }))),
        !home.sealed && !home.open && section('Einbrechen', button('Schloss knacken', () => pickDoor(home), '', { 'data-id': 'pick', disabled: state.data.picks < 1 }), state.data.picks < 1 && el('p', { class: 'ui-muted' }, 'Dafür brauchst du einen Dietrich.')),
    ];
}

function policeNodes(home) {
    const police = state.data.police;
    if (!police || (!police.search && !police.seal)) return [];
    const reason = () => state.fields.reason || '';
    return [section('Polizei',
        (!home.sealed || !police.seal) && field('reason', 'Begründung', { maxlength: 200 }),
        el('div', { class: 'pair' },
            police.search && !home.sealed && button('Tür aufbrechen und durchsuchen', async () => { if (await doorAct('search', home.place, reason(), 'Die Durchsuchung läuft 15 Minuten. Sie steht im Polizeicomputer.') !== null) state.fields.reason = ''; }, '', { 'data-id': 'search' }),
            police.seal && (home.sealed ? button('Siegel entfernen', () => doorAct('unseal', home.place, null, 'Die Tür ist wieder frei.'), '', { 'data-id': 'unseal' })
                : sureButton('seal', 'Tür versiegeln', 'Wirklich versiegeln', drawDoor, async () => { if (await doorAct('seal', home.place, reason(), 'Die Tür ist versiegelt.') !== null) state.fields.reason = ''; }, 'ui-btn--danger')))) ];
}

async function pickDoor(home) {
    const mine = state, started = await ask('pick', home.place);
    if (state !== mine) return;
    mine.error = mine.done = null;
    if (!started.ok) { mine.error = started.error; return reloadDoor(); }
    $('window').className = 'ui-window';
    const won = await Lock.play($('window'), home.label, started.data);
    if (state !== mine) return;
    const result = await ask('picked', won);
    if (state !== mine) return;
    if (result.ok) mine.done = 'Die Tür ist offen. Beeil dich.'; else mine.error = result.error;
    reloadDoor();
}

const statusOf = (home) => (home.role === 'owner' ? 'Deine Wohnung' : home.role ? 'Du wohnst hier' : home.free ? 'Frei' : home.sealed ? 'Versiegelt' : home.open ? 'Aufgebrochen' : 'Bewohnt');
const homeNodes = (home) => [...(home.free ? freeNodes(home) : home.role ? ownNodes(home) : strangerNodes(home)), ...(home.free ? [] : policeNodes(home))].filter(Boolean);
// Nach einem Rauswurf
const oldNodes = () => list(state.data.old).map((old) => section(`Alte Sachen aus ${old.label}`, el('p', { class: 'ui-muted' }, `Liegen hier bis ${old.last}.`),
    el('div', { class: 'pair' }, button('Lager öffnen', () => ask('old', old.id, false), '', { 'data-id': `old-${old.id}` }), button('Tresor öffnen', () => ask('old', old.id, true), '', { 'data-id': `olds-${old.id}` }))));

function drawDoor() {
    const { data } = state, homes = list(data.homes), home = shown();
    if (state.manage && home.role) {
        const back = el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Zurück', 'data-id': 'back', onclick: () => { state.manage = false; state.error = state.done = state.sure = null; drawDoor(); } }, UI.icon('back'));
        return swap(false, header(home.label, 'Verwalten', back), el('div', { class: 'page' }, manageNodes(home).filter(Boolean)));
    }
    state.manage = false;
    if (!data.building) return swap(false, header(data.label, home.free ? 'Zu verkaufen' : null), el('div', { class: 'page' }, [...oldNodes(), ...homeNodes(home)]));
    const free = homes.filter((entry) => entry.free).length;
    swap(true, header(data.label, free ? `${free} von ${homes.length} Wohnungen frei` : 'Ausgebucht'), el('div', { class: 'main' },
        el('nav', { class: 'side ui-list' }, homes.map((entry) => item(`h-${entry.place}`, `Nr. ${entry.number}`, statusOf(entry), entry.place === state.place, () => { state.place = entry.place; state.error = state.done = state.sure = null; state.fields = {}; drawDoor(); }))),
        el('div', { class: 'page' }, [...oldNodes(), ...homeNodes(home)])));
}

UI.on('door', (data) => {
    const homes = list(data.homes), first = homes.find((home) => home.role) || homes.find((home) => home.free) || homes[0];
    state = { kind: 'door', data, place: first.place, fields: {} };
    drawDoor();
});
