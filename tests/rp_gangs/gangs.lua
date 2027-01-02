-- Fraktionen gegen echte MariaDB
dofile 'boot.lua' FX.quiet = not os.getenv 'LAUT'
FX.con:execute("SET NAMES utf8mb4") FX.con:execute('SET FOREIGN_KEY_CHECKS=0')
for _, t in ipairs { 'faction_wash','faction_spots','faction_batches','faction_labs','faction_attacks','faction_areas','faction_log','faction_chat','faction_aliases','faction_lockers','faction_places','faction_members','faction_ranks','factions','inventories','money_log','characters','users','core_migrations' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end
FX.con:execute('SET FOREIGN_KEY_CHECKS=1')
local admins = { [1] = true }
local clock = os.time({ year = 2027, month = 3, day = 1, hour = 12 }) -- eigene Uhr
local function now() return clock + FX.now // 1000 end
FX.over = { GetVehicleType = function() return 'automobile' end, os = setmetatable({ time = function(t) return t and os.time(t) or now() end, date = function(f, t) return os.date(f, t or now()) end }, { __index = os }), IsPlayerAceAllowed = function(s) return admins[tonumber(s)] == true end }
boot()
local FILES = { 'rp_core/import.lua', 'rp_gangs/shared/config.lua', 'rp_gangs/shared/areas.lua', 'rp_gangs/shared/labs.lua', 'rp_gangs/shared/drugs.lua' }
for _, n in ipairs { 'base','factions','places','lockers','areas','war','labs','drugs','field','trade','window','members','chat','admin','main' } do FILES[#FILES+1] = 'rp_gangs/server/' .. n .. '.lua' end
local G = FX.resource('rp_gangs', FILES) FX.run(3000)
local pass = 0
local function ok(c, m, e) if c then pass = pass + 1 else print('FEHLT: ' .. tostring(m), e, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function A(src, n, ...) return ask(src, 'rp_gangs:' .. n, ...) end
local function bad(want, m, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function at(s, x, y) FX.players[s].coords = { x = x, y = y or 0, z = 30 } end
local function last(name, src) for i = #FX.clientLog, 1, -1 do local e = FX.clientLog[i] if e.name == name and e.src == src then return e.args[1] end end end
local function sql(q) local c = FX.con:execute(q) return c:fetch({}, 'a') end
local function DESK(s, ...) local was = FX.players[s].coords at(s, 200) local r = table.pack(A(s, ...)) FX.players[s].coords = was return table.unpack(r, 1, r.n) end -- kurz an den Cheftisch
local id = {} for s = 1, 5 do join(s) id[s] = play(s) end
-- Verwaltung
bad('no_right', 'Fremder verwaltet', A(2, 'admin:list'))
bad('no_faction', 'kein Cheftisch', A(2, 'desk')) eq(#A(1, 'admin:list').factions, 0, 'Verwaltung leer')
bad('faction_name', 'kurz', A(1, 'admin:save', { name = ' a ', color = 'red' })) bad('faction_color', 'Farbe', A(1, 'admin:save', { name = 'Ballas', color = 'x' })) bad('invalid_data', 'nichts', A(1, 'admin:save'))
local f = ok(A(1, 'admin:save', { name = 'Ballas', color = 'purple' })) bad('name_taken', 'doppelt', A(1, 'admin:save', { name = 'ballas', color = 'red' }))
local f2 = ok(A(1, 'admin:save', { name = 'Vägos', color = 'yellow' })) ok(A(1, 'admin:save', { id = f2.id, name = 'Vagos', color = 'yellow' })) bad('faction_gone', 'weg', A(1, 'admin:save', { id = 99, name = 'Xyzzy', color = 'red' }))
for i, k in ipairs { 'stash', 'desk', 'lockers', 'control' } do at(1, i * 100) ok(A(1, 'admin:place', f.id, k), k) end bad('invalid_data', 'Ort', A(1, 'admin:place', f.id, 'pool'))
bad('player_gone', 'ID', A(1, 'admin:boss', f.id, 77)) eq(ok(A(1, 'admin:boss', f.id, 2)).boss, 'Max Muster', 'Chef') bad('has_faction', 'zweite', A(1, 'admin:boss', f2.id, 2))
local t = ok(DESK(2, 'desk')) eq(t.me.boss, true, 'boss') eq(#t.ranks, 5, 'Ränge') eq(t.cash, 0, 'leer') bad('not_at_desk', 'nicht am Tisch', A(2, 'desk')) bad('not_at_control', 'nicht im Zentrum', A(2, 'control')) bad('not_at_desk', 'Buch nur am Tisch', A(2, 'log', 'book'))
eq(last('rp_gangs:client:state', 2).faction.name, 'Ballas', 'Zustand') eq(#last('rp_gangs:client:state', 5).lockers, 1, 'Spinde bekannt') ok(not last('rp_gangs:client:state', 5).faction, 'Fremder ohne')
-- Aufnehmen
at(2, 0) at(3, 50) bad('nobody_near', 'weit', A(2, 'invite', 3)) at(3, 1) bad('nobody_near', 'sich', A(2, 'invite', 2)) bad('no_faction', 'fremd', A(4, 'invite', 3))
ok(A(2, 'invite', 3)) eq(last('rp_gangs:client:offer', 3).rank, 'Anwärter', 'Angebot') ok(A(3, 'answer', false)) bad('offer_expired', 'weg', A(3, 'answer', true))
ok(A(2, 'invite', 3)) FX.run(61000) bad('offer_expired', 'alt', A(3, 'answer', true)) ok(A(2, 'invite', 3)) ok(A(3, 'answer', true)) bad('has_faction', 'schon', A(2, 'invite', 3))
bad('no_right', 'Anwärter lädt ein', A(3, 'invite', 4)) at(4, 1) ok(A(2, 'invite', 4)) ok(A(4, 'answer', true))
-- Handy-App
bad('no_phone', 'ohne Handy', A(2, 'app')) local rang, phones = {}, { [2] = '111111', [3] = '222222', [4] = '333333', [5] = '444444' } FX.exportsOf.rp_phone = { GetNumber = function(s) return phones[s] or false end, Notify = function(s, d) rang[#rang + 1] = { s, d } return true end }
bad('no_faction', 'Fremder', A(5, 'app')) local a = ok(A(2, 'app')) eq(#a.online, 3, 'drei da') eq(a.online[1].rank, 'Chef', 'Chef oben') ok(a.alias:match '^%S+ %d%d$', 'Deckname') eq(A(2, 'app').alias, a.alias, 'bleibt') eq(#a.messages, 0, 'leer')
bad('message_empty', 'leer', A(3, 'chat:send', '  ')) bad('message_empty', 'lang', A(3, 'chat:send', ('x'):rep(301))) bad('message_empty', 'kein Text', A(3, 'chat:send', {})) local m1 = ok(A(3, 'chat:send', 'Treffen um 8 <b>')) eq(m1.mine, true, 'meine') bad('busy', 'zu schnell', A(3, 'chat:send', 'nochmal'))
local got = last('rp_gangs:client:chat', 2) eq(got.text, 'Treffen um 8 <b>', 'kommt an') ok(got.mine == nil and got.character_id == nil and got.alias == m1.alias, 'kein Absender') ok(not last('rp_gangs:client:chat', 5), 'Fremder bekommt nichts') eq(#rang, 1, 'nur wer die App nicht offen hat') eq(rang[1][1], 4, 'vier') eq(rang[1][2].text, 'Neue Nachricht', 'ohne Inhalt')
bad('alias_taken', 'vergeben', A(2, 'chat:name', m1.alias:upper())) bad('alias_length', 'kurz', A(2, 'chat:name', 'x')) eq(A(2, 'chat:name', ' Der  Boss '), 'Der Boss', 'neuer Name') ok(A(2, 'chat:send', 'ja')) a = A(3, 'app') eq(#a.messages, 2, 'zwei') eq(a.messages[1].mine, true, 'eigene') eq(a.messages[2].mine, false, 'fremde') eq(a.messages[2].alias, 'Der Boss', 'Name') ok(a.messages[2].character_id == nil, 'kein Absender') eq(sql('SELECT character_id n FROM faction_chat ORDER BY id DESC').n + 0, id[2], 'Server kennt ihn') bad('no_faction', 'Fremder schreibt', A(5, 'chat:send', 'hi'))
at(2, 400) eq(ok(A(2, 'control')).faction.name, 'Ballas', 'Kontrollzentrum') at(2, 0)
-- Ränge nur am Cheftisch
t = DESK(2, 'desk') local R = {} for _, r in ipairs(t.ranks) do R[r.label] = r.id end
bad('not_at_desk', 'Tisch', A(2, 'member:rank', id[3], R['Mitglied'])) at(2, 200) ok(A(2, 'member:rank', id[3], R['Rechte Hand'])) bad('no_right', 'Anwärter', A(4, 'member:rank', id[3], R['Anwärter']))
at(3, 200) bad('rank_too_high', 'gleich hoch', A(3, 'member:rank', id[4], R['Rechte Hand'])) bad('rank_too_high', 'Chef', A(3, 'member:rank', id[2], R['Anwärter'])) bad('rank_too_high', 'Chefrang', A(3, 'member:rank', id[4], R['Chef'])) bad('rank_too_high', 'Chef raus', A(3, 'member:remove', id[2])) bad('no_right', 'Ränge', A(3, 'rank:save', { label = 'Hallo' }))
ok(A(3, 'member:rank', id[4], R['Mitglied'])) eq(DESK(4, 'desk').me.rights.stash, true, 'Recht') ok(DESK(4, 'desk').cash == nil, 'kein Geldstand')
-- Lager
local S = 'fraktion:' .. f.id .. ':lager'
at(4, 0) bad('too_far', 'Lager weit', A(4, 'stash')) at(4, 100) at(5, 100) bad('no_faction', 'fremd', A(5, 'stash')) ok(A(4, 'stash')) eq(ex('GetOpenStash', 4), S, 'offen')
ok(ex('AddItem', 4, 'cash', 500)) ok(ex('AddItem', 4, 'bandage', 3)) local v = view(4) eq(v.other.label, 'Lager: Ballas', 'Name')
local function item(v, zone, name) return ok(find(v, zone, name), zone .. ' ' .. name) end
local function where(v, name) for _, z in ipairs { 'pockets', 'bag' } do local i = find(v, z, name) if i then return P(z, i) end end end
ok(act(4, 'store', { from = where(v, 'cash') })) ok(act(4, 'store', { from = where(v, 'bandage'), count = 2 })) v = view(4)
bad('not_allowed', 'Geld nehmen', act(4, 'take', { from = P('other', item(v, 'other', 'cash')) })) local cash = item(v, 'other', 'cash')
bad('not_allowed', 'Geld ziehen', act(4, 'move', { from = P('other', cash), to = { zone = 'pockets', slot = 5 } })) bad('not_allowed', 'Geld tauschen', act(4, 'move', { from = where(v, 'bandage'), to = { zone = 'other', slot = cash.slot } }))
bad('not_allowed', 'teilen', act(4, 'split', { from = P('other', cash), count = 5 })) ok(act(4, 'take', { from = P('other', item(v, 'other', 'bandage')), count = 1 })) FX.run(200)
eq(sql("SELECT COUNT(*) n FROM faction_log WHERE kind='stash'").n + 0, 3, 'drei Einträge') eq(ex('GetStashContents', S).cash, 500, 'Inhalt') eq(DESK(2, 'desk').cash, 500, 'Geldstand')
bad('no_right', 'Buch', DESK(4, 'log', 'book')) bad('no_right', 'Geld', DESK(4, 'log', 'money'))
-- Geld in einer Tasche, die im Lager liegt
ok(A(4, 'stash'))
at(3, 100) ok(A(3, 'stash')) v = view(3) ok(act(3, 'take', { from = P('other', item(v, 'other', 'cash')), count = 200 }), 'Rechte Hand nimmt Geld') FX.run(200)
local m = ok(DESK(3, 'log', 'money')) eq(m.cash, 300, 'Rest') eq(#m.rows, 2, 'zwei Buchungen') eq(m.rows[1].amount, -200, 'heraus') eq(m.rows[1].money, true, 'Geld')
v = view(3) ok(act(3, 'move', { from = { zone = 'equip', slot = 'bag', id = find(v, 'equip', 'backpack').id }, to = { zone = 'other', slot = 20 } }), 'Rucksack ins Lager') v = view(3)
ok(v.inner, 'Tasche offen') ok(act(3, 'move', { from = where(v, 'cash') or P('inner', item(v, 'inner', 'cash')), to = { zone = 'inner', slot = 15, bag = v.inner.id } }), 'Geld in die Tasche') eq(ex('GetStashContents', S).cash, 500, 'mit Tasche')
v = view(4) local pack = item(v, 'other', 'backpack') bad('not_allowed', 'Tasche mit Geld', act(4, 'take', { from = P('other', pack) })) bad('not_allowed', 'alles umpacken', act(4, 'repack', { take = true, bag = v.inner.id })) bad('not_allowed', 'aus der Tasche', act(4, 'take', { from = { zone = 'inner', slot = 15, bag = v.inner.id } }))
FX.run(200) local b = ok(DESK(2, 'log', 'book')) ok(#b.rows >= 5, 'Buch') eq(#DESK(2, 'log', 'book', 'verban').rows, 2, 'Suche Item') eq(#DESK(2, 'log', 'book', 'max').rows, #b.rows, 'Suche Name') eq(#DESK(2, 'log', 'book', "x' OR 1=1 -- ").rows, 0, 'Suche nichts') eq(#DESK(2, 'log', 'book', '%').rows, 0, 'Platzhalter')
-- Recht weg: Lager geht zu
ok(A(4, 'stash')) at(2, 200) ok(A(2, 'rank:save', { id = R['Mitglied'], label = 'Soldat', rights = { cash = true, quatsch = true } })) eq(ex('GetOpenStash', 4), false, 'zu') bad('no_right', 'Recht weg', A(4, 'stash')) ok(A(2, 'rank:save', { id = R['Mitglied'], label = 'Soldat', rights = { stash = true } }))
bad('rank_label', 'Name', A(2, 'rank:save', { label = 'x' })) ok(A(2, 'rank:save', { label = 'Neuling', rights = {} })) t = DESK(2, 'desk') eq(t.ranks[1].label, 'Neuling', 'unten') eq(t.ranks[6].boss, true, 'Chef oben') ok(A(2, 'rank:up', t.ranks[1].id)) eq(DESK(2, 'desk').ranks[2].label, 'Neuling', 'höher') bad('rank_too_high', 'unter Chef', A(2, 'rank:up', R['Rechte Hand']))
bad('rank_used', 'benutzt', A(2, 'rank:delete', R['Mitglied'])) ok(A(2, 'rank:delete', t.ranks[1].id)) bad('rank_gone', 'Chefrang', A(2, 'rank:delete', R['Chef'])) bad('message_long', 'lang', A(2, 'settings', { message = ('x'):rep(201), color = 'red' })) ok(A(2, 'settings', { message = ' Heute 20 Uhr ', color = 'red' })) eq(DESK(4, 'desk').faction.message, 'Heute 20 Uhr', 'Nachricht')
-- Spinde
at(3, 300) at(4, 300) at(5, 300) at(2, 0) bad('too_far', 'Spind weit', A(2, 'lockers', f.id)) ok(A(3, 'locker:open', f.id)) eq(ex('GetOpenStash', 3), ('fraktion:%d:spind:%d'):format(f.id, id[3]), 'eigener') ok(ex('AddItem', 3, 'water', 2)) v = view(3) ok(act(3, 'store', { from = where(v, 'water') }))
local before = sql('SELECT COUNT(*) n FROM faction_log').n
local l = ok(A(5, 'lockers', f.id)) eq(l.own, false, 'Fremder') eq(#l.others, 1, 'einer') bad('locked', 'zu', A(5, 'locker:open', f.id, 1)) bad('locked', 'keiner', A(5, 'locker:open', f.id)) bad('no_lockpick', 'ohne', A(5, 'locker:pick', f.id, 1))
ok(ex('AddItem', 5, 'lockpick', 5)) bad('invalid_data', 'ohne Start', A(5, 'locker:picked', true)) ok(A(5, 'locker:pick', f.id, 1)) local r, e = A(5, 'locker:picked', true) ok(not r and (e == 'slipped' or e == 'pick_broke'), 'zu schnell')
ok(A(5, 'locker:pick', f.id, 1)) FX.run(5000) at(5, 0) bad('too_far', 'weggelaufen', A(5, 'locker:picked', true)) at(5, 300)
local broke = 0 for _ = 1, 12 do if ex('GetItemCount', 5, 'lockpick') == 0 then ex('AddItem', 5, 'lockpick', 1) end ok(A(5, 'locker:pick', f.id, 1)) FX.run(4000) local _, why = A(5, 'locker:picked', false) if why == 'pick_broke' then broke = broke + 1 end end ok(broke > 0 and broke < 12, 'bricht manchmal')
if ex('GetItemCount', 5, 'lockpick') == 0 then ex('AddItem', 5, 'lockpick', 1) end ok(A(5, 'locker:pick', f.id, 1)) FX.run(4000) eq(A(5, 'locker:picked', true), 1, 'offen') ok(A(5, 'locker:open', f.id, 1)) v = view(5) ok(act(5, 'take', { from = P('other', item(v, 'other', 'water')) })) FX.run(200)
eq(sql('SELECT COUNT(*) n FROM faction_log').n, before, 'kein Eintrag') eq(A(3, 'lockers', f.id).own.broken, true, 'sieht das Schloss') bad('already_open', 'nochmal', A(5, 'locker:pick', f.id, 1)) bad('not_broken', 'fremde Reparatur', A(4, 'locker:repair', f.id))
local have = core('GetMoney', 3, 'cash') ok(A(5, 'locker:open', f.id, 1)) ok(A(3, 'locker:repair', f.id)) eq(core('GetMoney', 3, 'cash'), have - 150, 'bezahlt') eq(ex('GetOpenStash', 5), false, 'Dieb raus') bad('locked', 'wieder zu', A(5, 'locker:open', f.id, 1))
-- Tot und gefesselt
FX.players[4].health = 0 bad('not_now', 'tot', A(4, 'desk')) FX.players[4].health = 200 ex('SetRestrained', 4, true) bad('not_now', 'gefesselt', A(4, 'lockers', f.id)) ex('SetRestrained', 4, false)
-- Übergabe, Austritt, Rauswurf, Neustart
at(2, 200) bad('boss_stays', 'Chef bleibt', A(2, 'leave')) ok(A(2, 'member:rank', id[3], R['Chef'])) eq(DESK(2, 'desk').me.label, 'Rechte Hand', 'alter Chef') eq(DESK(3, 'desk').me.boss, true, 'neuer Chef') at(3, 200) ok(A(3, 'member:remove', id[2])) bad('no_faction', 'draußen', DESK(2, 'desk')) ok(A(4, 'leave'))
at(4, 300) ok(A(4, 'lockers', f.id)) leave(3) G = FX.resource('rp_gangs', FILES) FX.run(3000) -- neu geladen (alte Anfragen antworten zuerst, deshalb nur den Stand prüfen)
local n = sql("SELECT COUNT(*) n FROM faction_members").n + 0 eq(n, 1, 'einer übrig') local g = G.Factions.list[f.id] eq(g.name, 'Ballas', 'geladen') eq(g.members[id[3]] ~= nil, true, 'Mitglied geladen') eq(#G.Factions.ranks(g), 5, 'Ränge geladen') eq(G.Factions.boss(g).id, id[3], 'Chef geladen') eq(g.places.control.x, 400.0, 'Ort geladen') eq(g.lockers[id[3]].broken, false, 'Spind geladen')
eq(FX.errors or 0, 0, 'keine Fehler') print('OK ' .. pass)
