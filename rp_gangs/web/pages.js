// Das große Fenster: links die Seiten, rechts der Inhalt
const Panel = (() => {
    let state = null; // { mode, page, map, view, error, done, sure, selected, form, tab, log, search, factions }

    const PAGES = {
        desk: [['dashboard', 'Überblick', 'keypad'], ['members', 'Mitglieder', 'contacts'], ['money', 'Finanzen', 'cash'], ['settings', 'Einstellungen', 'settings']],
        control: [['territories', 'Territorien', 'pin'], ['labs', 'Labore', 'drop']],
        admin: [['admin', 'Fraktionen', 'shield'], ['areas', 'Gebiete', 'pin'], ['spots', 'Labore und Händler', 'drop']],
    };
    const can = (right) => state.view.me.rights[right] === true;
    const field = (label, control, hint) => el('label', { class: 'ui-field' }, el('span', { class: 'ui-label' }, label), control, hint && el('span', { class: 'ui-hint' }, hint));
    const colorPicker = (chosen, onpick) => el('div', { class: 'colors' }, config.colors.map((color) => el('button', { type: 'button', 'data-id': `c-${color.id}`, style: `background:${color.hex}`, title: color.label, 'aria-label': color.label, 'aria-pressed': String(chosen === color.id), onclick: () => onpick(color.id) })));
    const item = (id, selected, onclick, ...inner) => el('button', { class: 'ui-item', type: 'button', 'data-id': id, 'aria-pressed': String(Boolean(selected)), onclick }, ...inner);

    // Gefährliches braucht zwei Klicks.
    const danger = (key, label, sure, run) => button(state.sure === key ? sure : label, () => {
        if (state.sure !== key) { state.sure = key; return draw(); }
        state.sure = null;
        run();
    }, 'ui-btn--danger', { 'data-id': key });

    async function reload() {
        const mine = state, result = await ask(mine.mode === 'admin' ? 'admin:list' : mine.mode);
        if (state !== mine) return;
        if (!result.ok) return close();
        mine.view = result.data;
        draw();
    }

    // Anfrage, danach alles neu laden. Liefert das Ergebnis oder null.
    async function act(name, a, b, done) {
        const mine = state;
        mine.error = mine.done = mine.sure = null;
        const result = await ask(name, a, b);
        if (state !== mine) return null;
        if (result.ok) mine.done = done || null; else mine.error = result.error || 'internal_error';
        await reload();
        return result.ok ? result.data ?? true : null;
    }

    async function go(page) {
        Object.assign(state, { page, error: null, done: null, sure: null, selected: null, form: null, log: null, search: '' });
        draw();
        if (page === 'money') loadLog(can('cash') ? 'money' : 'book');
    }

    // Seiten ------------------------------------------------------------------------------------------------

    const activity = () => rows(list(state.view.activity).map((entry) => row(`${entry.name} ${entry.text}`, entry.day)), 'Noch nichts passiert.');

    function dashboard() {
        const { faction, me } = state.view, members = list(state.view.members), boss = members.find((member) => member.boss);
        const number = (label, value) => el('div', { class: 'number' }, el('span', { class: 'ui-muted' }, label), el('strong', {}, value));
        return [
            faction.message && section('Nachricht vom Chef', el('p', { class: 'ui-notice message' }, faction.message)),
            el('div', { class: 'numbers' }, number('Online', `${members.filter((member) => member.online).length} von ${members.length}`), number('Chef', boss ? boss.name : 'Niemand'),
                number('Gebiete', `${state.view.areas} von ${state.view.maxAreas}`),
                me.rights.cash ? number('Geld im Lager', UI.money(state.view.cash ?? 0)) : number('Dein Rang', me.label)),
            section('Zuletzt passiert', activity()),
        ];
    }

    function memberDetail(member) {
        const { me, ranks } = state.view, manage = can('members') && !member.me && member.level < me.level;
        return [
            section(member.name, el('dl', { class: 'ui-facts' }, [['Rang', member.rankLabel], ['Dabei seit', member.joined], ['Zuletzt da', member.online ? 'Jetzt online' : member.seen]].map(([key, value]) => el('div', {}, el('dt', {}, key), el('dd', {}, value || 'Unbekannt'))))),
            manage && section('Rang ändern', el('div', { class: 'rows' }, list(ranks).filter((rank) => rank.level < me.level || (me.boss && rank.boss)).reverse().map((rank) => (rank.boss
                ? danger(`r-${rank.id}`, `${rank.label} werden lassen`, `Wirklich? ${member.name} übernimmt alles`, () => act('member:rank', member.id, rank.id, `${member.name} ist jetzt ${rank.label}.`))
                : item(`r-${rank.id}`, rank.id === member.rank, () => act('member:rank', member.id, rank.id, `${member.name} ist jetzt ${rank.label}.`), text(rank.label)))))),
            manage && danger('kick', 'Rauswerfen', `${member.name} wirklich rauswerfen`, () => act('member:remove', member.id, null, `${member.name} gehört nicht mehr dazu.`)),
            member.me && !me.boss && danger('leave', 'Fraktion verlassen', 'Wirklich verlassen', async () => { if ((await ask('leave')).ok) close(); else reload(); }),
        ];
    }

    function members() {
        const people = list(state.view.members), chosen = people.find((member) => member.id === state.selected);
        return [
            el('div', { class: 'split' },
                section(`${people.length} Mitglieder`, el('div', { class: 'ui-list' }, people.map((member) => item(`m-${member.id}`, member === chosen, () => { Object.assign(state, { selected: member.id, sure: null, error: null, done: null }); draw(); },
                    el('i', { class: `presence ${member.online ? 'presence--on' : ''}`, title: member.online ? 'Online' : 'Nicht da' }), text(member.me ? `${member.name} (Du)` : member.name, member.rankLabel))))),
                el('div', { class: 'stack' }, [...notices(state), ...(chosen ? memberDetail(chosen) : [el('p', { class: 'ui-muted' }, 'Wähle links jemanden aus.'), can('invite') && el('p', { class: 'ui-muted' }, 'Neue Leute nimmst du im Rad (Alt) auf, wenn sie neben dir stehen.')])].filter(Boolean))),
        ];
    }

    const FREE = '#9ba2ae';
    const labNames = (ids) => list(ids).map((id) => config.labs.find((lab) => lab.id === id)?.label || id).join(', ') || 'Keine';
    const shapes = (chosen) => list(state.view.areas).map((area) => ({ ...area, color: area.owner ? hexOf(area.owner.color) : FREE, chosen: area.id === chosen }));
    const choose = (id) => { Object.assign(state, { selected: id, sure: null, error: null, done: null }); draw(); };
    const facts = (entries) => el('dl', { class: 'ui-facts' }, entries.filter(Boolean).map(([key, value]) => el('div', {}, el('dt', {}, key), el('dd', {}, value))));

    function areaDetail(area) {
        const { faction, times } = state.view, { war } = config, own = area.owner?.id === faction.id, planned = list(state.view.attacks).find((entry) => entry.area === area.id);
        let action = null;
        if (planned) action = el('p', { class: 'ui-notice' }, planned.attack ? (planned.with ? `Ihr greift heute um ${planned.time} Uhr an.` : 'Ihr nehmt das Gebiet gerade ein.') : `${planned.with} greift heute um ${planned.time} Uhr an.`);
        else if (!area.owner) action = el('p', { class: 'ui-muted' }, `Zum Einnehmen zwischen ${war.fight[0]} und ${war.fight[1]} Uhr mit mindestens ${war.attackers} Leuten hinfahren und im Rad (Alt) „Gebiet einnehmen“ wählen.`);
        else if (!own && !can('war')) action = el('p', { class: 'ui-muted' }, 'Dein Rang darf keine Angriffe ankündigen.');
        else if (!own && !list(times).length) action = el('p', { class: 'ui-muted' }, `Angriffe kündigt man zwischen ${war.announce[0]} und ${war.announce[1]} Uhr an.`);
        else if (!own) action = section('Heute angreifen um', el('div', { class: 'times' }, list(times).map((time) => button(state.sure === time ? 'Sicher?' : time, () => {
            if (state.sure !== time) { state.sure = time; return draw(); }
            act('attack', area.id, time, 'Angekündigt. Die Besitzer wissen Bescheid.');
        }, state.sure === time ? 'ui-btn--confirm' : '', { 'data-id': `time-${time}` }))));
        return [button('Alle Gebiete', () => choose(null), '', { 'data-id': 'all' }),
            section(area.name, facts([['Gehört', area.owner ? area.owner.name : 'Niemandem'], ['Bringt am Tag', UI.money(area.income)], ['Labore', labNames(area.labs)], area.protected && ['Schutz bis', area.protected]])), ...notices(state), action];
    }

    function territories() {
        const { faction } = state.view, areas = list(state.view.areas), chosen = areas.find((area) => area.id === state.selected);
        const places = config.places.filter((place) => faction.places[place.kind]).map((place) => ({ ...faction.places[place.kind], label: place.label }));
        const entry = (area) => item(`a-${area.id}`, false, () => { choose(area.id); GameMap.show(area.points); }, dot(area.owner?.color), text(area.name, area.owner ? area.owner.name : 'Frei'));
        const own = areas.filter((area) => area.owner?.id === faction.id), others = areas.filter((area) => area.owner?.id !== faction.id);
        return [
            GameMap.create(state.map, { marks: places.length ? [{ ...places[places.length - 1], label: faction.name, color: hexOf(faction.color) }] : [], areas: shapes(state.selected), onpick: (area) => choose(area?.id) }),
            el('aside', { class: 'map-side' }, ...(chosen ? areaDetail(chosen) : [...notices(state), section('Eure Gebiete', rows(own.map(entry), 'Ihr habt noch keins.')), section('Andere Gebiete', rows(others.map(entry), 'Es gibt keine weiteren.'))]).filter(Boolean)),
        ];
    }

    // Gebiete in der Verwaltung
    function pickArea(area) {
        Object.assign(state, { sure: null, error: null, done: null, form: area ? { id: area.id, name: area.name, income: String(area.income), labs: Object.fromEntries(list(area.labs).map((id) => [id, true])), points: area.points.map((point) => [...point]), owner: area.owner ? area.owner.id : false } : { name: '', income: '', labs: {}, points: [], owner: false } });
        draw();
    }
    function areas() {
        const { form } = state, back = () => { Object.assign(state, { form: null, error: null, done: null, sure: null }); draw(); };
        if (!form) {
            return [GameMap.create(state.map, { areas: shapes(), onpick: (area) => area && pickArea(area) }), el('aside', { class: 'map-side' }, ...notices(state).filter(Boolean),
                section('Gebiete', el('div', { class: 'ui-list' }, list(state.view.areas).map((area) => item(`a-${area.id}`, false, () => { pickArea(area); GameMap.show(area.points); }, dot(area.owner?.color), text(area.name, area.owner ? area.owner.name : 'Frei'))),
                    el('button', { class: 'ui-item ui-item--add', type: 'button', 'data-id': 'new-area', onclick: () => pickArea(null) }, UI.icon('plus'), 'Neues Gebiet'))))];
        }
        const rest = shapes().filter((area) => area.id !== form.id), current = { name: '', points: form.points, color: '#ffffff', chosen: true };
        const owner = (id, label, color) => el('button', { class: 'check', type: 'button', 'data-id': `own-${id}`, 'aria-pressed': String(form.owner === id), onclick: () => { form.owner = id; draw(); } }, color && dot(color), label);
        return [GameMap.create(state.map, { areas: [...rest, current], edit: { points: form.points, onchange: draw } }), el('aside', { class: 'map-side' }, ...[
            ...notices(state),
            el('p', { class: 'ui-muted' }, 'Klick auf die Karte, um Ecken zu setzen. Vorhandene Ecken kannst du ziehen.'),
            el('div', { class: 'pair' }, button('Letzte Ecke weg', () => { form.points.pop(); draw(); }, '', { 'data-id': 'undo', disabled: !form.points.length }), button('Alle weg', () => { form.points.length = 0; draw(); }, '', { 'data-id': 'clear', disabled: !form.points.length })),
            field('Name', el('input', { class: 'ui-input', 'data-id': 'name', maxlength: 30, value: form.name, oninput: (event) => { form.name = event.target.value; } })),
            field('Schwarzgeld am Tag', el('input', { class: 'ui-input', 'data-id': 'income', inputmode: 'numeric', maxlength: 6, value: form.income, oninput: (event) => { event.target.value = event.target.value.replace(/\D/g, ''); form.income = event.target.value; } })),
            section('Erlaubte Labore', el('div', { class: 'rows' }, config.labs.map((lab) => el('button', { class: 'check', type: 'button', 'data-id': `l-${lab.id}`, 'aria-pressed': String(form.labs[lab.id] === true), onclick: () => { form.labs[lab.id] = !form.labs[lab.id]; draw(); } }, UI.icon('check'), lab.label)))),
            section('Gehört', el('div', { class: 'rows' }, owner(false, 'Niemandem'), factions().map((faction) => owner(faction.id, faction.name, faction.color)))),
            button('Gebiet speichern', async () => { if (await act('admin:area', { id: form.id, name: form.name, income: Number(form.income), labs: form.labs, points: form.points, owner: form.owner }, null, 'Gespeichert.') !== null) { state.form = null; draw(); } }, 'ui-btn--confirm', { 'data-id': 'save' }),
            button('Zurück', back, '', { 'data-id': 'back' }),
            form.id && danger('drop', 'Gebiet löschen', 'Wirklich löschen', async () => { if (await act('admin:area:delete', form.id, null, 'Gelöscht.') !== null) { state.form = null; draw(); } }),
        ].filter(Boolean))];
    }

    async function loadLog(tab) {
        const mine = state;
        if (mine.tab !== tab) mine.search = '';
        mine.tab = tab;
        const result = await ask('log', tab, mine.search || undefined);
        if (state !== mine || mine.page !== 'money' || mine.tab !== tab) return;
        mine.log = result.ok ? result.data : null;
        mine.error = result.ok ? null : result.error;
        draw();
    }
    let searchTimer = null;
    function money() {
        const tabs = [can('cash') && ['money', 'Geld'], can('logs') && ['book', 'Lagerbuch']].filter(Boolean);
        if (!tabs.length) return [el('p', { class: 'ui-muted' }, 'Dein Rang darf die Finanzen nicht sehen.')];
        const amount = (entry) => el('span', { class: `amount ${entry.amount < 0 ? 'amount--out' : ''}` }, `${entry.amount < 0 ? '−' : '+'}${entry.money ? UI.money(Math.abs(entry.amount)) : Math.abs(entry.amount)}`);
        const entries = list(state.log?.rows);
        return [
            tabs.length > 1 && el('div', { class: 'ui-segment' }, tabs.map(([key, label]) => el('button', { type: 'button', 'data-id': `t-${key}`, 'aria-pressed': String(state.tab === key), onclick: () => loadLog(key) }, label))),
            ...notices(state),
            state.tab === 'money' && state.log && el('div', { class: 'numbers' }, [['Bargeld', state.log.cash], ['Schwarzgeld', state.log.dirty]].map(([label, value]) => el('div', { class: 'number' }, el('span', { class: 'ui-muted' }, label), el('strong', {}, UI.money(value ?? 0))))),
            state.tab === 'book' && el('input', { class: 'ui-input', 'data-id': 'search', placeholder: 'Name oder Gegenstand', 'aria-label': 'Lagerbuch durchsuchen', value: state.search || '', oninput: (event) => { state.search = event.target.value; clearTimeout(searchTimer); searchTimer = setTimeout(() => state && loadLog('book'), 300); } }),
            state.log && section(state.tab === 'money' ? 'Ein- und Auszahlungen' : 'Wer hat was hineingelegt oder genommen', rows(entries.map((entry) => row(entry.money ? entry.name : `${entry.name}: ${entry.label}`, entry.day, amount(entry))), 'Keine Einträge.')),
        ];
    }

    function labs() {
        const own = list(state.view.labs), boss = state.view.me.boss, chosen = own.find((entry) => entry.area === state.selected) || own[0];
        if (!chosen) return [el('p', { class: 'ui-muted' }, 'Labore richtet ihr in euren Gebieten ein. Noch habt ihr keins.')];
        const kinds = config.kinds || {}, label = (id) => config.labs.find((lab) => lab.id === id)?.label || id;
        const status = (slot) => (slot.free ? 'Frei' : slot.left > 0 ? `${slot.amount} Stück, noch ${Math.ceil(slot.left / 60)} min` : `${slot.amount} Stück fertig`);
        const plants = (count) => (count && count.pots ? el('dl', { class: 'ui-facts' }, [['Töpfe', count.pots], ['Wachsen', count.growing], ['Brauchen Wasser', count.thirsty], ['Reif', count.ripe], count.dead && ['Vertrocknet', count.dead]].filter(Boolean).map(([key, value]) => el('div', {}, el('dt', {}, key), el('dd', {}, String(value))))) : el('p', { class: 'ui-muted' }, 'Die Halle ist leer. Stellt dort Töpfe auf, so viele ihr wollt.'));
        // Meth und Kokain: nur zählen, was im Gestell liegt
        const rack = (slots) => {
            const used = slots.filter((slot) => !slot.free), next = Math.min(...used.filter((slot) => slot.left > 0).map((slot) => slot.left));
            return section(kinds[chosen.kind].rack.label, el('dl', { class: 'ui-facts' }, [['Belegt', `${used.length} von ${slots.length}`], ['Fertig', used.filter((slot) => slot.left <= 0).length], Number.isFinite(next) && ['Nächstes Blech', `in ${Math.ceil(next / 60)} min`]].filter(Boolean).map(([key, value]) => el('div', {}, el('dt', {}, key), el('dd', {}, String(value))))));
        };
        const route = chosen.door && button('Eingang auf der Karte zeigen', () => UI.post('route', chosen.door), '', { 'data-id': 'route' });
        const empty = () => [section('Labor einrichten', rows(list(chosen.allowed).map((kind) => row(label(kind), UI.money(kinds[kind]?.price || 0), boss && button(state.sure === `buy-${kind}` ? 'Sicher?' : 'Einrichten', () => {
            if (state.sure !== `buy-${kind}`) { state.sure = `buy-${kind}`; return draw(); }
            act('lab:buy', chosen.area, kind, 'Das Labor steht. Der Code ist hier zu sehen.');
        }, state.sure === `buy-${kind}` ? 'ui-btn--confirm' : '', { 'data-id': `buy-${kind}` }))), 'Hier ist kein Labor erlaubt.')), el('p', { class: 'ui-muted' }, boss ? 'Bezahlt wird mit dem, was du bei dir hast: zuerst Schwarzgeld, dann Bargeld.' : 'Einrichten kann es nur der Chef.'), route];
        const full = () => [
            section(label(chosen.kind), el('dl', { class: 'ui-facts' }, [['Tür', chosen.locked ? 'Abgesperrt' : 'Offen'], chosen.code && ['Code', chosen.code]].filter(Boolean).map(([key, value]) => el('div', {}, el('dt', {}, key), el('dd', {}, value)))), route),
            chosen.kind === 'weed' ? section('Pflanzen', plants(chosen.plants)) : kinds[chosen.kind]?.rack ? rack(list(chosen.slots)) : section('Plätze', rows(list(chosen.slots).map((slot) => row(`Platz ${slot.slot}`, status(slot))))),
            section('Im Laborlager', rows(list(chosen.stock).map((entry) => row(entry.label, null, el('span', { class: 'amount' }, `${entry.count}x`))), 'Leer.')),
            boss && section('Neuer Code', el('div', { class: 'search' }, el('input', { class: 'ui-input', 'data-id': 'code', inputmode: 'numeric', maxlength: 4, 'aria-label': 'Neuer Code', value: state.code || '', oninput: (event) => { event.target.value = event.target.value.replace(/\D/g, ''); state.code = event.target.value; } }),
                button('Code ändern', async () => { const code = state.code || ''; state.code = ''; await act('lab:code', chosen.area, code, 'Der neue Code gilt.'); }, 'ui-btn--confirm', { 'data-id': 'save-code' }))),
            boss && danger('drop-lab', 'Labor abreißen', 'Wirklich abreißen? Das Geld ist weg', () => act('lab:drop', chosen.area, null, 'Abgerissen.')),
        ];
        return [el('div', { class: 'split list-side' },
            section('Eure Gebiete', el('div', { class: 'ui-list' }, own.map((entry) => item(`l-${entry.area}`, entry === chosen, () => { state.code = ''; choose(entry.area); }, text(entry.name, entry.kind ? label(entry.kind) : 'Kein Labor'))))),
            el('div', { class: 'stack' }, [...notices(state), ...(chosen.kind ? full() : empty())].filter(Boolean)))];
    }

    // Orte für Admins: dorthin stellen, dann hier klicken
    function spots() {
        const all = list(state.view.spots), here = state.view.lab, names = { exit: 'Ausgang', start: 'Ansetzen', take: 'Abholen', stash: 'Laborlager', rack: 'Gestell' };
        const place = (id) => button('Hierher', () => act('admin:spot', id, null, 'Der Ort ist gesetzt.'), '', { 'data-id': `spot-${id}` });
        const group = (id) => rows(all.filter((spot) => spot.group === id).map((spot) => row(spot.label, spot.x == null ? 'Noch nicht festgelegt' : null, spot.x != null && button('Route', () => UI.post('route', { x: spot.x, y: spot.y }), '', { 'data-id': `route-${spot.id}` }), place(spot.id))), 'Keine.');
        return [...notices(state), el('p', { class: 'ui-muted' }, 'Stell dich an die richtige Stelle, schau in die gewünschte Richtung und klick auf „Hierher“.'),
            el('div', { class: 'split' }, section('Eingänge der Labore', group('doors')), el('div', { class: 'stack' }, section('Händler', group('traders')),
                here ? section(`In diesem Labor: ${config.labs.find((lab) => lab.id === here)?.label}`, rows(Object.entries(names).filter(([name]) => config.kinds?.[here]?.spots?.[name]).map(([name, label]) => row(label, null, place(`${here}:${name}`)))))
                    : section('Labor ansehen', rows(config.labs.map((lab) => row(lab.label, null, button('Hinein', async () => { const result = await ask('admin:lab', lab.id); if (!result.ok && state) { state.error = result.error; draw(); } }, '', { 'data-id': `visit-${lab.id}` })))))))];
    }

    function rankForm() {
        const { form } = state, rank = list(state.view.ranks).find((entry) => entry.id === form.id);
        return [
            ...notices(state),
            field('Name', el('input', { class: 'ui-input', 'data-id': 'label', maxlength: 24, value: form.label, oninput: (event) => { form.label = event.target.value; } })),
            rank?.boss ? el('p', { class: 'ui-muted' }, 'Dieser Rang darf immer alles.')
                : section('Darf', el('div', { class: 'rows' }, config.rights.map((right) => el('button', { class: 'check', type: 'button', 'data-id': `w-${right.id}`, 'aria-pressed': String(form.rights[right.id] === true), onclick: () => { form.rights[right.id] = !form.rights[right.id]; draw(); } }, UI.icon('check'), right.label)))),
            el('div', { class: 'pair' }, button('Zurück', () => { Object.assign(state, { form: null, error: null }); draw(); }, '', { 'data-id': 'back' }),
                button('Rang speichern', async () => { if (await act('rank:save', { id: form.id, label: form.label, rights: form.rights }, null, 'Rang gespeichert.') !== null) { state.form = null; draw(); } }, 'ui-btn--confirm', { 'data-id': 'save' })),
            rank && !rank.boss && el('div', { class: 'pair' }, button('Eins höher', () => act('rank:up', rank.id), '', { 'data-id': 'up' }),
                danger('drop', 'Rang löschen', 'Wirklich löschen', async () => { if (await act('rank:delete', rank.id, null, 'Rang gelöscht.') !== null) { state.form = null; draw(); } })),
        ];
    }

    function settings() {
        const { me, faction, ranks } = state.view;
        if (!me.boss) return [el('p', { class: 'ui-muted' }, 'Einstellungen ändert nur der Chef.')];
        if (state.form?.label !== undefined) return rankForm();
        const form = state.form || (state.form = { message: faction.message, color: faction.color });
        return [
            ...notices(state),
            el('div', { class: 'split' },
                el('div', { class: 'stack' },
                    field('Nachricht an alle', el('textarea', { class: 'ui-input text-input', 'data-id': 'message', rows: 4, maxlength: 200, oninput: (event) => { form.message = event.target.value; } }, form.message), 'Steht bei allen im Handy in der App Crew.'),
                    section('Farbe', colorPicker(form.color, (color) => { form.color = color; draw(); })),
                    button('Einstellungen speichern', () => act('settings', { message: form.message, color: form.color }, null, 'Gespeichert.'), 'ui-btn--confirm', { 'data-id': 'save' })),
                section('Ränge', el('div', { class: 'ui-list' }, [...list(ranks)].reverse().map((rank) => item(`k-${rank.id}`, false, () => { Object.assign(state, { form: { id: rank.id, label: rank.label, rights: { ...rank.rights } }, error: null, done: null, sure: null }); draw(); }, text(rank.label, `${rank.count} ${rank.count === 1 ? 'Person' : 'Personen'}`), UI.icon('next'))),
                    list(ranks).length < config.maxRanks && el('button', { class: 'ui-item ui-item--add', type: 'button', 'data-id': 'new', onclick: () => { Object.assign(state, { form: { label: '', rights: {} }, error: null, done: null }); draw(); } }, UI.icon('plus'), 'Neuer Rang')))),
        ];
    }

    // Verwaltung für Admins ----------------------------------------------------------------------------------

    const factions = () => list(state.view.factions);
    function pickFaction(id) {
        const faction = factions().find((entry) => entry.id === id);
        state.selected = id;
        state.form = faction ? { id, name: faction.name, color: faction.color, boss: '' } : { name: '', color: null, boss: '' };
        state.sure = null;
        draw();
    }
    async function manage(name, a, b, done) {
        const result = await act(name, a, b, done);
        if (result !== null) pickFaction(result.id);
    }
    function admin() {
        const { form } = state, chosen = form?.id && factions().find((entry) => entry.id === form.id);
        const fresh = () => { state.error = state.done = null; };
        return [el('div', { class: 'split list-side' },
            section('Fraktionen', el('div', { class: 'ui-list' }, factions().map((faction) => item(`f-${faction.id}`, faction === chosen, () => { fresh(); pickFaction(faction.id); }, dot(faction.color), text(faction.name, `${faction.members} Mitglieder, Chef: ${faction.boss || 'niemand'}`))),
                el('button', { class: 'ui-item ui-item--add', type: 'button', 'data-id': 'create', onclick: () => { fresh(); pickFaction(null); } }, UI.icon('plus'), 'Neue Fraktion'))),
            el('div', { class: 'stack' }, [
                ...notices(state),
                !form && el('p', { class: 'ui-muted' }, 'Wähle links eine Fraktion aus oder leg eine neue an.'),
                form && field('Name', el('input', { class: 'ui-input', 'data-id': 'name', maxlength: 24, value: form.name, oninput: (event) => { form.name = event.target.value; } })),
                form && section('Farbe', colorPicker(form.color, (color) => { form.color = color; draw(); })),
                form && button(chosen ? 'Name und Farbe speichern' : 'Fraktion erstellen', () => manage('admin:save', { id: form.id, name: form.name, color: form.color }, null, chosen ? 'Gespeichert.' : 'Erstellt. Leg jetzt Chef und Orte fest.'), 'ui-btn--confirm', { 'data-id': 'save' }),
                chosen && section('Chef', el('div', { class: 'search' }, el('input', { class: 'ui-input', 'data-id': 'boss', inputmode: 'numeric', placeholder: 'Spieler-ID', 'aria-label': 'Spieler-ID des neuen Chefs', value: form.boss, oninput: (event) => { event.target.value = event.target.value.replace(/\D/g, ''); form.boss = event.target.value; } }),
                    button('Zum Chef machen', () => manage('admin:boss', form.id, Number(form.boss), 'Der neue Chef steht fest.'), '', { 'data-id': 'set-boss' }))),
                chosen && section('Orte', el('p', { class: 'ui-muted' }, 'Stell dich an die Stelle und leg sie hier fest.'), rows(config.places.map((place) => {
                    const at = chosen.places[place.kind];
                    return row(place.label, at ? 'Eingerichtet' : 'Fehlt noch', at && button('Route', () => UI.post('route', { x: at.x, y: at.y }), '', { 'data-id': `way-${place.kind}` }),
                        button(at ? 'Hierher verlegen' : 'Hier festlegen', () => manage('admin:place', form.id, place.kind, `${place.label} ist jetzt hier.`), '', { 'data-id': `at-${place.kind}` }));
                }))),
                chosen && danger('dissolve', 'Fraktion auflösen', `${chosen.name} wirklich auflösen`, async () => { if (await act('admin:dissolve', form.id, null, 'Aufgelöst.') !== null) { state.form = null; draw(); } }),
            ].filter(Boolean)))];
    }

    // Fenster ------------------------------------------------------------------------------------------------

    const CONTENT = { dashboard, members, territories, money, labs, settings, admin, areas, spots };
    function draw() {
        if (!state) return;
        const { view, page } = state, { faction } = view;
        const nav = ([key, label, icon]) => el('button', { class: 'ui-item', type: 'button', 'data-id': `nav-${key}`, 'aria-pressed': String(key === page), onclick: () => go(key) }, UI.icon(icon), label);
        const onMap = page === 'territories' || page === 'areas', pages = PAGES[state.mode], content = CONTENT[page]().flat().filter(Boolean);
        swap($('panel'), onMap ? '.map-side' : '.page',
            faction ? header(faction.name, `Dein Rang: ${view.me.label}`, dot(faction.color)) : header('Fraktionen', 'Verwaltung'),
            el('div', { class: 'main' }, pages.length > 1 && el('nav', { class: 'nav' }, pages.map(nav)),
                el('div', { class: `page ${onMap ? 'page--map' : ''}` }, content)));
        if (onMap) GameMap.draw();
    }

    UI.on('panel', ({ mode, map, view }) => {
        state = { mode, map, view };
        go(PAGES[mode][0][0]);
    });
    return { isOpen: () => state !== null, close: () => { state = null; $('panel').hidden = true; } };
})();
