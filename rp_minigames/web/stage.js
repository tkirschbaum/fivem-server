// Die Bühne: Leinwand, Bilder, Maus, Töne und gemeinsame Bausteine der Minispiele.
// Ein Spiel ist eine Funktion (stage, options) => { help, lives, cursor, update(dt), draw(ctx), down(), up(), done(), end() }.
// Gerechnet wird immer auf 1000 x 560, egal wie groß das Fenster ist.
const Games = {};
const Stage = (() => {
    const W = 1000, H = 560;
    const canvas = document.getElementById('canvas'), ctx = canvas.getContext('2d');
    const ITEMS = ['plant_pot', 'scissors', 'watering_can', 'weed_bud', 'weed_bag', 'coca_leaves', 'coca_paste', 'coke_powder', 'coke_brick', 'tape', 'mallet', 'meth_tray', 'meth_crystal', 'drying_tray', 'soil'];
    const images = {};
    function image(name) {
        if (images[name]) return images[name];
        const img = new Image();
        img.src = ITEMS.includes(name) ? `https://cfx-nui-rp_inventory/web/items/${name}.webp` : `img/${name}.webp`;
        images[name] = img;
        return img;
    }
    const ready = (names) => Promise.all(names.map((name) => { const img = image(name); return img.complete ? null : new Promise((done) => { img.addEventListener('load', done, { once: true }); img.addEventListener('error', done, { once: true }); }); }));

    const mouse = { x: W / 2, y: H / 2, down: false, speed: 0 };
    const probe = {}; // Zustand des laufenden Spiels für tests/rp_minigames
    const clamp = (value, low, high) => Math.max(low, Math.min(high, value));
    const lerp = (a, b, t) => a + (b - a) * t;
    const random = (low, high) => low + Math.random() * (high - low);
    const near = (ax, ay, bx, by) => Math.hypot(ax - bx, ay - by);

    function resize() {
        const box = canvas.getBoundingClientRect(), scale = window.devicePixelRatio || 1;
        canvas.width = Math.round(box.width * scale); canvas.height = Math.round(box.height * scale);
    }
    function point(event) {
        const box = canvas.getBoundingClientRect();
        mouse.x = clamp((event.clientX - box.left) / box.width * W, 0, W);
        mouse.y = clamp((event.clientY - box.top) / box.height * H, 0, H);
    }

    // Malen ------------------------------------------------------------------------------------------------

    const color = (name) => getComputedStyle(document.documentElement).getPropertyValue(`--ui-${name}`).trim();
    const C = { green: color('green') || '#3ecf98', red: color('red') || '#f27a7a', blue: color('blue') || '#5a92f5', bg: color('bg') || '#16181d', line: color('line') || '#2c3038', text: color('text') || '#eceef2', muted: color('muted') || '#9ba2ae' };

    // Bild mit Mittelpunkt x, y. Größe über w oder h. shadow: weicher Schatten auf dem Tisch, pivot: Drehpunkt als Anteil
    function sprite(name, x, y, { w, h, rot = 0, alpha = 1, shadow = 0, flip = false, pivot = [0.5, 0.5] } = {}) {
        const img = image(name);
        if (!img.naturalWidth) return;
        const ratio = img.naturalWidth / img.naturalHeight, width = w || h * ratio, height = h || w / ratio;
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(rot);
        if (flip) ctx.scale(-1, 1);
        ctx.globalAlpha *= alpha;
        if (shadow) { ctx.shadowColor = 'rgba(0,0,0,.55)'; ctx.shadowBlur = shadow * 1.6; ctx.shadowOffsetX = shadow * 0.5; ctx.shadowOffsetY = shadow * 0.8; }
        ctx.drawImage(img, -width * pivot[0], -height * pivot[1], width, height);
        ctx.restore();
    }
    function background(name) {
        const img = image(name);
        if (img.naturalWidth) ctx.drawImage(img, 0, 0, W, H); else { ctx.fillStyle = C.bg; ctx.fillRect(0, 0, W, H); }
    }
    function box(x, y, w, h, r, fill, stroke) {
        ctx.beginPath(); ctx.roundRect(x, y, w, h, r);
        if (fill) { ctx.fillStyle = fill; ctx.fill(); }
        if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = 1; ctx.stroke(); }
    }
    function text(value, x, y, { size = 15, weight = 600, fill = C.text, align = 'center' } = {}) {
        ctx.font = `${weight} ${size}px 'RP Inter', 'Segoe UI', sans-serif`; ctx.textAlign = align; ctx.textBaseline = 'middle'; ctx.fillStyle = fill; ctx.fillText(value, x, y);
    }

    // Anzeige mit grünem Bereich. vertical: Säule von unten nach oben, sonst Balken. Werte 0 bis 1
    function gauge({ x, y, w, h, value, from, to, label, vertical = true, fill = C.blue }) {
        const inside = value >= from && value <= to;
        box(x - 10, y - 30, w + 20, h + 42, 10, 'rgba(22,24,29,.88)', C.line);
        if (label) text(label, x + w / 2, y - 15, { size: 13, fill: C.muted });
        box(x, y, w, h, 6, '#0d0f12');
        ctx.save(); ctx.beginPath(); ctx.roundRect(x, y, w, h, 6); ctx.clip();
        const v = clamp(value, 0, 1);
        ctx.globalAlpha = 0.28; ctx.fillStyle = C.green;
        if (vertical) ctx.fillRect(x, y + h * (1 - to), w, h * (to - from)); else ctx.fillRect(x + w * from, y, w * (to - from), h);
        ctx.globalAlpha = 1; ctx.fillStyle = value > to ? C.red : inside ? C.green : fill;
        if (vertical) { ctx.fillRect(x + w * 0.3, y + h * (1 - v), w * 0.4, h * v); ctx.fillStyle = C.text; ctx.fillRect(x, y + h * (1 - v) - 1.5, w, 3); } else { ctx.fillRect(x, y + h * 0.3, w * v, h * 0.4); ctx.fillStyle = C.text; ctx.fillRect(x + w * v - 1.5, y, 3, h); }
        ctx.restore();
    }
    // Fortschritt als Balken oben
    function progress(value, tint = C.green) {
        box(350, 530, 300, 10, 5, 'rgba(13,15,18,.85)');
        if (value > 0.01) box(350, 530, 300 * clamp(value, 0, 1), 10, 5, tint);
    }
    function ring(x, y, inner, outer, tint) {
        ctx.lineWidth = 4; ctx.strokeStyle = 'rgba(255,255,255,.9)'; ctx.beginPath(); ctx.arc(x, y, inner, 0, 7); ctx.stroke();
        ctx.fillStyle = 'rgba(255,255,255,.14)'; ctx.fill();
        ctx.lineWidth = 3; ctx.strokeStyle = tint; ctx.beginPath(); ctx.arc(x, y, Math.max(1, outer), 0, 7); ctx.stroke();
    }

    // Teilchen: Erde, Wasser, Splitter ------------------------------------------------------------------------

    function Particles() {
        const list = [];
        return {
            list,
            add(p) { if (list.length < 500) list.push({ vx: 0, vy: 0, size: 3, life: 2, spin: Math.random() * 6, gravity: 900, color: '#fff', ...p }); },
            // hit(p) darf ein Teilchen schlucken, indem es true liefert
            update(dt, hit) {
                for (let i = list.length - 1; i >= 0; i -= 1) {
                    const p = list[i];
                    p.vy += p.gravity * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.life -= dt;
                    if (p.life <= 0 || p.y > H + 20 || hit?.(p)) list.splice(i, 1);
                }
            },
            draw() {
                for (const p of list) {
                    ctx.globalAlpha = clamp(p.life * 3, 0, 1) * (p.alpha ?? 1); ctx.fillStyle = p.color;
                    ctx.beginPath();
                    if (p.long) { const angle = Math.atan2(p.vy, p.vx); ctx.ellipse(p.x, p.y, p.size * 2.4, p.size * 0.7, angle, 0, 7); } else if (p.chip) { for (let k = 0; k < 5; k += 1) { const a = p.spin + k * 1.257, r = p.size * (k % 2 ? 0.7 : 1.1); ctx.lineTo(p.x + Math.cos(a) * r, p.y + Math.sin(a) * r); } } else ctx.arc(p.x, p.y, p.size, 0, 7);
                    ctx.fill();
                }
                ctx.globalAlpha = 1;
            },
        };
    }
    const SOIL = ['#2a1a10', '#3a2517', '#4a3120', '#1d120b', '#5b3e2a'];
    const soil = () => SOIL[Math.floor(Math.random() * SOIL.length)];

    // Töne, ohne Dateien ---------------------------------------------------------------------------------------

    let audio = null, noise = null, loop = null;
    function sound() {
        if (audio) return audio;
        audio = new AudioContext();
        noise = audio.createBuffer(1, audio.sampleRate * 2, audio.sampleRate);
        const data = noise.getChannelData(0);
        for (let i = 0; i < data.length; i += 1) data[i] = Math.random() * 2 - 1;
        return audio;
    }
    function hiss(frequency, volume, seconds, q = 1, type = 'bandpass') {
        try {
            const a = sound(), source = a.createBufferSource(), filter = a.createBiquadFilter(), gain = a.createGain();
            source.buffer = noise; filter.type = type; filter.frequency.value = frequency; filter.Q.value = q;
            gain.gain.setValueAtTime(volume, a.currentTime); gain.gain.exponentialRampToValueAtTime(0.0001, a.currentTime + seconds);
            source.connect(filter).connect(gain).connect(a.destination); source.start(0, Math.random()); source.stop(a.currentTime + seconds);
        } catch { /* ohne Ton geht es auch */ }
    }
    function tone(frequency, volume, seconds, type = 'sine') {
        try {
            const a = sound(), osc = a.createOscillator(), gain = a.createGain();
            osc.type = type; osc.frequency.value = frequency;
            gain.gain.setValueAtTime(volume, a.currentTime); gain.gain.exponentialRampToValueAtTime(0.0001, a.currentTime + seconds);
            osc.connect(gain).connect(a.destination); osc.start(); osc.stop(a.currentTime + seconds);
        } catch { /* dito */ }
    }
    const play = {
        snip: () => { hiss(5200, 0.16, 0.05, 3); setTimeout(() => hiss(3400, 0.12, 0.06, 3), 45); },
        good: () => { tone(660, 0.05, 0.12); setTimeout(() => tone(990, 0.05, 0.2), 80); },
        bad: () => tone(150, 0.1, 0.25, 'triangle'),
        thud: () => { tone(90, 0.25, 0.14); hiss(500, 0.12, 0.08); },
        crack: () => { hiss(3800, 0.22, 0.09, 0.8); tone(170, 0.14, 0.1, 'triangle'); },
        rustle: () => hiss(2600, 0.06, 0.16, 0.6),
        zip: () => hiss(4200, 0.05, 0.05, 5),
        boom: () => { hiss(120, 0.9, 1.6, 0.5, 'lowpass'); tone(48, 0.5, 1.2); },
    };
    // Dauerton, solange etwas läuft: stage.hum(600, 0.05) in jedem Bild, 0 macht leise
    function hum(frequency, volume) {
        try {
            if (!loop) {
                if (!volume) return;
                const a = sound(), source = a.createBufferSource(), filter = a.createBiquadFilter(), gain = a.createGain();
                source.buffer = noise; source.loop = true; filter.type = 'bandpass'; filter.Q.value = 0.7; gain.gain.value = 0;
                source.connect(filter).connect(gain).connect(a.destination); source.start();
                loop = { filter, gain };
            }
            loop.filter.frequency.value = frequency || 600;
            loop.gain.gain.setTargetAtTime(volume || 0, audio.currentTime, 0.05);
        } catch { /* dito */ }
    }

    // Spurt: einer Linie nachfahren. Für Schere und Klebeband -----------------------------------------------------

    // points: [[x, y], ...] der Reihe nach, tolerance in Punkten. Liefert den Anteil, der geschafft ist.
    function Trace(points, tolerance) {
        const lengths = [0];
        for (let i = 1; i < points.length; i += 1) lengths.push(lengths[i - 1] + near(...points[i - 1], ...points[i]));
        const total = lengths[lengths.length - 1];
        const at = (way) => {
            let i = 1;
            while (i < points.length - 1 && lengths[i] < way) i += 1;
            const t = clamp((way - lengths[i - 1]) / (lengths[i] - lengths[i - 1]), 0, 1);
            return [lerp(points[i - 1][0], points[i][0], t), lerp(points[i - 1][1], points[i][1], t), Math.atan2(points[i][1] - points[i - 1][1], points[i][0] - points[i - 1][0])];
        };
        const trace = {
            way: 0, total, at,
            get share() { return trace.way / total; },
            // true: weiter, false: abgerutscht, null: noch nicht am Anfang oder Maus los
            follow(x, y, dt) {
                if (!mouse.down) return null;
                const [cx, cy] = at(trace.way), off = near(x, y, cx, cy);
                if (!trace.held) { if (off > 34) return null; trace.held = true; }
                let best = trace.way, gap = off;
                for (let way = trace.way; way <= Math.min(total, trace.way + 420 * dt + 26); way += 3) { const [px, py] = at(way), d = near(x, y, px, py); if (d < gap) { gap = d; best = way; } }
                trace.way = best;
                if (gap > tolerance) { trace.held = false; return false; }
                return true;
            },
            path(from, to) { ctx.beginPath(); for (let way = from; way <= to; way += 4) { const [px, py] = at(way); if (way === from) ctx.moveTo(px, py); else ctx.lineTo(px, py); } },
        };
        return trace;
    }

    // Punkte im richtigen Moment treffen: Der Ring zieht sich zusammen, geklickt wird, wenn er auf dem Kreis liegt.
    // spots: [{ x, y, r }], time: Sekunden je Ring. onhit(spot, perfekt), onmiss(spot)
    function Rings(spots, { time = 1.3, pause = 0.25, size = 30 }, onhit, onmiss) {
        let index = 0, left = time, wait = 0.5;
        return {
            get over() { return index >= spots.length; },
            get spot() { return spots[index]; },
            update(dt) {
                probe.ring = index < spots.length && wait <= 0 ? { left, x: spots[index].x, y: spots[index].y, index } : null;
                if (index >= spots.length) return;
                if (wait > 0) { wait -= dt; return; }
                left -= dt;
                if (left < -0.18) this.next(false);
            },
            next(hit, perfect) { const spot = spots[index]; index += 1; left = time; wait = pause; if (hit) onhit(spot, perfect); else onmiss(spot); },
            press() {
                if (index >= spots.length || wait > 0) return;
                const spot = spots[index];
                if (near(mouse.x, mouse.y, spot.x, spot.y) > size + 16) return;
                this.next(Math.abs(left) <= 0.2, Math.abs(left) <= 0.08);
            },
            draw() {
                if (index >= spots.length || wait > 0) return;
                const spot = spots[index];
                ring(spot.x, spot.y, size, size + Math.max(0, left / time) * 80, Math.abs(left) <= 0.2 ? C.green : C.blue);
            },
        };
    }

    return { W, H, canvas, ctx, C, mouse, probe, image, ready, resize, point, clamp, lerp, random, near, sprite, background, box, text, gauge, progress, ring, Particles, soil, play, hum, Trace, Rings };
})();
