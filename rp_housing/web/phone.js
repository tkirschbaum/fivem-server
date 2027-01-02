// Die App "Zuhause": eigene Wohnungen und was frei ist
const $ = (id) => document.getElementById(id);
const { el } = UI;
const MESSAGES = { busy: 'Einen Moment noch.', no_phone: 'Du hast kein Handy mehr.', not_now: 'Das geht gerade nicht.', insufficient_funds: 'Auf deinem Konto ist nicht genug Geld.', not_due: 'Die Miete ist schon bezahlt.' };
const list = (value) => (Array.isArray(value) ? value : []);
const ask = (name, a) => UI.post('phone', { name, a });
const btn = (label, onclick, style = '') => el('button', { class: `ui-btn ${style}`, type: 'button', onclick }, label);
const head = (title, info, right) => el('div', { class: 'top' }, el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, title), info && el('span', { class: 'ui-item__sub' }, info)), right && el('span', { class: 'price' }, right));
const route = (entry) => btn('Route', () => UI.post('route', { x: entry.x, y: entry.y }));
let data = null, tab = null, error = null;

const own = () => list(data.own).map((home) => el('div', { class: 'card' },
    head(home.label, home.sealed ? 'Von der Polizei versiegelt' : home.role === 'member' ? 'Du wohnst mit' : home.due ? `Nächste Miete: ${home.due}` : 'Dein Haus', home.due && UI.money(home.price)),
    home.overdue && el('p', { class: 'error' }, 'Die Miete ist offen.'),
    el('div', { class: 'buttons' }, route(home), home.alarm && btn('Kamera', () => ask('camera', home.place)),
        home.overdue && home.role === 'owner' && btn('Bezahlen', async () => { const result = await ask('rent', home.place); error = result.ok ? null : result.error; load(); }, 'ui-btn--confirm'))));

const free = (kind) => list(data.free).filter((entry) => entry.kind === kind).map((entry) => el('div', { class: 'card' },
    head(entry.label, [entry.size, kind === 'rent' ? (entry.count ? `${entry.count} von ${entry.units} frei` : 'Ausgebucht') : 'mit Garage'].join(', '), kind === 'rent' ? `${UI.money(entry.price)} je Woche` : UI.money(entry.price)),
    el('div', { class: 'buttons' }, route(entry))));

function draw() {
    const page = $('page'), scroll = page.scrollTop;
    const problem = error && el('p', { class: 'error', role: 'alert' }, MESSAGES[error] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.');
    if (!data) return page.replaceChildren(problem || el('p', { class: 'ui-muted' }, 'Lädt'));
    tab = tab || (list(data.own).length ? 'own' : 'rent');
    $('tabs').replaceChildren(...[['own', 'Meine'], ['rent', 'Mieten'], ['house', 'Kaufen']].map(([key, label]) => el('button', { type: 'button', 'aria-pressed': String(tab === key), onclick: () => { tab = key; error = null; draw(); $('page').scrollTop = 0; } }, label)));
    const cards = tab === 'own' ? own() : free(tab === 'rent' ? 'rent' : 'own');
    page.replaceChildren(...[problem, ...(cards.length ? cards : [el('p', { class: 'ui-muted' }, tab === 'own' ? 'Du hast noch keine Wohnung. Unter „Mieten“ und „Kaufen“ siehst du, was frei ist.' : 'Gerade ist nichts frei.')]),
        tab !== 'own' && el('p', { class: 'ui-muted' }, 'Ansehen und unterschreiben kannst du direkt an der Tür.')].filter(Boolean));
    page.scrollTop = scroll;
}
async function load() {
    const result = await ask('app');
    if (result.ok) data = result.data; else { error = result.error; if (error === 'no_phone') data = null; }
    draw();
}
window.addEventListener('load', () => { draw(); load(); setInterval(load, 30000); });
