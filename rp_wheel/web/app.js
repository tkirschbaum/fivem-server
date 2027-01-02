// Ringstücke rund um die Mitte. Die Einträge kommen fertig vom Client.
const { el } = UI;
const SVG = 'http://www.w3.org/2000/svg';
const OUTER = 250, INNER = 96, GAP = 3;
const wheel = document.getElementById('wheel');

// Symbole, die es in rp_ui nicht gibt
const ICONS = {
    car: '<path d="M4 16.500v-3.500l2-5.500A2 2 0 0 1 7.900 6h8.200A2 2 0 0 1 18 7.500l2 5.500v3.500zM4 13h16M6 16.500V19M18 16.500V19M7.500 14.800h.1M16.500 14.800h.1"/>',
    card: '<rect x="3" y="5.500" width="18" height="13" rx="2"/><circle cx="8.500" cy="11" r="2"/><path d="M5.500 15.800c.5-1.500 1.600-2.300 3-2.300s2.500.8 3 2.300M14.500 10h4M14.500 13.500h4"/>',
    badge: '<path d="m12 3 2.400 2 3.100-.2.700 3 2.600 1.700-1.200 2.900 1.200 2.900-2.600 1.700-.7 3-3.100-.2L12 21.800l-2.400-2-3.100.2-.7-3-2.600-1.700 1.200-2.900L3.200 9.500l2.600-1.700.7-3 3.100.2z"/><path d="m9 12.300 2.200 2.200 4-4.300"/>',
    cuffs: '<circle cx="7" cy="14.500" r="4"/><circle cx="17" cy="14.500" r="4"/><path d="M10 11.800 12 10l2 1.800M7 10.500V8.500M17 10.500V8.500"/>',
    walk: '<circle cx="12.500" cy="4.500" r="1.750"/><path d="m8 11 3.500-3 2.500 1 1.500 3 2.500 1M11.500 8.500 10.500 14l3 2.500 1 4.500M10.500 14l-1 3.500L6.500 21"/>',
    door: '<path d="M5 20V9.500L11 4h8v16zM5 11.500h14M15.500 14.500h1.500"/>',
    seat: '<path d="M7.500 4h3l2 10h5.500v3.500H9zM9 17.500V20.500M17 17.500v3"/>',
    engine: '<path d="M12 3.500V12"/><path d="M7 6.700a7.500 7.500 0 1 0 10 0"/>',
    computer: '<rect x="3.500" y="5" width="17" height="11" rx="1.500"/><path d="M9 20h6M12 16v4"/>',
    tow: '<path d="M3 16.500V7l8 5.500M3 16.500h18v-4h-5l-2-4h-3v8"/><circle cx="7" cy="18" r="1.750"/><circle cx="17" cy="18" r="1.750"/>',
    jail: '<path d="M4 4h16M4 20h16M6.500 4v16M12 4v16M17.500 4v16"/>',
    handsup: '<circle cx="12" cy="7" r="2.250"/><path d="M5 4v5l4 3h6l4-3V4M9 12v8.500M15 12v8.500"/>',
    sit: '<circle cx="9" cy="5" r="2"/><path d="M9 9v6h6v5M9 15v5.500M9 11.500h4.500"/>',
    lean: '<circle cx="11" cy="5" r="2"/><path d="M18 3v18M11 8.500l4 5.500M11 8.500 9 14l1 6.500M12.500 11.500h4.500"/>',
};
function icon(name) {
    const node = UI.icon(name);
    if (ICONS[name]) node.innerHTML = ICONS[name];
    return node;
}

const shape = (tag, props) => {
    const node = document.createElementNS(SVG, tag);
    for (const [name, value] of Object.entries(props)) node.setAttribute(name, value);
    return node;
};
const at = (radius, angle) => [radius * Math.sin(angle), -radius * Math.cos(angle)].map((n) => n.toFixed(1)).join(' ');
function slice(from, to) {
    const out = GAP / OUTER, inn = GAP / INNER, large = to - from > Math.PI ? 1 : 0;
    return `M${at(OUTER, from + out)} A${OUTER} ${OUTER} 0 ${large} 1 ${at(OUTER, to - out)} L${at(INNER, to - inn)} A${INNER} ${INNER} 0 ${large} 0 ${at(INNER, from + inn)} Z`;
}

let page = null;    // { entries, title, back }
let hovered = null; // id

function mark() {
    const entry = page.entries.find((other) => other.id === hovered);
    for (const node of wheel.querySelectorAll('[data-id]')) {
        const on = node.dataset.id === hovered;
        if (node.tagName === 'path') node.classList.toggle('slice--on', on);
        else node.classList.toggle('label--on', on && !entry?.off);
    }
    wheel.querySelector('.middle strong').textContent = entry ? entry.label : page.title;
    wheel.querySelector('.middle span').textContent = entry?.off || (entry ? (entry.more ? 'Öffnen' : 'Auswählen') : page.back ? 'Zurück' : 'Schließen');
}

UI.on('wheel', (data) => {
    page = { ...data, entries: Array.isArray(data.entries) ? data.entries : [] };
    const step = (Math.PI * 2) / Math.max(page.entries.length, 1);
    const svg = shape('svg', { viewBox: '-256 -256 512 512' });
    const labels = page.entries.map((entry, index) => {
        const middle = index * step;
        const path = shape('path', { d: slice(middle - step / 2, middle + step / 2), class: entry.off ? 'slice slice--off' : 'slice', 'data-id': entry.id });
        path.addEventListener('pointerenter', () => { hovered = entry.id; mark(); });
        path.addEventListener('pointerleave', () => { if (hovered === entry.id) { hovered = null; mark(); } });
        if (!entry.off) path.addEventListener('click', () => { hovered = null; UI.post('select', { id: entry.id }); });
        svg.append(path);
        const radius = ((OUTER + INNER) / 2 / 512) * 100;
        return el('span', { class: `label ${entry.off ? 'label--off' : ''}`, 'data-id': entry.id, style: `left:${50 + radius * Math.sin(middle)}%;top:${50 - radius * Math.cos(middle)}%` }, icon(entry.icon || 'next'), entry.label);
    });
    wheel.replaceChildren(svg, ...labels, el('button', { class: 'middle', type: 'button', onclick: () => UI.post('back') }, el('strong'), el('span')));
    wheel.hidden = false;
    mark();
});
UI.on('close', () => { wheel.hidden = true; hovered = null; });

document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && !wheel.hidden) UI.post('close'); });
document.addEventListener('contextmenu', (event) => { event.preventDefault(); if (!wheel.hidden) UI.post('back'); });
UI.post('ready');
