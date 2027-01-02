// Gemeinsames, dazu die kleinen Fenster: Spinde und Einladung
const $ = (id) => document.getElementById(id);
const { el } = UI;
let config = { rights: [], places: [], colors: [], labs: [], maxRanks: 8, war: {} };

const MESSAGES = {
    busy: 'Einen Moment noch.', timeout: 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_now: 'Das geht gerade nicht.', too_far: 'Du bist zu weit weg.',
    database_error: 'Das konnte nicht gespeichert werden. Versuche es gleich noch einmal.', no_right: 'Das darf dein Rang nicht.', no_faction: 'Du gehörst zu keiner Fraktion mehr.',
    not_at_control: 'Das geht nur im Kontrollzentrum.', not_at_desk: 'Das geht nur am Cheftisch.', member_gone: 'Diese Person gehört nicht mehr zu euch.',
    rank_too_high: 'Das geht nur bei Rängen unter deinem eigenen.', rank_label: 'Gib dem Rang einen Namen mit 2 bis 24 Zeichen.', rank_gone: 'Diesen Rang gibt es nicht mehr.',
    rank_used: 'Diesen Rang hat noch jemand. Gib der Person zuerst einen anderen.', last_rank: 'Neben dem Chef muss ein Rang bleiben.', too_many_ranks: 'Mehr Ränge gehen nicht.',
    boss_stays: 'Gib zuerst jemand anderem den Rang des Chefs.', message_long: 'Die Nachricht darf höchstens 200 Zeichen haben.', offer_expired: 'Die Einladung gilt nicht mehr.',
    has_faction: 'Diese Person gehört schon zu einer Fraktion.', faction_full: 'Die Fraktion ist voll.', faction_name: 'Gib der Fraktion einen Namen mit 3 bis 24 Zeichen.',
    faction_color: 'Such eine Farbe aus.', name_taken: 'Diesen Namen gibt es schon.', faction_gone: 'Diese Fraktion gibt es nicht mehr.', player_gone: 'Mit dieser ID ist gerade niemand im Spiel.',
    locked: 'Der Spind ist abgeschlossen.', no_lockpick: 'Du hast keinen Dietrich dabei.', slipped: 'Abgerutscht. Der Dietrich hat gehalten.', pick_broke: 'Abgerutscht. Der Dietrich ist abgebrochen.',
    area_gone: 'Dieses Gebiet gibt es nicht mehr.', area_free: 'Das Gebiet ist frei. Fahrt hin und nehmt es über das Rad (Alt) ein.', own_area: 'Das gehört euch schon.',
    announce_time: 'Diese Uhrzeit geht nicht mehr.', area_attacked: 'Um dieses Gebiet wird heute schon gekämpft.', area_protected: 'Dieses Gebiet hat noch Schutz.',
    time_taken: 'Zu dieser Zeit kämpft ihr oder die Besitzer schon woanders. Wählt eine andere.', already_attacking: 'Ihr habt heute schon einen Angriff vor euch.', too_many_areas: 'Mehr Gebiete kann eine Fraktion nicht halten.',
    area_name: 'Gib dem Gebiet einen Namen mit 3 bis 30 Zeichen.', area_income: 'Gib die Einnahmen als Zahl bis 100.000 an.', area_points: 'Die Grenze braucht 3 bis 40 Ecken und darf sich nicht kreuzen.',
    lab_gone: 'Dieses Labor gibt es nicht mehr.', wrong_code: 'Der Code stimmt nicht.', keypad_blocked: 'Das Tastenfeld ist gesperrt. Versuche es später noch einmal.', lab_empty: 'Hier ist niemand.',
    no_device: 'Du hast kein Hack-Gerät dabei.', lab_guarded: 'Das Schloss wurde gerade erst überprüft. Versuche es später noch einmal.', owners_away: 'Das Schloss ist gerade ohne Strom. Versuche es später noch einmal.',
    hack_failed: 'Das hat nicht geklappt. Das Gerät ist noch ganz.', device_broke: 'Das hat nicht geklappt. Das Gerät ist durchgebrannt.', not_inside: 'Das geht nur in so einem Labor.', not_yours: 'Hier kannst du nichts ansetzen.',
    rack_full: 'Das Gestell ist voll.', slot_taken: 'Dieser Platz ist schon belegt.', slot_empty: 'Hier ist nichts mehr.', not_ready: 'Das ist noch nicht fertig.', missing_items: 'Dir fehlen Rohstoffe.', only_boss: 'Das darf nur der Chef.', has_lab: 'Hier steht schon ein Labor.',
    lab_not_here: 'Dieses Labor geht hier nicht.', no_door: 'Für dieses Gebiet ist noch kein Eingang festgelegt. Sag einem Admin Bescheid.', code_format: 'Der Code braucht genau vier Ziffern.', lab_busy: 'Holt zuerst alles ab, was noch läuft.',
    not_enough: 'So viel hast du nicht dabei.', not_enough_dirty: 'So viel Schwarzgeld hast du nicht dabei.', wash_min: 'So wenig nimmt er nicht.', wash_limit: 'So viel nimmt er heute nicht mehr von dir.', not_outside: 'Stell dich dafür nach draußen.',
    no_bag: 'Dafür brauchst du einen Rucksack oder eine Dufflebag mit freiem Platz.', hands_full: 'Du trägst schon etwas in den Händen.', no_space: 'Dafür hast du keinen Platz.', too_heavy: 'Das ist dir zu schwer.',
    already_open: 'Das Schloss ist schon kaputt.', not_broken: 'Das Schloss ist in Ordnung.', insufficient_funds: 'Du hast nicht genug Bargeld dabei.',
};
const message = (code) => MESSAGES[code] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.';

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const button = (label, onclick, style = '', props = {}) => el('button', { class: `ui-btn ${style}`, type: 'button', onclick, ...props }, label);
const text = (title, info) => el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, title), info && el('span', { class: 'ui-item__sub' }, info));
const section = (title, ...nodes) => el('section', { class: 'section' }, el('h2', { class: 'ui-group' }, title), ...nodes);
const row = (title, info, ...right) => el('div', { class: 'row' }, text(title, info), ...right);
const rows = (nodes, none) => (nodes.length ? el('div', { class: 'rows' }, nodes) : el('p', { class: 'ui-muted' }, none));
const hexOf = (id) => config.colors.find((color) => color.id === id)?.hex || '#999';
const dot = (color) => el('i', { class: 'dot', style: `background:${hexOf(color)}` });
const close = () => UI.post('close');
const closer = () => el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Schließen', onclick: close }, UI.icon('close'));
const header = (title, subtitle, ...left) => el('header', { class: 'ui-header' }, ...left, el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, title), subtitle && el('p', { class: 'ui-subtitle' }, subtitle)), closer());
const notices = (state) => [
    state.error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, message(state.error)),
    state.done && el('p', { class: 'ui-notice', role: 'status' }, state.done),
];

// Der Server bearbeitet je Spieler eine Anfrage nach der anderen, also hier anstellen.
let queue = Promise.resolve();
const ask = (name, a, b) => { queue = queue.then(() => UI.post('ask', { name, a, b })); return queue; };

// Nach dem Neuzeichnen bleiben Scrollstand und Tastaturfokus.
function swap(node, scroller, ...children) {
    const scroll = node.querySelector(scroller)?.scrollTop || 0, active = document.activeElement?.dataset?.id;
    const caret = active && document.activeElement.selectionStart;
    node.replaceChildren(...children.flat().filter(Boolean));
    node.hidden = false;
    const target = node.querySelector(scroller);
    if (target) target.scrollTop = scroll;
    const field = active && [...node.querySelectorAll('[data-id]')].find((entry) => entry.dataset.id === active);
    field?.focus({ preventScroll: true });
    if (field?.setSelectionRange && caret != null) field.setSelectionRange(caret, caret);
}

// Spinde ------------------------------------------------------------------------------------------------

let small = null; // offenes kleines Fenster: { kind, data, error, done }
const smallWindow = (title, subtitle, body, footer) => swap($('window'), '.ui-body', header(title, subtitle), el('div', { class: 'ui-body' }, body.flat().filter(Boolean)), footer && el('footer', { class: 'ui-footer' }, footer));

async function reloadLockers() {
    const mine = small, result = await ask('lockers', mine.data.faction);
    if (small !== mine) return;
    if (!result.ok) return close();
    mine.data = result.data;
    drawLockers();
}

function drawLockers() {
    const { own, others, picks, repair, faction } = small.data;
    const openIt = (number) => ask('locker:open', faction, number);
    smallWindow('Spinde', null, [
        notices(small),
        own && section('Deiner',
            own.broken && el('p', { class: 'ui-notice ui-notice--error' }, 'Das Schloss ist aufgebrochen. Jeder kommt hinein.'),
            row(own.number ? `Spind ${own.number}` : 'Freier Spind', null,
                own.broken && button(`Neues Schloss, ${UI.money(repair)}`, async () => {
                    const result = await ask('locker:repair', faction);
                    small.error = result.ok ? null : result.error;
                    small.done = result.ok ? 'Das neue Schloss ist drin.' : null;
                    reloadLockers();
                }, '', { 'data-id': 'repair' }),
                button('Öffnen', () => openIt(), 'ui-btn--primary', { 'data-id': 'open' }))),
        section(own ? 'Andere' : 'Hier stehen', rows(list(others).map((locker) => row(`Spind ${locker.number}`, locker.broken ? 'Schloss kaputt' : 'Abgeschlossen',
            locker.broken ? button('Öffnen', () => openIt(locker.number), '', { 'data-id': `o-${locker.number}` })
                : button('Aufbrechen', () => pickLock(locker.number), '', { 'data-id': `p-${locker.number}`, disabled: picks < 1, title: picks < 1 ? 'Du hast keinen Dietrich dabei.' : null }))), 'Kein Spind in Benutzung.')),
    ]);
}

async function pickLock(number) {
    const mine = small, { faction } = mine.data;
    const started = await ask('locker:pick', faction, number);
    if (small !== mine) return;
    mine.error = mine.done = null;
    if (!started.ok) { mine.error = started.error; return reloadLockers(); }
    const won = await Lock.play($('window'), `Spind ${number}`, 'Aufbrechen', started.data) === started.data.pins;
    if (small !== mine) return;
    const result = await ask('locker:picked', won);
    if (small !== mine) return;
    if (result.ok) mine.done = `Spind ${number} ist offen.`; else mine.error = result.error;
    reloadLockers();
}

// Einladung ------------------------------------------------------------------------------------------------

function drawOffer() {
    const { name, color, by, rank } = small.data;
    const answer = async (accept) => {
        const result = await ask('answer', accept);
        if (!result.ok && accept) { small.error = result.error; return drawOffer(); }
        close();
    };
    smallWindow(name, 'Einladung', [notices(small), el('p', {}, dot(color), ` ${by} will dich bei ${name} aufnehmen. Du fängst als ${rank} an.`)],
        [button('Ablehnen', () => answer(false), 'ui-btn--grow', { 'data-id': 'no' }), button('Beitreten', () => answer(true), 'ui-btn--confirm ui-btn--grow', { 'data-id': 'yes' })]);
}

// Fenster ------------------------------------------------------------------------------------------------

UI.on('lockers', (data) => { small = { kind: 'lockers', data }; drawLockers(); });
UI.on('offer', (data) => { small = { kind: 'offer', data }; drawOffer(); });
// Stand während eines Kampfes
let fightTimer = null;
UI.on('fight', (fight) => {
    clearInterval(fightTimer);
    $('fight').hidden = !fight;
    if (!fight) return;
    const until = performance.now() + fight.left * 1000, time = el('strong', { class: 'ui-number' });
    const tick = () => { const left = Math.max(0, Math.round((until - performance.now()) / 1000)); time.textContent = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`; };
    tick();
    fightTimer = setInterval(tick, 500);
    const note = !fight.inside ? 'Du bist nicht im Gebiet.' : fight.need ? `Es müssen ${fight.need} von euch zugleich hier sein.` : null;
    $('fight').replaceChildren(el('div', { class: 'fight__top' }, el('span', {}, `${fight.attack ? 'Angriff auf' : 'Verteidigt'} ${fight.name}`), time),
        el('div', { class: 'fight__bar', role: 'img', 'aria-label': `Ihr habt ${Math.round(fight.share * 100)} Prozent` }, el('i', { style: `width:${fight.share * 100}%` })),
        el('div', { class: 'fight__top' }, el('span', {}, `Ihr: ${fight.we}`), el('span', {}, `Gegner: ${fight.they}`)), ...[note && el('p', { class: 'ui-muted' }, note)].filter(Boolean));
});
UI.on('hint', (hint) => {
    $('hint').hidden = !hint;
    if (hint) $('hint').replaceChildren(el('span', { class: 'key' }, hint.key), hint.text);
});
UI.on('close', () => {
    small = null;
    Lock.stop();
    Hack.stop();
    Panel.close();
    $('window').hidden = true;
});
document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && (small || Panel.isOpen())) close(); });
window.addEventListener('load', async () => { config = (await UI.post('ready')).data || config; });
