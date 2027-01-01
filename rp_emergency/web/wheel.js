// Das Rad: Ringstücke rund um die Mitte. Die Einträge kommen fertig vom Client.
const SVG = 'http://www.w3.org/2000/svg';
const OUTER = 250, INNER = 92, GAP = 3;

const shape = (tag, props) => {
    const node = document.createElementNS(SVG, tag);
    for (const [name, value] of Object.entries(props)) node.setAttribute(name, value);
    return node;
};
const at = (radius, angle) => [radius * Math.sin(angle), -radius * Math.cos(angle)].map((n) => n.toFixed(1)).join(' ');

function slice(from, to) {
    const out = GAP / OUTER, inn = GAP / INNER;
    const large = to - from > Math.PI ? 1 : 0;
    return `M${at(OUTER, from + out)} A${OUTER} ${OUTER} 0 ${large} 1 ${at(OUTER, to - out)} L${at(INNER, to - inn)} A${INNER} ${INNER} 0 ${large} 0 ${at(INNER, from + inn)} Z`;
}

UI.on('wheel', (data) => {
    const entries = Array.isArray(data.entries) ? data.entries : [];
    const step = (Math.PI * 2) / Math.max(entries.length, 1);
    const svg = shape('svg', { viewBox: '-256 -256 512 512' });
    const labels = entries.map((entry, index) => {
        const middle = index * step;
        const path = shape('path', { d: slice(middle - step / 2, middle + step / 2), class: entry.can ? 'slice' : 'slice slice--off', 'data-id': entry.id });
        if (entry.can) path.addEventListener('click', () => UI.post('wheel', { id: entry.id }));
        svg.append(path);
        const radius = (OUTER + INNER) / 2 / 512 * 100;
        return UI.el('span', { class: `slice-label ${entry.can ? '' : 'slice-label--off'}`, style: `left:${50 + radius * Math.sin(middle)}%;top:${50 - radius * Math.cos(middle)}%` }, entry.label, entry.more && ' …');
    });
    $('wheel').replaceChildren(svg, ...labels, UI.el('button', { class: 'wheel-middle', type: 'button', onclick: () => UI.post('wheel', { id: 'back' }) },
        UI.el('span', {}, data.title), UI.el('span', { class: 'ui-muted note' }, data.back ? 'Zurück' : 'Schließen')));
    $('wheel').hidden = false;
});
document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && !$('wheel').hidden) close(); });
document.addEventListener('contextmenu', (event) => { event.preventDefault(); if (!$('wheel').hidden) UI.post('wheel', { id: 'back' }); });
