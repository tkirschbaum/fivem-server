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
  replies.treat = { ok: false, error: 'Die Person ist nicht mehr neben dir.' }; await v.send('bleed', 2); await v.send('work', { text: 'Verband anlegen', time: 5000 }); await v.send('patient', data); await v.shot('i1', true); await v.click('t-1'); await v.p.locator('[data-part=torso]').click(); await v.shot('i2'); await v.send('patient', { ...data, own: true, medic: false, down: false, health: 60 }); await v.shot('i3'); await v.send('patient', { ...data, injuries: {} }); await v.shot('i4');
  console.log(posts.join(' ')); await b.close();
})();
