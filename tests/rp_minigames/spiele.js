// Spielt Minispiele im Browser und macht Bilder. Aufruf: node spiele.js <repo> <ziel> [spiel ...]
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const [repo, out, ...only] = process.argv.slice(2);
const RUNS = require('./ablauf.js');
(async () => {
    const browser = await chromium.launch(); let bad = 0;
    await Promise.all(Object.entries(RUNS).filter(([name]) => !only.length || only.includes(name)).map(async ([name, { step, play, want, shots = [] }]) => {
        const page = await browser.newPage({ viewport: { width: 1280, height: 720 } }), posts = [];
        page.on('pageerror', (e) => { bad += 1; console.log(name, 'FEHLER', e.message); });
        await page.route('**/*', (r) => { const u = new URL(r.request().url()); if (r.request().method() === 'POST') { posts.push([u.pathname.slice(1), JSON.parse(r.request().postData() || '{}')]); return r.fulfill({ body: '{"ok":true}' }); } const m = u.host.match(/^cfx-nui-(\w+)$/), f = path.join(repo, m ? m[1] : 'rp_minigames/web', u.pathname); return fs.existsSync(f) ? r.fulfill({ path: f, headers: { 'access-control-allow-origin': '*' } }) : r.fulfill({ status: 404, body: '' }); });
        await page.goto('http://spiele.test/index.html');
        await page.evaluate(() => { document.documentElement.style.background = '#56645c'; });
        await page.evaluate((s) => window.postMessage({ action: 'play', data: { title: 'Minispiel', steps: [s] } }, '*'), { game: name, ...step });
        await page.waitForTimeout(400);
        const box = await page.locator('#canvas').boundingBox(), k = box.width / 1000;
        const at = (x, y) => [box.x + x * k, box.y + y * k]; let shot = 0;
        const tools = { page, posts, move: (x, y, steps = 1) => page.mouse.move(...at(x, y), { steps }), down: () => page.mouse.down(), up: () => page.mouse.up(), wait: (ms) => page.waitForTimeout(ms), shot: async () => { await page.screenshot({ path: `${out}/mg-${name}-${shot}.png` }); shot += 1; }, done: () => posts.find((p) => p[0] === 'done')?.[1] };
        await play(tools);
        for (let i = 0; i < 60 && !tools.done(); i += 1) await page.waitForTimeout(100);
        const result = JSON.stringify(tools.done()), ok = want(tools.done() || {});
        if (!ok) { bad += 1; await tools.shot(); }
        console.log(ok ? 'ok  ' : 'NEIN', name, result);
        await page.close();
    }));
    await browser.close(); console.log(bad ? `${bad} Fehler` : 'OK'); process.exit(bad ? 1 : 0);
})();
