// Hanf: Erdsack aufschneiden, Topf füllen, Setzling einsetzen, gießen, ernten, abpacken
(() => {
    const S = Stage, { ctx, mouse, C } = S;

    // Erde in der Öffnung des Blumentopfs: level 0 leer bis 1 randvoll. Der Topf steht mit der Mitte auf x, y.
    const POT = { w: 262, h: 275 };
    const rim = (x, y) => ({ x, y: y - POT.h * 0.352, rx: POT.w * 0.415, ry: POT.h * 0.098 });
    function soilIn(x, y, level) {
        if (level <= 0.02) return;
        const r = rim(x, y), img = S.image('pot_top');
        ctx.save();
        ctx.beginPath(); ctx.ellipse(r.x, r.y, r.rx, r.ry, 0, 0, 7); ctx.clip();
        ctx.beginPath(); ctx.ellipse(r.x, r.y + (1 - level) * r.ry * 1.7, r.rx * (0.86 + 0.14 * level), r.ry, 0, 0, 7); ctx.clip();
        const cut = img.naturalWidth * 0.14, size = img.naturalWidth - cut * 2;
        ctx.drawImage(img, cut, cut, size, size, r.x - r.rx, r.y + (1 - level) * r.ry * 1.7 - r.ry, r.rx * 2, r.ry * 2);
        ctx.restore();
    }
    const pot = (x, y) => S.sprite('plant_pot', x, y, { w: POT.w, h: POT.h, shadow: 22 });

    // Gestrichelte Linie, die hinter der Schere verschwindet
    function guide(trace, tint) {
        ctx.save();
        ctx.lineCap = 'round'; ctx.lineWidth = 3; ctx.setLineDash([12, 10]); ctx.strokeStyle = 'rgba(255,255,255,.9)';
        trace.path(trace.way, trace.total); ctx.stroke();
        ctx.setLineDash([]); ctx.lineWidth = 5; ctx.strokeStyle = tint || '#0c0d0f';
        if (trace.way > 4) { trace.path(0, trace.way); ctx.stroke(); }
        ctx.restore();
        if (!trace.held) { const [x, y] = trace.at(trace.way); S.ring(x, y, 12 + Math.sin(performance.now() / 180) * 3, 24, C.green); }
    }
    // Schere mit der Spitze am Zeiger. Die Klingen zeigen im Bild nach rechts oben.
    const scissors = (x, y, size = 150, work = 0) => S.sprite('scissors', x, y, { w: size, rot: 0.62 + Math.sin(work * 22) * 0.07, shadow: 10, pivot: [0.93, 0.08] });

    Games.soil_cut = (stage) => {
        const points = [], bits = S.Particles();
        for (let i = 0; i <= 30; i += 1) points.push([352 + i * 9.9, 128 + Math.sin(i / 30 * Math.PI * 2.5) * 8]);
        const trace = S.Trace(points, 17);
        let work = 0, snip = 0, open = 0;
        return {
            help: 'Halte die Maustaste und führe die Schere an der Linie entlang.', lives: 3, cursor: false, images: ['bg_wood', 'sack_closed', 'sack_open', 'scissors'],
            update(dt) {
                bits.update(dt);
                if (open) { open += dt; if (open > 1.1) stage.win(1); return; }
                const before = trace.way, went = trace.follow(mouse.x, mouse.y, dt);
                if (went === false) { trace.way = Math.max(0, trace.way - 60); mouse.down = false; return stage.miss('Abgerutscht'); }
                if (trace.way > before) { work += dt; snip += trace.way - before; if (snip > 26) { snip = 0; S.play.snip(); } }
                if (trace.share > 0.985) {
                    open = 0.01; S.play.rustle(); S.play.good();
                    for (let i = 0; i < 70; i += 1) bits.add({ x: S.random(370, 630), y: 120, vx: S.random(-120, 120), vy: S.random(-330, -80), size: S.random(1.5, 4.5), color: S.soil(), chip: true });
                }
            },
            draw() {
                S.background('bg_wood');
                const grow = open ? Math.min(1, open * 3) : 0;
                S.sprite(open ? 'sack_open' : 'sack_closed', 500, 300 - grow * 4, { h: 430 + grow * 8, shadow: 26 });
                bits.draw();
                if (!open) { guide(trace); scissors(mouse.x, mouse.y, 165, work); }
            },
        };
    };

    Games.soil_fill = (stage) => {
        const X = 470, Y = 395, bits = S.Particles(), from = 0.82, to = 0.97;
        let level = 0, spilled = 0, tilt = 0, still = 0, flow = 0;
        return {
            help: 'Halte die Maustaste, um Erde in den Topf zu schütten. Hör auf, wenn er im grünen Bereich ist.', lives: 3, cursor: false, images: ['bg_wood', 'plant_pot', 'pot_top', 'sack_open'],
            update(dt) {
                tilt = S.lerp(tilt, mouse.down ? 1 : 0, 1 - Math.exp(-dt * 9));
                flow = mouse.down ? Math.min(1, flow + dt * 0.7) : 0;
                const r = rim(X, Y);
                if (tilt > 0.8 && mouse.down) for (let i = 0; i < 2 + flow * 4; i += 1) bits.add({ x: mouse.x + S.random(-16, 20), y: mouse.y + S.random(-4, 14), vx: S.random(-20, 45), vy: S.random(40, 130), size: S.random(1.8, 5), color: S.soil(), chip: true });
                S.probe.value = level + bits.list.length * 0.00115;
                S.hum(900, mouse.down && tilt > 0.8 ? 0.05 + flow * 0.05 : 0);
                bits.update(dt, (p) => {
                    if (Math.abs(p.x - r.x) < r.rx - 6 && p.y > r.y + (1 - level) * 16 && p.y < r.y + 46) { level += 0.00125; return true; }
                    if (p.y > 525) { spilled += 1; return true; }
                    return false;
                });
                if (spilled > 110) { spilled = 0; mouse.down = false; return stage.miss('Zu viel daneben'); }
                if (level > to + 0.03) { level = 0.55; mouse.down = false; bits.list.length = 0; return stage.miss('Zu voll'); }
                still = !mouse.down && !bits.list.length && level >= from && level <= to + 0.03 ? still + dt : 0;
                if (still > 0.35) stage.win(1);
            },
            draw() {
                S.background('bg_wood');
                pot(X, Y); soilIn(X, Y, level); bits.draw();
                S.sprite('sack_open', mouse.x, mouse.y, { h: 290, rot: -0.15 - tilt * 2.05, shadow: 18, pivot: [0.5, 0.05] });
                S.gauge({ x: 880, y: 90, w: 44, h: 380, value: level, from, to, label: 'Erde' });
            },
            end: () => S.hum(0, 0),
        };
    };

    // Erst den Setzling ins Loch fallen lassen, dann rundum andrücken
    Games.seedling = (stage) => {
        const X = 500, Y = 420, bits = S.Particles();
        let sway = 0, speed = 0, last = mouse.x, drop = null, set = 0, time = 0;
        const spots = [0.3, 2.4, 4.5].map((a) => ({ x: 500 + Math.cos(a) * 105, y: 285 + Math.sin(a) * 105 })), pressed = [];
        const rings = S.Rings(spots, { time: 1.15, size: 32 }, (spot) => { pressed.push(spot); S.play.thud(); for (let i = 0; i < 14; i += 1) bits.add({ x: spot.x, y: spot.y, vx: S.random(-90, 90), vy: S.random(-90, 90), gravity: 0, life: 0.35, size: S.random(1.5, 3.5), color: S.soil(), chip: true }); if (pressed.length === spots.length) setTimeout(() => stage.win(1), 450); },
            (spot) => { spots.push({ ...spot }); stage.miss('Daneben'); });
        return {
            help: 'Halte den Setzling ruhig über das Loch und klicke, um ihn einzusetzen.', lives: 3, cursor: false, images: ['bg_wood', 'plant_pot', 'pot_top', 'seedling'],
            update(dt) {
                time += dt; bits.update(dt);
                if (set) { set += dt; if (set > 0.9) rings.update(dt); return; }
                if (drop) {
                    drop.v += 1500 * dt; drop.y += drop.v * dt;
                    if (drop.y < rim(X, Y).y + 42) return;
                    if (Math.abs(drop.x - X) > 24 || Math.abs(sway) > 0.2) { drop = null; stage.miss('Neben dem Loch'); return; }
                    set = 0.01; S.play.thud(); stage.help('Drück die Erde fest: Klicke, wenn der Ring den Kreis erreicht.');
                    for (let i = 0; i < 30; i += 1) bits.add({ x: X + S.random(-40, 40), y: rim(X, Y).y, vx: S.random(-90, 90), vy: S.random(-200, -40), size: S.random(1.5, 4), color: S.soil(), chip: true });
                    return;
                }
                // Der Setzling pendelt an der Hand, und die Hand zittert
                const push = (mouse.x - last) / Math.max(dt, 0.001); last = mouse.x;
                S.probe.sway = sway;
                speed += (-sway * 46 - speed * 2.2 - push * 0.012 + Math.sin(time * 2.1) * 1.1) * dt; sway = S.clamp(sway + speed * dt, -0.9, 0.9);
            },
            down() { if (set) { if (set > 0.9) rings.press(); } else if (!drop) { drop = { x: mouse.x + Math.sin(-sway) * 190, y: Math.min(mouse.y, 120) + 190, v: 0 }; } },
            draw() {
                S.background('bg_wood');
                if (set > 0.55) { // von oben
                    const show = Math.min(1, (set - 0.55) * 4);
                    ctx.save(); ctx.globalAlpha = show;
                    S.sprite('pot_top', 500, 285, { w: 430, shadow: 26 });
                    ctx.fillStyle = 'rgba(0,0,0,.35)'; for (const spot of pressed) { ctx.beginPath(); ctx.ellipse(spot.x, spot.y, 34, 30, 0, 0, 7); ctx.fill(); }
                    for (let i = 0; i < 7; i += 1) { const a = i * 0.898 + 0.3; leaf(500 + Math.cos(a) * 8, 285 + Math.sin(a) * 8, a, i % 2 ? 78 : 98); }
                    ctx.restore(); bits.draw(); rings.draw();
                    return S.progress(pressed.length / 3);
                }
                pot(X, Y); soilIn(X, Y, 0.92);
                const r = rim(X, Y);
                ctx.fillStyle = '#0d0805'; ctx.beginPath(); ctx.ellipse(r.x, r.y + 2, 38, 13, 0, 0, 7); ctx.fill();
                if (!drop && !set) { const gap = Math.abs(mouse.x + Math.sin(-sway) * 190 - X), good = gap < 24 && Math.abs(sway) < 0.2; ctx.setLineDash([6, 8]); ctx.lineWidth = 2; ctx.strokeStyle = good ? C.green : 'rgba(255,255,255,.45)'; ctx.beginPath(); ctx.moveTo(mouse.x - Math.sin(sway) * 190, Math.min(mouse.y, 120) + 210); ctx.lineTo(mouse.x - Math.sin(sway) * 190, r.y); ctx.stroke(); ctx.setLineDash([]); }
                ctx.save();
                if (drop || set) { ctx.beginPath(); ctx.rect(0, 0, S.W, r.y + 8); ctx.clip(); S.sprite('seedling', X === undefined ? 0 : (set ? X : drop.x), set ? r.y + 42 : drop.y, { h: 265, pivot: [0.5, 1] }); } else S.sprite('seedling', mouse.x, Math.min(mouse.y, 120) - 50, { h: 265, rot: sway, shadow: 14, pivot: [0.5, 0.05] });
                ctx.restore(); bits.draw();
            },
        };
    };
    // Ein Blatt von oben, fürs Andrücken
    function leaf(x, y, angle, length) {
        ctx.save(); ctx.translate(x, y); ctx.rotate(angle);
        const tint = ctx.createLinearGradient(0, -14, 0, 14); tint.addColorStop(0, '#7fb552'); tint.addColorStop(0.5, '#4f8a35'); tint.addColorStop(1, '#2f5f22');
        ctx.shadowColor = 'rgba(0,0,0,.5)'; ctx.shadowBlur = 8; ctx.shadowOffsetY = 4;
        ctx.fillStyle = tint; ctx.beginPath(); ctx.moveTo(0, 0);
        const teeth = 7;
        for (let i = 1; i <= teeth; i += 1) { const t = i / teeth, w = Math.sin(t * Math.PI * 0.92) * length * 0.2; ctx.lineTo(t * length - 3, -w - 2.5); ctx.lineTo(t * length - 1, -w * 0.86); }
        ctx.lineTo(length, 0);
        for (let i = teeth; i >= 1; i -= 1) { const t = i / teeth, w = Math.sin(t * Math.PI * 0.92) * length * 0.2; ctx.lineTo(t * length - 1, w * 0.86); ctx.lineTo(t * length - 3, w + 2.5); }
        ctx.closePath(); ctx.fill(); ctx.shadowColor = 'transparent';
        ctx.strokeStyle = 'rgba(190,220,140,.6)'; ctx.lineWidth = 1.2; ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(length * 0.95, 0);
        for (let i = 2; i < teeth; i += 1) { const t = i / teeth, w = Math.sin(t * Math.PI * 0.92) * length * 0.15; ctx.moveTo((t - 0.1) * length, 0); ctx.lineTo(t * length, -w); ctx.moveTo((t - 0.1) * length, 0); ctx.lineTo(t * length, w); }
        ctx.stroke(); ctx.restore();
    }

    // Feuchtigkeit im grünen Bereich halten. Der Bereich wandert.
    Games.water = (stage, { big = false }) => {
        const X = 500, NEED = 3.5, drops = S.Particles();
        let wet = 0.15, held = 0, tilt = 0, time = 0, high = 0;
        const base = big ? 500 : 515;
        return {
            help: 'Halte die Maustaste zum Gießen und bleib im grünen Bereich.', lives: 3, cursor: false, images: ['bg_wood', 'plant', 'seedling', 'plant_pot', 'pot_top', 'watering_can'],
            zone() { const mid = 0.58 + Math.sin(time * 0.9) * 0.13; return [mid - 0.13, mid + 0.13]; },
            update(dt) {
                time += dt;
                tilt = S.lerp(tilt, mouse.down ? 1 : 0, 1 - Math.exp(-dt * 8));
                const pouring = mouse.down && tilt > 0.7, top = big ? 385 : 322;
                if (pouring) for (let i = 0; i < 4; i += 1) drops.add({ x: mouse.x + S.random(-10, 10), y: mouse.y + S.random(-8, 12), vx: S.random(-95, -45), vy: S.random(40, 120), size: S.random(1.4, 2.8), color: '#bfe0f5', alpha: 0.75, long: true, life: 1.5 });
                S.hum(2400, pouring ? 0.07 : 0);
                let got = 0;
                drops.update(dt, (p) => { if (Math.abs(p.x - X) < 105 && p.y > top && p.y < top + 60) { got += 1; return true; } return p.y > 535; });
                wet = S.clamp(wet + got * 0.0021 - dt * 0.13, 0, 1.1);
                const [from, to] = this.zone();
                S.probe.value = wet; S.probe.mid = (from + to) / 2;
                if (wet >= from && wet <= to) held += dt;
                high = wet > to + 0.12 ? high + dt : 0;
                if (high > 0.5 || wet >= 1.08) { wet = 0.3; high = 0; mouse.down = false; drops.list.length = 0; return stage.miss('Zu viel Wasser'); }
                if (held >= NEED) stage.win(1);
            },
            draw() {
                S.background('bg_wood');
                if (big) S.sprite('plant', X, base + 20, { h: 470, shadow: 22, pivot: [0.5, 1] });
                else {
                    pot(X, 405); soilIn(X, 405, 0.92);
                    const r = rim(X, 405); ctx.save(); ctx.beginPath(); ctx.rect(0, 0, S.W, r.y + 6); ctx.clip(); S.sprite('seedling', X, r.y + 74, { h: 260, pivot: [0.5, 1] }); ctx.restore();
                }
                drops.draw();
                // Der Brausekopf sitzt im Bild rechts oben, gespiegelt zeigt er nach links
                S.sprite('watering_can', mouse.x, mouse.y, { w: 250, flip: true, rot: -0.05 - tilt * 0.62, shadow: 16, pivot: [0.95, 0.3] });
                const [from, to] = this.zone();
                S.gauge({ x: 880, y: 90, w: 44, h: 380, value: wet, from, to, label: 'Feuchte' });
                S.progress(held / NEED);
            },
            end: () => S.hum(0, 0),
        };
    };

    // Blüten abschneiden. Jede verpatzte fehlt in der Ernte, abbrechen gibt es trotzdem nicht gratis.
    Games.harvest = (stage, { count = 4 }) => {
        const H = 500, top = 48, at = (x, y) => ({ x: 430 + (x - 0.5) * H * 0.7056, y: top + y * H });
        const spots = [at(0.5, 0.09), at(0.215, 0.305), at(0.75, 0.275), at(0.46, 0.42), at(0.59, 0.49), at(0.28, 0.44)].slice(0, Math.max(1, count)), cuts = [], falling = [], bits = S.Particles();
        let hits = 0, work = 0, over = 0;
        const rings = S.Rings(spots, { time: 1.05, pause: 0.35, size: 34 }, (spot) => { hits += 1; work = 0.35; S.play.snip(); falling.push({ x: spot.x, y: spot.y, vx: (790 - spot.x) / 0.8, vy: -260, t: 0 }); chips(spot, 10); }, (spot) => { S.play.bad(); cuts.push({ ...spot, bad: true }); chips(spot, 22); stage.note('Zerdrückt', false); });
        const chips = (spot, number) => { for (let i = 0; i < number; i += 1) bits.add({ x: spot.x, y: spot.y, vx: S.random(-130, 130), vy: S.random(-180, 20), size: S.random(1.5, 3.5), color: ['#5d7c2f', '#8aa04b', '#3f5d22', '#a8763a'][i % 4], chip: true }); };
        const pile = [[0, 0, 0], [-46, 12, 1], [44, 14, 2], [-6, 30, 3], [30, 34, 4], [-34, 36, 5]];
        return {
            help: 'Schneide jede Blüte ab, wenn der Ring den Kreis erreicht.', lives: 0, cursor: false, images: ['bg_wood', 'plant', 'scissors', 'weed_bud', 'drying_tray'],
            update(dt) {
                bits.update(dt); rings.update(dt); work = Math.max(0, work - dt);
                for (const bud of falling) if (bud.t < 0.8) { bud.t = Math.min(0.8, bud.t + dt); bud.vy += 1150 * dt; bud.x += bud.vx * dt; bud.y = bud.t >= 0.8 ? 0 : bud.y + bud.vy * dt; if (bud.t >= 0.8) S.play.rustle(); }
                if (rings.over) { over += dt; if (over > 1.2) stage.win(hits / spots.length, hits); }
            },
            down() { rings.press(); work = Math.max(work, 0.18); },
            draw() {
                S.background('bg_wood');
                S.sprite('plant', 430, top, { h: H, shadow: 22, pivot: [0.5, 0] });
                S.sprite('drying_tray', 800, 420, { w: 330, shadow: 20 });
                falling.forEach((bud, index) => { if (bud.t >= 0.8) { const [dx, dy, r] = pile[index % 6]; S.sprite('weed_bud', 800 + dx, 400 + dy, { w: 82, rot: r, shadow: 6 }); } });
                for (const bud of falling) if (bud.t < 0.8) S.sprite('weed_bud', bud.x, bud.y, { w: 82, rot: bud.t * 5, shadow: 10 });
                bits.draw(); rings.draw();
                scissors(mouse.x, mouse.y, 150, work);
                S.text(`${hits} von ${spots.length}`, 800, 540, { size: 16 });
            },
        };
    };

    // Zwei Blüten ins Tütchen ziehen, zudrücken, nächstes. Aufhören geht jederzeit, was fertig ist, zählt.
    Games.bag = (stage, { count = 1, per = 2 }) => {
        const BX = 640, BY = 300, BH = 400, BW = BH * 631 / 892, edge = BY - BH / 2 + 18;
        const home = (i) => ({ x: 190 + (i % 2) * 120, y: 250 + Math.floor(i / 2) * 110 });
        let made = 0, slide = 1, zip = 0, sealed = 0, buds = [], held = null;
        const fresh = () => { buds = Array.from({ length: per }, (_, i) => ({ ...home(i), home: home(i), rot: i * 2.1 + made, in: false })); zip = 0; sealed = 0; slide = 1; };
        fresh();
        const full = () => buds.every((bud) => bud.in);
        return {
            help: `Zieh ${per} Blüten in das Tütchen und drück den Verschluss zu.`, lives: 0, partial: true, images: ['bg_wood', 'weed_bud', 'zip_open', 'drying_tray'],
            update(dt) {
                slide = Math.max(0, slide - dt * 4);
                if (sealed) { sealed += dt; if (sealed > 0.55) { made += 1; stage.count(made); if (made >= count) return stage.win(1, made); fresh(); } return; }
                if (held) { held.x = mouse.x; held.y = mouse.y; }
                for (const bud of buds) if (!bud.in && bud !== held) { bud.x = S.lerp(bud.x, bud.home.x, 1 - Math.exp(-dt * 10)); bud.y = S.lerp(bud.y, bud.home.y, 1 - Math.exp(-dt * 10)); } else if (bud.in) { bud.y = Math.min(bud.rest, bud.y + 620 * dt); }
                if (full() && mouse.down && Math.abs(mouse.y - edge) < 34) {
                    const share = (mouse.x - (BX - BW / 2)) / BW;
                    if (share > zip && share < zip + 0.2) { if (Math.floor(share * 12) > Math.floor(zip * 12)) S.play.zip(); zip = share; }
                    if (zip > 0.96) { zip = 1; sealed = 0.01; S.play.good(); }
                }
            },
            down() { if (sealed) return; for (const bud of buds) if (!bud.in && S.near(mouse.x, mouse.y, bud.x, bud.y) < 55) { held = bud; S.play.rustle(); return; } },
            up() {
                if (!held) return;
                const bud = held; held = null;
                if (Math.abs(mouse.x - BX) < BW / 2 && mouse.y > edge - 90 && mouse.y < BY + 120) { bud.in = true; bud.x = S.clamp(mouse.x, BX - 50, BX + 50); bud.y = Math.max(mouse.y, edge + 30); bud.rest = BY + BH / 2 - 62 - buds.filter((other) => other.in).length * 22; S.play.rustle(); if (full()) stage.help('Fahr mit gedrückter Maustaste von links nach rechts über den Verschluss.'); }
            },
            draw() {
                S.background('bg_wood');
                S.sprite('drying_tray', 250, 300, { w: 400, shadow: 22 });
                const out = sealed ? Math.max(0, sealed - 0.25) * 2600 : 0, shift = slide * slide * 420 + out;
                ctx.save(); ctx.translate(shift, 0);
                ctx.fillStyle = 'rgba(0,0,0,.25)'; ctx.beginPath(); ctx.ellipse(BX + 8, BY + BH / 2, BW * 0.5, 10, 0, 0, 7); ctx.fill();
                ctx.save(); ctx.beginPath(); ctx.rect(BX - BW / 2 + 4, edge - 20, BW - 8, BH); ctx.clip();
                for (const bud of buds) if (bud.in) S.sprite('weed_bud', bud.x, bud.y, { w: 128, rot: bud.rot });
                ctx.restore();
                S.sprite('zip_open', BX, BY, { h: BH });
                if (full() && !sealed) { ctx.strokeStyle = 'rgba(255,255,255,.7)'; ctx.lineWidth = 3; ctx.setLineDash([10, 8]); ctx.beginPath(); ctx.moveTo(BX - BW / 2 + BW * zip, edge); ctx.lineTo(BX + BW / 2, edge); ctx.stroke(); ctx.setLineDash([]); S.ring(BX - BW / 2 + BW * zip, edge, 12, 22 + Math.sin(performance.now() / 160) * 4, C.green); }
                if (zip) { ctx.strokeStyle = C.blue; ctx.lineWidth = 6; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(BX - BW / 2 + 4, edge); ctx.lineTo(BX - BW / 2 + BW * zip - 4, edge); ctx.stroke(); }
                ctx.restore();
                for (const bud of buds) if (!bud.in && bud !== held) S.sprite('weed_bud', bud.x, bud.y, { w: 120, rot: bud.rot, shadow: 9 });
                if (held) S.sprite('weed_bud', held.x, held.y, { w: 134, rot: held.rot, shadow: 20 });
                S.text(`${made} von ${count}`, 900, 300, { size: 18 });
            },
        };
    };
    Games.shared = { scissors, guide };
})();
