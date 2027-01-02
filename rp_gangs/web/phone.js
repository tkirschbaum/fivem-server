// Die App "Crew": wer ist da, Gruppenchat unter Decknamen
const $ = (id) => document.getElementById(id);
const { el } = UI;
const COLORS = { green: '#3fa34d', purple: '#8e4ec6', yellow: '#e0b62f', red: '#d64545', blue: '#3f7fe0', orange: '#e07b2f', pink: '#e05aa5', turquoise: '#2fb5ac', white: '#d9dde4', brown: '#9a6a3f' };
const MESSAGES = {
    busy: 'Einen Moment noch.', no_phone: 'Du hast kein Handy mehr.', no_faction: 'Du gehörst zu keiner Fraktion mehr.', not_now: 'Das geht gerade nicht.', message_empty: 'Schreib zuerst etwas.',
    alias_length: 'Der Deckname braucht 2 bis 20 Zeichen.', alias_taken: 'Diesen Decknamen hat schon jemand.',
};
const list = (value) => (Array.isArray(value) ? value : []);
const ask = (name, a) => UI.post('phone', { name, a });
let data = null, tab = 'online', error = null, alias = null; // alias: Eingabe, solange der Deckname geändert wird

function tabs() {
    $('tabs').replaceChildren(...[['online', 'Online'], ['chat', 'Chat']].map(([key, label]) => el('button', { type: 'button', 'aria-pressed': String(tab === key), onclick: () => { tab = key; error = alias = null; draw(true); } }, label)));
}

function online() {
    return [
        el('div', { class: 'head' }, el('i', { class: 'dot', style: `background:${COLORS[data.color] || '#999'}` }), data.name),
        data.message && el('p', { class: 'ui-notice message' }, data.message),
        ...list(data.attacks).map((entry) => el('p', { class: 'ui-notice ui-notice--error' }, entry.attack ? (entry.with ? `${entry.time} Uhr: Ihr greift ${entry.name} an.` : `Ihr nehmt gerade ${entry.name} ein.`) : `${entry.time} Uhr: ${entry.with} greift ${entry.name} an.`)),
        el('p', { class: 'ui-muted' }, `${list(data.online).length} von ${data.size} sind da`),
        el('div', { class: 'people' }, list(data.online).map((person) => el('div', { class: 'person' }, el('i'), el('span', { class: 'ui-item__text' },
            el('span', { class: 'ui-item__title' }, person.me ? `${person.name} (Du)` : person.name), el('span', { class: 'ui-item__sub' }, person.rank))))),
    ];
}

function chat() {
    let day = null;
    const messages = list(data.messages);
    return [
        ...messages.flatMap((entry) => {
            const head = entry.day !== day && el('span', { class: 'day' }, entry.day);
            day = entry.day;
            return [head, el('div', { class: `bubble ${entry.mine ? 'bubble--own' : ''}` }, el('small', {}, `${entry.alias}, ${entry.time}`), entry.text)];
        }),
        !messages.length && el('p', { class: 'ui-muted' }, 'Noch keine Nachrichten.'),
    ];
}

// Oben im Chat: der eigene Deckname
function aliasRow() {
    if (alias === null) return el('div', { class: 'alias' }, el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__sub' }, 'Dein Deckname'), data.alias), el('button', { class: 'ui-btn', type: 'button', onclick: () => { alias = data.alias; draw(); $('alias').focus(); } }, 'Ändern'));
    return el('div', { class: 'alias' }, el('input', { class: 'ui-input', id: 'alias', maxlength: 20, value: alias, 'aria-label': 'Deckname', oninput: (event) => { alias = event.target.value; }, onkeydown: (event) => { if (event.key === 'Enter') rename(); } }),
        el('button', { class: 'ui-btn ui-btn--confirm', type: 'button', onclick: rename }, 'Speichern'));
}
async function rename() {
    const result = await ask('chat:name', alias);
    error = result.ok ? null : result.error;
    if (result.ok) { data.alias = result.data; alias = null; }
    draw();
}

function draw(bottom) {
    tabs();
    const page = $('page'), down = bottom || page.scrollHeight - page.scrollTop - page.clientHeight < 40, scroll = page.scrollTop;
    document.querySelector('.top')?.remove();
    $('write').hidden = tab !== 'chat' || !data;
    page.className = tab;
    const problem = error && el('p', { class: 'error', role: 'alert' }, MESSAGES[error] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.');
    if (!data) return page.replaceChildren(problem || el('p', { class: 'ui-muted' }, 'Lädt'));
    page.replaceChildren(...[...(tab === 'chat' ? chat() : online()), problem].filter(Boolean));
    if (tab === 'chat') {
        page.before(el('div', { class: 'top' }, aliasRow()));
        page.scrollTop = down ? page.scrollHeight : scroll;
    }
}

function add(message) {
    if (!data || list(data.messages).some((entry) => entry.id === message.id)) return;
    data.messages = [...list(data.messages), message];
    if (tab === 'chat' && alias === null) draw(message.mine);
}

const input = el('input', { class: 'ui-input', placeholder: 'Nachricht', 'aria-label': 'Nachricht', maxlength: 300, autocomplete: 'off' });
$('write').append(input, el('button', { class: 'ui-btn ui-btn--icon ui-btn--primary', type: 'submit', 'aria-label': 'Senden' }, UI.icon('send')));
$('write').addEventListener('submit', async (event) => {
    event.preventDefault();
    const text = input.value.trim();
    if (!text) return;
    input.value = '';
    const result = await ask('chat:send', text);
    error = result.ok ? null : result.error;
    if (result.ok) return add(result.data);
    if (!input.value) input.value = text;
    draw(true);
});

async function load() {
    const first = !data, result = await ask('app');
    if (result.ok) { data = result.data; error = null; } else if (first || ['no_phone', 'no_faction'].includes(result.error)) { data = null; error = result.error; } else return;
    if (alias === null) draw(first);
}
UI.on('chat', add);
window.addEventListener('load', () => { draw(); load(); setInterval(load, 15000); });
