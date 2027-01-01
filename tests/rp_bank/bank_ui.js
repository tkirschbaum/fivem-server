// Bilder der Oberfläche. Aufruf: node bank_ui.js <Ordner mit den Skripten>, puppeteer-core muss auffindbar sein.
const pp = require('puppeteer-core'), fs = require('fs'); const W = process.argv[2];
const types = { html: 'text/html', js: 'text/javascript', css: 'text/css' };
const t = 1798750000, history = [[-120, 'Autokauf #12: Faggio'], [-850, 'Überweisung an Lena Hofer', 'Miete für Dezember'], [2000, 'Einzahlung in der Filiale'], [-300, 'Geldautomat: Abhebung'], [450, 'Überweisung von Jonas Berger'], [-100, 'Neue Bankkarte'], [-600, 'Abhebung in der Filiale'], [5000, 'Startguthaben'], [10, 'Test'], [10, 'Test'], [10, 'Test']].map(([delta, text, purpose], i) => ({ id: 99 - i, delta, text, purpose, balance: 1, time: t - i * 9000 }));
const bank = { label: 'Pacific Standard Bank', name: 'Max Muster', number: 48213077, bank: 128450, cash: 640, history, card: { exists: true, blocked: false, held: true, price: 100 } };
(async () => {
  const b = await pp.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox', '--disable-gpu'], headless: true });
  const p = await b.newPage(); await p.setViewport({ width: 1920, height: 1080 }); const posts = []; let reply = () => ({ ok: true });
  p.on('pageerror', (e) => console.log('ERR', e.message)); await p.setRequestInterception(true);
  p.on('request', (r) => { const u = new URL(r.url()), h = u.hostname.replace('cfx-nui-', ''), cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
    if (r.method() === 'OPTIONS') return r.respond({ status: 200, headers: cors });
    if (r.method() === 'POST') { posts.push(u.pathname.slice(1) + r.postData()); return r.respond({ status: 200, contentType: 'application/json', headers: cors, body: JSON.stringify(reply(u.pathname.slice(1))) }); }
    const f = W + '/' + h + u.pathname; if (!fs.existsSync(f)) return r.respond({ status: 404 }); r.respond({ status: 200, contentType: types[f.split('.').pop()] || 'text/plain', headers: cors, body: fs.readFileSync(f) }); });
  await p.goto('https://cfx-nui-rp_bank/web/index.html'); await p.addStyleTag({ content: 'body{height:100vh;background:linear-gradient(160deg,#7a8a93,#4b5a52 60%,#3b3f38)}' });
  const wait = () => new Promise((r) => setTimeout(r, 200));
  const send = async (a, d) => { await p.evaluate((a, d) => window.postMessage({ action: a, data: d }), a, d); await wait(); };
  const click = async (t) => { await p.evaluate((t) => [...document.querySelectorAll('button')].find((x) => x.textContent.startsWith(t)).click(), t); await wait(); };
  let n = 0; const shot = async () => { const e = await p.$('#window'); await e.screenshot({ path: `b${++n}.png` }); };
  const type = async (i, v) => { const f = (await p.$$('.ui-input'))[i]; await f.click(); await p.keyboard.type(v); await wait(); };
  await send('branch', bank); await shot(); // 1
  await click('Abheben'); await p.keyboard.type('1500'); await wait(); console.log('Feld', await p.$eval('.ui-input', (e) => e.value)); reply = () => ({ ok: true, data: { ...bank, bank: 126950, cash: 2140 } }); await p.keyboard.press('Enter'); await wait(); await shot(); // 2
  await click('Überweisen'); await type(0, '51407531'); await type(1, '850'); await type(2, 'Miete'); reply = () => ({ ok: false, error: 'account_not_found' }); await click('Weiter'); await shot(); // 3
  reply = () => ({ ok: true, data: { name: 'Lena Hofer', number: 51407531 } }); await click('Weiter'); await shot(); reply = () => ({ ok: true, data: bank }); await click('Jetzt'); console.log(await p.$eval('.ui-footer', (e) => e.innerText)); // 4
  await click('Karte'); await shot(); await send('close'); // 5
  await send('atm', { cards: [{ id: 'a', name: 'Max Muster', number: 48213077 }, { id: 'b', name: 'Lena Hofer', number: 51407531 }] }); await shot(); await click('Lena'); reply = () => ({ ok: false, error: 'wrong_pin' }); await p.keyboard.type('1234'); await wait(); await p.keyboard.type('12'); await wait(); await shot(); // 6 7
  await p.keyboard.type('3'); reply = () => ({ ok: true, data: { name: 'Lena Hofer', number: 51407531, bank: 3200, left: 19700, limit: 20000 } }); await p.keyboard.type('4'); await wait(); await p.keyboard.type('200'); await wait(); await shot(); // 8
  await p.keyboard.press('Escape'); await wait(); await send('close'); await p.setViewport({ width: 1280, height: 720 }); await send('branch', { ...bank, history: {}, card: { exists: false, price: 0 } }); await click('Karte'); await shot(); // 9
  console.log(posts.join('\n')); await b.close();
})();
