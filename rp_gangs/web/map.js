// Spielkarte zum Ziehen und Zoomen. marks: { x, y, label, color }, areas: { id, name, points, color, chosen }
// onpick(gebiet oder undefined) beim Anklicken. edit: Ecken zum Zeichnen { points, onchange }, dann setzt ein Klick eine Ecke
const GameMap = (() => {
    // Nur zur Orientierung, falls die Kacheln des Spiels nicht laden.
    const TOWNS = [['Los Santos', 100, -900], ['Flughafen', -1100, -2900], ['Vinewood', 300, 300], ['Hafen', 900, -3000], ['Del Perro', -1700, -700], ['Sandy Shores', 1850, 3700], ['Grapeseed', 2100, 4900], ['Paleto Bay', -200, 6300], ['Mount Chiliad', 500, 5550], ['Fort Zancudo', -2200, 3200]];
    const view = { x: 100, y: -900, scale: 0.14 }; // Weltpunkt in der Mitte, Pixel je Meter
    let map = null, marks = [], area = null, areas = [], edit = null;
    const SVG = 'http://www.w3.org/2000/svg';
    const X = (x) => area.clientWidth / 2 + (x - view.x) * view.scale, Y = (y) => area.clientHeight / 2 - (y - view.y) * view.scale;
    const middle = (points) => [(Math.min(...points.map((p) => p[0])) + Math.max(...points.map((p) => p[0]))) / 2, (Math.min(...points.map((p) => p[1])) + Math.max(...points.map((p) => p[1]))) / 2];
    const within = (points, x, y) => points.reduce((inside, a, i) => { const b = points[(i || points.length) - 1]; return (a[1] > y) !== (b[1] > y) && x < ((b[0] - a[0]) * (y - a[1])) / (b[1] - a[1]) + a[0] ? !inside : inside; }, false);

    const place = (x, y) => `left:${X(x)}px;top:${Y(y)}px`;
    function draw() {
        if (!area || !map) return;
        view.x = Math.min(map.left + map.columns * map.tile, Math.max(map.left, view.x));
        view.y = Math.min(map.top, Math.max(map.top - map.rows * map.tile, view.y));
        const size = map.tile * view.scale;
        for (const image of area.querySelectorAll('img')) {
            Object.assign(image.style, {
                width: `${size + 1}px`, height: `${size + 1}px`,
                left: `${area.clientWidth / 2 + (map.left + Number(image.dataset.column) * map.tile - view.x) * view.scale}px`,
                top: `${area.clientHeight / 2 - (map.top - Number(image.dataset.row) * map.tile - view.y) * view.scale}px`,
            });
        }
        const shape = ({ points, color, chosen }) => {
            const node = document.createElementNS(SVG, 'polygon');
            node.setAttribute('points', points.map(([x, y]) => `${X(x)},${Y(y)}`).join(' '));
            node.setAttribute('fill', color);
            node.setAttribute('stroke', color);
            if (chosen) node.setAttribute('class', 'chosen');
            return node;
        };
        const svg = document.createElementNS(SVG, 'svg');
        svg.append(...areas.filter((entry) => entry.points.length > 1).map(shape));
        area.querySelector('.map-marks').replaceChildren(svg,
            ...TOWNS.map(([name, x, y]) => el('div', { class: 'mark mark--town', style: place(x, y) }, name)),
            ...marks.map((mark) => el('div', { class: 'mark', style: place(mark.x, mark.y) }, el('i', { style: `background:${mark.color}` }), el('span', {}, mark.label))),
            ...areas.filter((entry) => entry.name && entry.points.length && (view.scale > 0.1 || entry.chosen)).map((entry) => el('div', { class: 'mark mark--area', style: place(...middle(entry.points)) }, entry.name)),
            ...(edit ? edit.points.map((point, index) => el('i', { class: 'corner', style: place(...point), 'data-corner': index })) : []));
    }
    function show(points) { const [x, y] = middle(points); centre(x, y); }
    function centre(x, y) { Object.assign(view, { x, y, scale: Math.max(view.scale, 0.3) }); draw(); }

    function create(data, options = {}) {
        map = data;
        marks = options.marks || [];
        areas = options.areas || [];
        edit = options.edit || null;
        area = el('div', { class: `map ${edit ? 'map--draw' : ''}` }, el('div', {}, (map?.tiles || []).map((tile) => el('img', {
            src: tile.url, alt: '', draggable: 'false', 'data-row': tile.row, 'data-column': tile.column,
            onload: (event) => event.target.closest('.map')?.classList.add('map--tiles'), onerror: (event) => event.target.remove(),
        }))), el('div', { class: 'map-marks' }));
        let drag = null;
        const own = area;
        const world = (event) => {
            const box = own.getBoundingClientRect();
            return [Math.round(view.x + (event.clientX - box.left - box.width / 2) / view.scale), Math.round(view.y - (event.clientY - box.top - box.height / 2) / view.scale)];
        };
        own.addEventListener('pointerdown', (event) => {
            drag = { x: event.clientX, y: event.clientY, way: 0, corner: event.target.dataset.corner };
            own.setPointerCapture(event.pointerId);
        });
        own.addEventListener('pointerup', (event) => {
            const click = drag && drag.way < 5 && drag.corner === undefined;
            drag = null;
            if (!click) return;
            const point = world(event);
            if (edit) { edit.points.push(point); draw(); edit.onchange(); } else options.onpick?.(areas.find((entry) => within(entry.points, ...point)));
        });
        own.addEventListener('pointermove', (event) => {
            if (!drag) return;
            drag.way += Math.abs(event.clientX - drag.x) + Math.abs(event.clientY - drag.y);
            if (drag.corner !== undefined) { edit.points[drag.corner] = world(event); drag.x = event.clientX; drag.y = event.clientY; return draw(); }
            view.x -= (event.clientX - drag.x) / view.scale;
            view.y += (event.clientY - drag.y) / view.scale;
            drag.x = event.clientX;
            drag.y = event.clientY;
            draw();
        });
        own.addEventListener('wheel', (event) => {
            event.preventDefault();
            const box = own.getBoundingClientRect(), dx = event.clientX - box.left - box.width / 2, dy = event.clientY - box.top - box.height / 2;
            const next = Math.min(1.2, Math.max(0.04, view.scale * (event.deltaY < 0 ? 1.25 : 0.8)));
            // Der Punkt unter der Maus bleibt, wo er ist.
            view.x += dx / view.scale - dx / next;
            view.y -= dy / view.scale - dy / next;
            view.scale = next;
            draw();
        }, { passive: false });
        return own;
    }
    return { create, draw, centre, show };
})();
