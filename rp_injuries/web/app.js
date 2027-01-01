const $ = (id) => document.getElementById(id);
const { el } = UI;
const list = (value) => (Array.isArray(value) ? value : []); // eine leere Lua-Liste kann als {} ankommen

// Die Figur von vorn: Ihr linker Arm ist rechts im Bild.
const SHAPES = {
    head: '<circle cx="70" cy="26" r="19"/>',
    torso: '<path d="M46 52h48q8 0 8 9l-5 84q0 6-6 6H49q-6 0-6-6l-5-84q0-9 8-9z"/>',
    arm_r: '<path d="M33 56q-10 2-12 14l-9 70q-1 9 7 10t10-7l9-62z"/>',
    arm_l: '<path d="M107 56q10 2 12 14l9 70q1 9-7 10t-10-7l-9-62z"/>',
    leg_r: '<path d="M44 157h23l-2 118q0 8-9 8t-9-8z"/>',
    leg_l: '<path d="M73 157h23l-3 118q0 8-9 8t-9-8z"/>',
};

let data = null;
let picked = null;  // Körperteil
let waiting = false;
let error = null;

const condition = () => (data.down ? 'Bewusstlos' : data.health >= 100 ? 'Bei Bewusstsein' : `Bei Bewusstsein, ${data.health} % Leben`);

function silhouette() {
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('viewBox', '0 0 140 290');
    svg.innerHTML = Object.entries(SHAPES).map(([part, shape]) => `<g data-part="${part}">${shape}</g>`).join('');
    return svg;
}

function figure() {
    const svg = silhouette();
    for (const node of svg.children) {
        const { part } = node.dataset;
        const here = list(data.injuries).filter((injury) => injury.part === part);
        node.firstChild.setAttribute('class', `part ${here.some((i) => i.bleeding) ? 'part--bleed' : here.length ? 'part--hurt' : ''} ${picked === part ? 'part--on' : ''}`);
        if (here.length) node.addEventListener('click', () => { picked = picked === part ? null : part; render(); });
    }
    return el('div', { class: 'figure' }, svg);
}

function injuryNode(injury) {
    const held = data.held?.[injury.item] || 0;
    const allowed = injury.action && (!injury.medic || (data.medic && !data.own));
    const state = injury.need || (injury.minutes ? `Behandelt, heilt in etwa ${injury.minutes} Min.` : '');
    return el('div', { class: `injury ${picked === injury.part ? 'injury--on' : ''}` },
        el('div', { class: 'injury__head' }, el('strong', {}, injury.label), el('span', { class: 'ui-muted' }, injury.place)),
        el('span', { class: injury.bleeding ? 'bleeds' : 'ui-muted' }, injury.bleeding ? 'Blutet stark' : state),
        allowed && el('div', { class: 'injury__act' }, ItemIcons.get(injury.item),
            el('button', { class: 'ui-btn ui-btn--confirm', type: 'button', 'data-id': `t-${injury.id}`, disabled: waiting || held < 1, onclick: () => treat(injury.id) }, held < 1 ? 'Material fehlt' : injury.action)),
        injury.action && !allowed && el('span', { class: 'ui-muted' }, 'Das kann nur der Rettungsdienst.'));
}

async function treat(id) {
    if (waiting) return;
    waiting = true; error = null; render();
    const result = await UI.post('treat', { id });
    waiting = false;
    error = result.ok ? null : result.error;
    if (data) render();
}

function render() {
    const injuries = list(data.injuries).slice().sort((a, b) => (b.part === picked) - (a.part === picked) || b.bleeding - a.bleeding);
    const scroll = $('window').querySelector('.injuries')?.scrollTop || 0;
    $('window').replaceChildren(
        el('header', { class: 'ui-header' }, el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, data.own ? 'Meine Verletzungen' : 'Untersuchung'), el('p', { class: 'ui-subtitle' }, condition())),
            el('button', { class: 'ui-btn ui-btn--icon', type: 'button', 'aria-label': 'Schließen', onclick: () => UI.post('close') }, UI.icon('close'))),
        el('div', { class: 'ui-body patient' }, figure(), el('div', { class: `injuries ${injuries.length ? '' : 'calm'}` },
            error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, error),
            injuries.length ? injuries.map(injuryNode) : el('p', { class: 'ui-muted' }, 'Keine Verletzungen.'))));
    $('window').querySelector('.injuries').scrollTop = scroll;
    $('window').hidden = false;
}

UI.on('patient', (value) => {
    if (!data || data.target !== value.target) { picked = error = null; waiting = false; }
    data = value;
    render();
});
UI.on('close', () => { data = null; $('window').hidden = true; });
// Solange man verletzt ist: kleine Figur am Rand und roter Bildrand, je stärker man blutet, desto kräftiger
UI.on('body', ({ bleed, parts }) => {
    $('bleed').hidden = !bleed;
    $('bleed').style.setProperty('--strength', Math.min(1, .45 + bleed * .1));
    $('body').hidden = !parts;
    if (!parts) return;
    const svg = silhouette();
    for (const node of svg.children) node.firstChild.setAttribute('class', `part ${parts[node.dataset.part] ? `part--${parts[node.dataset.part]}` : ''}`);
    $('body').replaceChildren(svg);
});
UI.on('sting', () => {
    $('sting').hidden = false;
    $('sting').animate([{ opacity: 0 }, { opacity: 1, offset: .15 }, { opacity: 0 }], { duration: 1100 }).onfinish = () => { $('sting').hidden = true; };
});
UI.on('game', async (value) => {
    if (!value) return Game.stop();
    UI.post('game', await Game.run(value.kind, value.title));
});
UI.on('hint', (text) => {
    $('hint').hidden = !text;
    if (text) $('hint').replaceChildren(el('span', { class: 'key' }, 'E'), text);
});

let timer = null;
UI.on('work', ({ text, time }) => {
    const fill = el('div');
    $('progress').replaceChildren(el('span', {}, text), el('div', { class: 'bar' }, fill));
    $('progress').hidden = false;
    fill.animate([{ width: '0%' }, { width: '100%' }], { duration: time, fill: 'forwards' });
    clearTimeout(timer);
    timer = setTimeout(() => { $('progress').hidden = true; }, time);
});

document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && data) UI.post('close'); });
UI.post('ready');
