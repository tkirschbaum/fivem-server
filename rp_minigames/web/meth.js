// Meth: kochen (der Server rechnet die Temperatur), zerschlagen, abwiegen
(() => {
    const S = Stage, { ctx, mouse, C } = S;

    Games.cook = (stage) => {
        const X = 360, Y = 285, W = 480, H = W * 876 / 890, px = (x) => X - W / 2 + (x - 366) / 294 * W, py = (y) => Y - H / 2 + (y - 602) / 288 * H;
        const SX = 905, ST = 110, SH = 330, steam = S.Particles(), flames = S.Particles();
        let now = { temp: 0.2, from: 0.45, to: 0.6, danger: 0.9, level: 0, left: 1, total: 1, quality: 1, valve: 0, phase: '' }, temp = 0.2, from = 0.45, to = 0.6, level = 0, sent = 0, drag = false, time = 0, valveSent = false;
        const set = (value) => { level = S.clamp(Math.round(value), 0, 10); if (level !== sent) { sent = level; stage.input({ level }); S.play.zip(); } };
        const clock = (seconds) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`;
        return {
            confirm: 'Noch einmal Esc, und der ganze Ansatz ist verloren.', help: 'Halte die Temperatur im grünen Bereich. Flamme: Mausrad, Regler oder A und D. Zischt das Ventil, klick es an.', lives: 0, images: ['bg_steel', 'kettle'],
            state(data) { if (data.valve && !now.valve) { S.play.bad(); valveSent = false; } now = { ...now, ...data }; if (data.boom) { S.play.boom(); stage.note('Explodiert', false); } },
            update(dt) {
                time += dt; now.left = Math.max(0, now.left - dt);
                temp = S.lerp(temp, now.temp, 1 - Math.exp(-dt * 3)); from = S.lerp(from, now.from, 1 - Math.exp(-dt * 2)); to = S.lerp(to, now.to, 1 - Math.exp(-dt * 2));
                if (drag) set((1 - (mouse.y - ST) / SH) * 10);
                S.hum(300 + level * 30, 0.012 + level * 0.005);
                // Blasen zischen je nach Hitze, am Ventil deutlich stärker
                const hot = S.clamp((temp - 0.35) * 2, 0, 1.4);
                if (Math.random() < hot * 0.25) steam.add({ x: px(508) + S.random(-90, 90), y: py(650), vx: S.random(-12, 12), vy: S.random(-60, -30), gravity: -14, size: S.random(8, 20), life: 1.4, alpha: 0.07, color: '#fff' });
                if (now.valve) for (let i = 0; i < 4; i += 1) steam.add({ x: px(440), y: py(620), vx: S.random(-70, 20), vy: S.random(-330, -200), gravity: 60, size: S.random(5, 15), life: 0.7, alpha: 0.16, color: '#fff' });
                steam.update(dt); flames.update(dt);
            },
            down() {
                if (now.valve && !valveSent && S.near(mouse.x, mouse.y, px(440), py(634)) < 48) { valveSent = true; now.valve = 0; stage.input({ valve: true }); S.play.good(); return; }
                if (Math.abs(mouse.x - SX) < 45 && mouse.y > ST - 25 && mouse.y < ST + SH + 25) drag = true;
            },
            up() { drag = false; },
            wheel(direction) { set(level + direction); },
            key(code) { if (code === 'KeyA' || code === 'ArrowDown') set(level - 1); if (code === 'KeyD' || code === 'ArrowUp') set(level + 1); },
            draw() {
                S.background('bg_steel');
                const shake = temp > now.danger - 0.06 ? Math.sin(time * 70) * 2.5 : 0;
                ctx.save(); ctx.translate(shake, 0);
                S.sprite('kettle', X, Y, { w: W, shadow: 26 });
                // Flammen rund um den Brenner
                if (level) {
                    ctx.save(); ctx.globalCompositeOperation = 'lighter';
                    for (let i = 0; i < 15; i += 1) {
                        const t = i / 14, x = S.lerp(px(440), px(584), t), y = py(838) + Math.sin(t * Math.PI) * 12, h = (9 + level * 4.2) * (0.75 + 0.25 * Math.sin(time * 17 + i * 2.1)) * (0.75 + 0.25 * Math.sin(t * Math.PI));
                        const tint = ctx.createLinearGradient(0, y, 0, y - h); tint.addColorStop(0, 'rgba(40,110,255,.95)'); tint.addColorStop(0.55, 'rgba(70,160,255,.55)'); tint.addColorStop(1, level > 7 ? 'rgba(255,150,40,.1)' : 'rgba(120,200,255,0)');
                        ctx.fillStyle = tint; ctx.beginPath(); ctx.moveTo(x - 8, y); ctx.quadraticCurveTo(x - 7, y - h * 0.5, x + Math.sin(time * 9 + i) * 2.5, y - h); ctx.quadraticCurveTo(x + 7, y - h * 0.5, x + 8, y); ctx.fill();
                    }
                    ctx.restore();
                }
                // Zeiger im runden Thermometer auf dem Deckel
                const dx = px(585), dy = py(624), a = Math.PI * (0.8 + S.clamp(temp, 0, 1) * 1.4);
                ctx.fillStyle = '#f5f5f2'; ctx.beginPath(); ctx.arc(dx, dy, 24, 0, 7); ctx.fill(); ctx.lineWidth = 4; ctx.strokeStyle = C.green; ctx.beginPath(); ctx.arc(dx, dy, 20, Math.PI * (0.8 + from * 1.4), Math.PI * (0.8 + to * 1.4)); ctx.stroke();
                ctx.strokeStyle = '#c22'; ctx.lineWidth = 3; ctx.beginPath(); ctx.moveTo(dx, dy); ctx.lineTo(dx + Math.cos(a) * 19, dy + Math.sin(a) * 19); ctx.stroke(); ctx.fillStyle = '#222'; ctx.beginPath(); ctx.arc(dx, dy, 3.5, 0, 7); ctx.fill();
                ctx.restore();
                steam.draw();
                if (now.valve) { S.ring(px(440), py(634), 26, 36 + Math.sin(time * 12) * 6, C.red); S.box(px(440) - 170, py(634) - 16, 124, 32, 6, 'rgba(22,24,29,.92)', C.red); S.text('Ventil öffnen!', px(440) - 108, py(634), { size: 15, fill: C.red }); }
                const warm = ctx.createLinearGradient(0, 0, 0, S.H), risk = S.clamp((temp - now.danger + 0.1) * 8, 0, 1); if (risk) { warm.addColorStop(0, `rgba(220,40,20,${risk * 0.3})`); warm.addColorStop(1, `rgba(220,40,20,${risk * 0.12})`); ctx.fillStyle = warm; ctx.fillRect(0, 0, S.W, S.H); }
                S.gauge({ x: 730, y: ST, w: 76, h: SH, value: temp, from, to, label: 'Temperatur' });
                ctx.fillStyle = C.red; ctx.fillRect(730, ST + SH * (1 - now.danger) - 1, 76, 2);
                S.box(SX - 45, ST - 30, 90, SH + 42, 10, 'rgba(22,24,29,.88)', C.line); S.text('Flamme', SX, ST - 15, { size: 13, fill: C.muted });
                S.box(SX - 3, ST + 6, 6, SH - 12, 3, '#0d0f12'); S.box(SX - 3, ST + 6 + (SH - 12) * (1 - level / 10), 6, (SH - 12) * level / 10, 3, C.blue);
                S.box(SX - 28, ST + 6 + (SH - 12) * (1 - level / 10) - 13, 56, 26, 6, drag ? C.blue : '#262a31', C.line); S.text(String(level), SX, ST + 6 + (SH - 12) * (1 - level / 10), { size: 15 });
                S.box(700, 478, 265, 62, 10, 'rgba(22,24,29,.88)', C.line);
                S.text(now.phase, 716, 496, { size: 14, align: 'left' }); S.text(clock(now.left), 949, 496, { size: 14, align: 'right', fill: C.muted });
                S.text('Qualität', 716, 521, { size: 14, align: 'left', fill: C.muted }); S.text(`${Math.round(now.quality * 100)} %`, 949, 521, { size: 16, align: 'right', fill: now.quality >= 0.8 ? C.green : now.quality >= 0.5 ? C.text : C.red });
            },
            end: () => S.hum(0, 0),
        };
    };

    // Die Platte mit dem Hammer zerschlagen
    Games.crush = (stage) => {
        const X = 480, Y = 290, W = 640, H = W * 0.6, chips = S.Particles(), cracks = [];
        const spots = [[0.5, 0.35], [0.3, 0.52], [0.66, 0.5], [0.44, 0.62], [0.54, 0.18], [0.78, 0.4], [0.33, 0.74]].map(([x, y]) => ({ x: X + (x - 0.5) * W, y: Y + (y - 0.5) * H }));
        let hits = 0, swing = 0, over = 0, shake = 0;
        const rings = S.Rings(spots, { time: 0.95, pause: 0.2, size: 32 }, (spot, perfect) => {
            hits += 1; S.play.crack(); shake = 0.22;
            cracks.push(Array.from({ length: perfect ? 10 : 7 }, () => { let a = S.random(0, 6.28), x = spot.x, y = spot.y; const line = [[x, y]]; for (let i = 0; i < 4; i += 1) { a += S.random(-0.6, 0.6); const step = S.random(12, perfect ? 34 : 26); x += Math.cos(a) * step; y += Math.sin(a) * step * 0.62; line.push([x, y]); } return line; }));
            for (let i = 0; i < 26; i += 1) chips.add({ x: spot.x, y: spot.y, vx: S.random(-240, 240), vy: S.random(-330, -40), size: S.random(2.5, 8), chip: true, life: 0.9, alpha: 0.9, color: ['#cfeef2', '#a5dbe3', '#e9fafc', '#83c5d1'][i % 4] });
        }, () => { S.play.thud(); stage.note('Daneben', false); });
        return {
            help: 'Schlag zu, wenn der Ring den Kreis erreicht.', lives: 0, cursor: false, images: ['bg_steel', 'meth_tray', 'mallet'],
            update(dt) { chips.update(dt); rings.update(dt); swing = Math.max(0, swing - dt * 5); shake = Math.max(0, shake - dt); if (rings.over) { over += dt; if (over > 0.8) stage.win(hits / spots.length, hits); } },
            down() { swing = 1; rings.press(); },
            draw() {
                S.background('bg_steel');
                const jolt = Math.sin(shake * 80) * shake * 18;
                S.sprite('meth_tray', X, Y + jolt, { w: W, shadow: 28 });
                ctx.lineJoin = 'round';
                for (const star of cracks) for (const line of star) { ctx.beginPath(); line.forEach(([x, y], i) => (i ? ctx.lineTo(x, y + jolt) : ctx.moveTo(x, y + jolt))); ctx.strokeStyle = 'rgba(40,95,110,.55)'; ctx.lineWidth = 3.5; ctx.stroke(); ctx.strokeStyle = 'rgba(240,253,255,.95)'; ctx.lineWidth = 1.6; ctx.stroke(); }
                chips.draw(); rings.draw();
                S.sprite('mallet', mouse.x + 10, mouse.y - 10, { w: 270, rot: 0.35 - swing * 0.55, shadow: 18, pivot: [0.13, 0.42] });
                S.text(`${hits} von ${spots.length}`, 900, 530, { size: 16 });
            },
        };
    };

    // Tütchen auf der Waage füllen: im richtigen Moment loslassen
    Games.weigh = (stage, { count = 1 }) => {
        const X = 560, TARGET = 5, WIDE = 0.35, bits = S.Particles();
        let made = 0, grams = 0, flow = 0, sealed = 0, slide = 1, tilt = 0;
        const reset = () => { grams = 0; flow = 0; sealed = 0; slide = 1; };
        return {
            help: 'Halte die Maustaste über dem Tütchen und lass bei 5,0 g los.', lives: 0, partial: true, cursor: false, images: ['bg_steel', 'scale', 'zip_open', 'meth_crystal'],
            update(dt) {
                S.probe.value = grams; S.probe.sealed = sealed;
                slide = Math.max(0, slide - dt * 4.5);
                if (sealed) { sealed += dt; if (sealed > 0.6) { made += 1; stage.count(made); if (made >= count) return stage.win(1, made); reset(); } bits.update(dt); return; }
                const over = mouse.down && Math.abs(mouse.x - X) < 75 && mouse.y < 215 && !slide;
                tilt = S.lerp(tilt, over ? 1 : 0, 0.25);
                flow = over ? Math.min(1, flow + dt * 0.9) : 0;
                if (over) for (let i = 0; i < 1 + flow * 2; i += 1) bits.add({ x: mouse.x + S.random(-22, 22), y: mouse.y + 35, vx: S.random(-15, 15), vy: 60, size: S.random(2, 6), chip: true, color: ['#cfeef2', '#a5dbe3', '#e9fafc'][i % 3], alpha: 0.95 });
                S.hum(3800, over ? 0.03 + flow * 0.03 : 0);
                bits.update(dt, (p) => p.y > 372 - grams * 14);
                if (over) grams += dt * (0.9 + flow * 3.4);
                if (grams > TARGET + WIDE + 0.25) { mouse.down = false; S.play.bad(); stage.note('Zu viel, nochmal', false); reset(); }
            },
            up() { if (sealed || grams < 0.3) return; if (Math.abs(grams - TARGET) <= WIDE) { sealed = 0.01; S.hum(0, 0); S.play.zip(); S.play.good(); } },
            draw() {
                S.background('bg_steel');
                S.sprite('scale', X, 415, { w: 400, shadow: 26 });
                const shift = slide * slide * 380 + (sealed ? Math.max(0, sealed - 0.3) * 2400 : 0), top = 155, h = 245, w = h * 631 / 892;
                ctx.save(); ctx.translate(shift, 0);
                if (grams > 0.1) { ctx.save(); ctx.beginPath(); ctx.rect(X - w / 2 + 6, top + 30, w - 12, h - 40); ctx.clip(); S.sprite('meth_crystal', X, top + h - 12, { w: w * 1.02, h: 22 + grams * 20, pivot: [0.5, 1] }); ctx.restore(); }
                S.sprite('zip_open', X, top + h / 2, { h }); ctx.restore();
                bits.draw();
                const good = Math.abs(grams - TARGET) <= WIDE;
                S.text(`${grams.toFixed(1).replace('.', ',')} g`, X - 2, 415 + 400 * 0.794 * 0.238, { size: 25, weight: 700, fill: good ? C.green : grams > TARGET ? C.red : '#7fd4ff' });
                S.sprite('meth_crystal', mouse.x, mouse.y, { w: 135, rot: tilt * 0.5, shadow: 16 });
                S.gauge({ x: 880, y: 90, w: 44, h: 380, value: grams / 6, from: (TARGET - WIDE) / 6, to: (TARGET + WIDE) / 6, label: 'Gewicht' });
                S.text(`${made} von ${count}`, 200, 300, { size: 18 });
            },
            end: () => S.hum(0, 0),
        };
    };
})();
