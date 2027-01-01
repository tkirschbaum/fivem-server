'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

class Element {
    constructor(tag, attrs, children) {
        this.tag = tag;
        this.attrs = attrs;
        this.children = children.flat().filter(child => child != null && child !== false);
        this.style = { setProperty() {} };
        this.dataset = {};
        this.hidden = false;
        this.value = attrs.value ?? '';
    }

    get textContent() {
        return this.children.map(child => child instanceof Element ? child.textContent : String(child)).join('');
    }

    set textContent(value) { this.children = [String(value)]; }
    get childElementCount() { return this.children.filter(child => child instanceof Element).length; }
    get lastElementChild() { return this.children.at(-1); }
    append(...children) { this.children.push(...children); }
    replaceChildren(...children) { this.children = children; }
    insertBefore(child, reference) { this.children.splice(this.children.indexOf(reference), 0, child); }
    setAttribute(key, value) { this.attrs[key] = value; }
    addEventListener(key, handle) { this['on' + key] = handle; }
    getContext() { return {}; }
}

const handlers = {};
const elements = Object.fromEntries(['tablet', 'nav', 'view', 'heading', 'status', 'refresh', 'close', 'brand', 'tag', 'mark']
    .map(id => [id, new Element('div', {}, [])]));
const create = (tag, attrs, ...children) => new Element(tag, attrs, children);
const sandbox = vm.createContext({
    Node: Element,
    document: { documentElement: {}, getElementById: id => elements[id], addEventListener() {} },
    UI: { el: create, on: (name, handler) => { handlers[name] = handler; } },
    clearTimeout() {}, setTimeout() {}, requestAnimationFrame() {},
});

for (const file of ['locales.js', 'app.js']) {
    vm.runInContext(fs.readFileSync(path.join(__dirname, '../web', file), 'utf8'), sandbox, { filename: file });
}

const example = { id: 1, name: '<img src=x>', tag: 'TST', status: 'active', level: 2, xp: 100, currentXp: 100, nextXp: 260 };
const active = {
    page: 'overview',
    view: { gang: example },
    gangId: 1,
    characterId: 1,
    active: true,
    leader: true,
    admin: true,
    permissions: Object.fromEntries(['invite', 'members', 'ranks', 'stash', 'territory', 'diplomacy', 'missions',
        'headquarters', 'skills', 'finances', 'business', 'logs', 'profile', 'garage'].map(key => [key, true])),
    features: Object.fromEntries(['territories', 'businesses', 'diplomacy', 'headquarters', 'garage', 'missions'].map(key => [key, true])),
};

handlers.open({ locale: 'de', payload: active });
assert.equal(elements.heading.textContent, 'Übersicht');
assert.equal(elements.brand.textContent, '<img src=x>');
assert.equal(elements.nav.children.length, 15);

const views = {
    members: { rows: [{ character_id: 1, display_name: '<script>', online: true }, { character_id: 2, rank_id: 5, display_name: 'Member' }],
        ranks: [{ id: 5, label: 'Recruit', priority: 0 }] },
    ranks: { rows: [{ id: 5, label: 'Recruit', priority: 0 }, { id: 6, label: 'Manager', priority: 20 }], permissions: active.permissions },
    territories: { zones: [{ id: 'docks', label: 'Docks', polygon: [[0, 0], [1, 0], [1, 1]] }] },
    businesses: { sites: [{ id: 'depot', label: 'Depot', price: 120, upkeep: 10, cap: 60 }] },
    finances: { balance: 150, totals: { income: 200, expenses: 50 } },
    missions: { templates: [{ id: 'delivery', label: 'Route', participants: 1, level: 1, money: 80, xp: 25, stops: [{ x: 1, y: 1, z: 1 }] }],
        weekly: { count: 3, target: 3 } },
    diplomacy: { gangs: [{ id: 2, name: 'Other' }], now: 1000 },
    headquarters: { hq: { site: 'dock', level: 1 }, sites: [{ id: 'dock', label: 'Docks', maxLevel: 3 }] },
    garage: { garage: { pos: { x: 1, y: 1, z: 1 } }, level: 3, vehicles: [{ id: 1, model: 'speedo' }],
        catalog: { speedo: { label: 'Speedo', price: 250 } } },
    skills: { level: 2, points: 2, entries: [{ id: 'economy', label: 'Wirtschaft', cost: 1, level: 2, current: 0, cap: 3 }] },
    leaderboard: { rows: [example] },
    logs: { rows: [{ actor_id: 1, action: 'founded', details: 'active', created_at: 1700000000 }] },
    settings: { gang: example },
    admin: { gangs: [{ ...example, balance: 100, members: 2, missions: 1, leader_id: 1 }],
        members: [{ gang_id: 1, character_id: 2, display_name: 'Member' }],
        ranks: [{ gang_id: 1, id: 5, label: 'Recruit' }], territories: [{ id: 'docks', label: 'Docks' }],
        contests: { docks: {} }, businesses: [{ business: 'depot' }] },
};

for (const [page, view] of Object.entries(views)) {
    sandbox.payload = { ...active, page, view };
    vm.runInContext('render(payload)', sandbox);
    assert.ok(elements.view.childElementCount > 0, page);
}

handlers.open({ locale: 'en', payload: { ...active, active: false, admin: false, gangId: null, view: { canFound: true } } });
assert.equal(elements.heading.textContent, 'Overview');
assert.equal(elements.nav.children.length, 2);
assert.match(elements.view.textContent, /Apply to found a gang/);
handlers.close();
assert.equal(elements.tablet.hidden, true);
console.log('Tablet DOM stubs: 15 views rendered, navigation and language checked');
