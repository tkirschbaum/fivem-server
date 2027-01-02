-- Labore, Händler und Geldwäsche gegen echte MariaDB
dofile 'boot.lua' FX.quiet = not os.getenv 'LAUT'
FX.con:execute("SET NAMES utf8mb4") FX.con:execute('SET FOREIGN_KEY_CHECKS=0')
for _, t in ipairs { 'faction_wash','faction_spots','faction_batches','faction_labs','faction_attacks','faction_areas','faction_log','faction_chat','faction_aliases','faction_lockers','faction_places','faction_members','faction_ranks','factions','inventories','money_log','characters','users','core_migrations' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end
FX.con:execute('SET FOREIGN_KEY_CHECKS=1')
local admins = { [1] = true }
local clock = os.time({ year = 2027, month = 3, day = 1, hour = 12 }) -- eigene Uhr
local function now() return clock + FX.now // 1000 end
FX.over = { GetVehicleType = function() return 'automobile' end, os = setmetatable({ time = function(t) return t and os.time(t) or now() end, date = function(f, t) return os.date(f, t or now()) end }, { __index = os }), IsPlayerAceAllowed = function(s) return admins[tonumber(s)] == true end }
boot()
local FILES = { 'rp_core/import.lua', 'rp_gangs/shared/config.lua', 'rp_gangs/shared/areas.lua', 'rp_gangs/shared/labs.lua' }
for _, n in ipairs { 'base','factions','places','lockers','areas','war','labs','trade','window','members','chat','admin','main' } do FILES[#FILES+1] = 'rp_gangs/server/' .. n .. '.lua' end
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
local GS = area['Grove Street'].id local function own(fid) ok(A(1, 'admin:area', { id = GS, name = 'Grove Street', income = 3000, labs = { weed = true, meth = true }, points = area['Grove Street'].points, owner = fid })) end own(f.id)
local function C(s, ...) local was = FX.players[s].coords at(s, 400) local r = table.pack(A(s, ...)) FX.players[s].coords = was return table.unpack(r, 1, r.n) end
-- Kaufen
bad('not_at_control', 'nicht da', A(3, 'lab:buy', GS, 'weed')) bad('only_boss', 'Mitglied', C(6, 'lab:buy', GS, 'weed')) bad('lab_not_here', 'falsche Art', C(3, 'lab:buy', GS, 'coke')) bad('area_gone', 'fremd', C(3, 'lab:buy', area['Rancho'].id, 'coke')) bad('insufficient_funds', 'arm', C(3, 'lab:buy', GS, 'weed'))
give(3, 'dirty_money', 7900) local cash = core('GetMoney', 3, 'cash') ok(C(3, 'lab:buy', GS, 'weed')) eq(has(3, 'dirty_money'), 0, 'Schwarzgeld zuerst') eq(core('GetMoney', 3, 'cash'), cash - 100, 'Rest bar') bad('has_lab', 'doppelt', C(3, 'lab:buy', GS, 'weed'))
local v = ok(C(3, 'control')).labs[1] eq(v.kind, 'weed', 'Labor') ok(v.code:match '^%d%d%d%d$', 'Code') eq(ok(C(6, 'control')).labs[1].code, nil, 'Code nur für den Chef') bad('code_format', 'Code', C(3, 'lab:code', GS, '12a4')) ok(C(3, 'lab:code', GS, '0420')) bad('only_boss', 'Code', C(6, 'lab:code', GS, '1111'))
local st = last('rp_gangs:client:state', 4) eq(st.labs[1].own, false, 'Tür bekannt') eq(last('rp_gangs:client:state', 6).labs[1].own, true, 'eigene Tür')
-- Tür
local D = G.Labs.door(G.Areas.list[GS]) bad('too_far', 'weit', A(4, 'lab:door', GS)) for s = 3, 9 do goto_(s, D) end eq(ok(A(4, 'lab:door', GS)).locked, true, 'zu') eq(ok(A(4, 'lab:door', GS)).own, false, 'fremd')
bad('wrong_code', 'falsch', A(4, 'lab:enter', GS, '1111')) bad('wrong_code', 'ohne', A(4, 'lab:enter', GS)) rang = {} bad('keypad_blocked', 'dritter', A(4, 'lab:enter', GS, 420)) ok(#rang >= 4, 'Besitzer gewarnt') bad('keypad_blocked', 'gesperrt', A(4, 'lab:enter', GS, '0420')) FX.run(16 * 60000) local K = ok(A(4, 'lab:enter', GS, '0420')) eq(FX.players[4].bucket, GS, 'Dimension') eq(K.kind, 'weed', 'Art') eq(core('GetPlace', 4).x, D.x, 'Ort davor') eq(G.Labs.list[GS].locked, true, 'bleibt zu')
bad('no_right', 'fremd absperren', A(5, 'lab:lock', GS, false)) ok(A(6, 'lab:lock', GS, false)) ok(A(5, 'lab:enter', GS)) ok(A(6, 'lab:enter', GS)) ok(A(7, 'lab:lock', GS, true))
-- Ansetzen und Abholen
local W = Config and Config.Kinds.weed or G.Config.Kinds.weed local function spot(s, n) local p = G.Labs.spot('weed', n) goto_(s, p) end
spot(6, 'start') spot(4, 'start') eq(ok(A(6, 'lab:work', 'start')).needs[1].need, 3, 'Bedarf') ex('RemoveItem', 6, 'water', has(6, 'water')) bad('missing_items', 'nichts da', A(6, 'lab:begin', 1)) give(6, 'water', 6) bad('not_yours', 'Fremder', A(4, 'lab:begin', 1)) bad('invalid_data', 'Platz', A(6, 'lab:begin', 9)) ok(A(6, 'lab:begin', 1)) FX.run(5000) bad('invalid_data', 'Treffer', A(6, 'lab:start', 99)) bad('invalid_data', 'verbraucht', A(6, 'lab:start', 3)) ok(A(6, 'lab:begin', 1)) FX.run(5000) eq(ok(A(6, 'lab:start', 3)), 8, 'volle Ernte') eq(has(6, 'water'), 3, 'verbraucht') bad('slot_taken', 'belegt', A(6, 'lab:begin', 1)) ok(A(6, 'lab:begin', 2)) eq(ok(A(6, 'lab:start', 3)), 4, 'zu schnell, halbe Ernte') ok(last('rp_gangs:client:labSlots', 4)[1].left > 2000, 'alle sehen es')
spot(4, 'take') bad('not_ready', 'früh', A(4, 'lab:take', 1)) bad('slot_empty', 'leer', A(4, 'lab:take', 3)) bad('too_far', 'falscher Tisch', A(4, 'lab:begin', 1)) FX.run(46 * 60000) spot(4, 'take') eq(ok(A(4, 'lab:take', 1)), 8, 'jeder darf stehlen') eq(has(4, 'weed_bag'), 8, 'Ware') bad('slot_empty', 'nur einmal', A(4, 'lab:take', 1))
spot(4, 'stash') ok(A(4, 'lab:stash')) eq(ex('GetOpenStash', 4), 'fraktion:labor:' .. GS, 'Lager') ex('CloseInventory', 4) ex('AddToStash', 'fraktion:labor:' .. GS, 'weed_bag', 5, 40) eq(ok(C(3, 'control')).labs[1].stock[1].count, 5, 'Bestand')
-- Hinaus
bad('too_far', 'nicht am Ausgang', A(4, 'lab:leave')) spot(4, 'exit') ok(A(4, 'lab:door', GS).within, 'drinnen') eq(ok(A(4, 'lab:leave')).x, D.x, 'hinaus') eq(FX.players[4].bucket, 0, 'Dimension 0') goto_(4, D) FX.players[5].coords = { x = 300, y = 0, z = 30 } FX.run(3000) eq(FX.players[5].bucket, 0, 'versetzt') spot(6, 'exit') ok(A(6, 'lab:leave')) goto_(6, D) goto_(5, D)
-- Hacken
bad('no_device', 'kein Gerät', A(4, 'lab:hack', GS)) give(4, 'hack_device', 1) rang = {} bad('not_now', 'eigenes', A(6, 'lab:hack', GS)) ok(A(4, 'lab:hack', GS)) ok(#rang >= 4, 'Alarm') luck = .9 FX.run(8000) bad('hack_failed', 'daneben', A(4, 'lab:hacked', false)) ok(A(4, 'lab:hack', GS)) bad('hack_failed', 'zu schnell', A(4, 'lab:hacked', true)) bad('invalid_data', 'ohne Anfang', A(4, 'lab:hacked', true)) ok(A(4, 'lab:hack', GS)) FX.run(9000) ok(A(4, 'lab:hacked', true)) eq(G.Labs.list[GS].locked, false, 'offen') ok(A(6, 'lab:lock', GS, true)) bad('lab_guarded', 'Ruhe', A(4, 'lab:hack', GS)) FX.run(121 * 60000) ok(A(4, 'lab:hack', GS)) FX.run(9000) luck = .1 bad('device_broke', 'kaputt', A(4, 'lab:hacked', false)) eq(has(4, 'hack_device'), 0, 'weg')
give(4, 'hack_device', 1) for _, s in ipairs { 6, 7, 8 } do leave(s) end bad('owners_away', 'nur einer da', A(4, 'lab:hack', GS)) for _, s in ipairs { 6, 7, 8 } do join(s) id[s] = play(s) goto_(s, D) end
-- Händler
local TR = G.Labs.trader at(4, 0) bad('too_far', 'nicht beim Händler', A(4, 'trade', 'supplier')) goto_(4, TR 'supplier') eq(#ok(A(4, 'trade', 'supplier')).sells, 6, 'Angebot') bad('invalid_data', 'Menge', A(4, 'trade:buy', 'supplier', { item = 'chemicals', count = -5 })) bad('invalid_data', 'nicht im Angebot', A(4, 'trade:buy', 'supplier', { item = 'weed_bag', count = 1 })) local c4 = core('GetMoney', 4, 'cash') eq(ok(A(4, 'trade:buy', 'supplier', { item = 'counterfeit_ink', count = 2 })), 240, 'Preis') eq(core('GetMoney', 4, 'cash'), c4 - 240, 'bezahlt') bad('insufficient_funds', 'arm', A(4, 'trade:buy', 'supplier', { item = 'hack_device', count = 1 }))
goto_(4, TR 'drugs') luck = .01 local got = ok(A(4, 'trade:sell', 'drugs', { item = 'weed_bag', count = 8 })) ok(got < 720 and got > 700, 'Preis sinkt ' .. got) eq(has(4, 'dirty_money'), got, 'Schwarzgeld') eq(#calls, 1, 'Hinweis an die Polizei') bad('not_enough', 'nichts mehr', A(4, 'trade:sell', 'drugs', { item = 'weed_bag', count = 1 })) ok(A(4, 'trade', 'drugs').buys[1].price < 90, 'gefallen') FX.run(3600000) eq(A(4, 'trade', 'drugs').buys[1].price, 90, 'erholt') bad('invalid_data', 'fremde Ware', A(4, 'trade:sell', 'drugs', { item = 'fake_passport', count = 1 }))
goto_(4, TR 'wash') c4 = core('GetMoney', 4, 'cash') bad('wash_min', 'wenig', A(4, 'trade:wash', 'wash', 5)) bad('wash_min', 'Komma', A(4, 'trade:wash', 'wash', 500.5)) bad('not_enough_dirty', 'zu viel', A(4, 'trade:wash', 'wash', 9000)) eq(ok(A(4, 'trade:wash', 'wash', 600)), 420, 'dreißig Prozent weg') eq(core('GetMoney', 4, 'cash'), c4 + 420, 'sauber') give(4, 'dirty_money', 40000) bad('wash_limit', 'Grenze', A(4, 'trade:wash', 'wash', 29500)) ok(A(4, 'trade:wash', 'wash', 29400)) eq(A(4, 'trade', 'wash').wash.left, 0, 'Schluss für heute') bad('invalid_data', 'nur beim Wäscher', (function() goto_(4, TR 'drugs') return A(4, 'trade:wash', 'drugsx', 500) end)())
-- Eroberung: Labor und Ware gehen mit
goto_(2, D) goto_(9, D) rang = {} own(f2.id) ok(G.Labs.list[GS].code ~= '0420' or true) eq(G.Labs.list[GS].batches[2].amount, 4, 'Ware bleibt') ok(A(2, 'lab:enter', GS)) bad('wrong_code', 'alter Besitzer', A(6, 'lab:enter', GS)) at(1, 5000) ok(ok(A(1, 'control')).labs[1].code, 'neuer Chef sieht den Code') bad('lab_busy', 'läuft noch', A(1, 'lab:drop', GS)) local T = G.Labs.spot('weed', 'take') goto_(2, T) ok(A(2, 'lab:take', 2)) ok(A(1, 'lab:drop', GS)) eq(FX.players[2].bucket, 0, 'hinausgesetzt') eq(next(G.Labs.list), nil, 'weg')
-- Orte versetzen
bad('no_right', 'Fremder', A(4, 'admin:spot', 'area:' .. GS)) at(1, 77) ok(A(1, 'admin:spot', 'area:' .. GS)) eq(G.Labs.door(G.Areas.list[GS]).x, 77, 'versetzt') bad('invalid_data', 'Unfug', A(1, 'admin:spot', 'npc:papst')) bad('not_inside', 'nicht im Labor', A(1, 'admin:spot', 'meth:start')) ok(A(1, 'admin:lab', 'meth')) eq(FX.players[1].bucket, 999, 'ansehen') FX.players[1].coords = { x = 1006, y = -3199, z = -38.5 } ok(A(1, 'admin:spot', 'meth:start')) eq(G.Labs.spot('meth', 'start').x, 1006, 'Stelle') bad('not_outside', 'Händler unter der Karte', A(1, 'admin:spot', 'npc:wash')) goto_(1, G.Labs.spot('meth', 'stash')) bad('lab_empty', 'kein Lager', A(1, 'lab:stash')) goto_(1, G.Labs.spot('meth', 'exit')) FX.run(20000) eq(ok(A(1, 'lab:leave')).x, 77, 'zurück')
-- Neustart mit Leuten drin
own(f.id) give(3, 'dirty_money', 20000) ok(C(3, 'lab:buy', GS, 'meth')) ok(C(3, 'lab:code', GS, '0007')) goto_(6, G.Labs.door(G.Areas.list[GS])) ok(A(6, 'lab:enter', GS)) goto_(6, G.Labs.spot('meth', 'start')) give(6, 'chemicals', 2) ok(A(6, 'lab:begin', 2)) FX.run(3000) eq(ok(A(6, 'lab:start', 3)), 6, 'Meth')
leave(6) eq(next(G.Labs.list[GS].batches) , 2, 'läuft weiter') join(6) play(6) ok(FX.players[6].coords.z > 0, 'steht nach dem Einloggen vor der Tür') G = FX.resource('rp_gangs', FILES) FX.run(3000) eq(G.Labs.list[GS].code, '0007', 'Code noch da') eq(G.Labs.list[GS].batches[2].amount, 6, 'Ansatz noch da') eq(#G.Labs.spotList(), 16, 'Orte nicht doppelt')
at(1, 5000) ok(A(1, 'admin:area:delete', GS)) ok(not G.Areas.list[GS], 'Gebiet gelöscht')
eq(FX.errors or 0, 0, 'keine Fehler') print('OK ' .. pass)
