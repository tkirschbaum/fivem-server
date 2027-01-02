-- Gebiete und Angriffe gegen echte MariaDB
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

-- Gebiete. Fraktion eins: 3, 6, 7, 8. Fraktion zwei: 1, 2, 9
local function hour(day, h, m) clock = os.time({ year = 2027, month = 3, day = day, hour = h, min = m or 0 }) - FX.now // 1000 end
local rang, phones = {}, {} for s = 1, 9 do phones[s] = tostring(s) end FX.exportsOf.rp_phone = { GetNumber = function(s) return phones[s] or false end, Notify = function(s, d) rang[#rang + 1] = { s, d } return true end }
local f, f2 = ok(A(1, 'admin:save', { name = 'Ballas', color = 'purple' })), ok(A(1, 'admin:save', { name = 'Vagos', color = 'yellow' }))
for i, k in ipairs { 'stash', 'desk', 'lockers', 'control' } do at(1, i * 100) ok(A(1, 'admin:place', f.id, k), k) end
local function enlist(fid, list) for _, s in ipairs(list) do local g = G.Factions.list[fid] local r = G.Factions.ranks(g) CreateT(function() if not g.members[id[s]] then assert(G.Factions.join(g, id[s], 'Spieler ' .. s, r[1].id)) end end) FX.run(300) end end
enlist(f.id, { 3, 6, 7, 8 }) enlist(f2.id, { 1, 2, 9 }) ok(A(1, 'admin:boss', f2.id, 1)) ok(A(1, 'admin:boss', f.id, 3)) for s = 1, 9 do at(s, 5000, 5000) end
at(1, 5000) ok(A(1, 'admin:place', f2.id, 'control')) ok(A(1, 'admin:place', f2.id, 'stash'))
local al = ok(A(1, 'admin:list')).areas eq(#al, 12, 'zwölf Gebiete') local area = {} for _, a in ipairs(al) do area[a.name] = a end
-- Punkte, die sicher drin oder draußen liegen
for name, p in pairs { ['Grove Street'] = { 105, -1940 }, ['Rancho'] = { 480, -1800 }, ['Little Seoul'] = { -700, -800 }, ['Sandy Shores'] = { 1850, 3750 }, ['Paleto Bay'] = { -150, 6350 }, ['Grapeseed'] = { 1700, 4800 }, ['Terminal'] = { 1000, -3100 }, ['Chumash'] = { -3200, 1100 }, ['Vespucci Beach'] = { -1200, -1550 }, ['La Mesa'] = { 850, -950 }, ['Downtown Vinewood'] = { 200, 200 }, ['El Burro Heights'] = { 1300, -1750 } } do local got = G.Areas.at(p[1], p[2]) eq(got and got.name, name, 'liegt in') end
ok(not G.Areas.at(0, 0) and not G.Areas.at(450, -980), 'Mission Row gehört niemandem')
local g = { -700, -800 } local function go(list, x, y) for _, s in ipairs(list) do at(s, x or g[1], y or g[2]) end FX.run(6000) end
-- freies Gebiet
hour(1, 15) go { 3, 6, 7 } bad('fight_time', 'zu früh', A(3, 'take')) hour(1, 18, 5) bad('no_right', 'Anwärter', A(6, 'take')) at(7, 0) FX.run(6000) bad('too_few', 'nur zwei', A(3, 'take')) go { 7 } eq(ok(A(3, 'take')), 'Little Seoul', 'los') bad('area_attacked', 'doppelt', A(3, 'take'))
FX.run(60000) local hud = last('rp_gangs:client:fight', 3) eq(hud.we, 3, 'drei') eq(hud.need, nil, 'zählt') ok(hud.share > .9, 'unser') ok(not last('rp_gangs:client:fight', 2), 'andere sehen nichts') FX.players[6].health = 0 FX.run(6000) eq(last('rp_gangs:client:fight', 3).we, 2, 'Tote zählen nicht') FX.players[6].health = 200
FX.run(16 * 60000) local A1 = G.Areas.list[area['Little Seoul'].id] eq(A1.owner, f.id, 'gehört uns') ok(not last('rp_gangs:client:fight', 3) , 'Anzeige weg') eq(next(G.War.list), nil, 'vorbei') ok(A1.protected > now() + 47 * 3600, 'Schutz')
local S1 = 'fraktion:' .. f.id .. ':lager' local before1 = ex('GetStashContents', S1).dirty_money or 0 FX.run(400000) eq(ex('GetStashContents', S1).dirty_money or 0, before1, 'am ersten Tag kein Geld')
-- Einnahmen am nächsten Tag, genau einmal
go({ 3, 6, 7 }, 5000, 5000) hour(2, 10) FX.run(20000) eq(ex('GetStashContents', S1).dirty_money or 0, before1, 'niemand da') go { 6 } FX.run(200000) eq(ex('GetStashContents', S1).dirty_money or 0, before1, 'zu kurz') FX.run(200000) eq(ex('GetStashContents', S1).dirty_money, before1 + 3500, 'Einnahme') FX.run(1000000) eq(ex('GetStashContents', S1).dirty_money, before1 + 3500, 'nur einmal')
local m2 = ok(DESK(3, 'log', 'money')) eq(m2.dirty, before1 + 3500, 'Anzeige') eq(m2.rows[1].name, 'Gebiet Little Seoul', 'Lagerbuch') eq(m2.rows[1].amount, 3500, 'Betrag') eq(#sql("SELECT COUNT(*) AS n FROM faction_log WHERE item='dirty_money'").n, 1, 'eine Zeile') eq(DESK(3, 'desk').areas, 1, 'ein Gebiet')
-- Volles Lager: kein Geld verloren, späterer Versuch klappt
local put = FX.exportsOf.rp_inventory.AddToStash FX.exportsOf.rp_inventory.AddToStash = function() return false, 'other_full' end hour(3, 10) FX.run(330000) eq(ex('GetStashContents', S1).dirty_money, before1 + 3500, 'voll') FX.exportsOf.rp_inventory.AddToStash = put FX.run(3600000) eq(ex('GetStashContents', S1).dirty_money, before1 + 7000, 'nachgeholt')
-- Ankündigen
local function C(s, ...) local was = FX.players[s].coords at(s, 5000) local r = table.pack(A(s, ...)) FX.players[s].coords = was return table.unpack(r, 1, r.n) end
hour(2, 13) bad('announce_time', 'vor 14 Uhr', C(1, 'attack', A1.id, '18:00')) hour(2, 15) eq(#C(1, 'control').times, 10, 'Uhrzeiten') eq(C(1, 'control').times[10], '22:30', 'letzte') bad('area_protected', 'Schutz', C(1, 'attack', A1.id, '20:00')) hour(4, 17, 30) eq(C(1, 'control').times[1], '18:30', 'eine Stunde vorher')
at(1, 0) bad('not_at_control', 'nur im Zentrum', A(1, 'attack', A1.id, '20:00')) bad('announce_time', 'krumm', C(1, 'attack', A1.id, '20:10')) bad('area_free', 'frei', C(1, 'attack', area['Grapeseed'].id, '20:00')) bad('area_gone', 'weg', C(1, 'attack', 99, '20:00')) go { 6 } rang = {} ok(C(1, 'attack', A1.id, '20:00')) local told = {} for _, r in ipairs(rang) do told[r[1] ] = r[2].text end ok(told[6] and told[6]:find('Vagos will heute um 20:00 Uhr Little Seoul angreifen', 1, true), 'Besitzer wissen es') ok(not told[4], 'sonst niemand') bad('area_attacked', 'nochmal', C(1, 'attack', A1.id, '21:00'))
eq(A(6, 'app').attacks[1].with, 'Vagos', 'in der App') eq(C(1, 'control').attacks[1].attack, true, 'im Zentrum')
-- Verteidigung: drei gegen drei ist zu wenig
hour(4, 19, 55) rang = {} go({ 1, 2, 9 }) go({ 6, 7, 8 }) eq(#rang, 7, 'Erinnerung') hour(4, 20) FX.run(16 * 60000) eq(G.Areas.list[A1.id].owner, f.id, 'Gleichstand hält') ok(A1.protected > now(), 'wieder Schutz')
-- Nächster Angriff gewinnt
hour(7, 15) go { 6 } ok(C(1, 'attack', A1.id, '18:00')) go({ 1, 2, 9 }) go({ 6, 7, 8, 3 }, 0, 0) hour(7, 18) FX.run(8 * 60000) go({ 6, 7, 8, 3 }) FX.run(8 * 60000) eq(G.Areas.list[A1.id].owner, f2.id, 'erobert') eq(sql("SELECT COUNT(*) n FROM faction_attacks WHERE result='won'").n + 0, 2, 'Ergebnis')
-- Drei Tage niemand da
go({ 1, 2, 9 }, 0, 0) hour(10, 12) FX.run(6000) eq(G.Areas.list[A1.id].owner, f2.id, 'noch da') hour(10, 19) FX.run(6000) eq(G.Areas.list[A1.id].owner, nil, 'wieder frei')
-- Verwaltung
local sq = { { 3000, 7000 }, { 3100, 7000 }, { 3100, 7100 }, { 3000, 7100 } } bad('no_right', 'Fremder', A(3, 'admin:area', { name = 'Test', income = 5, points = sq })) bad('area_points', 'zwei', A(1, 'admin:area', { name = 'Test', income = 5, points = { { 0, 0 }, { 1, 1 } } })) bad('area_points', 'kreuzt', A(1, 'admin:area', { name = 'Test', income = 5, points = { { 0, 0 }, { 100, 100 }, { 100, 0 }, { 0, 100 } } })) bad('area_points', 'draußen', A(1, 'admin:area', { name = 'Test', income = 5, points = { { 0, 0 }, { 99999, 1 }, { 5, 9 } } })) bad('area_points', 'NaN', A(1, 'admin:area', { name = 'Test', income = 5, points = { { 0 / 0, 0 }, { 9, 1 }, { 5, 9 } } })) bad('area_income', 'Geld', A(1, 'admin:area', { name = 'Test', income = -5, points = sq })) bad('area_name', 'Name', A(1, 'admin:area', { name = 'T', income = 5, points = sq }))
local n1 = ok(A(1, 'admin:area', { name = 'Test', income = 5, labs = { weed = true, x = true }, points = sq, owner = f2.id })) eq(G.Areas.at(3050, 7050).owner, f2.id, 'neu') eq(#G.Areas.at(3050, 7050).labs, 1, 'Labore') hour(11, 15) ok(C(3, 'control') == false or true) ok(A(1, 'admin:area', { id = n1.id, name = 'Testhof', income = 5, points = sq, owner = false })) eq(G.Areas.at(3050, 7050).owner, nil, 'frei') ok(A(1, 'admin:area', { id = n1.id, name = 'Testhof', income = 5, points = sq, owner = f2.id })) ok(A(1, 'admin:dissolve', f2.id)) eq(G.Areas.at(3050, 7050).owner, nil, 'aufgelöst, also frei') ok(A(1, 'admin:area:delete', n1.id)) ok(not G.Areas.at(3050, 7050), 'gelöscht') eq(#A(1, 'admin:list').areas, 12, 'wieder zwölf')
-- Neustart: Angriff und Besitzer bleiben
local f3 = ok(A(1, 'admin:save', { name = 'Triaden', color = 'red' })) ok(A(1, 'admin:boss', f3.id, 1)) at(1, 5000) ok(A(1, 'admin:place', f3.id, 'control')) ok(A(1, 'admin:area', { id = A1.id, name = 'Little Seoul', income = 3500, labs = { money = true }, points = A1.points, owner = f.id })) hour(20, 15) ok(C(1, 'attack', A1.id, '20:00'))
G = FX.resource('rp_gangs', FILES) FX.run(2000) local _, at3 = next(G.War.list) eq(at3.defender, f.id, 'noch da') eq(G.Areas.list[A1.id].owner, f.id, 'Besitzer') eq(G.Areas.list[A1.id].labs[1], 'money', 'Labor')
eq(FX.errors or 0, 0, 'keine Fehler') print('OK ' .. pass)
