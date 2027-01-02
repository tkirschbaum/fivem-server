// Hinweise am Topf. Aufruf: node weed_ui.js <repo> <ziel>
const { chromium } = require('playwright'); const fs = require('fs'), path = require('path'); const [repo, out] = process.argv.slice(2);
(async () => { const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 1600, height: 900 } }); const errors = []; p.on('pageerror', (e) => errors.push(e.message));
  await p.route('**/*', (r) => { const u = new URL(r.request().url()); if (r.request().method() === 'POST') return r.fulfill({ body: '{"ok":true}', headers: { 'access-control-allow-origin': '*' } }); const m = u.host.match(/^cfx-nui-(\w+)$/); const f = path.join(repo, m ? m[1] : 'rp_weed/web', m && m[1] !== 'rp_ui' ? '' : '', u.pathname); return fs.existsSync(f) ? r.fulfill({ path: f }) : r.fulfill({ status: 404, body: '' }); });
  await p.goto('http://weed.test/index.html'); await p.evaluate(() => { document.documentElement.style.background = '#56645c'; });
  const shots = [{ key: 'E', text: 'Gießen', status: 'Braucht Wasser' }, { status: 'Reif in 54 min' }, { key: 'E', text: 'Abstellen', cancel: 'X' }, { status: '3 abgepackt, noch 7', cancel: 'X' }];
  for (const [i, data] of shots.entries()) { await p.evaluate((d) => window.postMessage({ action: 'hint', data: d }, '*'), data); await p.waitForTimeout(150); await p.screenshot({ path: `${out}/weed-${i}.png`, clip: { x: 500, y: 720, width: 600, height: 100 } }); }
  await b.close(); console.log(errors.length ? errors : 'OK'); })();
