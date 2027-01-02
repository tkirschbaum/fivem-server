// Wie ein geübter Spieler die Minispiele löst. Stage.probe verrät den Zustand des Spiels.
const probe = (t) => t.page.evaluate(() => ({ ...Stage.probe }));
async function until(t, test, ms = 8000) { for (let i = 0; i < ms / 15; i += 1) { const p = await probe(t); if (test(p)) return p; await t.wait(12); } return probe(t); }
async function rings(t, count, shotAt) {
    for (let i = 0; i < count; i += 1) {
        const p = await until(t, (s) => s.ring && s.ring.index === i);
        await t.move(p.ring.x, p.ring.y);
        if (i === shotAt) { await t.wait(450); await t.shot(); }
        await until(t, (s) => s.ring && s.ring.left < 0.1);
        await t.down(); await t.up();
    }
}
// Haltet einen Wert in der Mitte: drücken, wenn er zu klein ist
async function hold(t, ms, shots = []) {
    const start = Date.now(); let down = false;
    while (Date.now() - start < ms && !t.done()) {
        const p = await probe(t), want = p.value < p.mid;
        if (want !== down) { down = want; await (down ? t.down() : t.up()); }
        if (shots.length && Date.now() - start > shots[0]) { shots.shift(); await t.shot(); }
        await t.wait(12);
    }
    if (down) await t.up();
}
module.exports = {
    soil_cut: { async play(t) { await t.move(352, 128); await t.down(); for (let i = 0; i <= 60; i += 1) { await t.move(352 + i * 4.95, 128 + Math.sin(i / 60 * Math.PI * 2.5) * 8); await t.wait(16); if (i === 30) await t.shot(); } await t.wait(250); await t.shot(); await t.up(); }, want: (r) => r.ok },
    soil_fill: { async play(t) { await t.move(430, 150); await t.down(); await until(t, (p) => p.value > 0.45, 15000); await t.shot(); await until(t, (p) => p.value > 0.88, 15000); await t.up(); await t.wait(900); await t.shot(); }, want: (r) => r.ok },
    seedling: { async play(t) { await t.move(490, 60); await t.wait(150); await t.move(500, 60); await until(t, (p) => Math.abs(p.sway) < 0.03 , 200); await t.shot(); await t.wait(1200); await until(t, (p) => Math.abs(p.sway) < 0.05); await t.down(); await t.up(); await rings(t, 3, 1); }, want: (r) => r.ok },
    water: { async play(t) { await t.move(620, 130); await hold(t, 20000, [1500, 3500]); }, want: (r) => r.ok },
    harvest: { step: { count: 4 }, async play(t) { await rings(t, 4, 2); await t.wait(900); await t.shot(); }, want: (r) => r.ok && r.count >= 3 },
    bag: { step: { count: 2 }, async play(t) {
        for (let k = 0; k < 2; k += 1) {
            await t.wait(300);
            for (const x of [190, 310]) { await t.move(x, 250); await t.down(); await t.move(640, 220, 8); await t.wait(40); if (!k && x === 310) await t.shot(); await t.up(); await t.wait(200); }
            await t.wait(300); await t.move(500, 118); await t.down(); for (let x = 500; x <= 790; x += 12) { await t.move(x, 118); await t.wait(12); if (!k && x === 644) await t.shot(); } await t.up(); await t.wait(650);
        } }, want: (r) => r.ok && r.count === 2 },
    pick: { step: { count: 5 }, async play(t) { for (let i = 0; i < 5; i += 1) { const { leaf } = await until(t, (p) => p.leaf && p.leaf.index === i); await t.move(leaf.x, leaf.y); await t.wait(60); await t.down(); for (let d = 0; d <= 135; d += 4) { await t.move(leaf.x + Math.cos(leaf.pull * Math.PI / 180) * d, leaf.y + Math.sin(leaf.pull * Math.PI / 180) * d); await t.wait(14); if (i === 2 && d === 80) await t.shot(); } await t.up(); } }, want: (r) => r.ok && r.count === 5 },
    stir: { async play(t) { await t.move(560, 285); await t.down(); const start = Date.now(); let n = 0; while (!t.done() && Date.now() - start < 16000) { const a = (Date.now() - start) / 1000 * 6.3; await t.move(440 + Math.cos(a) * 120, 285 + Math.sin(a) * 120); await t.wait(8); if (Date.now() - start > 1500 + n * 3500 && n < 2) { n += 1; await t.shot(); } } await t.up(); }, want: (r) => r.ok },
    spread: { async play(t) { await t.move(205, 120); await t.down(); let n = 0; for (const y of [130, 200, 275, 350, 420]) { for (let k = 0; k <= 28; k += 1) { await t.move(n % 2 ? 700 - k * 18 : 196 + k * 18, y); await t.wait(8); } n += 1; if (n === 3) await t.shot(); } for (const x of [200, 700]) for (let y = 110; y < 445; y += 12) { await t.move(x, y); await t.wait(6); } await t.up(); }, want: (r) => r.ok },
    press: { async play(t) { await t.move(300, 200); for (let i = 0; i < 3; i += 1) { await until(t, (p) => p.value < 0.02); await t.down(); await until(t, (p) => p.value > p.mid - 0.02); if (i === 1) await t.shot(); else await t.up(); if (i === 1) { await t.up(); await t.wait(1200); i -= t.again ? 0 : 1; t.again = true; } await t.wait(200); } }, want: (r) => r.ok },
    wrap: { async play(t) { for (const points of [[[338, 392], [338, 278], [617, 114]], [[606, 376], [602, 274], [406, 149]]]) { await t.move(...points[0]); await t.wait(50); await t.down(); for (const k of [0, 1]) for (let i = 0; i <= 25; i += 1) { const [a, b] = [points[k], points[k + 1]]; await t.move(a[0] + (b[0] - a[0]) * i / 25, a[1] + (b[1] - a[1]) * i / 25); await t.wait(28); if (i === 15 && k && a[0] === 602) await t.shot(); } await t.wait(120); await t.up(); } await t.wait(200); await t.shot(); }, want: (r) => r.ok },
    crush: { async play(t) { await rings(t, 7, 5); }, want: (r) => r.ok && r.count >= 6 },
    weigh: { step: { count: 2 }, async play(t) { for (let i = 0; i < 2; i += 1) { await until(t, (p) => !p.sealed && p.value === 0); await t.wait(350); await t.move(560, 110); await t.down(); await until(t, (p) => p.value > 4.75); await t.up(); if (!i) await t.shot(); await t.wait(150); } }, want: (r) => r.ok && r.count === 2 },
    cook: { async play(t) { const send = (data) => t.page.evaluate((d) => window.postMessage({ action: 'state', data: d }, '*'), data); await send({ temp: 0.55, from: 0.48, to: 0.62, danger: 0.9, left: 190, total: 300, quality: 0.86, valve: 3, phase: 'Aufkochen' }); await t.move(820, 300); for (let i = 0; i < 6; i += 1) await t.page.mouse.wheel(0, -100); await t.wait(1500); await t.shot(); await t.move(121 + 0, 100); await t.move(360 - 240 + (440 - 366) / 294 * 480, 285 - 236 + (634 - 602) / 288 * 472); await t.down(); await t.up(); await t.wait(200); t.posts.push(['done', { level: t.posts.filter((p) => p[1].level).pop()?.[1].level, valve: t.posts.some((p) => p[1].valve) }]); }, want: (r) => r.level === 6 && r.valve },
};
