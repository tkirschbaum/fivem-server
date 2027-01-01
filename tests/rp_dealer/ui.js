// Bilder der Oberfläche. Aufruf: node ui.js <Ordner mit den Skripten>, puppeteer-core muss auffindbar sein.
const pp = require('puppeteer-core'), fs = require('fs'); const W = process.argv[2];
const types = { html: 'text/html', js: 'text/javascript', css: 'text/css' };
const catalog = fs.readFileSync(W + '/rp_vehicles/shared/catalog.lua', 'utf8'), prices = fs.readFileSync(W + '/rp_dealer/shared/prices.lua', 'utf8'), config = fs.readFileSync(W + '/rp_dealer/shared/config.lua', 'utf8');
const price = Object.fromEntries([...prices.matchAll(/(\w+) = (\d+),/g)].map((m) => [m[1], +m[2]]));
const models = []; for (const [, head, body] of catalog.matchAll(/group\(\{([^\n]*?)\}, \{([\s\S]*?)\n\}\)/g)) { const cls = head.match(/class = '([^']+)'/)[1], tank = +head.match(/tank = (\d+)/)[1], trunk = +(head.match(/slots = (\d+)/) || [0, 0])[1]; for (const [, m, l] of body.matchAll(/(\w+) = '([^']+)'/g)) { const s = (m.charCodeAt(0) * 7 + m.length * 13) % 40; models.push({ model: m, label: l, class: cls, price: price[m], tank, trunk, stats: { speed: 140 + s, acceleration: .15 + s / 200, braking: .5 + s / 100, traction: 1.8 + s / 60 } }); } }
const colours = [...config.matchAll(/id = (\d+), label = '([^']+)', hex = '([^']+)'/g)].map((m) => ({ id: +m[1], label: m[2], hex: m[3] }));
const own = [{ id: 1, model: 'sultan', label: 'Karin Sultan', class: 'Sportwagen', plate: '46EEK572', price: 11960, new: 26000, engine: 87, body: 91, colour: 27 }];
(async () => {
  const b = await pp.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox', '--disable-gpu'], headless: true });
  const p = await b.newPage(); await p.setViewport({ width: 1920, height: 1080 }); const posts = []; let reply = () => ({ ok: true });
  p.on('pageerror', (e) => console.log('ERR', e.message)); await p.setRequestInterception(true);
  p.on('request', (r) => { const u = new URL(r.url()), h = u.hostname.replace('cfx-nui-', ''), cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
    if (r.method() === 'OPTIONS') return r.respond({ status: 200, headers: cors });
    if (r.method() === 'POST') { posts.push(u.pathname.slice(1) + r.postData()); return r.respond({ status: 200, contentType: 'application/json', headers: cors, body: JSON.stringify(reply(u.pathname.slice(1))) }); }
    const f = W + '/' + h + u.pathname; if (!fs.existsSync(f)) return r.respond({ status: 404 }); r.respond({ status: 200, contentType: types[f.split('.').pop()] || 'text/plain', headers: cors, body: fs.readFileSync(f) }); });
  await p.goto('https://cfx-nui-rp_dealer/web/index.html'); await p.addStyleTag({ content: 'body{height:100vh;background:linear-gradient(160deg,#7a8a93,#4b5a52 60%,#3b3f38)}' });
  const wait = () => new Promise((r) => setTimeout(r, 250));
  const send = async (a, d) => { await p.evaluate((a, d) => window.postMessage({ action: a, data: d }), a, d); await wait(); };
  const click = async (t) => { await p.evaluate((t) => [...document.querySelectorAll('button')].filter((x) => x.offsetParent).find((x) => x.textContent.startsWith(t)).click(), t); await wait(); };
  const shot = (n) => p.screenshot({ path: n + '.png' });
  await send('open', { label: 'Autohaus Innenstadt', models, own, colours }); await shot('d1');
  await click('Sportwagen'); await click('Karin Sultan'); await click('Zum Vergleich'); await click('Annis Elegy'); await shot('d2');
  reply = (n) => n === 'buy' ? { ok: false, error: 'insufficient_funds' } : { ok: true }; await click('Kaufen'); // Umschalter oben
  await p.evaluate(() => document.querySelector('.ui-footer .ui-btn--confirm').click()); await wait(); await shot('d3'); await click('Jetzt kaufen'); await shot('d4');
  await p.type('.ui-input', 'elegy'); await wait(); console.log('Suche', await p.evaluate(() => [document.activeElement.value, document.querySelectorAll('.ui-item').length].join()));
  await click('Verkaufen'); await shot('d5'); await p.keyboard.press('Escape'); await wait(); await send('close'); await send('clock', 90); await send('hint', { key: 'E', text: 'Autohaus Innenstadt' }); await shot('d6');
  await p.setViewport({ width: 1280, height: 720 }); await send('open', { label: 'Autohaus Innenstadt', models, own: {}, colours }); await shot('d7'); await click('Verkaufen'); await shot('d8');
  console.log(posts.join('\n')); await b.close();
})();
