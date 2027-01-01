// Bilder der Oberfläche. Aufruf: node jobs_ui.js <Ordner mit den Skripten> <Zielordner>
const { chromium } = require('playwright'), fs = require('fs'); const W = process.argv[2], OUT = process.argv[3];
const types = { html: 'text/html', js: 'text/javascript', css: 'text/css', webp: 'image/webp' };
const R = { rank: 1, ranks: 5, rankLabel: 'Einstieg', wage: 2000, best: 3500, nextLabel: 'Geübt', nextWage: 2300, progress: 36, minutesLeft: 115 };
const J = (name, label, group, depotLabel, description, x = {}) => ({ name, label, group, depotLabel, description, depot: { x: 1, y: 2, z: 3 }, ...R, ...x });
const center = { current: { name: 'parcel', label: 'Paketbote', kind: 'free' }, jobs: [J('trash', 'Müllabfuhr', true, 'Müllabfuhr', 'Fahr deine Straßen ab und wirf die Säcke in den Müllwagen. Zu zweit geht es am schnellsten.'), J('parcel', 'Paketbote', true, 'GoPostal', 'Belade deinen Transporter und bring Pakete an die Haustür. Allein oder mit Kollegen.'), J('taxi', 'Taxi', false, 'Downtown Cab Co.', 'Fahr Fahrgäste durch die Stadt. Andere Spieler rufen dich über das Handy.', { rank: 5, rankLabel: 'Spitze', wage: 3500, nextLabel: undefined, progress: 100 })] };
const menu = { ...J('parcel', 'Paketbote', true, 'GoPostal'), deposit: 250, atDepot: true, groups: [{ id: 4, name: 'Lena Hofer', count: 2, max: 4 }] };
const shift = (x, w) => ({ id: 1, job: 'parcel', leader: true, open: true, earned: 188, plate: 'POST 01', members: [{ id: 1, name: 'Max Muster', leader: true }, { id: 2, name: 'Lena Hofer' }], work: { phase: 'stops', index: 5, total: 8, ...w }, ...x });
(async () => {
  const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'] }); const p = await b.newPage({ viewport: { width: 1920, height: 1080 } });
  let reply = { ok: true }; const posts = []; p.on('pageerror', (e) => console.log('ERR', e.message));
  await p.route('**/*', (r) => { const u = new URL(r.request().url()), h = u.hostname.replace('cfx-nui-', ''); const headers = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
    if (r.request().method() === 'OPTIONS') return r.fulfill({ status: 200, headers }); if (r.request().method() === 'POST') { posts.push(u.pathname.slice(1) + ' ' + r.request().postData()); return r.fulfill({ status: 200, headers, contentType: 'application/json', body: JSON.stringify(reply) }); }
    const f = W + '/' + h + u.pathname; if (!fs.existsSync(f)) { console.log('fehlt', u.href); return r.fulfill({ status: 404 }); } r.fulfill({ status: 200, headers, contentType: types[f.split('.').pop()], body: fs.readFileSync(f) }); });
  await p.goto('https://cfx-nui-rp_jobs/web/index.html'); await p.addStyleTag({ content: 'body{height:100vh;background:linear-gradient(160deg,#7a8a93,#4b5a52 60%,#3b3f38)}' });
  const wait = () => p.waitForTimeout(150), send = async (action, data) => { await p.evaluate((m) => window.postMessage(m), { action, data }); await wait(); }, click = async (t) => { await p.click(t); await wait(); };
  let n = 0; const shot = async (full) => (full ? p : p.locator('#window')).screenshot({ path: `${OUT}/j${++n}.png` });
  await send('center', center); await shot(); // 1
  await click('[data-id=quit]'); await shot(); await click('[data-id=taxi]'); reply = { ok: false, error: 'on_shift' }; await click('[data-id=take]'); await shot(); await send('close'); // 2, 3
  await send('menu', menu); reply = { ok: false, error: 'insufficient_funds' }; await click('[data-id=cash]'); await click('[data-id=begin]'); await shot(); await send('close'); // 4
  await send('menu', { ...menu, atDepot: false, shift: shift() }); await click('[data-id=abort]'); await shot(); await send('close'); // 5
  await send('menu', { ...menu, shift: shift({}, { phase: 'return' }) }); await shot(); await send('close'); // 6
  await send('bill', { amount: 74, km: 1.6, driver: 'Max Muster' }); reply = { ok: true }; await shot(); await click('[data-id=pay]'); await send('close'); // 7
  await send('panel', { title: 'Paketbote', task: 'Spanish Avenue', detail: 'Bring das Paket zur Haustür.', step: 4, total: 8, earned: 188, key: 'Alt' }); await send('hint', { key: 'E', text: 'Paket zustellen' }); await send('meter', { amount: 42, km: 0.8 }); await shot(true); // 8
  // Trucker
  for (const a of ['panel', 'hint', 'meter']) await send(a, false); reply = { ok: false, error: 'offer_gone' };
  const T = { ...J('truck', 'Trucker', false, 'Spedition am Hafen'), rank: 3, rankLabel: 'Erfahren', wage: 2650, deposit: 250, atDepot: true, group: false };
  await send('menu', { ...T, vehicles: [{ model: 'hauler', label: 'Hauler', rank: 1, text: 'Solide und gutmütig' }, { model: 'packer', label: 'Packer', rank: 2, text: 'Schneller auf der Autobahn' }, { model: 'phantom', label: 'Phantom', rank: 3, text: 'Zieht kräftig und liegt ruhig' }, { model: 'phantom3', label: 'Phantom Custom', rank: 5, text: 'Die stärkste Maschine im Fuhrpark' }] }); await shot(); await send('close'); // 9
  const O = (id, type, good, from, to, k, minutes, amount, x = {}) => ({ id, type, good, from, to, km: k, approach: 1.4, minutes, pay: amount, bonus: 5, ...x });
  const board = { offers: [O(1, 'Eilfracht', 'Ersatzteile', 'Flughafen Los Santos', 'Flugplatz Sandy Shores', 11.2, 16, 756, { express: true, due: 14, late: 30 }), O(2, 'Kraftstoff', 'Benzin', 'Tanklager am Hafen', 'Tankstelle Sandy Shores', 9.8, 14, 680, { limit: 80, fragile: true, supply: 'stations' }), O(3, 'Empfindliche Ware', 'Medikamente', 'Containerterminal', 'Mesa', 6, 10, 472, { fragile: true, supply: 'shops' }), O(4, 'Lebensmittel', 'Obst und Gemüse', 'Elysian Island', 'Supermarkt Paleto Bay', 13, 18, 795, { supply: 'shops' }), O(5, 'Erz und Schrott', 'Altmetall', 'Schrottplatz', 'Gießerei', 2.1, 6, 260, { heavy: true }), O(6, 'Holz', 'Baumstämme', 'Sägewerk', 'Downtown', 8, 12, 530)], locked: [{ label: 'Neuwagen', rank: 4 }, { label: 'Yacht', rank: 4 }, { label: 'Schwertransport', rank: 5 }] };
  const ts = (w, x) => ({ ...T, shift: { id: 1, job: 'truck', leader: true, earned: 1188, plate: 'TRUCK 01', members: [{ id: 1, name: 'Max Muster', leader: true }], work: w }, ...x });
  await send('menu', ts({ phase: 'free' }, { board })); await click('[data-id=offer-2]'); await shot(); await click('[data-id=accept]'); await shot(); await send('close'); // 10, 11
  await send('menu', ts({ phase: 'haul', good: 'Benzin', type: 'Kraftstoff', from: 'Tanklager am Hafen', to: 'Tankstelle Sandy Shores', condition: 92 }, { atDepot: false })); await click('[data-id=drop]'); await shot(); await send('close'); // 12
  await send('menu', ts({ phase: 'couple', good: 'Baumstämme', type: 'Holz', from: 'Holzhof Route 68', to: 'Baustelle Innenstadt', condition: 100 }, { atDepot: false })); await p.locator('#window').screenshot({ path: `${OUT}/k1.png` }); await send('close');
  await send('panel', { title: 'Trucker', task: 'Tankstelle Sandy Shores', detail: 'Liefere die Fracht ab: Benzin.', earned: 1188, key: 'Alt', stats: [{ label: 'Ladung', value: '92 %', bad: true }, { label: 'Zeit', value: '8:04' }, { label: 'Höchstens', value: '80 km/h' }] });
  await send('guide', { x: 1.6, y: 4, turn: 14, width: 2.96, length: 12.7 }); await send('hint', { key: 'E', text: 'Auf dem Hof abstellen, ohne Rampenbonus' }); await shot(true); await p.locator('#guide').screenshot({ path: `${OUT}/g1.png` });
  await send('guide', { x: 0.3, y: -0.4, turn: -3, ok: true, width: 4.7, length: 16.6 }); await p.locator('#guide').screenshot({ path: `${OUT}/g2.png` }); // 13
  console.log(posts.join('\n')); await b.close();
})();
