// Geschicklichkeit beim Behandeln. Jedes Spiel zeichnet auf eine Fläche von 640 x 400 und meldet geschafft oder misslungen.
const Game = (() => {
    const W = 640, H = 400, MAX_SLIPS = 3, LIMIT = 60; // Sekunden
    const TAU = Math.PI * 2;
    const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
    const clamp = (value, low, high) => Math.min(high, Math.max(low, value));
    const random = (low, high) => low + Math.random() * (high - low);

    // Zeichnen ---------------------------------------------------------------------------------------------
    function line(c, points, width, colour, dash = []) {
        c.beginPath();
        points.forEach((p, i) => (i ? c.lineTo(p.x, p.y) : c.moveTo(p.x, p.y)));
        Object.assign(c, { lineWidth: width, strokeStyle: colour, lineCap: 'round', lineJoin: 'round' });
        c.setLineDash(dash); c.stroke(); c.setLineDash([]);
    }
    function disc(c, p, radius, fill, stroke, width = 2) {
        c.beginPath(); c.arc(p.x, p.y, radius, 0, TAU);
        if (fill) { c.fillStyle = fill; c.fill(); }
        if (stroke) { c.lineWidth = width; c.strokeStyle = stroke; c.stroke(); }
    }
    const FRECKLES = Array.from({ length: 46 }, () => ({ x: Math.random() * W, y: Math.random() * H, r: random(.6, 2) }));
    function skin(c) {
        const g = c.createRadialGradient(300, 150, 40, 320, 200, 460);
        g.addColorStop(0, '#d9a684'); g.addColorStop(.6, '#b87f5f'); g.addColorStop(1, '#6e4433');
        c.fillStyle = g; c.fillRect(0, 0, W, H);
        for (const f of FRECKLES) disc(c, f, f.r, 'rgba(92,50,34,.28)');
    }
    // Arm oder Bein quer durchs Bild
    function limb(c) {
        c.fillStyle = '#15171b'; c.fillRect(0, 0, W, H);
        const g = c.createLinearGradient(0, 120, 0, 290);
        g.addColorStop(0, '#8d5d46'); g.addColorStop(.35, '#d6a27f'); g.addColorStop(.7, '#b57c5d'); g.addColorStop(1, '#63402f');
        c.beginPath(); c.moveTo(-10, 128); c.bezierCurveTo(160, 112, 330, 126, 650, 148); c.lineTo(650, 262); c.bezierCurveTo(400, 280, 200, 300, -10, 286); c.closePath();
        c.fillStyle = g; c.fill();
    }
    function wound(c, x, y, rx, ry) {
        const g = c.createRadialGradient(x, y, 2, x, y, Math.max(rx, ry));
        g.addColorStop(0, '#2b0508'); g.addColorStop(.55, '#6d1014'); g.addColorStop(1, 'rgba(140,40,34,0)');
        c.save(); c.translate(x, y); c.scale(1, ry / rx); c.translate(-x, -y); disc(c, { x, y }, rx, g); c.restore();
    }
    function gauge(c, value, low, high, label) {
        const x = 590, y = 50, h = 300;
        c.fillStyle = 'rgba(12,14,18,.8)'; c.fillRect(x - 8, y - 8, 34, h + 16);
        c.fillStyle = 'rgba(62,207,152,.55)'; c.fillRect(x, y + h * (1 - high), 18, h * (high - low));
        const top = y + h * (1 - clamp(value, 0, 1));
        c.fillStyle = '#eceef2'; c.fillRect(x - 5, top - 2, 28, 4);
        c.fillStyle = '#eceef2'; c.font = '13px sans-serif'; c.textAlign = 'right'; c.fillText(label, x + 26, y + h + 28);
    }

    // Spiele: text (Anleitung), frame(c, now, dt), optional move, down, up, key --------------------------------

    // Verband: gleichmäßig um Arm oder Bein wickeln
    function bandage(g) {
        const centre = { x: 300, y: 205 }, TURNS = 4;
        let angle = null, total = 0, speed = 0, since = 0;
        return {
            text: 'Kreise mit der Maus um die Wunde und wickle den Verband gleichmäßig fest.',
            pilot: () => ({ centre, turns: TURNS }),
            move(p) {
                const radius = dist(p, centre), now = Math.atan2(p.y - centre.y, p.x - centre.x);
                if (radius < 45 || radius > 195) { angle = null; return; }
                if (angle !== null) {
                    let step = now - angle;
                    if (step > Math.PI) step -= TAU; else if (step < -Math.PI) step += TAU;
                    total += step; since += Math.abs(step);
                }
                angle = now;
            },
            frame(c, now, dt) {
                speed = speed * .9 + (since / Math.max(dt, .001)) * .1; since = 0;
                if (speed > 13) { g.slip('Zu schnell, der Verband rutscht.'); total *= .7; speed = 0; }
                const progress = clamp(Math.abs(total) / (TAU * TURNS), 0, 1);
                limb(c); wound(c, centre.x, centre.y, 42, 26);
                const bands = Math.ceil(progress * 12);
                for (let i = 0; i < bands; i += 1) {
                    const x = centre.x - 78 + (i * 5 % 12) * 14, lean = i % 2 ? 16 : -16;
                    const cloth = c.createLinearGradient(0, 117, 0, 290); cloth.addColorStop(0, '#a8a294'); cloth.addColorStop(.35, i % 2 ? '#f2eee4' : '#e6e0d3'); cloth.addColorStop(1, '#8f897c'); c.fillStyle = cloth; c.strokeStyle = 'rgba(90,80,66,.45)'; c.lineWidth = 1;
                    c.beginPath(); c.moveTo(x + lean, 117); c.lineTo(x + 30 + lean, 117); c.lineTo(x + 30 - lean, 290); c.lineTo(x - lean, 290); c.closePath(); c.fill(); c.stroke();
                }
                c.beginPath(); c.arc(centre.x, centre.y, 130, 0, TAU); c.strokeStyle = 'rgba(236,238,242,.16)'; c.lineWidth = 30; c.stroke();
                if (angle !== null) { const p = { x: centre.x + Math.cos(angle) * 130, y: centre.y + Math.sin(angle) * 130 }; disc(c, p, 17, '#efeade', '#a89f8c', 3); disc(c, p, 6, '#a89f8c'); }
                gauge(c, speed / 14, .2, .8, 'Tempo');
                g.progress(progress);
                if (progress >= 1) g.done(true);
            },
        };
    }

    // Pinzette: durch den Wundkanal zur Kugel und wieder heraus, ohne den Rand zu berühren
    function forceps(g) {
        const path = [{ x: 70, y: 320 }, { x: 170, y: 300 }, { x: 235, y: 205 + random(-25, 25) }, { x: 345, y: 190 + random(-20, 20) }, { x: 420, y: 265 + random(-20, 20) }, { x: 545, y: 130 }];
        const REACH = 21, end = path[path.length - 1], start = path[0];
        let inside = false, held = false, tip = { ...start }, mouse = { ...start };
        const gap = (p) => Math.min(...path.slice(1).map((b, i) => {
            const a = path[i], t = clamp(((p.x - a.x) * (b.x - a.x) + (p.y - a.y) * (b.y - a.y)) / dist(a, b) ** 2, 0, 1);
            return dist(p, { x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t });
        }));
        return {
            text: 'Klick auf die Öffnung, führe die Pinzette zur Kugel, klick sie an und zieh sie heraus. Nicht den Rand berühren.',
            pilot: () => ({ path }),
            move(p) { mouse = p; },
            down(p) {
                if (!inside && dist(p, start) < 26) { inside = true; mouse = p; } else if (inside && !held && dist(tip, end) < 22) held = true;
            },
            frame(c, now) {
                const tremor = { x: Math.sin(now * 9) * 2.2 + Math.sin(now * 23), y: Math.cos(now * 11) * 2.2 };
                tip = inside ? { x: mouse.x + tremor.x, y: mouse.y + tremor.y } : start;
                if (inside && gap(tip) > REACH) { g.slip('Du hast den Wundrand berührt.'); inside = held = false; }
                if (held && dist(tip, start) < 18) { g.progress(1); return g.done(true); }
                g.progress(held ? .55 + .45 * clamp(1 - dist(tip, start) / dist(start, end), 0, 1) : inside ? .5 * clamp(1 - dist(tip, end) / dist(start, end), 0, 1) : 0);
                skin(c);
                line(c, path, 64, 'rgba(120,34,30,.5)'); line(c, path, 48, '#7c1a1c'); line(c, path, 40, '#3a070b'); line(c, path, 14, 'rgba(150,40,44,.25)');
                const bullet = held ? tip : end;
                c.save(); c.translate(bullet.x, bullet.y); c.rotate(-.7);
                const metal = c.createLinearGradient(0, -8, 0, 8); metal.addColorStop(0, '#f2d493'); metal.addColorStop(.5, '#b98b43'); metal.addColorStop(1, '#6d4c1e');
                c.fillStyle = metal; c.beginPath(); c.ellipse(4, 0, 13, 7.5, 0, 0, TAU); c.fill(); c.restore();
                if (!inside) disc(c, start, 24 + Math.sin(now * 5) * 2, null, '#eceef2', 3);
                const jaw = held ? 5 : 10, grip = { x: tip.x - 170, y: tip.y + 190 };
                for (const side of [-1, 1]) {
                    const bend = { x: tip.x - 60 + side * jaw, y: tip.y + 62 + side * jaw };
                    line(c, [{ x: tip.x + side * jaw * .6, y: tip.y + side * jaw * .6 }, bend, { x: grip.x + side * 14, y: grip.y + side * 14 }], 8, '#5d646d');
                    line(c, [{ x: tip.x + side * jaw * .6, y: tip.y + side * jaw * .6 }, bend, { x: grip.x + side * 14, y: grip.y + side * 14 }], 4, '#cdd4db');
                }
            },
        };
    }

    // Nähen: die Einstiche der Reihe nach genau treffen, bevor der Ring zu ist
    function suture(g) {
        const COUNT = 10, TIME = 2.4, points = [];
        for (let i = 0; i < COUNT; i += 1) points.push({ x: 130 + Math.floor(i / 2) * 92 + random(-8, 8) + (i % 2) * 22, y: 200 + Math.sin(i / 2) * 16 + (i % 2 ? 42 : -42) + random(-7, 7) });
        let next = 0, left = TIME, needle = { x: 60, y: 60 };
        return {
            text: 'Setz die Nadel der Reihe nach genau in die markierten Punkte, bevor sich der Ring schließt.',
            pilot: () => ({ points, next }),
            move(p) { needle = p; },
            down(p) {
                if (dist(p, points[next]) <= 13) { next += 1; left = TIME; } else { g.slip('Daneben gestochen.'); left = TIME; }
            },
            frame(c, now, dt) {
                g.progress(next / COUNT);
                skin(c);
                const open = 1 - next / COUNT * .75;
                c.beginPath(); c.moveTo(80, 200); c.bezierCurveTo(200, 200 - 46 * open, 400, 200 - 30 * open, 560, 206); c.bezierCurveTo(400, 210 + 40 * open, 200, 204 + 40 * open, 80, 200);
                c.fillStyle = '#4a0a0e'; c.fill(); c.strokeStyle = '#98403a'; c.lineWidth = 5; c.stroke();
                if (next > 0) line(c, [...points.slice(0, next), ...(next < COUNT ? [needle] : [])], 2.5, '#14161b');
                points.forEach((p, i) => { if (i < next) disc(c, p, 4, '#1a1d22'); });
                if (next >= COUNT) return g.done(true);
                left -= dt;
                if (left <= 0) { g.slip('Zu langsam, der Faden ist locker.'); left = TIME; }
                disc(c, points[next], 13, 'rgba(236,238,242,.22)', '#eceef2', 2);
                c.beginPath(); c.arc(points[next].x, points[next].y, 20, -Math.PI / 2, -Math.PI / 2 + TAU * clamp(left / TIME, 0, 1)); c.strokeStyle = left < .8 ? '#f27a7a' : '#3ecf98'; c.lineWidth = 4; c.stroke();
                c.beginPath(); c.arc(needle.x + 17, needle.y - 17, 24, Math.PI * .75, Math.PI * 1.85); c.strokeStyle = '#4c535c'; c.lineWidth = 6; c.stroke(); c.strokeStyle = '#e3e8ed'; c.lineWidth = 3; c.stroke();
            },
        };
    }

    // Schiene: erst den Knochen gerade richten, dann drei Gurte richtig festziehen
    function splint(g) {
        const offset = random(14, 24) * (Math.random() < .5 ? -1 : 1), LOW = .6, HIGH = .82;
        let pulling = false, angle = offset, mouse = { x: 320, y: 200 }, steady = 0, straight = false, straps = 0, pressure = 0;
        return {
            text: 'Halte die Maustaste und richte den Knochen gerade. Halt ihn kurz ruhig.',
            pilot: () => ({ straight, straps, pressure, aim: 320 - offset * 8 }),
            move(p) { mouse = p; },
            down() { pulling = true; },
            up() {
                if (straight && pulling && pressure > .05) {
                    if (pressure >= LOW && pressure <= HIGH) straps += 1; else g.slip(pressure < LOW ? 'Der Gurt ist zu locker.' : 'Der Gurt ist zu fest.');
                    pressure = 0;
                }
                pulling = false;
            },
            frame(c, now, dt) {
                if (!straight) {
                    const aim = pulling ? offset + (mouse.x - 320) / 8 + Math.sin(now * 2.3) * .8 : offset;
                    angle += (aim - angle) * Math.min(1, dt * 7);
                    steady = pulling && Math.abs(angle) < 3 ? steady + dt : Math.max(0, steady - dt * 2);
                    if (steady >= 1.2) { straight = true; angle = 0; pulling = false; g.text('Halte die Maustaste, um den Gurt festzuziehen, und lass im grünen Bereich los.'); }
                } else if (pulling) {
                    pressure += dt * .62;
                    if (pressure >= 1) { g.slip('Der Gurt ist zu fest.'); pressure = 0; pulling = false; }
                }
                g.progress(straight ? .4 + straps * .2 : clamp(steady / 1.2, 0, 1) * .4);
                limb(c);
                const bone = (dx, turn) => {
                    c.save(); c.translate(300, 205); c.rotate(turn); c.globalAlpha = .9; c.fillStyle = '#efe6d2'; c.strokeStyle = '#a5967a'; c.lineWidth = 2;
                    c.beginPath(); c.roundRect(dx < 0 ? -230 : 4, -13, 226, 26, 12); c.fill(); c.stroke();
                    for (const y of [-11, 11]) { c.beginPath(); c.arc(dx * 222, y, 15, 0, TAU); c.fill(); }
                    c.restore();
                };
                bone(-1, 0); bone(1, angle * Math.PI / 180);
                if (!straight) {
                    line(c, [{ x: 300, y: 205 }, { x: 560, y: 205 }], 2, Math.abs(angle) < 3 ? '#3ecf98' : 'rgba(236,238,242,.5)', [8, 8]);
                } else {
                    c.globalAlpha = .88; c.fillStyle = '#e2662f'; c.beginPath(); c.roundRect(90, 240, 430, 46, 12); c.fill(); c.beginPath(); c.roundRect(90, 120, 430, 40, 12); c.fill(); c.globalAlpha = 1;
                    [150, 290, 430].forEach((x, i) => {
                        const tight = i < straps ? 0 : i === straps ? 22 * (1 - pressure) : 22;
                        if (i <= straps) { c.fillStyle = i < straps ? '#1c1f25' : '#3a3f48'; c.beginPath(); c.roundRect(x, 110 - tight, 36, 186 + tight * 2, 8); c.fill(); c.fillStyle = '#8b929c'; c.fillRect(x + 4, 196, 28, 14); }
                    });
                    gauge(c, pressure, LOW, HIGH, 'Zug');
                }
                if (straps >= 3) g.done(true);
            },
        };
    }

    // Brandsalbe: die ganze Verbrennung sanft bestreichen
    function gel(g) {
        const cells = [], CELL = 20, centre = { x: 310, y: 200 }, edge = (a) => 1 + Math.sin(a * 3) * .13 + Math.cos(a * 5) * .08;
        const blisters = Array.from({ length: 26 }, () => { const a = random(0, TAU), far = Math.sqrt(Math.random()) * .85 * edge(a); return { x: centre.x + Math.cos(a) * 185 * far, y: centre.y + Math.sin(a) * 118 * far, r: random(4, 11) }; });
        for (let x = 110; x <= 510; x += CELL) for (let y = 70; y <= 330; y += CELL) {
            if (Math.hypot((x - centre.x) / 185, (y - centre.y) / 118) < edge(Math.atan2((y - centre.y) / 118, (x - centre.x) / 185))) cells.push({ x, y, on: false });
        }
        let pressing = false, last = null, moved = 0, speed = 0;
        const strokes = [];
        return {
            text: 'Halte die Maustaste und verteile die Salbe sanft auf der ganzen Verbrennung.',
            pilot: () => ({ cells }),
            down(p) { pressing = true; last = p; strokes.push([p]); this.cover(p); },
            up() { pressing = false; last = null; },
            cover(p) { for (const cell of cells) if (dist(cell, p) < 30) cell.on = true; },
            move(p) {
                if (!pressing) return;
                const steps = Math.ceil(dist(p, last) / 12);
                for (let i = 1; i <= steps; i += 1) this.cover({ x: last.x + (p.x - last.x) * i / steps, y: last.y + (p.y - last.y) * i / steps });
                moved += dist(p, last); last = p; strokes[strokes.length - 1].push(p);
            },
            frame(c, now, dt) {
                speed = speed * .88 + (moved / Math.max(dt, .001)) * .12; moved = 0;
                if (speed > 1500) { g.slip('Zu grob, das tut weh.'); speed = 0; pressing = false; }
                skin(c);
                [[1.14, 'rgba(190,70,50,.45)'], [1.02, 'rgba(178,44,34,.7)'], [.68, 'rgba(140,24,22,.55)']].forEach(([size, colour]) => {
                    c.beginPath();
                    for (let a = 0; a <= TAU + .05; a += .1) { const e = edge(a) * size; c.lineTo(centre.x + Math.cos(a) * 185 * e, centre.y + Math.sin(a) * 118 * e); }
                    c.fillStyle = colour; c.fill();
                });
                for (const b of blisters) { disc(c, b, b.r, 'rgba(240,186,150,.5)', 'rgba(110,24,20,.45)', 1); disc(c, { x: b.x - b.r * .3, y: b.y - b.r * .35 }, b.r * .22, 'rgba(255,245,235,.6)'); }
                for (const stroke of strokes) { if (stroke.length === 1) disc(c, stroke[0], 27, 'rgba(226,240,246,.3)'); else line(c, stroke, 54, 'rgba(226,240,246,.3)'); }
                if (last) disc(c, last, 27, null, 'rgba(255,255,255,.7)', 2);
                const share = cells.filter((cell) => cell.on).length / cells.length;
                g.progress(share / .96);
                gauge(c, speed / 1600, .05, .7, 'Druck');
                if (share >= .96) g.done(true);
            },
        };
    }

    // Herzdruckmassage: 110 Schläge je Minute
    function cpr(g) {
        const BEAT = 60 / 110, COUNT = 22, NEED = 16, WINDOW = .15;
        let begin = null, hits = 0, judged = 0, pressed = {}, depth = 0, flash = null;
        const press = (now) => {
            if (begin === null) return;
            depth = 1;
            const index = Math.round((now - begin) / BEAT), off = (now - begin) - index * BEAT;
            if (index < 0 || index >= COUNT || pressed[index]) return;
            pressed[index] = true;
            const good = Math.abs(off) <= WINDOW;
            if (good) hits += 1;
            flash = { text: good ? 'Gut' : off < 0 ? 'Zu früh' : 'Zu spät', good, until: now + .4 };
        };
        return {
            text: 'Drück im Takt: Leertaste oder Maustaste, immer wenn sich die Kreise treffen.',
            pilot: () => ({ begin, beat: BEAT, count: COUNT }),
            down(p, now) { press(now); }, key(now) { press(now); },
            frame(c, now, dt) {
                if (begin === null) begin = now + 1.6;
                depth = Math.max(0, depth - dt * 5);
                const at = (now - begin) / BEAT;
                judged = clamp(Math.floor(at + .5), 0, COUNT);
                g.progress(judged / COUNT);
                c.fillStyle = '#15171b'; c.fillRect(0, 0, W, H);
                const push = depth * 16;
                const g1 = c.createLinearGradient(0, 120, 0, 330); g1.addColorStop(0, '#d6a27f'); g1.addColorStop(1, '#7a4f3b');
                c.beginPath(); c.moveTo(30, 400); c.bezierCurveTo(70, 190, 190, 150, 255, 176 + push); c.quadraticCurveTo(320, 196 + push * 1.6, 385, 176 + push); c.bezierCurveTo(450, 150, 570, 190, 610, 400); c.closePath(); c.fillStyle = g1; c.fill();
                line(c, [{ x: 320, y: 225 + push }, { x: 320, y: 385 }], 2, 'rgba(70,38,26,.5)');
                const y = 176 + push * 1.5; // gestreckte Arme, zwei Hände übereinander
                for (const side of [-1, 1]) {
                    line(c, [{ x: 320 + side * 92, y: -20 }, { x: 320 + side * 46, y: y - 88 }, { x: 320 + side * 12, y: y - 14 }], 42, 'rgba(0,0,0,.35)');
                    line(c, [{ x: 320 + side * 92, y: -20 }, { x: 320 + side * 46, y: y - 88 }], 40, '#a5342c');
                    line(c, [{ x: 320 + side * 44, y: y - 84 }, { x: 320 + side * 10, y: y - 12 }], 30, side < 0 ? '#c08a6b' : '#cf9a78');
                }
                [['#b98365', 8], ['#cf9a78', -8]].forEach(([colour, dy]) => {
                    for (let finger = 0; finger < 4; finger += 1) line(c, [{ x: 292 + finger * 19, y: y + dy - 4 }, { x: 290 + finger * 20, y: y + dy + 15 }], 15, colour);
                    c.fillStyle = colour; c.beginPath(); c.roundRect(282, y + dy - 20, 76, 28, 13); c.fill();
                    c.strokeStyle = 'rgba(70,38,26,.45)'; c.lineWidth = 1.5; for (let finger = 0; finger < 3; finger += 1) { c.beginPath(); c.moveTo(301 + finger * 19, y + dy); c.lineTo(300 + finger * 20, y + dy + 19); c.stroke(); }
                });
                const heart = { x: 104, y: 112 }, phase = at - Math.floor(at);
                disc(c, heart, 24, flash && flash.until > now ? (flash.good ? 'rgba(62,207,152,.6)' : 'rgba(242,122,122,.6)') : 'rgba(236,238,242,.14)', '#eceef2', 3);
                if (at > -3 && judged < COUNT) disc(c, heart, 24 + 48 * (1 - phase), null, '#5a92f5', 4);
                c.fillStyle = '#eceef2'; c.textAlign = 'center'; c.font = '600 18px sans-serif';
                if (flash && flash.until > now) c.fillText(flash.text, 104, 30);
                c.font = '15px sans-serif'; c.fillText(at < -.5 ? 'Gleich geht es los' : `${hits} im Takt`, 536, 118);
                if (at > COUNT - .3) g.done(hits >= NEED, hits >= NEED ? null : 'Du warst zu selten im Takt.');
            },
        };
    }

    const GAMES = { bandage, forceps, suture, splint, gel, cpr };
    let current = null;

    // Liefert { ok, slips, aborted }
    function run(kind, title) {
        stop();
        return new Promise((resolve) => {
            const node = document.getElementById('game'), canvas = UI.el('canvas', { width: W * 2, height: H * 2, 'aria-label': title });
            const text = UI.el('p', { class: 'game__text' }), alert_ = UI.el('p', { class: 'game__alert', role: 'status' }), fill = UI.el('div');
            const marks = UI.el('div', { class: 'game__slips', 'aria-label': 'Fehler' }, Array.from({ length: kind === 'cpr' ? 0 : MAX_SLIPS }, () => UI.el('i')));
            const state = { kind, slips: 0, over: false, lastSlip: -9, now: 0 };
            const finish = (ok, aborted = false) => {
                if (current !== state) return;
                current = null;
                cancelAnimationFrame(state.frame);
                node.hidden = true; node.replaceChildren();
                document.body.classList.remove('playing');
                resolve({ ok, slips: state.slips, aborted });
            };
            const g = {
                text: (value) => { text.textContent = value; },
                progress: (value) => { fill.style.width = `${clamp(value, 0, 1) * 100}%`; },
                slip(message) {
                    if (state.over || state.now - state.lastSlip < .8) return;
                    state.lastSlip = state.now; state.slips += 1;
                    alert_.textContent = message;
                    marks.children[state.slips - 1]?.classList.add('on');
                    canvas.animate([{ transform: 'translateX(-6px)' }, { transform: 'translateX(6px)' }, { transform: 'none' }], { duration: 160 });
                    if (state.slips >= MAX_SLIPS) g.done(false, message);
                },
                // Das Ergebnis bleibt einen Moment stehen.
                done(ok, message) {
                    if (state.over) return;
                    state.over = true;
                    alert_.textContent = ok ? 'Geschafft.' : message || 'Das ging daneben.';
                    alert_.classList.toggle('good', ok);
                    setTimeout(() => finish(ok), 800);
                },
            };
            const game = GAMES[kind](g);
            Object.assign(state, { finish, game, pilot: game.pilot });
            current = state;
            const point = (event) => { const box = canvas.getBoundingClientRect(); return { x: (event.clientX - box.left) / box.width * W, y: (event.clientY - box.top) / box.height * H }; };
            const live = (fn) => (event) => { if (!state.over) fn(point(event)); };
            const clock = () => (performance.now() - state.start) / 1000;
            canvas.addEventListener('pointermove', live((p) => game.move?.(p)));
            canvas.addEventListener('pointerdown', (event) => { canvas.setPointerCapture(event.pointerId); live((p) => game.down?.(p, clock()))(event); });
            canvas.addEventListener('pointerup', live((p) => game.up?.(p)));
            state.key = () => { if (!state.over) game.key?.(clock()); };
            g.text(game.text);
            node.replaceChildren(UI.el('header', { class: 'ui-header' }, UI.el('div', { class: 'ui-heading' }, UI.el('h1', { class: 'ui-title' }, title)), marks), canvas,
                UI.el('div', { class: 'game__foot' }, UI.el('div', { class: 'bar' }, fill), text, UI.el('div', { class: 'game__line' }, alert_, UI.el('span', { class: 'ui-muted' }, UI.el('span', { class: 'key' }, 'Esc'), ' Abbrechen'))));
            node.hidden = false;
            document.body.classList.add('playing');
            const c = canvas.getContext('2d');
            c.scale(2, 2);
            state.start = performance.now();
            const tick = () => {
                if (current !== state) return;
                const now = clock(), dt = Math.min(.1, now - state.now);
                state.now = now;
                if (!state.over) { game.frame(c, now, dt); if (now > LIMIT) g.done(false, 'Das hat zu lange gedauert.'); }
                state.frame = requestAnimationFrame(tick);
            };
            state.frame = requestAnimationFrame(tick);
        });
    }
    function stop() { current?.finish(false, true); }

    document.addEventListener('keydown', (event) => {
        if (!current) return;
        if (event.key === 'Escape') { event.stopImmediatePropagation(); stop(); } else if (event.code === 'Space' && !event.repeat) { event.preventDefault(); current.key(); }
    }, true);
    // pilot und clock nur für die Tests
    return { run, stop, pilot: () => current?.pilot?.(), clock: () => (performance.now() - current.start) / 1000 };
})();
