// Im richtigen Moment drücken, einmal daneben ist Schluss. Für Spindschlösser und für die Arbeit im Labor.
const Lock = (() => {
    let finish = null;

    // Liefert die Zahl der Treffer.
    function play(node, title, subtitle, { pins, seconds }) {
        return new Promise((resolve) => {
            let pin = 0, from = 0, width = 0, speed = 0, start = performance.now(), at = 0, frame = 0;
            const end = start + seconds * 1000;
            const marks = Array.from({ length: pins }, () => el('i'));
            const zone = el('div', { class: 'zone' }), needle = el('div', { class: 'needle' });
            const next = () => {
                width = 17 - pin * 2.5;
                speed = 0.055 + pin * 0.012; // Prozent je Millisekunde
                from = 10 + Math.random() * (80 - width);
                start = performance.now();
                Object.assign(zone.style, { left: `${from}%`, width: `${width}%` });
                marks.forEach((mark, index) => { mark.className = index < pin ? 'set' : index === pin ? 'now' : ''; });
            };
            finish = () => {
                finish = null;
                cancelAnimationFrame(frame);
                document.removeEventListener('keydown', onkey);
                resolve(pin);
            };
            const press = () => {
                if (!finish) return;
                if (at < from || at > from + width) return finish();
                pin += 1;
                if (pin === pins) return finish();
                next();
            };
            const onkey = (event) => { if (event.code === 'Space' && !event.repeat) { event.preventDefault(); press(); } };
            const tick = (now) => {
                if (!finish) return;
                if (now > end) return finish();
                const way = ((now - start) * speed) % 200;
                at = way > 100 ? 200 - way : way;
                needle.style.left = `${at}%`;
                frame = requestAnimationFrame(tick);
            };
            document.addEventListener('keydown', onkey);
            node.replaceChildren(header(title, subtitle), el('div', { class: 'ui-body' }, el('div', { class: 'lock', onpointerdown: press },
                el('div', { class: 'pins' }, marks), el('div', { class: 'slide' }, zone, needle),
                el('p', { class: 'ui-muted' }, 'Drück ', el('span', { class: 'key' }, 'Leertaste'), ' oder klick, wenn der Strich im grünen Feld ist.'))));
            next();
            frame = requestAnimationFrame(tick);
        });
    }
    return { play, stop: () => finish?.() };
})();
