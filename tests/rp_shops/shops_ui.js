// Bilder der Oberfläche. Aufruf: node shops_ui.js <Ordner mit den Skripten> <Zielordner>
const { chromium } = require('playwright'), fs = require('fs'); const W = process.argv[2], OUT = process.argv[3];
const types = { html: 'text/html', js: 'text/javascript', css: 'text/css', webp: 'image/webp' };
const G = (name, label, price, x = {}) => ({ name, label, price, max: 50, locked: false, description: label, ...x });
const market = { label: '24/7 Supermarkt', logo: '247', branch: 'Hawick', cash: 482, contactless: 100, cards: [{ id: 'a', name: 'Max Muster', number: 48213077 }], goods: [G('water', 'Wasser', 5), G('ecola', 'eCola', 4), G('sandwich', 'Sandwich', 8), G('snack', 'Schokoriegel', 3), G('cigarettes', 'Zigaretten', 12), G('papers', 'Papes', 2), G('lighter', 'Feuerzeug', 3), G('phone', 'Smartphone', 250)] };
const L = { locked: true };
const ammu = { label: 'Ammu-Nation', logo: 'ammu', branch: 'Pillbox Hill', discount: 10, cash: 6200, contactless: 100, cards: [], goods: [G('weapon_license', 'Waffenschein', 2500, { max: 1 }), G('weapon_pistol', 'Pistole', 3500, L), G('weapon_combatpistol', 'Kampfpistole', 4800, L), G('weapon_pumpshotgun', 'Schrotflinte', 9500, L), G('ammo_9mm', '9-mm-Munition', 30, { pack: 12, ...L }), G('ammo_shotgun', 'Schrotpatronen', 40, { pack: 8, ...L }), G('vest', 'Schutzweste', 1200, L), G('weapon_belt', 'Waffengurt', 250), G('weapon_knife', 'Messer', 120), G('weapon_bat', 'Baseballschläger', 80), G('weapon_flashlight', 'Taschenlampe', 40)] };
(async () => {
  const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'] }); const p = await b.newPage({ viewport: { width: 1920, height: 1080 } });
  let reply = { ok: true }; const posts = []; p.on('pageerror', (e) => console.log('ERR', e.message));
  await p.route('**/*', (r) => { const u = new URL(r.request().url()), h = u.hostname.replace('cfx-nui-', ''); const headers = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
    if (r.request().method() === 'OPTIONS') return r.fulfill({ status: 200, headers }); if (r.request().method() === 'POST') { posts.push(u.pathname.slice(1) + r.request().postData()); return r.fulfill({ status: 200, headers, contentType: 'application/json', body: JSON.stringify(reply) }); }
    const f = W + '/' + h + u.pathname; if (!fs.existsSync(f)) { console.log('fehlt', u.href); return r.fulfill({ status: 404 }); } r.fulfill({ status: 200, headers, contentType: types[f.split('.').pop()], body: fs.readFileSync(f) }); });
  await p.goto('https://cfx-nui-rp_shops/web/index.html'); await p.addStyleTag({ content: 'body{height:100vh;background:linear-gradient(160deg,#7a8a93,#4b5a52 60%,#3b3f38)}' });
  const wait = () => p.waitForTimeout(150), send = async (action, data) => { await p.evaluate((m) => window.postMessage(m), { action, data }); await wait(); }, click = async (t) => { await p.click(t); await wait(); };
  let n = 0; const shot = async () => p.locator('#window').screenshot({ path: `${OUT}/s${++n}.png` });
  await send('open', market); for (const x of ['water', 'water', 'sandwich', 'phone', 'cigarettes']) await click(`[data-id=add-${x}]`); await shot(); // 1
  await click('[data-id=card]'); await click('[data-id=pay]'); reply = { ok: false, error: 'wrong_pin' }; await p.keyboard.type('1234'); await wait(); await shot(); // 2
  reply = { ok: false, error: 'too_big_pockets', item: 'water' }; await p.keyboard.type('1234'); await wait(); await shot(); // 3
  reply = { ok: true, data: { ...market, cash: 100 } }; await click('[data-id=cash]'); await click('[data-id=pay]'); await wait(); await shot(); await send('close'); // 4
  await send('open', ammu); await click('[data-id=add-weapon_license]'); await click('[data-id=add-weapon_license]'); await click('[data-id=add-weapon_bat]'); await shot(); await send('close'); // 5
  await p.setViewportSize({ width: 1280, height: 720 }); await send('open', { ...market, cards: [{ id: 'a', name: 'Max Muster', number: 48213077 }, { id: 'b', name: 'Lena Hofer', number: 51407531 }] }); for (const x of ['water', 'ecola', 'sandwich', 'snack', 'cigarettes', 'papers']) await click(`[data-id=add-${x}]`); await click('[data-id=card]'); await shot(); // 6
  console.log(posts.join('\n')); await b.close();
})();
