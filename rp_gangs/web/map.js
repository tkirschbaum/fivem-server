// Spielkarte zum Ziehen und Zoomen. marks: { x, y, label, color }
const GameMap = (() => {
    // Nur zur Orientierung, falls die Kacheln des Spiels nicht laden.
    const TOWNS = [['Los Santos', 100, -900], ['Flughafen', -1100, -2900], ['Vinewood', 300, 300], ['Hafen', 900, -3000], ['Del Perro', -1700, -700], ['Sandy Shores', 1850, 3700], ['Grapeseed', 2100, 4900], ['Paleto Bay', -200, 6300], ['Mount Chiliad', 500, 5550], ['Fort Zancudo', -2200, 3200]];
    const view = { x: 100, y: -900, scale: 0.14 }; // Weltpunkt in der Mitte, Pixel je Meter
    let map = null, marks = [], area = null;

    const place = (x, y) => `left:${area.clientWidth / 2 + (x - view.x) * view.scale}px;top:${area.clientHeight / 2 - (y - view.y) * view.scale}px`;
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
        area.querySelector('.map-marks').replaceChildren(
            ...TOWNS.map(([name, x, y]) => el('div', { class: 'mark mark--town', style: place(x, y) }, name)),
            ...marks.map((mark) => el('div', { class: 'mark', style: place(mark.x, mark.y) }, el('i', { style: `background:${mark.color}` }), el('span', {}, mark.label))));
    }
    function centre(x, y) { Object.assign(view, { x, y, scale: Math.max(view.scale, 0.3) }); draw(); }

    function create(data, list) {
        map = data;
        marks = list;
        area = el('div', { class: 'map' }, el('div', {}, (map?.tiles || []).map((tile) => el('img', {
            src: tile.url, alt: '', draggable: 'false', 'data-row': tile.row, 'data-column': tile.column,
            onload: (event) => event.target.closest('.map')?.classList.add('map--tiles'), onerror: (event) => event.target.remove(),
        }))), el('div', { class: 'map-marks' }));
        let drag = null;
        const own = area;
        own.addEventListener('pointerdown', (event) => { drag = { x: event.clientX, y: event.clientY }; own.setPointerCapture(event.pointerId); });
        own.addEventListener('pointerup', () => { drag = null; });
        own.addEventListener('pointermove', (event) => {
            if (!drag) return;
            view.x -= (event.clientX - drag.x) / view.scale;
            view.y += (event.clientY - drag.y) / view.scale;
            drag = { x: event.clientX, y: event.clientY };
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
    return { create, draw, centre };
})();
