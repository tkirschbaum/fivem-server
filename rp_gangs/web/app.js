'use strict';

const $ = id => document.getElementById(id);
let lang = 0;
let current;
let profile;
let generation = 0;
let locked = false;
let mapTimer;
let confirmation;
const mapState = { zoom: 1, x: 0, y: 0, filter: 'all', selected: null };
const t = key => translations[key]?.[lang] ?? String(key);
const label = row => (lang === 1 ? row.en : row.label) ?? row.label ?? row.id;
const money = amount => new Intl.NumberFormat(lang ? 'en-US' : 'de-DE').format(amount) + ' $';
const date = value => value ? new Date(value * 1000).toLocaleString(lang ? 'en-US' : 'de-DE') : '–';
const list = value => Array.isArray(value) ? value : [];
const can = key => current.permissions?.[key] === true;
const text = (tag, value) => UI.el(tag, {}, String(value ?? '–'));
const muted = value => UI.el('p', { class: 'ui-muted' }, String(value));

function button(key, handle, style = '') {
    const el = UI.el('button', { type: 'button', class: 'ui-btn ' + style }, t(key));
    el.addEventListener('click', handle);
    return el;
}

function controls(...elements) { return UI.el('div', { class: 'row' }, ...elements); }
function card(title, ...elements) { return UI.el('section', { class: 'card' }, text('h3', title), ...elements); }
function stack(...elements) { return UI.el('div', { class: 'stack' }, ...elements); }
function grid(...elements) { return UI.el('div', { class: 'grid' }, ...elements); }
function empty() { return muted(t('empty')); }

function notify(message, error = false) {
    $('status').textContent = message;
    $('status').hidden = !message;
    $('status').dataset.error = String(error);
}

async function request(action, payload) {
    try { return await UI.post('request', { action, payload }); }
    catch { return { ok: false, error: 'internal_error' }; }
}

async function load(page, retainStatus = false) {
    if (locked) return;
    const token = ++generation;
    clearTimeout(mapTimer);
    if (!retainStatus) notify(t('loading'));
    const response = await request('read', { page });
    if (token !== generation || $('tablet').hidden) return;
    if (!response.ok) {
        notify(t(response.error || 'internal_error'), true);
        return;
    }
    if (!retainStatus) notify('');
    render(response.data);
}

async function act(action, payload = {}, confirm = false) {
    if (locked || confirmation) return;
    if (confirm && !await confirmAction(action)) return;
    const token = ++generation;
    locked = true;
    clearTimeout(mapTimer);
    notify(t('loading'));
    const response = await request(action, payload);
    if (token !== generation || $('tablet').hidden) return;
    locked = false;
    if (!response.ok) {
        notify(t(response.error || 'internal_error'), true);
        return;
    }
    notify(t('saved'));
    const destination = ['found', 'activate', 'answer_invite', 'leave'].includes(action) ? 'overview' : current.page;
    await load(destination, true);
}

function confirmAction(action) {
    return new Promise(resolve => {
        const dialog = UI.el('dialog', { class: 'confirm-dialog', 'aria-label': t('confirm') });
        const finish = allowed => {
            confirmation = undefined;
            dialog.remove();
            resolve(allowed);
        };
        confirmation = () => finish(false);
        dialog.append(text('h3', t(action)), controls(
            button('close', () => finish(false)),
            button('confirm', () => finish(true), 'ui-btn--confirm')));
        dialog.addEventListener('cancel', event => { event.preventDefault(); finish(false); });
        $('tablet').append(dialog);
        dialog.showModal();
    });
}

function field(key, options = {}) {
    const { type = 'text', value, choices, required = true, ...attributes } = options;
    let input;
    if (choices) {
        input = UI.el('select', { name: key });
        for (const [id, title] of choices) input.append(UI.el('option', { value: String(id) }, title));
    } else {
        input = UI.el(type === 'textarea' ? 'textarea' : 'input', { name: key, type, ...attributes });
    }
    if (value !== undefined) input.value = value;
    input.required = required;
    return { element: UI.el('label', {}, text('span', t(key)), input), input, key, type };
}

function form(fields, submitLabel, handler) {
    const root = UI.el('form', { class: 'stack' }, grid(...fields.map(item => item.element)));
    root.append(controls(UI.el('button', { type: 'submit', class: 'ui-btn ui-btn--confirm' }, t(submitLabel))));
    root.addEventListener('submit', event => {
        event.preventDefault();
        const values = {};
        for (const { key, input, type } of fields) {
            values[key] = type === 'number' ? Number(input.value) : input.value;
        }
        handler(values);
    });
    return root;
}

function table(headings, rows) {
    if (!rows.length) return empty();
    const head = UI.el('thead', {}, UI.el('tr', {}, ...headings.map(key => text('th', t(key)))));
    const body = UI.el('tbody', {}, ...rows.map(row => UI.el('tr', {}, ...row.map(value =>
        value instanceof Node ? UI.el('td', {}, value) : text('td', value)))));
    return UI.el('div', { class: 'table-wrap' }, UI.el('table', {}, head, body));
}

function filtered(placeholder, rows, renderRow) {
    const input = UI.el('input', { type: 'search', placeholder: t(placeholder), 'aria-label': t(placeholder) });
    const container = stack();
    const filter = () => {
        const query = input.value.toLocaleLowerCase();
        const matches = rows.filter(row => row.search.toLocaleLowerCase().includes(query));
        container.replaceChildren(matches.length ? renderRow(matches) : empty());
    };
    input.addEventListener('input', filter);
    filter();
    return stack(input, container);
}

const logos = { crown: '♛', diamond: '◆', shield: '⬟', bolt: 'ϟ' };
const logTable = rows => table(['time', 'actor', 'action', 'description'],
    list(rows).map(row => [date(row.created_at), row.actor_id, t(row.action), row.details]));

function profileForm(gang, action, extra = [], additional = {}) {
    return form([
        ...extra,
        field('name', { value: gang.name, maxlength: 40 }),
        field('tag', { value: gang.tag, maxlength: 8, pattern: '[A-Za-z0-9]{2,8}' }),
        field('description', { value: gang.description, type: 'textarea', maxlength: 400, required: false }),
        field('color', { value: gang.color || '#5a92f5', type: 'color' }),
        field('secondary', { value: gang.secondary || '#3ecf98', type: 'color' }),
        field('logo', { value: gang.logo, choices: Object.entries(logos) }),
    ], action === 'profile' ? 'save' : action, values => act(action, { ...values, ...additional }));
}

function overview(view) {
    const output = stack();
    const gang = view.gang;
    if (gang) {
        const metrics = [
            ['level', gang.level], ['reputation', gang.reputation], ['online', gang.online + ' / ' + gang.memberCount],
            ['territories', gang.territories], ['businesses', gang.businesses], ['missions', gang.missions], ['conflicts', gang.conflicts],
        ];
        if (gang.balance !== undefined) metrics.push(['balance', money(gang.balance)]);
        output.append(card(gang.name, muted(gang.description || t(gang.status)),
            text('p', t('xp') + ' ' + gang.xp + (gang.nextXp ? ' / ' + gang.nextXp : '')),
            UI.el('progress', { max: gang.nextXp ? gang.nextXp - gang.currentXp : 1,
                value: gang.nextXp ? gang.xp - gang.currentXp : 1, 'aria-label': t('xp') })),
        grid(...metrics.map(([key, value]) => UI.el('div', { class: 'card metric' }, muted(t(key)), text('strong', value)))));
        if (gang.status === 'pending') {
            output.append(card(t('pending'), current.leader && !view.needsApproval
                ? button('activate', () => act('activate')) : muted(t('pending'))));
        }
        if (view.logs) output.append(card(t('logs'), logTable(view.logs)));
    } else if (view.canFound) {
        output.append(card(t('found'), profileForm({}, 'found')));
    }
    const rows = list(view.invitations);
    if (rows.length) output.append(card(t('invites'), ...rows.map(row => controls(text('strong', row.name),
        muted(date(row.expires_at)), button('accept', () => act('answer_invite', { id: row.id, accept: true })),
        button('reject', () => act('answer_invite', { id: row.id, accept: false }))))));
    return output.childElementCount ? output : empty();
}

function members(view) {
    const output = stack();
    if (current.leader || current.active && can('invite')) {
        output.append(card(t('invite'), form([field('source', { type: 'number', min: 1, max: 65535 })], 'invite', data => act('invite', data))));
    }
    const rows = list(view.rows).map(row => ({ ...row, search: row.display_name + ' ' + (row.label ?? '') }));
    output.append(filtered('search', rows, matches => stack(...matches.map(row => {
        const parts = [muted([t(row.online ? 'online' : 'offline'), row.label || t('leader'),
            t('joined') + ' ' + date(row.joined_at), t('last_seen') + ' ' + date(row.last_seen),
            t('contribution') + ' ' + row.contribution].join(' · '))];
        const own = rows.find(item => item.character_id === current.characterId);
        const eligible = current.active && can('members') && row.character_id !== current.characterId && row.rank_id
            && (current.leader || own?.priority > row.priority);
        if (eligible) {
            const choices = list(view.ranks).filter(rank => current.leader || rank.priority < own.priority)
                .map(rank => [rank.id, rank.label]);
            if (choices.length) {
                parts.push(form([field('rank', { choices, value: row.rank_id })], 'assign_rank', data =>
                    act('assign_rank', { rank: Number(data.rank), target: row.character_id })));
            }
            parts.push(form([field('note', { maxlength: 400 })], 'note', data => act('note', { target: row.character_id, body: data.note })),
                form([field('warning', { maxlength: 400 })], 'warning', data => act('warning', { target: row.character_id, body: data.warning })),
                controls(button('remove', () => act('remove', { target: row.character_id }, true), 'ui-btn--danger')));
            if (current.leader) parts.push(button('transfer', () => act('transfer', { target: row.character_id, confirm: true }, true)));
        }
        return card(row.display_name, ...parts);
    }))));
    if (list(view.notes).length) output.append(card(t('notes'), table(['time', 'id', 'actor', 'type', 'description'],
        list(view.notes).map(row => [date(row.created_at), row.character_id, row.actor_id, t(row.kind), row.body]))));
    if (!current.leader) output.append(button('leave', () => act('leave', {}, true), 'ui-btn--danger'));
    return output;
}

function ranks(view) {
    const labels = Object.keys(view.permissions ?? {});
    function editor(row) {
        const assigned = list(view.assigned).filter(item => item.rank_id === row.id).map(item => item.permission);
        if (!can('ranks') || row.priority === 0) return card(row.label, muted(assigned.map(t).join(' · ') || t('empty')));
        const input = labels.filter(can).map(permission => {
            const check = UI.el('input', { type: 'checkbox' });
            check.checked = assigned.includes(permission);
            return { permission, check, element: UI.el('label', { class: 'checkbox' }, check, t(permission)) };
        });
        const editorBody = form([field('name', { value: row.label, maxlength: 32 }),
            field('priority', { value: row.priority, type: 'number', min: 1, max: 999 })], 'save', data =>
            act('set_rank', { id: row.id, label: data.name, priority: data.priority,
                permissions: input.filter(item => item.check.checked).map(item => item.permission) }));
        editorBody.insertBefore(grid(...input.map(item => item.element)), editorBody.lastElementChild);
        const output = card(row.label || t('new_rank'), editorBody);
        if (row.id) output.append(button('delete_rank', () => act('delete_rank', { id: row.id }, true), 'ui-btn--danger'));
        return output;
    }
    const rows = list(view.rows).map(editor);
    if (can('ranks')) rows.push(editor({}));
    return stack(...rows);
}

function finances(view) {
    const totals = view.totals ?? {};
    const choices = list(view.reserveAmounts).map(value => [value, money(value)]);
    const moves = choices.length ? grid(...[true, false].map(toReserve => form([
        field('reserve_amount', { choices }),
    ], toReserve ? 'reserve_add' : 'reserve_release',
    values => act('reserve_move', { amount: Number(values.reserve_amount), toReserve })))) : null;
    return stack(grid(...[['balance', view.balance], ['reserve', view.reserve], ['income', totals.income], ['expenses', totals.expenses]]
        .map(([key, value]) => card(t(key), text('strong', money(value || 0))))),
    moves, table(['id', 'time', 'actor', 'account', 'type', 'amount', 'description'], list(view.rows).map(row =>
        [row.id, date(row.created_at), row.actor_id, t(row.account), t(row.kind), money(row.amount), row.description])));
}

function skills(view) {
    return stack(text('p', t('points') + ' ' + view.points), grid(...list(view.entries).map(entry => {
        const item = card(label(entry), muted(t(entry.id + '_effect')),
            text('p', entry.current + ' / ' + entry.cap),
            muted(t('cost') + ' ' + entry.cost + ' · ' + t('level') + ' ' + entry.level));
        const requirement = list(view.entries).find(item => item.id === entry.requires);
        if (requirement) item.append(muted(label(requirement) + ' · ' + t('level') + ' ' + entry.requiresLevel));
        if (can('skills') && entry.current < entry.cap && view.points >= entry.cost && view.level >= entry.level
            && (!requirement || requirement.current >= entry.requiresLevel)) {
            item.append(button('unlock', () => act('skill', { id: entry.id }), 'ui-btn--confirm'));
        }
        return item;
    })));
}

function headquarters(view) {
    const choices = list(view.sites);
    const hq = view.hq;
    if (!hq) return grid(...choices.map(site => {
        const item = card(label(site), muted(t('mission_location') + ' ' + coords(site.coords)));
        if (can('headquarters')) item.append(button('claim', () => act('hq_claim', { id: site.id })));
        return item;
    }));
    const site = choices.find(entry => entry.id === hq.site);
    const actions = [];
    if (can('stash')) actions.push(button('stash', () => act('stash')));
    if (can('headquarters') && site && hq.level < site.maxLevel) actions.push(button('upgrade', () => act('hq_upgrade', {}, true)));
    return card(site ? label(site) : hq.site, text('p', t('level') + ' ' + hq.level),
        site ? muted(coords(site.coords)) : empty(), controls(...actions));
}

function businesses(view) {
    return grid(...list(view.sites).map(site => {
        const business = list(view.rows).find(row => row.business === site.id);
        const item = card(label(site), muted(t('upkeep') + ' ' + money(site.upkeep * (business?.level || 1))
            + ' · ' + t('cap') + ' ' + money(site.cap)),
        muted(business ? t('level') + ' ' + business.level : t('cost') + ' ' + money(site.price)),
        muted(coords(site.coords)));
        if (can('business')) {
            if (!business) item.append(button('buy', () => act('business_buy', { id: site.id }, true)));
            else if (business.level < site.maxLevel) item.append(button('upgrade', () => act('business_upgrade', { id: site.id }, true)));
            if (business) item.append(button(business.enabled ? 'pause' : 'resume', () =>
                act('business_toggle', { id: site.id, enabled: !business.enabled })));
        }
        if (business) item.append(muted(t('stock') + ' ' + business.stock + ' / ' + site.capacity * business.level));
        return item;
    }));
}

function garage(view) {
    if (!view.garage) return empty();
    const catalog = view.catalog ?? {};
    const output = stack(muted(t('mission_location') + ' ' + coords(view.garage.pos)),
        muted(t('level') + ' ' + view.level));
    const vehicles = list(view.vehicles);
    if (vehicles.length) output.append(grid(...vehicles.map(row => {
        const action = row.out ? 'fleet_in' : 'fleet_out';
        const item = card(catalog[row.model]?.label ?? row.model, muted('#' + row.id + ' · ' + t(row.out ? 'deployed' : 'parked')));
        if (can('garage')) item.append(button(action, () => act(action, { id: row.id })));
        return item;
    })));
    if (can('garage')) output.append(grid(...Object.entries(catalog).map(([model, entry]) =>
        card(entry.label, text('p', money(entry.price)), button('fleet_buy', () => act('fleet_buy', { model }, true))))));
    output.append(card(t('logs'), logTable(view.history)));
    return output;
}

const coords = pos => pos ? [pos.x, pos.y, pos.z].map(value => value.toFixed(1)).join(' / ') : '–';

function missions(view) {
    const templates = list(view.templates);
    const item = view.current;
    const output = stack();
    if (view.weekly) {
        const week = view.weekly;
        const objective = card(t('weekly'), text('p', week.count + ' / ' + week.target));
        if (week.claimed) objective.append(muted(t('completed')));
        else if (week.count >= week.target && can('missions')) objective.append(button('weekly_claim', () => act('weekly_claim')));
        output.append(objective);
    }
    if (item) {
        const template = templates.find(row => row.id === item.template);
        output.append(card(template ? label(template) : item.template,
            muted(t('mission_location') + ' ' + coords(template?.stops[item.current_step - 1])),
            text('p', item.current_step + ' / ' + (template?.stops.length ?? '–') + ' · ' + date(item.expires_at)),
            controls(button('mission_step', () => act('mission_step', { id: item.id, step: item.current_step }), 'ui-btn--confirm'),
                ...(can('missions') ? [button('mission_cancel', () => act('mission_cancel', {}, true), 'ui-btn--danger')] : []))));
    } else {
        output.append(grid(...templates.map(row => {
            const entry = card(label(row), muted(t('mission_location') + ' ' + coords(row.stops[0])),
                muted(t('mission_participants') + ' ' + row.participants + ' · ' + t('level') + ' ' + row.level),
                text('p', t('mission_reward') + ' ' + money(row.money) + ' · ' + row.xp + ' XP'));
            if (can('missions')) entry.append(button('mission_start', () => act('mission_start', { id: row.id })));
            return entry;
        })));
    }
    output.append(table(['time', 'type', 'action'], list(view.history).map(row => [date(row.started_at), row.template, t(row.state)])));
    return output;
}

function diplomacy(view) {
    const directory = list(view.gangs).filter(row => row.id !== current.gangId);
    const rows = directory.map(gang => {
        const relationship = list(view.rows).find(row => row.gang_a === gang.id || row.gang_b === gang.id);
        const status = relationship?.status || 'neutral';
        const offer = relationship?.expires_at > view.now ? relationship : null;
        const send = action => act('diplomacy', { action, id: gang.id }, action === 'war' || action === 'dissolve');
        const parts = [text('p', t(status))];
        if (offer) parts.push(muted(t(offer.offer_from === gang.id ? 'received' : 'sent')
            + ' · ' + t(offer.offer_type) + (offer.offer_district ? ' · ' + offer.offer_district : '') + ' · ' + date(offer.expires_at)));
        if (can('diplomacy')) {
            const options = status === 'allied' ? ['dissolve'] : status === 'at_war' ? []
                : ['friendly', 'rival', 'hostile', 'war'];
            if (!offer && status !== 'allied' && status !== 'at_war') options.push('alliance');
            if (!offer && ['at_war', 'hostile'].includes(status)) options.push('truce', 'peace');
            if (offer?.offer_from === gang.id) options.push('accept', 'reject');
            if (options.length) parts.push(controls(...options.map(key => button(key, () => send(key)))));
            const districts = list(view.districts);
            if (!offer && can('territory') && current.features.territories && districts.length && ['allied', 'friendly'].includes(status)) {
                parts.push(form([field('district', { choices: districts.map(row => [row.district, row.district]) })], 'offer_district',
                    values => act('diplomacy', { action: 'offer_district', id: gang.id, district: values.district })));
            }
        }
        return card(gang.name, ...parts);
    });
    return stack(rows.length ? grid(...rows) : empty(), card(t('logs'), logTable(view.history)));
}

function territories(view) {
    const canvas = UI.el('canvas', { class: 'map-canvas', 'aria-label': t('map') });
    const context = canvas.getContext('2d');
    const zones = list(view.zones);
    const ownership = new Map(list(view.rows).map(row => [row.district, row]));
    const gangs = new Map(list(view.gangs).map(row => [row.id, row]));
    const allies = new Set(list(view.relations).filter(row => row.status === 'allied')
        .map(row => row.gang_a === current.gangId ? row.gang_b : row.gang_a));
    const filter = field('territories', { value: mapState.filter, choices: ['all', 'own', 'ally', 'contested'].map(key => [key, t(key)]) });
    const detail = stack();
    const options = stack();
    let hitAreas = [];
    let drag;

    function visibleZones() {
        return zones.filter(zone => {
            const owner = ownership.get(zone.id)?.owner_id;
            if (mapState.filter === 'own') return owner === current.gangId;
            if (mapState.filter === 'ally') return allies.has(owner);
            if (mapState.filter === 'contested') return !!view.contests?.[zone.id];
            return true;
        });
    }

    function draw() {
        const width = canvas.clientWidth;
        const height = canvas.clientHeight;
        if (!width || !height) return;
        const ratio = window.devicePixelRatio || 1;
        canvas.width = width * ratio;
        canvas.height = height * ratio;
        context.scale(ratio, ratio);
        const colors = getComputedStyle($('tablet'));
        const palette = key => colors.getPropertyValue('--ui-' + key).trim();
        context.fillStyle = palette('bg');
        context.fillRect(0, 0, width, height);
        const points = zones.flatMap(zone => zone.polygon);
        if (!points.length) return;
        const xs = points.map(p => p[0]), ys = points.map(p => p[1]);
        const minX = Math.min(...xs), maxX = Math.max(...xs);
        const minY = Math.min(...ys), maxY = Math.max(...ys);
        const scale = Math.min(width / (maxX - minX + 500), height / (maxY - minY + 650)) * mapState.zoom;
        const project = ([x, y]) => [width / 2 + mapState.x + (x - (maxX + minX) / 2) * scale,
            height / 2 + mapState.y - (y - (maxY + minY) / 2) * scale];
        context.strokeStyle = palette('line');
        context.beginPath();
        for (let x = (mapState.x % 40) - 40; x < width; x += 40) { context.moveTo(x, 0); context.lineTo(x, height); }
        for (let y = (mapState.y % 40) - 40; y < height; y += 40) { context.moveTo(0, y); context.lineTo(width, y); }
        context.stroke();
        hitAreas = [];
        for (const zone of visibleZones()) {
            const outline = new Path2D();
            const poly = zone.polygon.map(project);
            poly.forEach(([x, y], i) => i ? outline.lineTo(x, y) : outline.moveTo(x, y));
            outline.closePath();
            const cx = poly.reduce((sum, p) => sum + p[0], 0) / poly.length;
            const cy = poly.reduce((sum, p) => sum + p[1], 0) / poly.length;
            const owner = gangs.get(ownership.get(zone.id)?.owner_id);
            const ownerColor = owner?.id === current.gangId ? palette('blue') : allies.has(owner?.id) ? palette('green') : owner?.color;
            const color = /^#[0-9a-f]{6}$/i.test(ownerColor || '') ? ownerColor : palette('muted');
            context.fillStyle = color + '55';
            context.fill(outline);
            context.strokeStyle = view.contests?.[zone.id] ? palette('red') : color;
            context.lineWidth = mapState.selected === zone.id ? 3 : 1.5;
            context.stroke(outline);
            context.beginPath();
            context.arc(cx, cy, 5, 0, Math.PI * 2);
            context.fillStyle = context.strokeStyle;
            context.fill();
            context.font = '12px sans-serif';
            context.fillStyle = palette('text');
            context.fillText(label(zone), cx + 9, cy + 4);
            hitAreas.push({ zone, outline, cx, cy });
        }
    }

    function select(zone) {
        mapState.selected = zone?.id;
        if (!zone) { detail.replaceChildren(empty()); draw(); return; }
        const row = ownership.get(zone.id);
        const owner = gangs.get(row?.owner_id);
        const contest = view.contests?.[zone.id];
        const elements = [muted(t(zone.category)), text('p', t('owner') + ' · ' + (owner?.name ?? t('unclaimed'))),
            text('p', t('influence') + ' · ' + (row?.influence ?? 0) + '%')];
        if (contest) elements.push(text('p', t('contested') + ' · ' + contest.progress + ' / ' + zone.ticks));
        if (can('territory') && !contest && owner?.id !== current.gangId) {
            elements.push(button('territory_start', () => act('territory_start', { id: zone.id })));
        }
        detail.replaceChildren(card(label(zone), ...elements));
        draw();
    }

    function update() {
        const visible = visibleZones();
        options.replaceChildren(controls(...visible.map(zone => {
            const item = button(zone.id, () => select(zone));
            item.textContent = label(zone);
            return item;
        })));
        select(visible.find(zone => zone.id === mapState.selected) || visible[0]);
    }
    filter.input.onchange = () => { mapState.filter = filter.input.value; update(); };
    function zoom(delta) { mapState.zoom = Math.max(.55, Math.min(20, mapState.zoom * delta)); draw(); }
    canvas.addEventListener('wheel', event => { event.preventDefault(); zoom(event.deltaY > 0 ? .85 : 1.18); }, { passive: false });
    canvas.onpointerdown = event => {
        drag = { x: event.clientX, y: event.clientY, dx: 0, dy: 0 };
        canvas.setPointerCapture(event.pointerId);
    };
    canvas.onpointermove = event => {
        if (!drag) return;
        const dx = event.clientX - drag.x, dy = event.clientY - drag.y;
        mapState.x += dx - drag.dx; mapState.y += dy - drag.dy;
        drag.dx = dx; drag.dy = dy;
        draw();
    };
    canvas.onpointerup = event => {
        if (drag && Math.hypot(drag.dx, drag.dy) < 5) {
            const rect = canvas.getBoundingClientRect();
            const x = event.clientX - rect.left, y = event.clientY - rect.top;
            const ratio = window.devicePixelRatio || 1;
            const hit = hitAreas.find(area => Math.hypot(x - area.cx, y - area.cy) < 14
                || context.isPointInPath(area.outline, x * ratio, y * ratio));
            if (hit) select(hit.zone);
        }
        drag = undefined;
    };
    canvas.onpointercancel = () => { drag = undefined; };
    const zoomIn = button('+', () => zoom(1.25));
    const zoomOut = button('−', () => zoom(.8));
    const reset = button('reset', () => { mapState.x = 0; mapState.y = 0; mapState.zoom = 1; draw(); });
    requestAnimationFrame(update);
    mapTimer = setTimeout(() => { if (!drag && !confirmation && current.page === 'territories') load('territories', true); }, 20000);
    return stack(card(t('map'), controls(filter.element, zoomOut, zoomIn, reset), canvas), options, detail);
}

function leaderboard(view) {
    const keys = ['xp', 'reputation', 'influence', 'economy', 'completed', 'seasonal'];
    const metric = field('leaderboard', { choices: keys.map(key => [key, t(key)]) });
    const output = stack();
    function update() {
        const key = metric.input.value;
        const rows = [...list(view.rows)].sort((a, b) => Number(b[key]) - Number(a[key]) || a.id - b.id);
        output.replaceChildren(table(['id', 'name', key], rows.map((row, i) => [i + 1, row.name, row[key]])));
    }
    metric.input.addEventListener('change', update);
    update();
    return stack(metric.element, output);
}

function admin(view) {
    const gangs = list(view.gangs);
    const contests = Object.keys(view.contests ?? {});
    const conflict = current.features.territories && contests.length ? card(t('admin_conflict'), form([
        field('id', { choices: contests.map(key => [key, key]) }), field('reason', { maxlength: 250 }),
    ], 'admin_conflict', data => act('admin_conflict', data, true))) : null;
    const businessRows = list(view.businesses);
    const business = current.features.businesses && businessRows.length ? card(t('admin_business_reset'), form([
        field('id', { choices: businessRows.map(row => [row.business, row.business]) }), field('reason', { maxlength: 250 }),
    ], 'admin_business_reset', data => act('admin_business_reset', data, true))) : null;
    const territory = current.features.territories ? card(t('admin_territory'), form([
        field('id', { choices: list(view.territories).map(zone => [zone.id, label(zone)]) }),
        field('owner', { choices: [[0, t('unclaimed')], ...gangs.filter(row => row.status === 'active').map(row => [row.id, row.name])] }),
        field('reason', { maxlength: 250 }),
    ], 'admin_territory', data => act('admin_territory', { ...data, owner: Number(data.owner) }, true))) : null;
    const found = card(t('admin_found'), profileForm({}, 'admin_found',
        [field('source', { type: 'number', min: 1, max: 65535 }), field('reason', { maxlength: 250 })]));
    return stack(found, territory, business, conflict,
    filtered('search', gangs.map(row => ({ ...row, search: row.name + ' ' + row.tag })), matches => stack(...matches.map(row => {
        const forms = [text('p', t(row.status) + ' · ' + t('balance') + ' ' + money(row.balance)
            + ' · ' + t('members') + ' ' + row.members + ' · ' + t('missions') + ' ' + row.missions)];
        if (row.status === 'pending') forms.push(form([field('reason', { maxlength: 300 })], 'approve', data =>
            act('admin_approve', { id: row.id, reason: data.reason })));
        if (row.status !== 'archived') {
            forms.push(profileForm(row, 'admin_profile', [field('reason', { maxlength: 250 })], { id: row.id }));
            forms.push(form([field('source', { type: 'number', min: 1, max: 65535 }), field('reason', { maxlength: 250 })], 'invite', data =>
                act('admin_member', { id: row.id, target: data.source, mode: 'add', reason: data.reason })));
            const targets = list(view.members).filter(item => item.gang_id === row.id && item.character_id !== row.leader_id)
                .map(item => [item.character_id, item.display_name]);
            const roles = list(view.ranks).filter(item => item.gang_id === row.id).map(item => [item.id, item.label]);
            if (targets.length) forms.push(form([field('members', { choices: targets }), field('reason', { maxlength: 250 })],
                'remove', data => act('admin_member', { id: row.id, target: Number(data.members), mode: 'remove', reason: data.reason }, true)));
            if (targets.length && roles.length) forms.push(form([
                field('members', { choices: targets }), field('rank', { choices: roles }), field('reason', { maxlength: 250 }),
            ], 'assign_rank', data => act('admin_member', { id: row.id, target: Number(data.members),
                mode: 'rank', rank: Number(data.rank), reason: data.reason })));
            if (current.features.missions && row.missions > 0) forms.push(form([field('reason', { maxlength: 250 })],
                'admin_mission_cancel', data => act('admin_mission_cancel', { id: row.id, reason: data.reason }, true)));
            forms.push(form([field('xp', { type: 'number', min: 0, max: 1000000000, value: row.xp }),
                field('reason', { maxlength: 300 })], 'admin_progress', data => act('admin_progress', { ...data, id: row.id })),
            form([field('reason', { maxlength: 300 })], 'archive', data => act('admin_archive', { id: row.id, reason: data.reason }, true)));
        }
        return card(row.name + ' [' + row.tag + ']', ...forms);
    }))), card(t('logs'), filtered('search', list(view.logs).map(row => ({ ...row,
        search: [row.gang_id, row.actor_id, row.action, row.details].join(' ') })), logTable)));
}

const pages = { overview, members, ranks, territories, businesses, finances, missions, diplomacy, headquarters, garage, skills,
    leaderboard, logs: view => logTable(view.rows), settings: view => current.permissions.profile ? profileForm(view.gang, 'profile') : empty(),
    admin };

function render(data) {
    current = data;
    if (data.page === 'overview') profile = data.view.gang;
    const accent = /^#[0-9a-f]{6}$/i.test(profile?.color || '') ? profile.color : '';
    $('tablet').style.setProperty('--gang-accent', accent);
    $('mark').textContent = logos[profile?.logo] ?? logos.diamond;
    $('brand').textContent = profile?.name ?? 'Gang-Tablet';
    $('tag').textContent = profile ? '[' + profile.tag + ']' : '';
    $('heading').textContent = t(data.page);
    $('refresh').textContent = t('refresh');
    $('close').textContent = t('close');
    const visible = ['overview'];
    if (data.gangId) visible.push('members');
    if (data.active) {
        visible.push('ranks');
        if (data.features.territories) visible.push('territories');
        if (data.features.businesses) visible.push('businesses');
        if (can('finances')) visible.push('finances');
        for (const key of ['missions', 'diplomacy', 'headquarters', 'garage']) {
            if (data.features[key] && (key !== 'garage' || data.features.headquarters)) visible.push(key);
        }
        visible.push('skills');
    }
    visible.push('leaderboard');
    if (data.active && can('logs')) visible.push('logs');
    if (data.active && can('profile')) visible.push('settings');
    if (data.admin) visible.push('admin');
    $('nav').replaceChildren(...visible.map(key => {
        const item = UI.el('button', { type: 'button' }, t(key));
        if (data.page === key) item.setAttribute('aria-current', 'page');
        item.onclick = () => load(key);
        return item;
    }));
    $('view').replaceChildren(pages[data.page](data.view));
}

function close() { UI.post('close').catch(() => undefined); }
$('close').onclick = close;
$('refresh').onclick = () => current && load(current.page);
document.addEventListener('keydown', event => {
    if (event.key === 'Escape' && !confirmation && !$('tablet').hidden) close();
});
UI.on('open', ({ locale, payload }) => {
    lang = locale === 'en' ? 1 : 0;
    document.documentElement.lang = lang ? 'en' : 'de';
    locked = false;
    $('tablet').hidden = false;
    notify('');
    render(payload);
});
UI.on('close', () => {
    if (confirmation) confirmation();
    generation++;
    locked = false;
    clearTimeout(mapTimer);
    $('tablet').hidden = true;
    $('view').replaceChildren();
});
