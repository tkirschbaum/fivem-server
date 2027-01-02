// Kokain: Blätter pflücken, zu Paste rühren, auf dem Blech verstreichen, pressen, einwickeln
(() => {
    const S = Stage, { ctx, mouse, C } = S;
    const sheet = (w, h) => { const canvas = document.createElement('canvas'); canvas.width = w; canvas.height = h; return canvas; };

    // Lage der Blätter im Bild: Mitte, Länge, Breite, Winkel, Zugrichtung. Alles im Maß der Vorlage (223 x 285).
    const LEAVES = [
        { x: 82, y: 52, l: 104, w: 46, a: 55, pull: -125 }, { x: 154, y: 42, l: 100, w: 42, a: -58, pull: -58 }, { x: 175, y: 99, l: 114, w: 46, a: -31, pull: -25 },
        { x: 47, y: 125, l: 112, w: 48, a: 34, pull: -150 }, { x: 152, y: 160, l: 78, w: 40, a: 8, pull: 0 }, { x: 159, y: 193, l: 106, w: 40, a: -17, pull: 18 }, { x: 38, y: 208, l: 80, w: 42, a: 8, pull: 178 },
    ];
    Games.pick = (stage, { count = 5 }) => {
        const H = 500, K = H / 285, W = 223 * K, left = 300, top = 30, REACH = 120;
        const order = LEAVES.map((leaf) => ({ ...leaf, r: Math.random() })).sort((a, b) => a.r - b.r).slice(0, count), flying = [];
        let branch = null, index = 0, clean = 0, held = false, over = 0, last = null, shake = 0;
        const centre = (leaf) => ({ x: left + leaf.x * K, y: top + leaf.y * K });
        function shape(c, leaf) { c.beginPath(); c.ellipse(leaf.x * K, leaf.y * K, leaf.l * K * 0.54, leaf.w * K * 0.56, leaf.a * Math.PI / 180, 0, 7); }
        function prepare() {
            branch = sheet(W, H); branch.getContext('2d').drawImage(S.image('branch'), 0, 0, W, H);
            for (const leaf of order) {
                leaf.art = sheet(W, H); const c = leaf.art.getContext('2d');
                shape(c, leaf); c.clip(); c.drawImage(branch, 0, 0);
            }
        }
        function loosen(leaf) { const c = branch.getContext('2d'); c.save(); c.globalCompositeOperation = 'destination-out'; shape(c, leaf); c.fill(); c.restore(); }
        function next(good) {
            const leaf = order[index]; index += 1; held = false; mouse.down = false; shake = 0.35;
            if (good) { clean += 1; S.play.rustle(); S.play.good(); flying.push({ leaf, x: leaf.dx, y: leaf.dy, t: 0 }); } else { S.play.bad(); stage.note('Zerrissen', false); flying.push({ leaf, x: leaf.dx, y: leaf.dy, t: 0, torn: true }); }
        }
        return {
            help: 'Halte ein Blatt fest und zieh es gleichmäßig in Pfeilrichtung ab. Zu schnell, und es reißt.', lives: 0, images: ['bg_wood', 'branch', 'coca_leaves'],
            update(dt) {
                if (!branch) prepare();
                shake = Math.max(0, shake - dt);
                for (const f of flying) f.t += dt;
                const leaf = order[index];
                S.probe.leaf = leaf ? { ...centre(leaf), pull: leaf.pull, index } : null;
                if (!leaf) { over += dt; if (over > 1) stage.win(clean / count, clean); return; }
                if (!held) { leaf.dx = S.lerp(leaf.dx || 0, 0, 0.2); leaf.dy = S.lerp(leaf.dy || 0, 0, 0.2); return; }
                const c = centre(leaf), dx = mouse.x - held.x, dy = mouse.y - held.y, far = Math.hypot(dx, dy), angle = leaf.pull * Math.PI / 180;
                const speed = last ? Math.hypot(mouse.x - last.x, mouse.y - last.y) / Math.max(dt, 0.001) : 0;
                held.speed = S.lerp(held.speed, speed, 0.25); last = { x: mouse.x, y: mouse.y };
                loosen.done || (leaf.dx = dx * 0.45, leaf.dy = dy * 0.45);
                if (held.speed > 620) return next(false);
                if (far > 45 && Math.cos(Math.atan2(dy, dx) - angle) < 0.8) return next(false);
                if (far > REACH) { leaf.dx = dx; leaf.dy = dy; loosen(leaf); next(true); }
                void c;
            },
            down() { const leaf = order[index]; if (!leaf || held) return; const c = centre(leaf); if (S.near(mouse.x, mouse.y, c.x, c.y) < 55) { held = { x: mouse.x, y: mouse.y, speed: 0 }; last = null; S.play.rustle(); } },
            up() { held = false; },
            draw() {
                S.background('bg_wood');
                if (!branch) return;
                const swing = Math.sin(shake * 40) * shake * 8, leaf = order[index];
                ctx.save(); ctx.shadowColor = 'rgba(0,0,0,.5)'; ctx.shadowBlur = 24; ctx.shadowOffsetX = 10; ctx.shadowOffsetY = 16; ctx.drawImage(branch, left + swing, top, W, H); ctx.restore();
                if (leaf) {
                    if (held) ctx.drawImage(leaf.art, left + (leaf.dx || 0), top + (leaf.dy || 0), W, H);
                    const c = centre(leaf), a = leaf.pull * Math.PI / 180, far = 46 + Math.sin(performance.now() / 200) * 6;
                    if (!held) S.ring(c.x, c.y, 24, 34, C.green);
                    ctx.save(); ctx.translate(c.x + Math.cos(a) * far, c.y + Math.sin(a) * far); ctx.rotate(a);
                    ctx.fillStyle = '#fff'; ctx.shadowColor = 'rgba(0,0,0,.7)'; ctx.shadowBlur = 8; ctx.beginPath(); ctx.moveTo(0, -5); ctx.lineTo(46, -5); ctx.lineTo(46, -14); ctx.lineTo(70, 0); ctx.lineTo(46, 14); ctx.lineTo(46, 5); ctx.lineTo(0, 5); ctx.closePath(); ctx.fill(); ctx.restore();
                    if (held) S.gauge({ x: 880, y: 90, w: 44, h: 380, value: held.speed / 620, from: 0, to: 0.7, label: 'Zug' });
                }
                if (clean) S.sprite('coca_leaves', 140, 430, { w: 130 + clean * 14, shadow: 16 });
                for (const f of flying) {
                    const t = Math.min(1, f.t / 0.5), c = centre(f.leaf); if (t >= 1) continue;
                    ctx.save(); ctx.globalAlpha = f.torn ? 1 - t : 1; const tx = (140 - c.x) * t * (f.torn ? 0.1 : 1), ty = (430 - c.y) * t * (f.torn ? 0 : 1) + (f.torn ? 160 * t * t : -90 * Math.sin(t * Math.PI));
                    ctx.drawImage(f.leaf.art, left + f.x * (1 - t) + tx, top + f.y * (1 - t) + ty, W, H); ctx.restore();
                }
                S.text(`${clean} von ${count}`, 140, 530, { size: 16 });
            },
        };
    };

    // Im Kreis rühren, nicht zu langsam und nicht zu schnell
    Games.stir = (stage) => {
        const X = 440, Y = 285, R = 232, IN = R * 0.79, NEED = 6, from = 0.42, to = 0.72;
        let angle = null, turn = 0, speed = 0, done = 0, high = 0;
        const drops = S.Particles();
        function mash(name, sx, sy, sw, sh, alpha) { const img = S.image(name); if (!img.naturalWidth) return; ctx.save(); ctx.globalAlpha = alpha; ctx.beginPath(); ctx.arc(X, Y, IN, 0, 7); ctx.clip(); ctx.translate(X, Y); ctx.rotate(turn); ctx.drawImage(img, sx * img.naturalWidth, sy * img.naturalHeight, sw * img.naturalWidth, sh * img.naturalHeight, -IN * 1.03, -IN * 1.03, IN * 2.06, IN * 2.06); ctx.restore(); }
        return {
            help: 'Halte die Maustaste und rühre im Kreis. Bleib mit dem Tempo im grünen Bereich.', lives: 3, cursor: false, images: ['bg_steel', 'bowl_top', 'coca_paste'],
            update(dt) {
                drops.update(dt);
                const far = S.near(mouse.x, mouse.y, X, Y), now = Math.atan2(mouse.y - Y, mouse.x - X);
                let step = angle === null || !mouse.down || far < 35 || far > IN + 30 ? 0 : now - angle;
                if (step > Math.PI) step -= Math.PI * 2; if (step < -Math.PI) step += Math.PI * 2;
                angle = now;
                speed = S.lerp(speed, step / Math.max(dt, 0.001), 1 - Math.exp(-dt * 4)); turn += speed * dt * 0.6;
                const tempo = Math.abs(speed) / 11;
                S.probe.value = tempo;
                S.hum(420, Math.min(0.09, tempo * 0.08));
                if (tempo >= from && tempo <= to) done += dt;
                if (tempo > 0.85 && Math.random() < 0.5) drops.add({ x: X + Math.cos(now) * IN, y: Y + Math.sin(now) * IN, vx: Math.cos(now) * 220, vy: Math.sin(now) * 220 - 90, size: S.random(3, 7), color: done > NEED / 2 ? '#b9a98c' : '#6d6a2d', life: 0.8 });
                high = tempo > 1 ? high + dt : 0;
                if (high > 0.45) { high = 0; speed = 0; mouse.down = false; return stage.miss('Übergeschwappt'); }
                if (done >= NEED) stage.win(1);
            },
            draw() {
                S.background('bg_steel');
                S.sprite('bowl_top', X, Y, { w: R * 2, shadow: 28 });
                const share = done / NEED;
                mash('bowl_top', 0.13, 0.13, 0.74, 0.74, 1);
                mash('coca_paste', 0.2, 0.27, 0.6, 0.38, Math.min(0.96, share * 1.05));
                const glow = ctx.createRadialGradient(X - 60, Y - 70, 20, X, Y, IN); glow.addColorStop(0, 'rgba(255,255,255,.1)'); glow.addColorStop(0.75, 'rgba(0,0,0,0)'); glow.addColorStop(1, 'rgba(0,0,0,.5)');
                ctx.fillStyle = glow; ctx.beginPath(); ctx.arc(X, Y, IN, 0, 7); ctx.fill();
                drops.draw();
                // Holzlöffel: Der Kopf steckt in der Masse
                const far = Math.min(IN - 24, S.near(mouse.x, mouse.y, X, Y)), a = Math.atan2(mouse.y - Y, mouse.x - X), sx = X + Math.cos(a) * far, sy = Y + Math.sin(a) * far;
                ctx.save(); ctx.translate(sx, sy); ctx.rotate(-0.75 + Math.cos(a) * 0.12); ctx.shadowColor = 'rgba(0,0,0,.5)'; ctx.shadowBlur = 14; ctx.shadowOffsetY = 12;
                const wood = ctx.createLinearGradient(0, -12, 0, 12); wood.addColorStop(0, '#d9a868'); wood.addColorStop(0.5, '#b47b40'); wood.addColorStop(1, '#774a22'); ctx.fillStyle = wood;
                ctx.beginPath(); ctx.roundRect(0, -10, 300, 20, 10); ctx.fill(); ctx.beginPath(); ctx.ellipse(0, 0, 40, 25, 0, 0, 7); ctx.fill(); ctx.shadowColor = 'transparent';
                ctx.fillStyle = share > 0.5 ? 'rgba(190,175,148,.85)' : 'rgba(104,101,42,.85)'; ctx.beginPath(); ctx.ellipse(-8, 3, 33, 19, 0.1, 0, 7); ctx.fill(); ctx.restore();
                S.gauge({ x: 880, y: 90, w: 44, h: 380, value: Math.abs(speed) / 11, from, to, label: 'Tempo' });
                S.progress(share);
            },
            end: () => S.hum(0, 0),
        };
    };

    // Die Paste gleichmäßig auf dem ganzen Blech verteilen
    Games.spread = (stage) => {
        const X = 450, Y = 275, TW = 620, TH = 446, IW = TW * 0.83, IH = TH * 0.79, TIME = 14, COLS = 26, ROWS = 17;
        const layer = sheet(1000, 560), paint = layer.getContext('2d'), covered = new Set();
        let left = TIME, last = null, angle = 0, pattern = null;
        const inside = (x, y) => Math.abs(x - X) < IW / 2 && Math.abs(y - Y) < IH / 2;
        function stroke(x, y) {
            paint.save(); paint.beginPath(); paint.roundRect(X - IW / 2, Y - IH / 2, IW, IH, 18); paint.clip();
            paint.translate(x, y); paint.rotate(angle); paint.beginPath(); paint.roundRect(-20, -46, 40, 92, 14); paint.rotate(-angle); paint.translate(-x, -y);
            paint.fillStyle = pattern || '#c6b69a'; paint.fill(); // Muster liegt fest auf dem Blech, darüber Spuren der Klinge
            paint.translate(x, y); paint.rotate(angle); paint.lineCap = 'round';
            for (const k of [-44, -31, -12, 9, 27, 44]) { paint.strokeStyle = k % 2 ? 'rgba(255,248,232,.10)' : 'rgba(95,75,48,.10)'; paint.lineWidth = Math.abs(k) === 44 ? 3 : 2; paint.beginPath(); paint.moveTo(-12, k); paint.lineTo(12, k); paint.stroke(); }
            paint.restore();
            for (let c = 0; c < COLS; c += 1) for (let r = 0; r < ROWS; r += 1) { const cx = X - IW / 2 + (c + 0.5) * IW / COLS, cy = Y - IH / 2 + (r + 0.5) * IH / ROWS, dx = cx - x, dy = cy - y; if (Math.abs(dx * Math.cos(angle) + dy * Math.sin(angle)) < 24 && Math.abs(-dx * Math.sin(angle) + dy * Math.cos(angle)) < 46) covered.add(c * 100 + r); }
        }
        return {
            help: 'Halte die Maustaste und verstreiche die Paste auf dem ganzen Blech, bevor sie fest wird.', lives: 3, cursor: false, images: ['bg_steel', 'tray_top', 'coca_paste'],
            update(dt) {
                if (!pattern) { const img = S.image('coca_paste'), tile = sheet(520, 360), c = tile.getContext('2d'); for (const [fx, fy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) { c.setTransform(fx, 0, 0, fy, fx < 0 ? 520 : 0, fy < 0 ? 360 : 0); c.drawImage(img, img.naturalWidth * 0.27, img.naturalHeight * 0.3, img.naturalWidth * 0.46, img.naturalHeight * 0.33, 0, 0, 261, 181); } pattern = paint.createPattern(tile, 'repeat'); }
                left -= dt;
                if (mouse.down && inside(mouse.x, mouse.y)) {
                    if (last) { const far = S.near(mouse.x, mouse.y, last.x, last.y); if (far > 5) { angle = Math.atan2(mouse.y - last.y, mouse.x - last.x); for (let d = 0; d <= far; d += 9) stroke(S.lerp(last.x, mouse.x, d / far), S.lerp(last.y, mouse.y, d / far)); last = { x: mouse.x, y: mouse.y }; } S.hum(700, far > 1 ? 0.05 : 0.01); } else last = { x: mouse.x, y: mouse.y };
                } else { last = null; S.hum(0, 0); }
                const share = covered.size / (COLS * ROWS);
                if (share >= 0.94) return stage.win(1);
                if (left <= 0) { left = 6; stage.miss('Zu langsam'); }
            },
            draw() {
                S.background('bg_steel');
                S.sprite('tray_top', X, Y, { h: TW, rot: Math.PI / 2, shadow: 24 });
                ctx.drawImage(layer, 0, 0);
                ctx.save(); ctx.translate(mouse.x, mouse.y); ctx.rotate(angle); ctx.shadowColor = 'rgba(0,0,0,.5)'; ctx.shadowBlur = 14; ctx.shadowOffsetY = 10; // Spachtel
                const steel = ctx.createLinearGradient(0, -48, 0, 48); steel.addColorStop(0, '#8f959b'); steel.addColorStop(0.45, '#e9edf0'); steel.addColorStop(1, '#7b8187'); ctx.fillStyle = steel;
                ctx.beginPath(); ctx.moveTo(6, -48); ctx.lineTo(18, -48); ctx.lineTo(-62, -15); ctx.lineTo(-62, 15); ctx.lineTo(18, 48); ctx.lineTo(6, 48); ctx.closePath(); ctx.fill();
                const wood = ctx.createLinearGradient(0, -14, 0, 14); wood.addColorStop(0, '#5a3b22'); wood.addColorStop(0.4, '#8e6138'); wood.addColorStop(1, '#3f2815'); ctx.fillStyle = wood; ctx.beginPath(); ctx.roundRect(-200, -14, 145, 28, 12); ctx.fill(); ctx.restore();
                S.gauge({ x: 880, y: 90, w: 44, h: 380, value: covered.size / (COLS * ROWS), from: 0.94, to: 1, label: 'Blech' });
                S.progress(left / TIME, left < 4 ? C.red : C.blue);
            },
            end: () => S.hum(0, 0),
        };
    };

    // Druck aufbauen und im grünen Bereich loslassen, dreimal
    Games.press = (stage) => {
        const X = 420, Y = 285, H = 510, W = H * 730 / 900, KX = W / 236, KY = H / 308, px = (x) => X - W / 2 + (x - 58) * KX, py = (y) => Y - H / 2 + (y - 590) * KY;
        let force = 0, good = 0, from = 0.62, width = 0.16, shake = 0, deep = 0; const dust = S.Particles();
        return {
            help: 'Halte die Maustaste, um Druck aufzubauen, und lass im grünen Bereich los.', lives: 3, images: ['bg_steel', 'press', 'press_plate', 'coke_powder'],
            update(dt) {
                dust.update(dt); shake = Math.max(0, shake - dt);
                S.probe.value = force; S.probe.mid = from + width / 2;
                if (mouse.down) { force += dt * (0.28 + force * 0.75); S.hum(220 + force * 200, 0.03 + force * 0.05); } else { force = Math.max(0, force - dt * 2.4); S.hum(0, 0); }
                deep = S.lerp(deep, Math.min(1, force * 1.1), 0.3);
                if (force > from + width + 0.03) { mouse.down = false; shake = 0.4; stage.miss('Zu viel Druck'); }
            },
            up() {
                if (force < 0.12) return;
                if (force < from) { stage.miss('Zu wenig Druck'); return; }
                good += 1; shake = 0.25; S.play.thud();
                for (let i = 0; i < 26; i += 1) dust.add({ x: S.random(px(125), px(226)), y: py(800), vx: S.random(-140, 140), vy: S.random(-150, -10), gravity: 260, size: S.random(1.5, 4), life: 0.9, alpha: 0.7, color: '#f4f4f0' });
                if (good >= 3) return stage.win(1);
                S.play.good(); from = S.random(0.5, 0.78); width = 0.16 - good * 0.025;
            },
            draw() {
                S.background('bg_steel');
                const jolt = Math.sin(shake * 70) * shake * 10, drop = deep * 24 * KY;
                S.sprite('press', X + jolt, Y, { h: H, shadow: 28 });
                // Pulver in der Form
                ctx.fillStyle = '#eeeeea'; ctx.beginPath(); ctx.moveTo(px(137) + jolt, py(801)); ctx.lineTo(px(168) + jolt, py(793)); ctx.lineTo(px(213) + jolt, py(801)); ctx.lineTo(px(180) + jolt, py(809)); ctx.closePath(); ctx.fill();
                const plate = S.image('press_plate'), pw = 110 * KX, ph = 71 * KY;
                if (plate.naturalWidth) {
                    ctx.save(); ctx.beginPath(); ctx.rect(0, py(711), S.W, 400); ctx.clip();
                    const cut = plate.naturalHeight * 0.38; // Spindel strecken, Stempel schieben
                    ctx.drawImage(plate, 0, 0, plate.naturalWidth, cut, px(120) + jolt, py(710), pw, ph * 0.38 + drop + 1);
                    ctx.drawImage(plate, 0, cut, plate.naturalWidth, plate.naturalHeight - cut, px(120) + jolt, py(710) + ph * 0.38 + drop, pw, ph * 0.62);
                    ctx.restore();
                }
                dust.draw();
                S.gauge({ x: 880, y: 90, w: 44, h: 380, value: force, from, to: from + width, label: 'Druck' });
                S.progress(good / 3);
            },
            end: () => S.hum(0, 0),
        };
    };

    // Den Block mit Klebeband umwickeln
    Games.wrap = (stage) => {
        const X = 500, Y = 280, lines = [[[338, 392], [338, 278], [617, 114]], [[606, 376], [602, 274], [406, 149]]].map((points) => S.Trace(points, 26)); // vorn hoch und oben über den Block
        let index = 0, over = 0, sound = 0;
        function band(trace, upTo) {
            ctx.save(); ctx.lineJoin = 'bevel'; ctx.globalAlpha = 0.93;
            for (const [width, tint] of [[62, '#a87a4c'], [54, '#c1935f'], [14, '#d3ab7c']]) { trace.path(0, upTo); ctx.lineWidth = width; ctx.strokeStyle = tint; ctx.stroke(); }
            ctx.restore();
        }
        return {
            help: 'Halte die Maustaste und zieh das Klebeband gerade über den Block.', lives: 3, cursor: false, images: ['bg_steel', 'coke_brick', 'tape'],
            update(dt) {
                if (over) { over += dt; if (over > 0.9) stage.win(1); return; }
                const trace = lines[index], before = trace.way, went = trace.follow(mouse.x, mouse.y, dt);
                if (went === false) { trace.way = 0; mouse.down = false; return stage.miss('Schief geklebt'); }
                sound += trace.way - before; if (sound > 40) { sound = 0; S.play.zip(); }
                if (trace.share > 0.97) { S.play.rustle(); trace.way = trace.total; index += 1; mouse.down = false; if (index >= lines.length) over = 0.01; }
            },
            draw() {
                S.background('bg_steel');
                ctx.save(); if (!over) ctx.filter = 'grayscale(1) brightness(1.12)'; S.sprite('coke_brick', X, Y, { w: 470, shadow: 26 }); ctx.restore();
                if (!over) {
                    lines.forEach((trace, i) => { if (trace.way > 4 && i <= index) band(trace, trace.way); });
                    Games.shared.guide(lines[index], 'rgba(0,0,0,0)');
                    S.sprite('tape', mouse.x, mouse.y, { w: 120, rot: mouse.x / 60, shadow: 16 });
                }
            },
        };
    };
})();
