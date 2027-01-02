// Labor: Tür, Handgriffe und Hacken. Dazu die Händler.
(() => {
    const time = (seconds) => (seconds < 60 ? 'weniger als eine Minute' : `noch ${Math.ceil(seconds / 60)} min`);
    const set = (kind, data, more) => { small = { kind, data, ...more }; };
    const notice = (error, done) => { small.error = error || null; small.done = done || null; };

    // Anfrage und danach den Inhalt des Fensters neu laden
    async function run(name, a, b, done, again) {
        const mine = small, result = await ask(name, a, b);
        if (small !== mine) return null;
        notice(result.ok ? null : result.error, result.ok && done ? done(result.data) : null);
        const fresh = await ask(...again);
        if (small !== mine) return null;
        if (!fresh.ok) { close(); return null; }
        mine.data = fresh.data;
        DRAW[mine.kind]();
        return result;
    }

    // Tür ------------------------------------------------------------------------------------------------

    async function enter(code) {
        const mine = small, result = await ask('lab:enter', mine.data.id, code);
        if (small !== mine || result.ok) return; // drinnen schließt sich das Fenster von selbst
        mine.code = '';
        notice(result.error);
        door();
    }
    const press = (digit) => {
        if ((small.code || '').length >= 4) return;
        small.code = (small.code || '') + digit;
        notice();
        door();
        if (small.code.length === 4) enter(small.code);
    };
    const erase = () => { small.code = (small.code || '').slice(0, -1); door(); };

    function door() {
        const { id, name, locked, own, within, device } = small.data, code = small.code || '';
        const again = ['lab:door', id], lock = own && button(locked ? 'Aufsperren' : 'Absperren', () => run('lab:lock', id, !locked, () => (locked ? 'Die Tür ist offen. Jetzt kommt jeder hinein.' : 'Die Tür ist zu.'), again), 'ui-btn--grow', { 'data-id': 'lock' });
        const keypad = !own && locked && !within;
        const go = within ? button('Hinausgehen', () => UI.post('labLeave'), 'ui-btn--primary ui-btn--grow', { 'data-id': 'go' }) : !keypad && button('Hineingehen', () => enter(), 'ui-btn--primary ui-btn--grow', { 'data-id': 'go' });
        const foot = [lock, go].filter(Boolean);
        smallWindow(own || within ? `Labor: ${name}` : 'Labortür', locked ? 'Abgesperrt' : 'Offen', [
            notices(small),
            !keypad && el('p', { class: 'ui-muted' }, locked ? 'Von außen kommen nur Mitglieder hinein und wer den Code kennt.' : 'Die Tür ist offen. Jeder kann hinein.'),
            keypad && el('div', { class: 'keypad' }, el('div', { class: 'keypad__code', 'aria-label': `${code.length} von 4 Ziffern` }, Array.from({ length: 4 }, (_, index) => el('i', { class: index < code.length ? 'set' : '' }))),
                el('div', { class: 'keypad__keys' }, ['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((digit) => button(digit, () => press(digit), '', { 'data-id': `n-${digit}` })),
                    el('span'), button('0', () => press('0'), '', { 'data-id': 'n-0' }), button('Zurück', erase, '', { 'data-id': 'erase', disabled: !code }))),
            keypad && device && button('Hacken', hack, '', { 'data-id': 'hack' }),
        ], foot.length ? foot : null);
    }

    async function hack() {
        const mine = small, started = await ask('lab:hack', mine.data.id);
        if (small !== mine) return;
        if (!started.ok) { notice(started.error); return door(); }
        const won = await Hack.play($('window'), started.data);
        if (small !== mine) return;
        await run('lab:hacked', won, undefined, () => 'Das Schloss ist offen.', ['lab:door', mine.data.id]);
    }

    // Ansetzen und Abholen ---------------------------------------------------------------------------------

    async function begin(slot) {
        const mine = small, { where, title, gives } = mine.data, started = await ask('lab:begin', slot);
        if (small !== mine) return;
        if (!started.ok) { notice(started.error); return work(); }
        UI.post('labBusy', { on: true });
        const hits = await Lock.play($('window'), title, 'Mehr Treffer, mehr Ware', started.data);
        UI.post('labBusy', { on: false });
        if (small !== mine) return;
        await run('lab:start', hits, undefined, (amount) => `Angesetzt. Das werden ${amount}x ${gives}.`, ['lab:work', where]);
    }

    function work() {
        const { where, title, name, own, needs, minutes, slots, gives } = small.data, again = ['lab:work', where];
        const enough = list(needs).every((need) => need.have >= need.need);
        const action = (slot) => {
            if (where === 'start') return slot.free && own && button('Ansetzen', () => begin(slot.slot), 'ui-btn--primary', { 'data-id': `s-${slot.slot}`, disabled: !enough });
            return !slot.free && slot.left <= 0 && button('Abholen', () => run('lab:take', slot.slot, undefined, (amount) => `${amount}x ${gives} eingepackt.`, again), 'ui-btn--primary', { 'data-id': `s-${slot.slot}` });
        };
        smallWindow(title, name, [
            notices(small),
            where === 'start' && section('Du brauchst je Ansatz', rows(list(needs).map((need) => row(need.label, `Du hast ${need.have}`, el('span', { class: `amount ${need.have < need.need ? 'amount--out' : ''}` }, `${need.need}x`)))), el('p', { class: 'ui-muted' }, `Dauert ${minutes} Minuten, auch wenn niemand da ist.`)),
            section('Plätze', rows(list(slots).map((slot) => row(`Platz ${slot.slot}`, slot.free ? 'Frei' : slot.left > 0 ? `${slot.amount}x ${gives}, ${time(slot.left)}` : `${slot.amount}x ${gives} fertig`, action(slot))))),
        ]);
    }

    // Meth und Kokain: Schritte mit Minispielen, dazu das Gestell -----------------------------------------------

    const GRADES = ['gestreckt', 'gut', 'rein'];
    function drugwork() {
        const { where, title, name, steps, rack } = small.data, again = ['drug:work', where];
        const step = (entry) => {
            const needs = list(entry.needs), enough = needs.every((need) => need.have >= need.need);
            return section(entry.title, entry.info && el('p', { class: 'ui-muted' }, entry.info),
                rows(needs.map((need) => row(need.label, need.tool ? 'Werkzeug, bleibt dir' : `Du hast ${need.have}`, el('span', { class: `amount ${need.have < need.need ? 'amount--out' : ''}` }, need.tool ? (need.have ? 'Dabei' : 'Fehlt') : `${need.need}x`)))),
                entry.maskless && el('p', { class: 'ui-notice ui-notice--error' }, 'Du hast keine Gasmaske dabei. Im Dampf verlierst du langsam Leben.'),
                entry.closed ? el('p', { class: 'ui-muted' }, 'Hier arbeitet nur die Fraktion, der das Labor gehört.')
                    : button(entry.taken ? 'Hier kocht schon jemand' : entry.button, () => UI.post('drugStep', { step: entry.id }), 'ui-btn--primary', { 'data-id': `step-${entry.id}`, disabled: !enough || entry.taken }));
        };
        const slots = rack && list(rack.slots), used = rack && slots.filter((slot) => !slot.free).sort((a, b) => a.left - b.left);
        smallWindow(title, name, [
            notices(small),
            rack && section(`Im Gestell, ${used.length} von ${slots.length} Plätzen belegt`, rows(used.map((slot) => row(slot.quality && slot.left <= 0 ? `${rack.gives}, ${GRADES[slot.quality - 1]}` : rack.gives, slot.left > 0 ? time(slot.left) : 'Fertig',
                slot.left <= 0 && button('Nehmen', () => run('drug:take', slot.slot, undefined, (text) => text, again), 'ui-btn--primary', { 'data-id': `s-${slot.slot}` }))), 'Noch leer.'), el('p', { class: 'ui-muted' }, `Dauert ${rack.minutes} Minuten, auch wenn niemand da ist.`)),
            ...list(steps).map(step),
        ]);
    }

    // Händler ------------------------------------------------------------------------------------------------

    function trade() {
        const { id, label, hint, sells, buys, wash, dirty } = small.data, again = ['trade', id];
        const counts = small.counts || (small.counts = {});
        const field = (key, max) => el('input', { class: 'ui-input count', 'data-id': `c-${key}`, inputmode: 'numeric', maxlength: 2, 'aria-label': 'Anzahl', value: counts[key] ?? String(max), oninput: (event) => { event.target.value = event.target.value.replace(/\D/g, ''); counts[key] = event.target.value; } });
        const count = (key, fallback) => Number(counts[key] ?? fallback);
        smallWindow(label, `Du hast ${UI.money(dirty)} Schwarzgeld dabei`, [
            notices(small),
            hint && el('p', { class: 'ui-muted' }, `„${hint}“`),
            sells && section('Verkauft dir', rows(list(sells).map((entry) => row(entry.label, `${UI.money(entry.price)} je Stück`, field(entry.item, 1),
                button('Kaufen', () => run('trade:buy', id, { item: entry.item, count: count(entry.item, 1) }, (paid) => `Gekauft für ${UI.money(paid)}.`, again), '', { 'data-id': `b-${entry.item}` }))), ''), el('p', { class: 'ui-muted' }, 'Bezahlt wird zuerst mit Schwarzgeld, dann mit Bargeld.')),
            buys && section('Nimmt dir ab', rows(list(buys).map((entry) => { const all = Math.min(50, entry.have), key = `${entry.item}${entry.quality || ''}`; return row(entry.label, `etwa ${UI.money(entry.price)} je Stück, du hast ${entry.have}`, entry.have > 0 && field(key, all),
                button('Verkaufen', () => { const amount = count(key, all); delete counts[key]; run('trade:sell', id, { item: entry.item, quality: entry.quality, count: amount }, (got) => `Du hast ${UI.money(got)} Schwarzgeld bekommen.`, again); }, '', { 'data-id': `v-${key}`, disabled: entry.have < 1 })); }), ''), el('p', { class: 'ui-muted' }, 'Je mehr ihr verkauft, desto weniger zahlt er. Nach einer Weile steigt der Preis wieder.')),
            wash && section('Geld waschen', el('p', { class: 'ui-muted' }, `Er behält ${Math.round(wash.cut * 100)} %. Heute nimmt er von dir noch ${UI.money(wash.left)}.`),
                el('div', { class: 'search' }, el('input', { class: 'ui-input', 'data-id': 'wash', inputmode: 'numeric', maxlength: 6, 'aria-label': 'Schwarzgeld', value: counts.wash ?? String(Math.min(dirty, wash.left)), oninput: (event) => { event.target.value = event.target.value.replace(/\D/g, ''); counts.wash = event.target.value; } }),
                    button('Waschen', () => { const amount = Number(counts.wash ?? Math.min(dirty, wash.left)); delete counts.wash; run('trade:wash', id, amount, (clean) => `Du hast ${UI.money(clean)} Bargeld bekommen.`, again); }, 'ui-btn--confirm', { 'data-id': 'do-wash', disabled: dirty < wash.min || wash.left < wash.min }))),
        ]);
    }

    const DRAW = { labdoor: door, labwork: work, drugwork, trade };
    for (const kind of Object.keys(DRAW)) UI.on(kind, (data) => { set(kind, data); DRAW[kind](); });
    document.addEventListener('keydown', (event) => {
        if (small?.kind !== 'labdoor' || !$('window').querySelector('.keypad') || event.repeat) return;
        if (/^\d$/.test(event.key)) press(event.key); else if (event.key === 'Backspace') erase();
    });
})();

// Schloss hacken: Die gesuchte Folge im Feld finden, bevor die Zeit um ist.
const Hack = (() => {
    let finish = null;
    const pair = () => Math.floor(Math.random() * 256).toString(16).toUpperCase().padStart(2, '0');
    const word = () => `${pair()} ${pair()}`;
    // Sieht der gesuchten Folge ähnlich
    const near = (target) => (Math.random() < 0.5 ? `${target.slice(0, 2)} ${pair()}` : `${pair()} ${target.slice(3)}`);

    function play(node, { rounds, seconds }) {
        return new Promise((resolve) => {
            let round = 0, timer = 0;
            finish = (won) => { finish = null; clearTimeout(timer); resolve(won); };
            const next = () => {
                const target = word(), words = new Set([target]);
                while (words.size < 20) words.add(Math.random() < 0.5 ? near(target) : word());
                const cells = [...words].map((text) => ({ text, at: Math.random() })).sort((a, b) => a.at - b.at);
                const pick = (text) => {
                    if (!finish) return;
                    if (text !== target) return finish(false);
                    round += 1;
                    clearTimeout(timer);
                    if (round === rounds) finish(true); else next();
                };
                node.replaceChildren(header('Türschloss', `Verbindung ${round + 1} von ${rounds}`), el('div', { class: 'ui-body hack' },
                    el('p', { class: 'ui-muted' }, 'Finde die Folge:'), el('strong', { class: 'hack__target' }, target),
                    el('div', { class: 'hack__time' }, el('i', { style: `animation-duration:${seconds}s` })),
                    el('div', { class: 'hack__grid' }, cells.map((cell) => el('button', { class: 'ui-btn', type: 'button', onclick: () => pick(cell.text) }, cell.text)))));
                timer = setTimeout(() => finish?.(false), seconds * 1000);
            };
            next();
        });
    }
    return { play, stop: () => finish?.(false) };
})();
