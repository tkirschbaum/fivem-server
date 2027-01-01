const $ = (id) => document.getElementById(id);
const { el } = UI;

UI.on('hint', (data) => {
    $('hint').hidden = !data;
    if (data) $('hint').replaceChildren(el('span', { class: 'key' }, data.key), data.text);
});

// Ton -------------------------------------------------------------------------------------

let audio = null;
// Kurzer Schlag auf Stein, bei gutem Treffer mit hellem Klang
function strike(result) {
    try {
        audio = audio || new AudioContext();
        const now = audio.currentTime;
        const noise = audio.createBufferSource();
        const buffer = audio.createBuffer(1, audio.sampleRate * 0.12, audio.sampleRate);
        buffer.getChannelData(0).forEach((_, i, data) => { data[i] = (Math.random() * 2 - 1) * (1 - i / data.length) ** 3; });
        noise.buffer = buffer;
        const filter = new BiquadFilterNode(audio, { type: 'lowpass', frequency: result ? 2600 : 700 });
        noise.connect(filter).connect(new GainNode(audio, { gain: 0.25 })).connect(audio.destination);
        noise.start(now);
        for (const frequency of [[], [2100], [2100, 3350]][result]) {
            const gain = new GainNode(audio, { gain: 0.05 });
            const tone = new OscillatorNode(audio, { frequency });
            gain.gain.setValueAtTime(0.05, now);
            gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.35);
            tone.connect(gain).connect(audio.destination);
            tone.start(now);
            tone.stop(now + 0.36);
        }
    } catch { /* ohne Ton geht es auch */ }
}

// Abbauen ---------------------------------------------------------------------------------

const LEAD = 900; // Zeit zum Hinsehen, bevor der erste Punkt kommt
const VERDICTS = ['Daneben', 'Gut', 'Perfekt'];
let work = null;

const rem = () => parseFloat(getComputedStyle(document.documentElement).fontSize);

function stepsNode() {
    return el('div', { class: 'bar__steps' }, work.hits.map((_, i) => el('i', { class: i < work.results.length ? `step--${work.results[i]}` : '' })));
}

function showSpot() {
    const hit = work.hits[work.index];
    work.ring = el('span', { class: 'spot__ring' });
    work.spot = el('div', { class: 'spot', style: `left:calc(50% + ${hit.x}rem);top:calc(50% + ${hit.y}rem)` }, el('span', { class: 'spot__core' }), work.ring);
    work.spotAt = performance.now();
    $('work').append(work.spot);
}

// Ein Punkt ist getroffen, verfehlt oder abgelaufen.
function resolve(click, result) {
    const hit = work.hits[work.index];
    work.clicks.push(click);
    work.results.push(result);
    work.spot.remove();
    work.spot = null;
    const text = el('div', { class: `verdict verdict--${result}`, style: `left:calc(50% + ${hit.x}rem);top:calc(50% + ${hit.y}rem)` }, VERDICTS[result]);
    $('work').append(text);
    setTimeout(() => text.remove(), 450);
    $('work').querySelector('.bar__steps').replaceWith(stepsNode());
    if (click) { UI.post('swing', { result }); strike(result); }
    // Der nächste Punkt kommt immer nach derselben Zeit, auch wenn man zu früh klickt.
    work.nextAt = work.spotAt + hit.time + work.good + work.pause;
    work.index += 1;
}

function frame() {
    const mine = work;
    if (!mine) return;
    const now = performance.now();
    if (mine.spot) {
        const hit = mine.hits[mine.index];
        const t = now - mine.spotAt;
        mine.ring.style.transform = `scale(${Math.max(0.6, 1 + 2 * (1 - t / hit.time))})`;
        mine.spot.classList.toggle('spot--now', Math.abs(t - hit.time) <= mine.good);
        if (t > hit.time + mine.good) resolve(false, 0);
    } else if (now >= mine.nextAt) {
        if (mine.index < mine.hits.length) {
            showSpot();
        } else {
            UI.post('finish', { clicks: mine.clicks });
            work = null;
            return;
        }
    }
    requestAnimationFrame(frame);
}

UI.on('work', (data) => {
    $('work').hidden = !data;
    work = null;
    $('work').replaceChildren();
    if (!data) return;
    work = { ...data, index: 0, clicks: [], results: [], spot: null, nextAt: performance.now() + LEAD };
    $('work').append(el('div', { class: 'ui-panel bar' },
        el('div', { class: 'bar__top' }, data.title, el('span', { class: 'ui-muted' }, el('span', { class: 'key' }, 'ESC'), ' Abbrechen')),
        stepsNode(), el('p', { class: 'ui-muted' }, 'Klick den Punkt an, sobald der Ring ihn erreicht.')));
    requestAnimationFrame(frame);
});

$('work').addEventListener('pointerdown', (event) => {
    if (!work || !work.spot || event.button !== 0) return;
    const hit = work.hits[work.index];
    const size = rem();
    const x = (event.clientX - innerWidth / 2) / size;
    const y = (event.clientY - innerHeight / 2) / size;
    if (Math.hypot(x - hit.x, y - hit.y) > work.radius) return;
    const t = performance.now() - work.spotAt;
    const off = Math.abs(t - hit.time);
    resolve({ x, y, t }, off <= work.perfect ? 2 : off <= work.good ? 1 : 0);
});

// Verkauf ---------------------------------------------------------------------------------

const MESSAGES = {
    nothing: 'Davon hast du nichts mehr bei dir.',
    price_changed: 'Die Preise haben sich gerade geändert. Sieh sie dir noch einmal an.',
    not_paid: 'Die Auszahlung hat nicht geklappt. Deine Ware hast du zurückbekommen.',
    too_far: 'Du bist zu weit weg.',
    busy: 'Einen Moment noch.',
    timeout: 'Der Server antwortet nicht. Sieh im Inventar nach, bevor du es noch einmal versuchst.',
};
let sale = null; // { label, subtitle, goods, chosen, waiting, error, success }

// Abweichung vom normalen Preis, damit man weiß, ob sich das Verkaufen gerade lohnt
function trend({ price, normal }) {
    const percent = Math.round((price / normal - 1) * 100);
    if (!percent) return 'normaler Preis';
    return `${Math.abs(percent)} % ${percent > 0 ? 'über' : 'unter'} normal`;
}
const pieces = (count) => `${count} Stück`;

function setOffer(data) {
    sale = { ...sale, ...data, goods: Array.isArray(data.goods) ? data.goods : [] };
    sale.chosen = new Set(sale.goods.filter((good) => good.count > 0).map((good) => good.name));
}

function toggle(name) {
    if (sale.waiting) return;
    if (!sale.chosen.delete(name)) sale.chosen.add(name);
    sale.error = sale.success = null;
    renderSale();
}

function goodNode(good) {
    return el('button', {
        class: 'ui-item good', type: 'button', disabled: good.count === 0, 'data-id': good.name,
        'aria-pressed': String(sale.chosen.has(good.name)), onclick: () => toggle(good.name),
    }, ItemIcons.get(good.name),
    el('span', { class: 'ui-item__text' }, el('span', { class: 'ui-item__title' }, good.label),
        el('span', { class: 'ui-item__sub ui-number' }, `${UI.money(good.price)} pro Stück, ${trend(good)}`)),
    el('span', { class: 'ui-muted ui-number' }, good.count ? pieces(good.count) : ''),
    el('span', { class: `good__sum${good.count ? '' : ' good__sum--none'}` }, good.count ? UI.money(good.count * good.price) : 'Keine dabei'));
}

function renderSale() {
    const chosen = sale.goods.filter((good) => sale.chosen.has(good.name));
    const count = chosen.reduce((sum, good) => sum + good.count, 0);
    const total = chosen.reduce((sum, good) => sum + good.count * good.price, 0);
    const focus = document.activeElement?.dataset?.id;
    $('sale').replaceChildren(
        el('header', { class: 'ui-header' },
            el('div', { class: 'ui-heading' }, el('h1', { class: 'ui-title' }, sale.label), el('p', { class: 'ui-subtitle' }, sale.subtitle)),
            el('button', { class: 'ui-btn', type: 'button', onclick: closeSale }, el('span', { class: 'key' }, 'ESC'), 'Schließen')),
        el('div', { class: 'ui-body ui-list' }, sale.goods.map(goodNode)),
        el('footer', { class: 'ui-footer sale__foot' }, [
            sale.error && el('p', { class: 'ui-notice ui-notice--error', role: 'alert' }, MESSAGES[sale.error] || 'Das hat nicht geklappt. Versuche es gleich noch einmal.'),
            sale.success && el('p', { class: 'ui-notice', role: 'status' }, sale.success),
            el('div', { class: 'sale__total' }, el('span', { class: 'ui-muted' }, 'Summe'), el('strong', {}, UI.money(total))),
            el('button', { class: 'ui-btn ui-btn--confirm', type: 'button', 'data-id': 'sell', disabled: sale.waiting || !count, onclick: sell },
                sale.waiting ? 'Einen Moment' : count ? `${pieces(count)} verkaufen` : 'Nichts ausgewählt'),
        ].filter(Boolean)));
    if (focus) $('sale').querySelector(`[data-id="${focus}"]`)?.focus({ preventScroll: true });
}

async function sell() {
    if (sale.waiting) return;
    const opened = sale;
    sale.waiting = true;
    sale.error = sale.success = null;
    renderSale();
    const res = await UI.post('sell', { names: [...sale.chosen], stamp: sale.stamp });
    if (sale !== opened) return; // inzwischen geschlossen
    sale.waiting = false;
    if (res.ok) {
        const { total, pieces: sold, offer } = res.data;
        if (offer) setOffer(offer);
        sale.success = `${pieces(sold)} für ${UI.money(total)} verkauft. Das Geld steckt im Portemonnaie.`;
    } else {
        if (res.offer) {
            const { chosen } = sale;
            setOffer(res.offer);
            for (const name of sale.chosen) if (!chosen.has(name)) sale.chosen.delete(name); // Auswahl behalten
        }
        sale.error = res.error;
    }
    renderSale();
}

function closeSale() { if (sale && !sale.waiting) UI.post('closeSale'); }

UI.on('sale', (data) => {
    $('sale').hidden = !data;
    sale = null;
    $('sale').replaceChildren();
    if (!data) return;
    sale = { waiting: false, error: null, success: null };
    setOffer(data);
    renderSale();
});

document.addEventListener('keydown', (event) => {
    if (event.key !== 'Escape' || event.repeat) return;
    if (!$('work').hidden) { work = null; UI.post('cancel'); } else closeSale();
});

UI.post('ready');
