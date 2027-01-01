// Spielt das Abbauen mit echten Klicks und macht Bilder. Aufruf: node gathering_ui.js <Ordner mit den Skripten> <Zielordner>
const { chromium } = require('playwright'), fs = require('fs'); const W = process.argv[2], OUT = process.argv[3];
const types = { html: 'text/html', js: 'text/javascript', css: 'text/css', webp: 'image/webp' };
const G = (name, label, price, count) => ({ name, label, price, count, normal: { coal: 4, iron_ore: 7, copper_ore: 10, silver_ore: 18, gold_ore: 35, raw_emerald: 75, raw_diamond: 250 }[name] });
const offer = { label: 'Erzankauf', stamp: 1, subtitle: 'Barzahlung. Neue Preise jede halbe Stunde.', goods: [G('coal', 'Kohle', 4, 23), G('iron_ore', 'Eisenerz', 9, 17), G('copper_ore', 'Kupfererz', 8, 14), G('silver_ore', 'Silbererz', 18, 9), G('gold_ore', 'Golderz', 42, 4), G('raw_emerald', 'Rohsmaragd', 75, 1), G('raw_diamond', 'Rohdiamant', 219, 0)] };
(async () => {
  const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'] }); const p = await b.newPage({ viewport: { width: 1920, height: 1080 } });
  let reply = { ok: true }; const posts = []; p.on('pageerror', (e) => console.log('ERR', e.message));
  await p.route('**/*', (r) => { const u = new URL(r.request().url()), h = u.hostname.replace('cfx-nui-', ''); const headers = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
    if (r.request().method() === 'OPTIONS') return r.fulfill({ status: 200, headers }); if (r.request().method() === 'POST') { posts.push([u.pathname.slice(1), JSON.parse(r.request().postData())]); return r.fulfill({ status: 200, headers, contentType: 'application/json', body: JSON.stringify(reply) }); }
    const f = W + '/' + h + u.pathname; if (!fs.existsSync(f)) { console.log('fehlt', u.href); return r.fulfill({ status: 404 }); } r.fulfill({ status: 200, headers, contentType: types[f.split('.').pop()], body: fs.readFileSync(f) }); });
  await p.goto('https://cfx-nui-rp_gathering/web/index.html'); await p.addStyleTag({ content: 'body{height:100vh;background:linear-gradient(160deg,#a89a80,#8a7a62 55%,#5c5142)}' });
  const send = async (action, data) => { await p.evaluate((m) => window.postMessage(m), { action, data }); await p.waitForTimeout(150); };
  const size = await p.evaluate(() => parseFloat(getComputedStyle(document.documentElement).fontSize));
  // Punkte 1 bis 3 treffen, 4 zu früh, 5 gar nicht, 6 vorbei, dann 6 richtig
  const hits = [[-12, -6], [14, 8], [0, 0], [10, -8], [-14, 7], [5, 5]].map(([x, y]) => ({ x, y, time: 1000 }));
  const data = { title: 'Fels abbauen', hits, radius: 2.6, good: 220, perfect: 80, pause: 500 };
  const spot = () => p.waitForSelector('.spot'), gone = () => p.waitForSelector('.spot', { state: 'detached' }), to = (h, dx = 0) => p.mouse.move(960 + (h.x + dx) * size, 540 + h.y * size);
  await send('hint', { key: 'E', text: 'Fels abbauen' }); await p.screenshot({ path: `${OUT}/g1.png` }); await send('hint', false); await send('work', data);
  for (let i = 0; i < 6; i++) { await to(hits[i], i === 5 ? 4 : 0); await spot(); if (i === 4) { await gone(); continue; } if (i === 5) { await p.mouse.down(); await p.mouse.up(); await to(hits[5]); }
    await p.waitForTimeout(i === 3 ? 200 : 760); if (i === 1) await p.screenshot({ path: `${OUT}/g2.png` }); if (i !== 3) await p.waitForFunction(() => document.querySelector('.spot--now')).catch(() => {}); if (i < 3) await p.waitForTimeout(150); await p.mouse.down(); await p.mouse.up(); await gone(); if (i === 3) await p.screenshot({ path: `${OUT}/g3.png` }); }
  await p.waitForTimeout(900); const fin = posts.find(([n]) => n === 'finish'); console.log(JSON.stringify(fin), posts.filter(([n]) => n === 'swing').map(([, d]) => d.result).join(' ')); await send('work', false);
  await send('work', data); await p.keyboard.press('Escape'); await p.waitForTimeout(100); console.log(posts.at(-1)[0]); await send('work', false);
  const shot = (n) => p.locator('#sale').screenshot({ path: `${OUT}/${n}.png` });
  await send('sale', offer); await p.click('[data-id=gold_ore]'); await p.waitForTimeout(150); await shot('g4');
  reply = { ok: false, error: 'price_changed', offer: { ...offer, stamp: 2 } }; await p.click('[data-id=sell]'); await p.waitForTimeout(250); await shot('g6'); console.log(await p.getAttribute('[data-id=gold_ore]', 'aria-pressed'));
  reply = { ok: true, data: { total: 708, pieces: 64, offer: { ...offer, goods: offer.goods.map((g) => ({ ...g, count: g.name === 'gold_ore' ? 4 : 0 })) } } }; await p.click('[data-id=sell]'); await p.waitForTimeout(250); await shot('g5'); console.log(JSON.stringify(posts.at(-1)));
  await b.close();
})();
