// Bilder der Fenster. Aufruf: node injuries_ui.js <Ordner mit den Skripten> <Zielordner>
const { chromium } = require('playwright'), fs = require('fs'); const W = process.argv[2], OUT = process.argv[3];
const types = { html: 'text/html', js: 'text/javascript', css: 'text/css', webp: 'image/webp' };
(async () => {
  const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'] }); let replies = {}; const posts = [];
  async function page(name) {
    const p = await b.newPage({ viewport: { width: 1600, height: 900 } }); p.on('pageerror', (e) => console.log('ERR', e.message));
    await p.route('**/*', (r) => { const u = new URL(r.request().url()), h = u.hostname.replace('cfx-nui-', ''); const headers = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
      if (r.request().method() === 'OPTIONS') return r.fulfill({ status: 200, headers });
      if (r.request().method() === 'POST') { const d = JSON.parse(r.request().postData() || '{}'), k = u.pathname.slice(1) === 'ask' || u.pathname.slice(1) === 'act' ? d.name : u.pathname.slice(1); posts.push(k === 'mdt:units' ? '' : k); return r.fulfill({ status: 200, headers, contentType: 'application/json', body: JSON.stringify(replies[k] || { ok: true }) }); }
      const f = W + '/' + h + u.pathname; if (!fs.existsSync(f)) { console.log('fehlt', u.href); return r.fulfill({ status: 404 }); } r.fulfill({ status: 200, headers, contentType: types[f.split('.').pop()], body: fs.readFileSync(f) }); });
    await p.goto(`https://cfx-nui-${name}/web/index.html`); await p.addStyleTag({ content: 'body{height:100vh;background:linear-gradient(160deg,#7a8a93,#4b5a52 60%,#3b3f38)}' });
    const wait = () => p.waitForTimeout(200);
    return { p, send: async (action, data) => { await p.evaluate((m) => window.postMessage(m), { action, data }); await wait(); }, click: async (id) => { await p.click(`[data-id="${id}"]`, { timeout: 3000 }); await wait(); }, shot: (n, full) => (full ? p : p.locator('#window')).screenshot({ path: `${OUT}/${n}.png` }) };
  }
  const v = await page('rp_injuries'); const inj = (id, kind, part, label, place, bleeding, need, action, item, medic, minutes) => ({ id, kind, part, label, place, bleeding, need, action, item, medic, minutes });
  const data = { target: 4, own: false, medic: true, down: true, health: 0, held: { bandage: 3, suture_kit: 2 }, injuries: [inj(1, 'gunshot', 'arm_l', '2 Schusswunden', 'Linker Arm', true, 'Blutung stoppen', 'Verband anlegen', 'bandage', false), inj(2, 'cut', 'torso', 'Schnittwunde', 'Oberkörper', false, 'Muss genäht werden', 'Wunde nähen', 'suture_kit', true), inj(3, 'fracture', 'leg_r', 'Knochenbruch', 'Rechtes Bein', false, 'Muss geschient werden', 'Schiene anlegen', 'splint', true), inj(4, 'concussion', 'head', 'Gehirnerschütterung', 'Kopf', false, null, null, null, false, 3)] };
  replies.treat = { ok: false, error: 'Die Person ist nicht mehr neben dir.' }; await v.send('body', { bleed: 4, parts: { arm_l: 'bleed', leg_r: 'hurt' } }); await v.shot('i0', true); await v.send('work', { text: 'Verband anlegen', time: 5000 }); await v.send('patient', data); await v.shot('i1', true); await v.click('t-1'); await v.p.locator('#window [data-part=torso]').click(); await v.shot('i2'); await v.send('patient', { ...data, own: true, medic: false, down: false, health: 60 }); await v.shot('i3'); await v.send('patient', { ...data, injuries: {} }); await v.shot('i4');
  // Geschicklichkeit: einmal gut, einmal schlecht gespielt
  const results = []; await v.p.route('**/game', (r) => { if (r.request().method() === 'POST') results.push(JSON.parse(r.request().postData())); return r.fulfill({ status: 200, headers: { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' }, contentType: 'application/json', body: '{"ok":true}' }); });
  const m = v.p.mouse, sleep = (t) => v.p.waitForTimeout(t), pilot = () => v.p.evaluate(() => Game.pilot() || null); let box, before = 0;
  const to = (q, steps = 1) => m.move(box.x + q.x / 640 * box.width, box.y + q.y / 400 * box.height, { steps });
  const start = async (kind) => { before = results.length; await v.send('game', { kind, title: 'Linker Arm: ' + kind }); box = await v.p.locator('#game canvas').boundingBox(); };
  const end = async (kind, want) => { for (let i = 0; i < 60 && results.length === before; i += 1) await sleep(100); const r = results[before]; console.log(r && r.ok === want ? 'gut' : 'FEHLER', kind, want, JSON.stringify(r)); };
  const snap = (n) => v.p.locator('#game').screenshot({ path: `${OUT}/g-${n}.png` });
  const good = {
    async bandage() { const { centre: c } = await pilot(); for (let i = 0; i < 300 && await pilot(); i += 1) { const a = i * .13; await to({ x: c.x + Math.cos(a) * 130, y: c.y + Math.sin(a) * 130 }); await sleep(8); if (i === 110) await snap('bandage'); if (i > 205) break; } },
    async forceps() { const { path } = await pilot(); const walk = async (list) => { for (let i = 1; i < list.length; i += 1) { const a = list[i - 1], b = list[i]; for (let k = 1; k <= 12; k += 1) { await to({ x: a.x + (b.x - a.x) * k / 12, y: a.y + (b.y - a.y) * k / 12 }); await sleep(20); } } }; await to(path[0]); await m.down(); await m.up(); await walk(path); await sleep(60); await snap('forceps'); await m.down(); await m.up(); await walk([...path].reverse()); },
    async suture() { for (let i = 0; i < 10; i += 1) { const { points, next } = await pilot(); await to(points[next]); if (i === 5) await snap('suture'); await m.down(); await m.up(); await sleep(60); } },
    async splint() { let s = await pilot(); await to({ x: s.aim, y: 200 }); await m.down(); await sleep(900); await snap('splint1'); for (let i = 0; i < 40 && !(s = await pilot()).straight; i += 1) await sleep(100); await m.up(); for (let k = 0; k < 3; k += 1) { await m.down(); while ((s = await pilot()).pressure < .66) await sleep(15); if (k === 1) await snap('splint2'); await m.up(); await sleep(80); } },
    async gel() { await to({ x: 110, y: 70 }); await m.down(); let n = 0; for (let y = 75; y <= 335; y += 32) { const r = n++ % 2; for (let k = 0; k <= 20; k += 1) { await to({ x: r ? 520 - k * 21 : 100 + k * 21, y }); await sleep(12); } if (n === 5) await snap('gel'); } await m.up(); },
    async cpr() { await sleep(300); const s = await pilot(); await v.p.evaluate(({ beat, count }) => { const t0 = performance.now(), b = Game.pilot().begin; let i = 0; const now = () => Game.clock(); const id = setInterval(() => { if (i >= count || !Game.pilot()) return clearInterval(id); if (now() >= b + i * beat) { i += 1; document.dispatchEvent(new KeyboardEvent('keydown', { code: 'Space' })); } }, 5); }, s); await sleep(5000); await snap('cpr'); await sleep(8000); },
  };
  const bad = {
    async bandage() { const { centre: c } = await pilot(); for (let i = 0; i < 900 && await pilot(); i += 1) await to({ x: c.x + Math.cos(i) * 130, y: c.y + Math.sin(i) * 130 }); },
    async forceps() { const { path } = await pilot(); for (let i = 0; i < 3; i += 1) { await to(path[0]); await m.down(); await m.up(); await sleep(50); await to({ x: 320, y: 20 }); await sleep(900); } },
    async suture() { for (let i = 0; i < 3; i += 1) { await to({ x: 600, y: 380 }); await m.down(); await m.up(); await sleep(900); } },
    async splint() { const s = await pilot(); await to({ x: s.aim, y: 200 }); await m.down(); for (let i = 0; i < 40 && !(await pilot()).straight; i += 1) await sleep(100); await m.up(); for (let k = 0; k < 3; k += 1) { await m.down(); await sleep(300); await m.up(); await sleep(900); } },
    async gel() { for (let j = 0; j < 3; j += 1) { await to({ x: 20, y: 20 }); await m.down(); for (let i = 0; i < 14; i += 1) { await to({ x: i % 2 ? 620 : 20, y: 20 }); await sleep(12); } await m.up(); await sleep(900); } },
    async cpr() { await sleep(13500); },
  };
  for (const kind of (process.argv[4] || 'bandage forceps suture splint gel cpr').split(' ')) { await start(kind); await good[kind](); await end(kind, true); await start(kind); await bad[kind](); await end(kind, false); }
  // Esc bricht nur das Spiel ab, das Fenster bleibt offen
  await v.send('patient', data); await start('suture'); await v.p.keyboard.press('Escape'); await sleep(200); console.log(results.at(-1).aborted && !(await v.p.locator('#window').isHidden()) && !posts.includes('close') ? 'gut' : 'FEHLER', 'Esc');
  console.log(posts.join(' ')); await b.close();
})();
