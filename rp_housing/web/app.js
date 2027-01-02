// Gemeinsames, dazu Lager, Kleiderschrank, Klingel, Angebote
const $ = (id) => document.getElementById(id);
const { el } = UI;

const MESSAGES = {
    busy: 'Einen Moment noch.', timeout: 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_now: 'Das geht gerade nicht.', too_far: 'Du bist zu weit weg.',
    database_error: 'Das konnte nicht gespeichert werden. Versuche es gleich noch einmal.', insufficient_funds: 'Auf deinem Konto ist nicht genug Geld.', no_space: 'Du hast keinen Platz für den Schlüssel.',
    taken: 'Das ist schon vergeben.', has_flat: 'Du hast schon eine Wohnung. Kündige sie zuerst.', has_houses: 'Mehr Häuser kannst du nicht besitzen.',
    payment_pending: 'Die Bank braucht noch einen Moment. Ist das Geld gebucht, gilt der Vertrag in wenigen Minuten.', not_empty: 'Räum zuerst Lager und Tresor leer.', not_alone: 'Es ist noch jemand drinnen.',
    sealed: 'Die Polizei hat die Tür versiegelt.', not_owner: 'Das darf nur der Besitzer.', not_resident: 'Du wohnst hier nicht.', not_due: 'Die Miete ist schon bezahlt.',
    no_alarm_here: 'Für dieses Haus gibt es keine Alarmanlage.', has_alarm: 'Hier ist schon eine Alarmanlage.', nobody_near: 'Neben dir steht niemand.', person_busy: 'Die Person hat gerade ein anderes Angebot offen.',
    lives_here: 'Diese Person wohnt schon hier.', person_has_houses: 'Diese Person kann keine weiteren Häuser besitzen.', bad_price: 'Gib einen Preis bis 10.000.000 $ an.', members_full: 'Mehr Mitbewohner gehen nicht.',
    member_gone: 'Diese Person wohnt nicht mehr hier.', offer_expired: 'Das Angebot gilt nicht mehr.', own_home: 'Du wohnst hier selbst.', already_open: 'Die Tür ist schon offen.',
    protected: 'Hier wurde erst eingebrochen. Das neue Schloss hält.', no_lockpick: 'Du hast keinen Dietrich dabei.', slipped: 'Abgerutscht. Der Dietrich hat gehalten.', pick_broke: 'Abgerutscht. Der Dietrich ist abgebrochen.',
    no_right: 'Das darf dein Rang nicht.', reason: 'Schreib eine Begründung mit mindestens 5 Zeichen.', not_sealed: 'Hier ist nichts versiegelt.', not_taken: 'Hier wohnt niemand.', locked: 'Abgeschlossen.',
    outfit_name: 'Gib dem Outfit einen Namen mit 2 bis 24 Zeichen.', wardrobe_full: 'Der Schrank ist voll. Wirf zuerst ein Outfit weg.', outfit_gone: 'Dieses Outfit gibt es nicht mehr.', outfit_worn: 'Das trägst du schon.',
    not_yours: 'Das gehört dir nicht.', bell_gone: 'Vor der Tür ist niemand mehr.', not_in_room: 'Geh zuerst in diesen Innenraum.', not_outside: 'Das geht nur draußen.',
};
const message = (code) => MESSAGES[code] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.';

const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen
const button = (label, onclick, style = '', props = {}) => el('button', { class: `ui-btn ${style}`, type: 'button', onclick, ...props }, label);
const text = (title, info) => el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, title), info && el('span', { class: 'ui-item__sub' }, info));
const section = (title, ...nodes) => el('section', { class: 'section' }, el('h2', { class: 'ui-group' }, title), ...nodes);
const row = (title, info, ...right) => el('div', { class: 'row' }, text(title, info), ...right);
const item = (id, title, info, pressed, onclick) => el('button', { class: 'ui-item', type: 'button', 'data-id': id, 'aria-pressed': String(Boolean(pressed)), onclick }, text(title, info));
const facts = (pairs) => el('dl', { class: 'ui-facts' }, pairs.filter(Boolean).map(([name, value]) => el('div', {}, el('dt', {}, name), el('dd', {}, String(value)))));
const close = () => UI.post('close');
const go = (name, id) => UI.post('go', { name, id });
const header = (title, subtitle, ...left) => el('header', { class: 'ui-header' }, ...left, el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, title), subtitle && el('p', { class: 'ui-subtitle' }, subtitle)),
    el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Schließen', onclick: close }, UI.icon('close')));
const notices = () => [
    state.error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, message(state.error)),
    state.done && el('p', { class: 'ui-notice', role: 'status' }, state.done),
];

let state = null; // offenes Fenster: { kind, data, error, done, sure, ... }

// Der Server bearbeitet je Spieler eine Anfrage nach der anderen, also hier anstellen.
let queue = Promise.resolve();
const ask = (name, a, b) => { queue = queue.then(() => UI.post('ask', { name, a, b })); return queue; };

// Nach dem Neuzeichnen bleiben Scrollstand und Tastaturfokus.
function swap(wide, ...children) {
    const node = $('window'), scrolls = ['.page', '.side'].map((name) => node.querySelector(name)?.scrollTop || 0), active = document.activeElement?.dataset?.id;
    const caret = active && document.activeElement.selectionStart;
    node.className = `ui-window ${wide ? 'wide' : ''}`;
    node.replaceChildren(...children.flat().filter(Boolean));
    node.hidden = false;
    ['.page', '.side'].forEach((name, index) => { const target = node.querySelector(name); if (target) target.scrollTop = scrolls[index]; });
    const field = active && [...node.querySelectorAll('[data-id]')].find((entry) => entry.dataset.id === active);
    field?.focus({ preventScroll: true });
    if (field?.setSelectionRange && caret != null) field.setSelectionRange(caret, caret);
}
const small = (title, subtitle, body, footer) => swap(false, header(title, subtitle), el('div', { class: 'page' }, body.flat().filter(Boolean)), footer && el('footer', { class: 'ui-footer' }, footer));

// Anfrage, danach Meldung und neu zeichnen. Liefert das Ergebnis oder null.
async function act(draw, name, a, b, done) {
    const mine = state, result = await ask(name, a, b);
    if (state !== mine) return null;
    mine.error = result.ok ? null : result.error;
    mine.done = result.ok ? done : null;
    mine.sure = null;
    if (!result.ok) draw();
    return result.ok ? result.data : null;
}
// Knopf, der vor Wichtigem einmal nachfragt
const sureButton = (id, label, sure, draw, run, style = '') => button(state.sure === id ? sure : label, () => {
    if (state.sure !== id) { state.sure = id; state.error = state.done = null; return draw(); }
    run();
}, style, { 'data-id': id });

// Lager oder Tresor --------------------------------------------------------------------------------------

UI.on('storage', (data) => {
    state = { kind: 'storage', data };
    small('Lager', null, [el('div', { class: 'pair' }, button('Lager öffnen', () => ask('stash', false), 'ui-btn--primary', { 'data-id': 'stash' }), button('Tresor öffnen', () => ask('stash', true), '', { 'data-id': 'safe' }))]);
});

// Kleiderschrank -----------------------------------------------------------------------------------------

async function reloadWardrobe() {
    const mine = state, result = await ask('wardrobe');
    if (state !== mine) return;
    if (!result.ok) return close();
    mine.data = result.data;
    drawWardrobe();
}
function drawWardrobe() {
    const outfits = list(state.data.outfits), worn = outfits.find((outfit) => outfit.worn);
    const save = async () => { if (await act(drawWardrobe, 'outfit:save', state.name, null, worn ? 'Umbenannt.' : 'Dein Outfit hat jetzt einen Platz im Schrank.') !== null) { state.name = ''; reloadWardrobe(); } };
    small('Kleiderschrank', `${outfits.length} von ${state.data.max} Plätzen belegt`, [
        notices(),
        section(worn ? `Du trägst: ${worn.name}` : 'Was du gerade trägst', el('div', { class: 'line' },
            el('input', { class: 'ui-input', 'data-id': 'name', placeholder: 'Name, zum Beispiel: Arbeit', 'aria-label': 'Name des Outfits', maxlength: 24, value: state.name || '', oninput: (event) => { state.name = event.target.value; }, onkeydown: (event) => { if (event.key === 'Enter') save(); } }),
            button(worn ? 'Umbenennen' : 'Outfit speichern', save, '', { 'data-id': 'save' }))),
        section('Im Schrank', outfits.some((outfit) => !outfit.worn) ? el('div', { class: 'rows' }, outfits.filter((outfit) => !outfit.worn).map((outfit) => row(outfit.name, null,
            sureButton(`d-${outfit.id}`, 'Wegwerfen', 'Wirklich weg?', drawWardrobe, async () => { if (await act(drawWardrobe, 'outfit:delete', outfit.id, null, `${outfit.name} ist weg.`) !== null) reloadWardrobe(); }, 'ui-btn--danger'),
            button('Anziehen', async () => { if (await act(drawWardrobe, 'outfit:wear', outfit.id, null, `Du trägst jetzt: ${outfit.name}.`) !== null) reloadWardrobe(); }, 'ui-btn--primary', { 'data-id': `w-${outfit.id}` }))))
            : el('p', { class: 'ui-muted' }, 'Hier hängt noch nichts.')),
        el('p', { class: 'ui-muted' }, 'Beim Umziehen kommt das, was du anhast, in den Schrank.'),
    ]);
}
UI.on('wardrobe', (data) => { state = { kind: 'wardrobe', data, name: '' }; drawWardrobe(); });

// Klingel und Angebote -----------------------------------------------------------------------------------

function drawBell() {
    const { from, text: said } = state.data;
    const open = async () => { if (await act(drawBell, 'bell:open', from) !== null) close(); };
    small('Es klingelt', null, [notices(), el('p', { class: 'text' }, said ? `Jemand vor der Tür sagt: „${said}“` : 'Jemand steht vor der Tür.')],
        [button('Nicht aufmachen', close, 'ui-btn--grow', { 'data-id': 'no' }), button('Hereinlassen', open, 'ui-btn--confirm ui-btn--grow', { 'data-id': 'yes' })]);
}
UI.on('bell', (data) => { state = { kind: 'bell', data }; drawBell(); });

function drawOffer() {
    const { kind, label, by, price, size } = state.data, sale = kind === 'sale';
    const answer = async (accept) => {
        const result = await act(drawOffer, 'answer', accept);
        if (result !== null || !accept) close();
    };
    small(label, sale ? 'Haus kaufen' : 'Einziehen', [notices(),
        el('p', { class: 'text' }, sale ? `${by} bietet dir das Haus an. Der Preis geht sofort von deinem Konto ab.` : `${by} möchte, dass du hier mit einziehst. Du bekommst einen Schlüssel und darfst Lager, Schrank und Garage benutzen.`),
        sale && facts([['Preis', UI.money(price)], ['Größe', size]])],
    [button('Ablehnen', () => answer(false), 'ui-btn--grow', { 'data-id': 'no' }), button(sale ? `Für ${UI.money(price)} kaufen` : 'Einziehen', () => answer(true), 'ui-btn--confirm ui-btn--grow', { 'data-id': 'yes' })]);
}
UI.on('offer', (data) => { state = { kind: 'offer', data }; drawOffer(); });

// Fenster ------------------------------------------------------------------------------------------------

UI.on('hint', (hint) => {
    $('hint').hidden = !hint;
    if (hint) $('hint').replaceChildren(el('span', { class: 'key' }, hint.key), hint.text);
});
UI.on('close', () => {
    state = null;
    Lock.stop();
    $('window').hidden = true;
});
document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && state) close(); });
window.addEventListener('load', () => UI.post('ready'));
