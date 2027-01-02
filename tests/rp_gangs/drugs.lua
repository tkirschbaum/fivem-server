-- Kokafeld, Kokain und Meth gegen echte MariaDB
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
local id = {} for s = 1, 9 do join(s) id[s] = play(s) end

-- Fraktion eins: 3, 6, 7, 8. Fraktion zwei: 1, 2, 9
local function hour(day, h, m) clock = os.time({ year = 2027, month = 3, day = day, hour = h, min = m or 0 }) - FX.now // 1000 end
local rang, phones = {}, {} for s = 1, 9 do phones[s] = tostring(s) end FX.exportsOf.rp_phone = { GetNumber = function(s) return phones[s] or false end, Notify = function(s, d) rang[#rang + 1] = { s, d } return true end }
local f, f2 = ok(A(1, 'admin:save', { name = 'Ballas', color = 'purple' })), ok(A(1, 'admin:save', { name = 'Vagos', color = 'yellow' }))
for i, k in ipairs { 'stash', 'desk', 'lockers', 'control' } do at(1, i * 100) ok(A(1, 'admin:place', f.id, k), k) end
local function enlist(fid, list) for _, s in ipairs(list) do local g = G.Factions.list[fid] local r = G.Factions.ranks(g) CreateT(function() if not g.members[id[s]] then assert(G.Factions.join(g, id[s], 'Spieler ' .. s, r[1].id)) end end) FX.run(300) end end
enlist(f.id, { 3, 6, 7, 8 }) enlist(f2.id, { 1, 2, 9 }) ok(A(1, 'admin:boss', f2.id, 1)) ok(A(1, 'admin:boss', f.id, 3)) for s = 1, 9 do at(s, 5000, 5000) end
at(1, 5000) ok(A(1, 'admin:place', f2.id, 'control')) ok(A(1, 'admin:place', f2.id, 'stash'))

local inv = FX.exportsOf.rp_inventory local function has(s, n) return ex('GetItemCount', s, n) or 0 end local function give(s, n, c) ok(ex('AddItem', s, n, c), 'geben ' .. n) end
local function goto_(s, p) FX.players[s].coords = { x = p.x, y = p.y, z = p.z } end local real = math.random local luck = nil math.random = function(...) if select('#', ...) == 0 and luck then return luck end return real(...) end FX.exportsOf.rp_gangs = FX.exportsOf.rp_gangs or {}
local calls = {} FX.exportsOf.rp_emergency = { AddCall = function(j, c) calls[#calls + 1] = c return true end, IsJailed = function() return false end, GetEscorted = function() return false end }
local al = ok(A(1, 'admin:list')) eq(#al.areas, 12, 'Gebiete') eq(#al.spots, 16, 'Orte') for _, s in ipairs(al.spots) do ok(s.x, 'Ort fehlt: ' .. s.label) end local area = {} for _, a in ipairs(al.areas) do area[a.name] = a end
for name, door in pairs(Config and Config.Doors or {}) do eq(G.Areas.at(door[1], door[2]).name, name, 'Eingang im Gebiet') end
local GS = area['Grove Street'].id local function own(fid) ok(A(1, 'admin:area', { id = GS, name = 'Grove Street', income = 3000, labs = { weed = true, meth = true, coke = true, money = true }, points = area['Grove Street'].points, owner = fid })) end own(f.id)
local function C(s, ...) local was = FX.players[s].coords at(s, 400) local r = table.pack(A(s, ...)) FX.players[s].coords = was return table.unpack(r, 1, r.n) end
-- Kokafeld: jeder darf, der Server kennt die Sträucher
FX.exportsOf.rp_injuries = { AddInjury = function(s, k, p) calls[#calls + 1] = { injury = k, src = s, part = p } return true end }
local F, Q = G.Config.Field, G.Config.Cook
local function bush(s, i) local x, y = F.spot(i) FX.players[s].coords = { x = x + 1, y = y, z = 45 } end
ex('AddItem', 4, 'dufflebag', 1) ex('AddItem', 6, 'dufflebag', 1) ex('AddItem', 3, 'dufflebag', 1)
local function pick(s, i, n) bush(s, i) local r, e = A(s, 'field:begin', i) if not r then return r, e end FX.run(4000) return A(s, 'field:done', n or 5) end
at(4, 0) bad('too_far', 'weit weg', A(4, 'field:begin', 1)) bush(4, 1) bad('invalid_data', 'Strauch', A(4, 'field:begin', 25)) bad('too_far', 'anderer Strauch', A(4, 'field:begin', 13)) bad('invalid_data', 'ohne Anfang', A(4, 'field:done', 5))
eq(ok(pick(4, 1, 4)), 4, 'vier Blätter') eq(has(4, 'coca_leaves'), 4, 'eingesteckt') bad('bush_bare', 'leer', A(4, 'field:begin', 1)) eq(last('rp_gangs:client:field', -1), 1, 'alle erfahren es') eq(#ok(A(4, 'field')), 1, 'Liste')
bush(4, 2) ok(A(4, 'field:begin', 2)) bush(5, 2) bad('bush_taken', 'zu zweit', A(5, 'field:begin', 2)) bad('invalid_data', 'zu schnell', A(4, 'field:done', 5)) ok(A(4, 'field:begin', 2)) FX.run(4000) bad('invalid_data', 'zu viele', A(4, 'field:done', 6)) bad('invalid_data', 'negativ', pick(4, 2, -1)) eq(ok(pick(4, 2)), 5, 'neuer Versuch')
FX.run(31 * 60000) eq(#ok(A(4, 'field')), 0, 'nachgewachsen') eq(ok(pick(4, 1)), 5, 'wieder voll')
-- Einrichtung: ein Kokslabor und danach ein Methlabor
local D = G.Labs.door(G.Areas.list[GS]) local function setup(kind, price) give(3, 'dirty_money', price) ok(C(3, 'lab:buy', GS, kind)) ok(C(3, 'lab:code', GS, '0420')) for _, s in ipairs { 4, 6 } do goto_(s, D) ok(A(s, 'lab:enter', GS, '0420')) end end
local kind local function spot(s, n) goto_(s, G.Labs.spot(kind, n)) end
-- Schritt: anfangen, spielen, melden
local function step(s, n, result, ms) local r, e = A(s, 'drug:begin', n) if not r then return r, e end FX.run(ms or 15000) local d, f = A(s, 'drug:done', result or { ok = true, count = r.steps[1].count or 0 }) if d then return d, r end return d, f end
kind = 'coke' setup('coke', 25000)
spot(6, 'start') bad('invalid_data', 'alter Weg', A(6, 'lab:work', 'start')) bad('invalid_data', 'alter Ansatz', A(6, 'lab:begin', 1)) local w = ok(A(6, 'drug:work', 'start')) eq(w.steps[1].id, 'stir', 'Schritt') eq(w.steps[1].needs[1].need, 8, 'Bedarf') bad('missing_items', 'nichts da', A(6, 'drug:begin', 'stir')) give(6, 'coca_leaves', 20) give(6, 'chemicals', 2) spot(4, 'start') give(4, 'coca_leaves', 10) give(4, 'chemicals', 1) bad('not_yours', 'Fremder', A(4, 'drug:begin', 'stir')) eq(ok(A(4, 'drug:work', 'start')).steps[1].closed, true, 'Hinweis') bad('too_far', 'falsche Stelle', A(6, 'drug:begin', 'spread')) bad('too_far', 'andere Stelle', A(6, 'drug:begin', 'crush')) bad('invalid_data', 'Unfug', A(6, 'drug:begin', 'x'))
bad('invalid_data', 'zu schnell', step(6, 'stir', nil, 1000)) bad('invalid_data', 'ohne Anfang', A(6, 'drug:done', { ok = true })) bad('step_failed', 'verpatzt', step(6, 'stir', { ok = false })) eq(has(6, 'coca_leaves'), 16, 'vier Blätter weg') eq(has(6, 'chemicals'), 2, 'Chemikalien bleiben') ok(step(6, 'stir')) eq(has(6, 'coca_paste'), 2, 'Paste') eq(has(6, 'coca_leaves'), 8, 'verbraucht') eq(has(6, 'chemicals'), 1, 'verbraucht')
spot(6, 'rack') bad('missing_items', 'kein Blech', A(6, 'drug:begin', 'spread')) give(6, 'drying_tray', 2) ok(step(6, 'spread')) ok(step(6, 'spread')) eq(has(6, 'drying_tray'), 0, 'liegen im Gestell') w = ok(A(6, 'drug:work', 'rack')) eq(#w.rack.slots, 12, 'zwölf Plätze') eq(w.rack.slots[2].free, nil, 'zwei belegt') bad('not_ready', 'feucht', A(6, 'drug:take', 1)) local v = ok(C(3, 'control')).labs[1] eq(#v.slots, 12, 'Kontrollzentrum') FX.run(31 * 60000) spot(4, 'rack') ok(A(4, 'drug:take', 1)) eq(has(4, 'coke_powder'), 1, 'jeder darf stehlen') eq(has(4, 'drying_tray'), 1, 'samt Blech') bad('slot_empty', 'nur einmal', A(6, 'drug:take', 1)) ok(A(6, 'drug:take', 2))
spot(6, 'take') spot(4, 'take') bad('missing_items', 'ein Pulver', A(6, 'drug:begin', 'press')) give(6, 'coke_powder', 1) give(6, 'tape', 2) bad('step_failed', 'verpatzt', step(6, 'press', { ok = false })) eq(has(6, 'tape'), 1, 'Band weg') eq(has(6, 'coke_powder'), 2, 'Pulver bleibt') ok(step(6, 'press')) eq(has(6, 'coke_brick'), 1, 'Block')
for _, n in ipairs { 'coca_leaves', 'chemicals' } do ex('RemoveItem', 6, n, has(6, n)) end
-- volles Gestell
spot(6, 'rack') for i = 1, 12 do CreateT(function() if not G.Labs.list[GS].batches[i] then G.Labs.addBatch(G.Labs.list[GS], i, 5, 1, 2) end end) end FX.run(500) give(6, 'coca_paste', 1) give(6, 'drying_tray', 1) bad('rack_full', 'voll', A(6, 'drug:begin', 'spread')) for i = 1, 12 do CreateT(function() FX.con:execute('DELETE FROM faction_batches') G.Labs.list[GS].batches[i] = nil end) end FX.run(300)
ex('RemoveItem', 6, 'coca_paste', 1) ok(C(3, 'lab:drop', GS)) eq(FX.players[6].bucket, 0, 'draußen')
-- Kochen: ein guter, ein mittlerer, ein schlechter und ein viel zu heißer Topf, erst nur gerechnet
local function simulate(drive, valve) local p, over = G.Drugs.newPot() while not over do p.level = drive(p) if p.valve and valve then p.valve = nil end over = G.Drugs.step(p, .1) end return over, G.Drugs.quality(p), p end
local function keen(p) local want = p.center - p.temp return want > .02 and 10 or want < -.02 and 0 or math.floor((p.center - .1) / .105 + .5) end
local over, q = simulate(keen, true) eq(over, 'done', 'fertig') ok(q > .95, 'aufmerksam ist rein: ' .. q) _, q = simulate(function(p) return p.time < 90 and 4 or p.time < 220 and 6 or 3 end, true) ok(q > .4 and q < .85, 'grob nach Ansage: ' .. q) print('  grob nach Ansage', q) _, q = simulate(function() return 5 end, false) ok(q < .55, 'einfach stehen lassen: ' .. q) print('  stehen lassen', q) over = simulate(function() return 10 end, true) eq(over, 'boom', 'Vollgas') local _, cold = simulate(function() return 0 end, true) ok(cold < .3, 'kalt verdorben')
-- Kochen im Labor
kind = 'meth' setup('meth', 20000) local L = G.Labs.list[GS] spot(6, 'start') spot(4, 'start') ex('RemoveItem', 6, 'drying_tray', has(6, 'drying_tray')) bad('missing_items', 'nichts', A(6, 'drug:begin', 'cook')) give(6, 'chemicals', 5) give(6, 'chemicals', 4) give(6, 'drying_tray', 3) w = ok(A(6, 'drug:work', 'start')) eq(w.steps[1].maskless, true, 'Warnung')
local function steer(s, sec, drive) for _ = 1, sec * 2 do FX.run(500) local st = last('rp_gangs:client:cook', s) if st then drive(st) end if last('rp_gangs:client:cookEnd', s) == nil and FX.ended then return end end end
local function input(s, d) FX.net(s, 'rp_gangs:server:cook', d) end
local function ended(s) for i = #FX.clientLog, 1, -1 do local e = FX.clientLog[i] if e.src == s and e.name == 'rp_gangs:client:cookEnd' then return true end end return false end
ok(A(6, 'drug:begin', 'cook')) eq(has(6, 'chemicals'), 6, 'verbraucht') eq(has(6, 'drying_tray'), 2, 'Blech weg') FX.run(2000) ok(last('rp_gangs:client:cook', 6), 'Zustand kommt') eq(last('rp_gangs:client:fumes', 6), false, 'ohne Maske') eq(last('rp_gangs:client:fumes', 4), false, 'auch der Besucher') input(6, { stop = true }) FX.run(500) eq(has(6, 'chemicals'), 9, 'früh abgebrochen, alles zurück') eq(ended(6), true, 'Spiel zu')
-- Koch zwei muss warten, Unfug vom Client ändert nichts
ok(A(6, 'drug:begin', 'cook')) give(4, 'gas_mask', 1) bad('not_yours', 'fremd', A(4, 'drug:begin', 'cook')) eq(ok(A(6, 'drug:work', 'start')).steps[1].taken, true, 'belegt') bad('stove_taken', 'besetzt', A(6, 'drug:begin', 'cook')) input(6, { level = 99 }) input(6, 'x') input(4, { level = 9 }) FX.run(6000) ok(last('rp_gangs:client:cook', 6).temp < .15, 'noch kalt') eq(last('rp_gangs:client:fumes', 4), true, 'mit Maske')
steer(6, 310, function(st) local mid = (st.from + st.to) / 2 local d = mid - st.temp input(6, { level = d > .03 and 10 or d < -.03 and 0 or math.floor((mid - .1) / .105 + .5) }) if st.valve > 0 then input(6, { valve = true }) end end)
local b = L.batches[1] ok(b, 'im Gestell') eq(b.quality, 3, 'rein') eq(#calls, 0, 'nichts passiert') spot(6, 'rack') bad('not_ready', 'heiß', A(6, 'drug:take', 1)) FX.run(21 * 60000) ok(A(6, 'drug:take', 1)) local tray = ex('GetItems', 6, 'meth_tray')[1] eq(tray.meta.quality, 3, 'Güte am Item') eq(has(6, 'drying_tray'), 2, 'Blech steckt noch drunter')
-- Explosion
spot(6, 'start') ok(A(6, 'drug:begin', 'cook')) FX.run(1500) input(6, { level = 10 }) FX.run(60000) eq(calls[1].injury, 'burn', 'verbrannt') eq(calls[1].src, 6, 'der Koch') eq(next(L.batches), nil, 'verloren') ok(last('rp_gangs:client:labBoom', 4), 'alle sehen es') eq(has(6, 'chemicals'), 3, 'Zutaten weg')
-- Weggehen
ok(A(6, 'drug:begin', 'cook')) FX.run(10000) spot(6, 'rack') goto_(6, G.Labs.spot('meth', 'exit')) FX.run(2000) spot(6, 'start') ok(not ok(A(6, 'drug:work', 'start')).steps[1].taken, 'Topf frei') eq(has(6, 'chemicals'), 0, 'weg')
-- Zerschlagen und Abwiegen
spot(6, 'take') bad('missing_tool', 'kein Hammer', A(6, 'drug:begin', 'crush')) give(6, 'mallet', 1) bad('step_again', 'daneben', step(6, 'crush', { ok = false })) bad('invalid_data', 'zu viele Treffer', step(6, 'crush', { ok = true, count = 8 })) ok(step(6, 'crush', { ok = true, count = 7 })) eq(has(6, 'meth_crystal'), 8, 'acht Portionen') eq(has(6, 'drying_tray'), 1, 'Blech zurück') eq(has(6, 'meth_tray'), 0, 'Platte weg')
ok(ex('AddItem', 6, 'meth_crystal', 3, { quality = 1 })) eq(#ex('GetItems', 6, 'meth_crystal'), 2, 'Güte getrennt') give(6, 'zip_bag', 20) local done, game = step(6, 'weigh') ok(done) eq(game.steps[1].count, 8, 'die meisten zuerst') local bags = ex('GetItems', 6, 'meth_bag') eq(#bags, 1, 'ein Stapel') eq(bags[1].count, 8, 'acht Tütchen') eq(bags[1].meta.quality, 3, 'rein') ok(step(6, 'weigh', { ok = true, count = 2 })) eq(has(6, 'meth_crystal'), 1, 'zwischendurch aufgehört') bad('invalid_data', 'mehr als da', step(6, 'weigh', { ok = true, count = 2 }))
ok(ex('AddItem', 6, 'meth_bag', 4, { quality = 3 })) eq(#ex('GetItems', 6, 'meth_bag'), 2, 'stapelt gleiche Güte')
-- Verkaufen nach Güte, Altes ohne Güte
spot(6, 'exit') ok(A(6, 'lab:leave')) goto_(6, G.Labs.trader 'drugs') give(6, 'meth_bag', 1) local buys = ok(A(6, 'trade', 'drugs')).buys eq(#buys, 5, 'je Güte eine Zeile') eq(buys[2].price, 311, 'rein') eq(buys[2].have, 12, 'zwölf') eq(buys[3].price, 138, 'gestreckt') eq(buys[4].price, 230, 'ohne Angabe') eq(ok(A(6, 'trade:sell', 'drugs', { item = 'meth_bag', quality = 3, count = 1 })), 311, 'Preis') eq(has(6, 'meth_bag'), 14, 'eins weg') bad('not_enough', 'nicht so viele', A(6, 'trade:sell', 'drugs', { item = 'meth_bag', quality = 2, count = 1 })) bad('not_enough', 'Unfug', A(6, 'trade:sell', 'drugs', { item = 'meth_bag', quality = 9, count = 1 }))
ok(A(6, 'trade', 'drugs').buys[2].price < 311, 'Preis gefallen')
local sup = (function() goto_(6, G.Labs.trader 'supplier') return ok(A(6, 'trade', 'supplier')) end)() ok(sup.hint:find 'Alamo', 'Hinweis auf das Feld') for _, r in ipairs(sup.sells) do ok(r.item ~= 'coca_leaves', 'keine Blätter mehr') end
-- Alte Ansätze kommen ins Lager, neue bleiben
CreateT(function() FX.con:execute('INSERT INTO faction_batches (area_id, slot, ready_at, amount, quality) VALUES (' .. GS .. ', 1, 5, 6, 0), (' .. GS .. ', 2, 5, 1, 2)') G.Labs.load() end) FX.run(1000) eq(ex('GetStashContents', 'fraktion:labor:' .. GS).meth_bag, 6, 'alte Ware') eq(G.Labs.list[GS].batches[1], nil, 'Platz frei') eq(G.Labs.list[GS].batches[2].quality, 2, 'neue bleibt')
eq(FX.errors or 0, 0, 'keine Fehler') print('OK ' .. pass)
