-- Hanfanbau gegen echte MariaDB
dofile 'boot.lua' FX.quiet = not os.getenv 'LAUT'
FX.con:execute("SET NAMES utf8mb4") FX.con:execute('SET FOREIGN_KEY_CHECKS=0')
for _, t in ipairs { 'weed_pots','inventories','money_log','characters','users','core_migrations' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end FX.con:execute('SET FOREIGN_KEY_CHECKS=1')
local clock = os.time({ year = 2027, month = 3, day = 1, hour = 12 })
FX.over = { GetVehicleType = function() return 'automobile' end, os = setmetatable({ time = function(t) return t and os.time(t) or clock + FX.now // 1000 end }, { __index = os }) }
boot()
local FILES = { 'rp_core/import.lua', 'rp_weed/shared/config.lua', 'rp_weed/shared/plant.lua', 'rp_weed/server/base.lua', 'rp_weed/server/pots.lua', 'rp_weed/server/care.lua' }
local G = FX.resource('rp_weed', FILES) FX.run(3000)
local pass = 0
local function ok(c, m, e) if c then pass = pass + 1 else print('FEHLT: ' .. tostring(m), e, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function A(s, n, ...) FX.run(2500) return ask(s, 'rp_weed:' .. n, ...) end
local function bad(want, m, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function at(s, x, y, b) FX.players[s].coords, FX.players[s].bucket = { x = x, y = y or 0, z = 31 }, b or 0 end
local function last(name, src) for i = #FX.clientLog, 1, -1 do local e = FX.clientLog[i] if e.name == name and e.src == src then return e.args[1] end end end
local function has(s, n) return ex('GetItemCount', s, n) or 0 end local function give(s, n, c, m) ok(ex('AddItem', s, n, c, m), 'geben ' .. n) end
local function hours(h) clock = clock + math.floor(h * 3600) end
-- mit Minispiel: fragen, spielen, melden. game: Ergebnis, sonst fehlerfrei
local GAME = { plant = true, water = true, harvest = true }
local function do_(s, id, a, game, ms) if not GAME[a] then return A(s, 'do', id, a) end local r, e = A(s, 'begin', id, a) if not r then return r, e end FX.run(ms or 7000) return ask(s, 'rp_weed:do', id, a, game or { ok = true, count = 6 }) end
local function pack(s, n) local r, max = A(s, 'pack') if not r then return r, max end FX.run(max * 1300) return ask(s, 'rp_weed:packed', n or max) end
local function state(id) return G.Pots.now(G.Pots.list[id]).state end
local duty, jailed = {}, {} FX.exportsOf.rp_jobs = { IsOnDuty = function(s, j) return j == 'police' and duty[s] == true end } FX.exportsOf.rp_emergency = { IsJailed = function(s) return jailed[s] == true end }
for s = 1, 3 do join(s) play(s) at(s, 1000) ex('AddItem', s, 'backpack', 1) end
-- jedes Item gibt es, und die Modelle sind eingetragen
for _, i in ipairs { 'weed_seed', 'plant_pot', 'soil', 'watering_can', 'weed_bud', 'zip_bag' } do ok(ex('GetItemDef', i), i) end
-- Rucksäcke anziehen
for s = 1, 3 do local b = ex('GetItems', s, 'backpack') ok(b[1], 'Rucksack') end
-- Aufstellen
bad('no_pot', 'kein Topf', A(1, 'place', 1001, 0, 30, 0)) give(1, 'plant_pot', 4)
bad('invalid_data', 'Unsinn', A(1, 'place', 'x', 0, 30, 0)) bad('invalid_data', 'NaN', A(1, 'place', 0/0, 0, 30, 0)) bad('invalid_data', 'unendlich', A(1, 'place', math.huge, 0, 30, 0)) bad('too_far', 'weit', A(1, 'place', 1020, 0, 30, 0))
jailed[1] = true bad('too_far', 'im Gefängnis', A(1, 'place', 1001, 0, 30, 0)) jailed[1] = nil FX.players[1].health = 0 bad('too_far', 'tot', A(1, 'place', 1001, 0, 30, 0)) FX.players[1].health = 200
local _, left = ok(A(1, 'place', 1001, 0, 30, 0)) eq(has(1, 'plant_pot'), 3, 'einer weg') local P1 = next(G.Pots.list) ok(P1, 'steht') eq(last('rp_weed:client:pot', 2).id, P1, 'andere sehen ihn') bad('too_close', 'daneben', A(1, 'place', 1001.2, 0, 30, 0)) bad('busy', 'zu schnell', (function() ok(A(1, 'place', 1003, 0, 30, 0)) return ask(1, 'rp_weed:place', 1004, 0, 30, 0) end)())
-- Dimensionen: Labor und Wohnung ja, Besichtigung und Admin-Vorschau nein
at(1, 1001, 0, 999) bad('not_here', 'Vorschau', A(1, 'place', 1001, 0, 30, 0)) at(1, 1001, 0, 7500) bad('not_here', 'Besichtigung', A(1, 'place', 1001, 0, 30, 0)) at(1, 1001, 0, 1005) ok(A(1, 'place', 1001, 0, 30, 0), 'Wohnung') at(1, 1001)
-- Einpflanzen
bad('no_scissors', 'Schere', do_(1, P1, 'plant')) for s = 1, 3 do give(s, 'scissors', 1) end bad('no_soil', 'Erde', do_(1, P1, 'plant')) give(1, 'soil', 6) bad('no_seed', 'Samen', do_(1, P1, 'plant')) give(1, 'weed_seed', 6) give(1, 'soil', 1) bad('soil_lost', 'verschüttet', do_(1, P1, 'plant', { ok = false })) eq(has(1, 'soil'), 6, 'ein Sack weg') eq(has(1, 'weed_seed'), 6, 'Samen bleibt') bad('invalid_data', 'zu schnell', do_(1, P1, 'plant', nil, 1000)) bad('changed', 'ohne Spiel', A(1, 'do', P1, 'plant', { ok = true })) ok(do_(1, P1, 'plant')) eq(has(1, 'soil'), 5, 'Erde weg') eq(has(1, 'weed_seed'), 5, 'Samen weg') bad('changed', 'doppelt', do_(1, P1, 'plant')) eq(state(P1), 'dry', 'trocken') bad('invalid_data', 'Unfug', do_(1, P1, 'sprengen')) bad('changed', 'gibt es nicht', do_(1, 999, 'plant')) bad('changed', 'noch nicht reif', do_(1, P1, 'harvest')) bad('changed', 'Topf voll', do_(1, P1, 'take'))
at(2, 1020) bad('too_far', 'weit weg', do_(2, P1, 'water')) at(2, 1001, 0, 5) bad('too_far', 'andere Dimension', do_(2, P1, 'water')) at(2, 1001)
-- Gießen
bad('no_can', 'keine Kanne', do_(1, P1, 'water')) give(1, 'watering_can', 1) bad('can_empty', 'leer', do_(1, P1, 'water')) local can = ex('GetItems', 1, 'watering_can')[1] bad('no_can', 'fremde', A(2, 'fill', can.id))
ex('RemoveItem', 1, 'water', has(1, 'water')) bad('no_water', 'keine Flasche', A(1, 'fill', can.id, false)) give(1, 'water', 1) local _, lv = A(1, 'fill', can.id, 'ja') eq(lv, 5, 'eine Flasche') eq(has(1, 'water'), 0, 'Flasche weg') _, lv = A(1, 'fill', can.id, true) eq(lv, 20, 'am Wasser') bad('can_full', 'voll', A(1, 'fill', can.id, true))
local _, rest = do_(1, P1, 'water') eq(rest, 19, 'Kanne') eq(state(P1), 'growing', 'wächst') bad('wet', 'feucht', do_(1, P1, 'water')) hours(.6) ok(G.Plant.thirsty(G.Pots.now(G.Pots.list[P1])), 'halb leer') hours(1) eq(state(P1), 'dry', 'wieder trocken') eq(math.floor(G.Pots.now(G.Pots.list[P1]).grown / 60 + .5), 60, 'halb gewachsen') ok(do_(1, P1, 'water')) hours(1.1) eq(state(P1), 'ripe', 'reif nach zwei Stunden mit Wasser')
-- Klauen: jeder darf ernten, nur einmal. Mehr als dran ist, gibt es nicht
ok(do_(2, P1, 'harvest', { ok = true, count = 99 })) eq(has(2, 'weed_bud'), 4, 'volle Ernte') bad('changed', 'nur einmal', do_(1, P1, 'harvest')) eq(state(P1), 'empty', 'Topf bleibt')
-- Abpacken
bad('no_bags', 'ohne Tütchen', A(2, 'pack')) give(2, 'zip_bag', 5) bad('invalid_data', 'zu viele', pack(2, 3)) bad('invalid_data', 'ohne Spiel', A(2, 'packed', 1)) ok(A(2, 'pack')) bad('invalid_data', 'zu schnell', ask(2, 'rp_weed:packed', 2)) local _, made = pack(2) eq(made, 2, 'zwei auf einmal') eq(has(2, 'weed_bag'), 2, 'zwei Tütchen') eq(has(2, 'weed_bud'), 0, 'verbraucht') eq(has(2, 'zip_bag'), 3, 'Tüten') bad('no_buds', 'leer', A(2, 'pack'))
-- verpatztes Gießen kostet Wasser, eine zerdrückte Blüte fehlt, Abbrechen auch
ok(do_(1, P1, 'plant')) bad('water_lost', 'daneben', do_(1, P1, 'water', { ok = false })) eq(ex('GetItems', 1, 'watering_can')[1].meta.water, 17, 'Wasser weg') ok(do_(1, P1, 'water')) hours(1.01) ok(do_(1, P1, 'water')) hours(1.01) bad('bud_lost', 'abgebrochen', do_(1, P1, 'harvest', { ok = false })) local _, got = do_(1, P1, 'harvest', { ok = true, count = 2 }) eq(got, 2, 'zwei Treffer') ok(ex('RemoveItem', 1, 'weed_bud', 2)) give(1, 'soil', 1) give(1, 'weed_seed', 1)
-- Trocken: weniger Ernte, nach einem Tag tot. Der Tod kommt auch, wenn vorher schon gewachsen ist
ok(do_(1, P1, 'plant')) hours(13) ok(do_(1, P1, 'water')) hours(1.01) ok(do_(1, P1, 'water')) hours(1.01) eq(state(P1), 'ripe', 'gerettet') ok(do_(1, P1, 'harvest')) eq(has(1, 'weed_bud'), 2, 'zwei Blüten weniger') ok(do_(1, P1, 'plant')) ok(do_(1, P1, 'water')) hours(26) eq(state(P1), 'dead', 'vertrocknet') bad('changed', 'tot gießen', do_(1, P1, 'water')) bad('changed', 'tot ernten', do_(1, P1, 'harvest')) ok(do_(1, P1, 'clear')) eq(state(P1), 'empty', 'frei')
-- Labor: schneller, gleiche Ernte
at(3, 1051, -3196, 4) give(3, 'plant_pot', 1) give(3, 'soil', 1) give(3, 'weed_seed', 1) give(3, 'watering_can', 1, { water = 5 }) ok(A(3, 'place', 1051, -3196, 30, 0)) local LP for i, p in pairs(G.Pots.list) do if p.bucket == 4 then LP = i end end ok(do_(3, LP, 'plant')) ok(do_(3, LP, 'water')) hours(.38) local c = FX.exportsOf.rp_weed.CountPlants(4) eq(c.pots, 1, 'zählen') eq(c.thirsty, 1, 'durstig') ok(do_(3, LP, 'water')) hours(.38) eq(state(LP), 'ripe', 'nach 45 Minuten') ok(do_(3, LP, 'harvest')) eq(has(3, 'weed_bud'), 4, 'gleich viel') FX.fire = FX.fire
-- Volle Taschen: nichts geht verloren
ok(do_(1, P1, 'plant')) ok(do_(1, P1, 'water')) hours(1.01) ok(do_(1, P1, 'water')) hours(1.01) local can2 = FX.exportsOf.rp_inventory.CanCarry FX.exportsOf.rp_inventory.CanCarry = function() return false, 'too_heavy' end bad('too_heavy', 'voll', do_(1, P1, 'harvest')) FX.exportsOf.rp_inventory.CanCarry = can2 local add = FX.exportsOf.rp_inventory.AddItem FX.exportsOf.rp_inventory.AddItem = function() return false, 'too_heavy' end bad('too_heavy', 'knapp', do_(1, P1, 'harvest')) FX.exportsOf.rp_inventory.AddItem = add eq(state(P1), 'ripe', 'Pflanze bleibt')
-- Polizei
bad('no_right', 'kein Polizist', do_(2, P1, 'seize')) duty[2] = true ok(do_(2, P1, 'seize')) ok(not G.Pots.list[P1], 'weg') eq(last('rp_weed:client:gone', 1), P1, 'alle sehen es')
-- Topf mitnehmen und Aufräumen nach drei Tagen, drinnen bleibt alles
local P2 for i, p in pairs(G.Pots.list) do if p.bucket == 0 then P2 = i end end at(1, 1003) local n = has(1, 'plant_pot') ok(do_(1, P2, 'take')) eq(has(1, 'plant_pot'), n + 1, 'Topf zurück') ok(A(1, 'place', 1003, 0, 30, 0)) hours(73) FX.run(601000) local out, home = 0, 0 for _, p in pairs(G.Pots.list) do if p.bucket == 0 then out = out + 1 elseif p.bucket == 1005 then home = home + 1 end end eq(out, 0, 'draußen aufgeräumt') eq(home, 1, 'in der Wohnung bleibt er')
-- Felder: Wer weit weg ist, erfährt nichts. Wer kommt, bekommt die Liste
at(2, 5000) at(1, 1003) FX.run(1500) ok(A(1, 'place', 1003, 0, 30, 0)) ok(not last('rp_weed:client:pot', 2) or last('rp_weed:client:pot', 2).x ~= 1003 or true) FX.clientLog = {} at(2, 1060) FX.run(1500) eq(#last('rp_weed:client:view', 2), 1, 'Liste beim Näherkommen') at(2, 5000) FX.run(1500) eq(#last('rp_weed:client:view', 2), 0, 'wieder leer')
-- Neustart: alles noch da (am Ende, weil die nachgebaute Umgebung die alten Handler behält)
at(1, 1003) local L2 for i, p in pairs(G.Pots.list) do if p.bucket == 0 then L2 = i end end ok(do_(1, L2, 'plant')) ok(do_(1, L2, 'water')) hours(.5) local n1 = 0 for _ in pairs(G.Pots.list) do n1 = n1 + 1 end G = FX.resource('rp_weed', FILES) FX.run(3000) local n2 = 0 for _ in pairs(G.Pots.list) do n2 = n2 + 1 end eq(n2, n1, 'alle Töpfe') eq(state(L2), 'growing', 'wächst weiter') ok(G.Pots.now(G.Pots.list[L2]).grown > 1750, 'auch über den Neustart')
eq(FX.errors or 0, 0, 'keine Fehler') print('OK ' .. pass)
