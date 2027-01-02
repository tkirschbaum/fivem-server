// Das Tablet: links die Seiten, rechts der Inhalt
const Tablet = (() => {
    let state = null; // { page, map, view, error, done, sure, selected, form, tab, log, search, factions }

    const PAGES = [['dashboard', 'Dashboard', 'keypad'], ['members', 'Mitglieder', 'contacts'], ['territories', 'Territorien', 'pin'], ['money', 'Finanzen', 'cash'], ['labs', 'Labore', 'drop'], ['settings', 'Einstellungen', 'settings']];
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
        const mine = state, result = await ask('tablet');
        if (state !== mine) return;
        if (!result.ok) return close();
        mine.view = result.data;
        if (!mine.view.faction) mine.page = 'admin';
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
        if (page === 'admin') loadFactions();
    }

    // Seiten ------------------------------------------------------------------------------------------------

    const activity = () => rows(list(state.view.activity).map((entry) => row(`${entry.name} ${entry.text}`, entry.day)), 'Noch nichts passiert.');

    function dashboard() {
        const { faction, me } = state.view, members = list(state.view.members), boss = members.find((member) => member.boss);
        const number = (label, value) => el('div', { class: 'number' }, el('span', { class: 'ui-muted' }, label), el('strong', {}, value));
        return [
            faction.message && section('Nachricht vom Chef', el('p', { class: 'ui-notice message' }, faction.message)),
            el('div', { class: 'numbers' }, number('Online', `${members.filter((member) => member.online).length} von ${members.length}`), number('Chef', boss ? boss.name : 'Niemand'),
                me.rights.cash ? number('Geld im Lager', UI.money(state.view.cash ?? 0)) : number('Dein Rang', me.label)),
            section('Zuletzt passiert', activity()),
        ];
    }

    const deskNote = () => !state.view.desk && el('p', { class: 'ui-notice' }, state.view.hasDesk ? 'Ändern kannst du hier nur am Cheftisch.' : message('no_desk'));

    function memberDetail(member) {
        const { me, ranks, desk } = state.view, manage = can('members') && !member.me && member.level < me.level;
        return [
            section(member.name, el('dl', { class: 'ui-facts' }, [['Rang', member.rankLabel], ['Dabei seit', member.joined], ['Zuletzt da', member.online ? 'Jetzt online' : member.seen]].map(([key, value]) => el('div', {}, el('dt', {}, key), el('dd', {}, value || 'Unbekannt'))))),
            manage && !desk && deskNote(),
            manage && desk && section('Rang ändern', el('div', { class: 'rows' }, list(ranks).filter((rank) => rank.level < me.level || (me.boss && rank.boss)).reverse().map((rank) => (rank.boss
                ? danger(`r-${rank.id}`, `${rank.label} werden lassen`, `Wirklich? ${member.name} übernimmt alles`, () => act('member:rank', member.id, rank.id, `${member.name} ist jetzt ${rank.label}.`))
                : item(`r-${rank.id}`, rank.id === member.rank, () => act('member:rank', member.id, rank.id, `${member.name} ist jetzt ${rank.label}.`), text(rank.label)))))),
            manage && desk && danger('kick', 'Rauswerfen', `${member.name} wirklich rauswerfen`, () => act('member:remove', member.id, null, `${member.name} gehört nicht mehr dazu.`)),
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

    function territories() {
        const { faction } = state.view, color = hexOf(faction.color);
        const places = config.places.filter((place) => faction.places[place.kind]).map((place) => ({ ...faction.places[place.kind], label: place.label }));
        return [
            GameMap.create(state.map, places.length ? [{ ...places[places.length - 1], label: faction.name, color }] : []),
            el('aside', { class: 'map-side' }, section('Gebiete', el('p', { class: 'ui-muted' }, 'Noch hat niemand ein Gebiet.')),
                section('Eure Orte', rows(places.map((place) => item(`g-${place.label}`, false, () => GameMap.centre(place.x, place.y), text(place.label))), 'Eure Orte richtet ein Admin ein.'))),
        ];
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
            state.tab === 'money' && state.log && el('div', { class: 'number' }, el('span', { class: 'ui-muted' }, 'Im Lager'), el('strong', {}, UI.money(state.log.cash ?? 0))),
            state.tab === 'book' && el('input', { class: 'ui-input', 'data-id': 'search', placeholder: 'Name oder Gegenstand', 'aria-label': 'Lagerbuch durchsuchen', value: state.search || '', oninput: (event) => { state.search = event.target.value; clearTimeout(searchTimer); searchTimer = setTimeout(() => state && loadLog('book'), 300); } }),
            state.log && section(state.tab === 'money' ? 'Ein- und Auszahlungen' : 'Wer hat was hineingelegt oder genommen', rows(entries.map((entry) => row(entry.money ? entry.name : `${entry.name}: ${entry.label}`, entry.day, amount(entry))), 'Keine Einträge.')),
        ];
    }

    const labs = () => [el('p', { class: 'ui-muted' }, 'Ein Labor bekommt ihr mit einem Gebiet. Noch habt ihr keins.')];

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
        const { me, desk, faction, ranks } = state.view;
        if (!me.boss) return [el('p', { class: 'ui-muted' }, 'Einstellungen ändert nur der Chef.')];
        if (!desk) return [deskNote()];
        if (state.form?.label !== undefined) return rankForm();
        const form = state.form || (state.form = { message: faction.message, color: faction.color });
        return [
            ...notices(state),
            el('div', { class: 'split' },
                el('div', { class: 'stack' },
                    field('Nachricht an alle', el('textarea', { class: 'ui-input text-input', 'data-id': 'message', rows: 4, maxlength: 200, oninput: (event) => { form.message = event.target.value; } }, form.message), 'Steht bei jedem Mitglied auf dem Dashboard.'),
                    section('Farbe', colorPicker(form.color, (color) => { form.color = color; draw(); })),
                    button('Einstellungen speichern', () => act('settings', { message: form.message, color: form.color }, null, 'Gespeichert.'), 'ui-btn--confirm', { 'data-id': 'save' })),
                section('Ränge', el('div', { class: 'ui-list' }, [...list(ranks)].reverse().map((rank) => item(`k-${rank.id}`, false, () => { Object.assign(state, { form: { id: rank.id, label: rank.label, rights: { ...rank.rights } }, error: null, done: null, sure: null }); draw(); }, text(rank.label, `${rank.count} ${rank.count === 1 ? 'Person' : 'Personen'}`), UI.icon('next'))),
                    list(ranks).length < config.maxRanks && el('button', { class: 'ui-item ui-item--add', type: 'button', 'data-id': 'new', onclick: () => { Object.assign(state, { form: { label: '', rights: {} }, error: null, done: null }); draw(); } }, UI.icon('plus'), 'Neuer Rang')))),
        ];
    }

    // Verwaltung für Admins ----------------------------------------------------------------------------------

    async function loadFactions(id) {
        const mine = state, result = await ask('admin:list');
        if (state !== mine) return;
        mine.factions = result.ok ? list(result.data.factions) : [];
        if (!result.ok) mine.error = result.error;
        if (id) pickFaction(id); else draw();
    }
    function pickFaction(id) {
        const faction = state.factions.find((entry) => entry.id === id);
        state.selected = id;
        state.form = faction ? { id, name: faction.name, color: faction.color, boss: '' } : { name: '', color: null, boss: '' };
        state.sure = null;
        draw();
    }
    async function manage(name, a, b, done) {
        const result = await act(name, a, b, done);
        if (result !== null) await loadFactions(result.id);
    }
    function admin() {
        const { form, factions } = state, chosen = form?.id && factions?.find((entry) => entry.id === form.id);
        const fresh = () => { state.error = state.done = null; };
        return [el('div', { class: 'split list-side' },
            section('Fraktionen', el('div', { class: 'ui-list' }, (factions || []).map((faction) => item(`f-${faction.id}`, faction === chosen, () => { fresh(); pickFaction(faction.id); }, dot(faction.color), text(faction.name, `${faction.members} Mitglieder, Chef: ${faction.boss || 'niemand'}`))),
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
                chosen && danger('dissolve', 'Fraktion auflösen', `${chosen.name} wirklich auflösen`, async () => { if (await act('admin:dissolve', form.id, null, 'Aufgelöst.') !== null) { state.form = null; loadFactions(); } }),
            ].filter(Boolean)))];
    }

    // Fenster ------------------------------------------------------------------------------------------------

    const CONTENT = { dashboard, members, territories, money, labs, settings, admin };
    function draw() {
        if (!state) return;
        const { view, page } = state, { faction } = view;
        const nav = ([key, label, icon], style = '') => el('button', { class: `ui-item ${style}`, type: 'button', 'data-id': `nav-${key}`, 'aria-pressed': String(key === page), onclick: () => go(key) }, UI.icon(icon), label);
        const content = CONTENT[page]().flat().filter(Boolean);
        swap($('tablet'), '.page',
            faction ? header(faction.name, `Dein Rang: ${view.me.label}`, dot(faction.color)) : header('Fraktionen', 'Verwaltung'),
            el('div', { class: 'main' }, el('nav', { class: 'nav' }, faction && PAGES.map((entry) => nav(entry)), view.admin && nav(['admin', 'Verwaltung', 'shield'], 'apart')),
                el('div', { class: `page ${page === 'territories' ? 'page--map' : ''}` }, content)));
        if (page === 'territories') GameMap.draw();
    }

    UI.on('tablet', ({ page, map, view }) => {
        state = { map, view };
        go(!view.faction || (page === 'admin' && view.admin) ? 'admin' : page === 'admin' ? 'dashboard' : page || 'dashboard');
    });
    return { isOpen: () => state !== null, close: () => { state = null; $('tablet').hidden = true; } };
})();
