-- Trucker: Server gegen echte MariaDB. Ausführen wie jobs.lua.
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
for _, t in ipairs { 'job_account_log','job_accounts','job_experience','job_members','bank_accounts','dealer_orders','shop_orders' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end dropTables()
FX.over.GetEntityPopulationType = function(e) return W.cars[e].pop or 7 end FX.over.GetEntityRotation = function(e) return { x = 0, y = W.cars[e].roll or 0, z = 0 } end FX.over.GetEntitySpeed = function(e) return W.cars[e].speed or 0 end
boot() startVehicles()
FX.resource('rp_bank', { 'rp_core/import.lua','rp_bank/shared/config.lua','rp_bank/server/accounts.lua','rp_bank/server/main.lua','rp_bank/server/api.lua' })
local shops = FX.resource('rp_shops', { 'rp_core/import.lua','rp_shops/shared/config.lua','rp_shops/server/orders.lua','rp_shops/server/main.lua' }) FX.run(1500)
local J = { 'rp_core/import.lua','rp_jobs/shared/config.lua','rp_jobs/shared/places.lua','rp_jobs/shared/haulage.lua' } for _, n in ipairs { 'storage','jobs','company','shift','parcel','trash','taxi','truck','boss','main','api' } do J[#J+1] = 'rp_jobs/server/' .. n .. '.lua' end
local jobs = FX.resource('rp_jobs', J) FX.run(2000)
local C, T, H = jobs.Config, jobs.Config.Jobs.truck, jobs.Haulage
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function near(a, b, t, m) ok(math.abs(a - b) <= t, m .. ': ' .. tostring(a) .. ' statt etwa ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function A(src, n, ...) return ask(src, 'rp_jobs:' .. n, ...) end
local function last(name, src) for i = #FX.clientLog, 1, -1 do local e = FX.clientLog[i] if e.name == name and e.src == src then return e.args[1] end end end
local function shift(src) return last('rp_jobs:client:shift', src) end
local function bank(src) return core('GetMoney', src, 'bank') end
local function at(src, p) local q = FX.players[src] q.vehicle, q.driving = nil, nil q.coords = { x = p.x, y = p.y, z = p.z } end
local function put(e, p, h) W.cars[e].coords = { x = p.x, y = p.y, z = p.z } if h then W.cars[e].h = h end end
local function secs(s) for _ = 1, math.ceil(s / 5) do FX.run(5000) end end
local function count() local n = 0 for _ in pairs(W.cars) do n = n + 1 end return n end
local function truck(src) return shift(src).netId + 5000 end
local function rank(c, g) sql('REPLACE INTO job_experience (character_id, job, seconds) VALUES (' .. c .. ',"truck",' .. C.Ranks[g].hours * 3600 .. ')') end
-- Daten stimmen
local models, shopIds = {}, {} for _, s in ipairs(shops.Config.Shops) do shopIds[s.id] = s end
for id, p in pairs(H.Places) do ok(#p.spots > 0 and p.label, id) for _, s in ipairs(p.shops or {}) do ok(shopIds[s], s) end for _, s in ipairs(p.stations or {}) do ok(veh.Config.Stations[s], id .. s) local a, b = p.spots[1], veh.Config.Stations[s] ok(math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) < 3500, id .. ' Tankstelle ' .. s .. ' weit weg') end end
-- Jede Ware, jeder Abholort und jedes Ziel kommt vor; kein Ort ist übrig
local usedPlaces = {}
for _, f in ipairs(T.freights) do
    local n, seenGoods, seenFrom, seenTo, names = 0, {}, {}, {}, {}
    local function has(list, id) if not list then return true end for _, v in ipairs(list) do if v == id then return true end end return false end
    for _, a in ipairs(f.from) do ok(H.Places[a], a) for _, b in ipairs(f.to) do ok(H.Places[b], b)
        local r, any = a ~= b and H.road(a, b), false
        if r and r >= T.road[1] and r <= T.road[2] then for _, g in ipairs(f.goods) do local t = type(g) == 'table' and g or { g } if has(t.from, a) and has(t.to, b) then any, seenGoods[t[1]] = true, true end end end
        if any then n = n + 1 seenFrom[a], seenTo[b], usedPlaces[a], usedPlaces[b] = true, true, true, true end
    end end
    for _, a in ipairs(f.from) do ok(seenFrom[a], f.id .. ': nie ab ' .. a) end for _, b in ipairs(f.to) do ok(seenTo[b], f.id .. ': nie nach ' .. b) end
    for _, g in ipairs(f.goods) do local t = type(g) == 'table' and g or { g } ok(seenGoods[t[1]], f.id .. ': nie ' .. t[1]) for _, list in ipairs { t.from or {}, t.to or {} } do for _, p in ipairs(list) do ok(has(f.from, p) or has(f.to, p), t[1] .. ' ' .. p) end end end
    ok(n >= 3, f.id .. ': zu wenig Strecken ' .. n)
end
for id in pairs(H.Places) do ok(usedPlaces[id], id .. ' wird nie gebraucht') end
join(1) local c1 = play(1) join(2) local c2 = play(2) for s, c in pairs { c1, c2 } do at(s, C.JobCenter.pos) ok(A(s, 'take', 'truck'), 'Trucker') end eq(#A(1, 'center').jobs, 4, 'vier Jobs')
local depot = T.depot.pos at(1, depot) at(2, depot) eq(#A(1, 'menu').vehicles, 4, 'Fuhrpark')
err('Rang', 'rank_locked', A(1, 'begin', { account = 'bank', vehicle = 'phantom3' })) err('Quatsch', 'invalid_data', A(1, 'begin', { account = 'bank', vehicle = 'adder' })) local b0 = bank(1)
ok(A(1, 'begin', { account = 'bank', vehicle = 'phantom' }), 'Schicht') eq(bank(1), b0 - 250, 'Kaution') applyAll() local t = truck(1) eq(W.cars[t].model, 'phantom', 'Modell') at(1, W.cars[t].coords) FX.players[1].vehicle, FX.players[1].driving = t, true
-- Rang per Admin-Befehl, auch mitten in der Schicht, und zurück
local function cmd(...) local a = { ... } jobs.CreateThread(function() FX.cmd_job(table.unpack(a)) end) end cmd(0, { '1', 'truck', '5' }) FX.run(500) eq(A(1, 'menu').rank, 5, 'Rang 5') ok(shift(1), 'Schicht läuft weiter') eq(tonumber(sql("SELECT seconds FROM job_experience WHERE character_id = " .. c1 .. " AND job = 'truck'").seconds), C.Ranks[5].hours * 3600, 'gespeichert') cmd(0, { '1', 'truck' }) FX.run(500) eq(A(1, 'menu').rank, 5, 'ohne Rang bleibt er') cmd(0, { '1', 'truck', '6' }) FX.run(500) eq(A(1, 'menu').rank, 5, 'Rang 6 gibt es nicht') cmd(0, { '1', 'truck', '1' }) FX.run(500) eq(A(1, 'menu').rank, 1, 'zurück')
-- Börse
local m = A(1, 'menu') eq(#m.board.offers, T.offers, 'Angebote') ok(#m.board.locked == 8, 'gesperrte') for _, o in ipairs(m.board.offers) do ok(o.pay > 0 and o.km >= 1.8 and o.from ~= o.to and not o.limit, 'Angebot') end eq(A(1, 'menu').board.offers[1].id, m.board.offers[1].id, 'bleibt stehen') err('weg', 'offer_gone', A(1, 'truck:accept', 9999)) err('nichts da', 'no_freight', A(1, 'truck:drop'))
local function accept(src, id) local o = jobs.Shift.of(src == 1 and c1 or c2) local pick = o.board.offers[1] if id then pick = { id = 900000 + math.random(99999), type = id[1], good = 'X', from = id[2], to = id[3], road = H.road(id[2], id[3]) } o.board.offers[1] = pick end ok(A(src, 'truck:accept', pick.id), 'annehmen') return o.haul end
local function fetch(src) local w = shift(src).work local e = truck(src) secs(300) put(e, { x = w.target.x + 60, y = w.target.y, z = w.target.z }) ok(A(src, 'truck:trailer', {}), 'Auflieger') applyAll() w = shift(src).work eq(w.phase, 'couple', 'ankuppeln') local tr = w.trailer + 5000 put(e, { x = W.cars[tr].coords.x + 9, y = W.cars[tr].coords.y, z = w.target.z }) ok(A(src, 'truck:coupled'), 'dran') eq(shift(src).work.phase, 'haul', 'los') return tr end
local function go(src, tr, dx, turn, time) local w = shift(src).work secs(time or 1200) put(tr, { x = w.target.x + (dx or 0), y = w.target.y, z = w.target.z + 2 }, (w.target.h + (turn or 0)) % 360) put(truck(src), { x = w.target.x + 9, y = w.target.y, z = w.target.z }) end
-- Lebensmittel sauber abliefern
local haul = accept(1, { 'groceries', 'terminal', 'mesa_halls' }) err('zweite', 'has_freight', A(1, 'truck:accept', 1)) eq(count(), 1, 'noch kein Auflieger') err('zu weit', 'too_far', A(1, 'truck:trailer', {})) err('noch nicht da', 'busy', A(1, 'truck:coupled')) err('nicht abliefern', 'no_freight', A(1, 'truck:deliver'))
-- Das Spiel hat dort selbst einen Auflieger geparkt; ein Spielerauto bleibt stehen
W.cars[9001] = { model = 'trailers2', coords = { x = haul.from.x, y = haul.from.y, z = 6 }, h = 0, state = {}, pop = 2, engine = 1000, body = 1000, tank = 1000, dirt = 0 } W.cars[9002] = { model = 'sultan', coords = { x = haul.from.x + 5, y = haul.from.y, z = 6 }, h = 0, state = {}, pop = 7, engine = 1000, body = 1000, tank = 1000, dirt = 0 }
local tr = fetch(1) eq(W.cars[9001], nil, 'geparkter weg') ok(W.cars[9002], 'Spielerauto bleibt') W.cars[9002] = nil eq(count(), 2, 'Zug') eq(W.cars[tr].kind, 'trailer', 'Typ') ok(W.cars[tr].state.rpVehicle.trailer, 'Kennung') near(W.cars[tr].coords.x, haul.from.x, 1, 'am Platz') err('doppelt', 'busy', A(1, 'truck:trailer', {})) err('zu weit', 'too_far', A(1, 'truck:deliver'))
go(1, tr) W.cars[tr].speed = 5 err('rollt', 'still_moving', A(1, 'truck:deliver')) W.cars[tr].speed = 0 b0 = bank(1) local r, res = A(1, 'truck:deliver') ok(r, 'abliefern') eq(res.ramp, true, 'Rampe') eq(res.condition, 100, 'heil') eq(res.supplied, 'shops', 'versorgt') near(res.amount, haul.seconds / 3600 * 2000, 1, 'Lohn') FX.run(1000) eq(bank(1), b0 + res.amount, 'Konto') err('nochmal', 'no_freight', A(1, 'truck:deliver'))
eq(count(), 2, 'steht noch') put(t, { x = 0, y = 0, z = 30 }) secs(5) eq(count(), 1, 'Auflieger weg, sobald man fährt')
-- Laden billiger, Waffenladen nicht, läuft ab
local function open(id) for _, s in ipairs(shops.Config.Shops) do if s.id == id then at(2, s) end end return ask(2, 'rp_shops:open', id) end
local o = open 'market_strawberry' eq(o.discount, 20, 'Rabatt') eq(o.goods[1].price, 4, 'Wasser') local cash = core('GetMoney', 2, 'cash') ok(ask(2, 'rp_shops:buy', 'market_strawberry', { { name = 'water', count = 2 } }, { method = 'cash' }), 'kaufen') eq(core('GetMoney', 2, 'cash'), cash - 8, 'bezahlt') eq(open('market_sandy').discount, 0, 'anderer nicht')
open 'market_strawberry' FX.exportsOf.rp_shops.SetDiscount('market_strawberry', 0, 1) ok(ask(2, 'rp_shops:buy', 'market_strawberry', { { name = 'snack', count = 1 } }, { method = 'cash' }), 'angezeigter Preis gilt') eq(core('GetMoney', 2, 'cash'), cash - 10, 'noch billig') eq(open('market_strawberry').goods[1].price, 5, 'normal') eq(open('ammu_pillbox').goods[1].price, 2500, 'Schein')
-- Umsetzen und geprüfte Plätze
FX.players[1].vehicle, FX.players[1].driving = t, true A(1, 'menu') haul = accept(1, { 'logs', 'logyard', 'youtool' }) err('noch keiner da', 'busy', A(1, 'truck:relocate')) secs(300) local f = { x = haul.from.x, y = haul.from.y, z = haul.from.z, h = haul.from.h } put(t, { x = f.x + 50, y = f.y, z = f.z })
ok(A(1, 'truck:trailer', {}, { { x = f.x + 60, y = f.y, z = f.z, h = 10 }, { x = 0/0, y = f.y, z = f.z, h = 1 }, { x = f.x + 4, y = f.y, z = f.z + .2, h = 12.5 } }), 'geprüfter Platz') applyAll() local w0 = shift(1).work near(w0.target.x, f.x + 4, .1, 'versetzt') near(w0.target.h, 12.5, .1, 'gedreht') near(W.cars[w0.trailer + 5000].h, 12.5, .1, 'Auflieger gedreht') eq(count(), 2, 'Zug')
secs(5) ok(A(1, 'truck:relocate'), 'umsetzen') eq(shift(1).work.phase, 'pickup', 'wieder abholen') eq(count(), 1, 'alter weg') near(shift(1).work.target.x, f.x, .01, 'Ausgangsplatz') eq(shift(1).work.trailer, nil, 'kein Auflieger') ok(A(1, 'truck:trailer', {}, { { x = f.x - 8, y = f.y, z = f.z, h = 200 } }), 'neuer') applyAll() eq(count(), 2, 'genau einer') near(shift(1).work.target.x, f.x - 8, .1, 'neuer Platz') err('zu schnell', 'busy', A(1, 'truck:relocate'))
err('noch nicht', 'busy', A(1, 'truck:target', f)) local wt = shift(1).work.trailer + 5000 put(t, W.cars[wt].coords) ok(A(1, 'truck:coupled'), 'dran') err('unterwegs', 'busy', A(1, 'truck:relocate')) local g = shift(1).work.target err('zu weit', 'invalid_data', A(1, 'truck:target', { x = g.x + 26, y = g.y, z = g.z, h = 0 })) ok(A(1, 'truck:target', { x = g.x + 3, y = g.y, z = g.z, h = g.h + 180 }), 'Rampe gedreht') near(shift(1).work.target.x, g.x + 3, .01, 'Ziel') err('nur einmal', 'busy', A(1, 'truck:target', g)) go(1, wt) r, res = A(1, 'truck:deliver') eq(res.ramp, true, 'gedrehte Rampe zählt') put(t, { x = 0, y = 0, z = 30 }) secs(5) eq(count(), 1, 'weg')
-- Hof statt Rampe
FX.players[1].vehicle, FX.players[1].driving = t, true A(1, 'menu') haul = accept(1, { 'building', 'elysian', 'downtown' }) tr = fetch(1) go(1, tr, 12, 0) r, res = A(1, 'truck:deliver') ok(r, 'Hof') eq(res.ramp, false, 'keine Rampe') eq(res.supplied, nil, 'niemand') near(res.amount, haul.seconds / 3600 * 2000 * .95, 1, 'ohne Bonus')
-- schief an der Rampe, Auflieger direkt vor der neuen Fracht weg
A(1, 'menu') haul = accept(1, { 'logs', 'logyard', 'route68' }) eq(count(), 1, 'alter weg') tr = fetch(1) go(1, tr, 1, 25) eq(select(2, A(1, 'truck:deliver')).ramp, false, 'schief')
-- Schäden: Blech liest der Server, Stöße kommen dazu, nie heilen
rank(c1, 3) leave(1) eq(count(), 0, 'alles weg beim Verlassen') join(1) play(1) FX.run(500) at(1, depot) eq(A(1, 'menu').rank, 3, 'Rang 3') ok(A(1, 'begin', { account = 'bank', vehicle = 'phantom' }), 'Phantom') applyAll() t = truck(1) FX.players[1].vehicle, FX.players[1].driving = t, true A(1, 'menu')
haul = accept(1, { 'fragile', 'terminal', 'harmony' }) tr = fetch(1) secs(5) W.cars[tr].body = 950 secs(10) eq(shift(1).work.condition, 90, 'Delle mal zwei') W.cars[tr].body = 1000 secs(10) eq(shift(1).work.condition, 90, 'heilt nicht')
FX.net(1, 'rp_jobs:server:truckJolt', 10) FX.net(1, 'rp_jobs:server:truckJolt', 10) FX.net(1, 'rp_jobs:server:truckJolt', -50) FX.net(1, 'rp_jobs:server:truckJolt', 0/0) FX.net(2, 'rp_jobs:server:truckJolt', 10) secs(5) eq(shift(1).work.condition, 80, 'Stoß, höchstens alle 0,4 s') go(1, tr) r, res = A(1, 'truck:deliver') eq(res.condition, 80, 'Zustand') near(res.amount, haul.seconds / 3600 * 2650 * 1.07 * .8, 1, 'weniger Lohn') eq(res.supplied, 'shops', 'Apotheke')
-- Gefahrgut zu schnell, Tankstelle
A(1, 'menu') haul = accept(1, { 'fuel', 'tankfarm', 'delperro_station' }) tr = fetch(1) secs(5) local x = W.cars[tr].coords for i = 1, 10 do put(tr, { x = x.x + i * 60, y = x.y, z = x.z }) FX.run(2000) end near(shift(1).work.condition, 90, 1, '108 km/h') for i = 1, 10 do put(tr, { x = x.x + 600 + i * 42, y = x.y, z = x.z }) FX.run(2000) end near(shift(1).work.condition, 90, 1, '75 km/h sind in Ordnung')
go(1, tr) r, res = A(1, 'truck:deliver') eq(res.supplied, 'stations', 'Sprit') local id = ok(vex('CreateVehicle', c2, 'sultan', {}), 'Auto') local st = veh.Config.Stations[15] ok(vex('Release', id, { pos = st, spots = { { x = st.x, y = st.y, z = st.z, h = 0 } } }), 'an die Tankstelle') applyAll() local car = carOf(id) ok(vex('SetFuel', id, 0), 'leer') at(2, st) local p = ok(ask(2, 'rp_vehicles:pump', car - 5000), 'Zapfsäule') eq(p.discount, 20, 'Rabatt') local bb = bank(2) ok(ask(2, 'rp_vehicles:fill', car - 5000, 10, 'bank'), 'tanken') eq(bank(2), bb - 16, '10 Liter') ok(vex('DeleteVehicle', id), 'weg')
-- Eilfracht zu spät
A(1, 'menu') haul = accept(1, { 'express', 'airport', 'mesa_halls' }) tr = fetch(1) ok(shift(1).work.left > 60, 'Uhr') go(1, tr) r, res = A(1, 'truck:deliver') eq(res.late, true, 'zu spät') near(res.amount, haul.seconds / 3600 * 2650 * 1.07 * .7, 1, 'weniger')
-- Umgekippt, zerstört, zurückgegeben: kein Lohn, nichts bleibt liegen
A(1, 'menu') accept(1, { 'logs', 'logyard', 'route68' }) local e0 = shift(1).earned tr = fetch(1) W.cars[tr].roll = 90 secs(10) eq(shift(1).work.phase, 'free', 'umgekippt') eq(count(), 1, 'weg')
A(1, 'menu') accept(1, { 'fuel', 'tankfarm', 'rex' }) tr = fetch(1) W.cars[tr].engine = -4000 secs(15) eq(shift(1).work.phase, 'free', 'explodiert') eq(count(), 1, 'weg')
A(1, 'menu') accept(1, { 'logs', 'logyard', 'route68' }) tr = fetch(1) ok(A(1, 'truck:drop'), 'zurück') eq(count(), 1, 'weg') eq(shift(1).earned, e0, 'kein Lohn')
-- Auflieger taucht nicht doppelt auf, wenn die Entity verschwindet; langes Ziehen gilt nicht als abgestellt
A(1, 'menu') accept(1, { 'groceries', 'terminal', 'harmony' }) tr = fetch(1) local tid for i, v in pairs(veh.Vehicles.all) do if v.entity == tr then tid = i end end W.cars[tr] = nil secs(10) local again, n = carOf(tid) eq(n, 1, 'genau einer') applyAll() for i = 1, 60 do put(again, { x = i * 100, y = 0, z = 30 }) put(t, { x = i * 100 + 9, y = 0, z = 30 }) secs(60) end eq(shift(1).work.phase, 'haul', 'eine Stunde unterwegs')
FX.players[1].vehicle, FX.players[1].driving = nil, nil for _ = 1, 47 do secs(60) end eq(shift(1), false, 'beide 45 Minuten stehen gelassen oder Schicht vorbei') eq(count(), 0, 'nichts bleibt liegen')
-- Teleport: Lohn ist durch die Uhr begrenzt
at(2, depot) ok(A(2, 'begin', { account = 'bank' }), 'ohne Wahl der erste') applyAll() t = truck(2) eq(W.cars[t].model, 'phantom', 'Phantom') FX.players[2].vehicle, FX.players[2].driving = t, true local start = FX.now local b2 = bank(2) for _ = 1, 4 do A(2, 'menu') accept(2, { 'groceries', 'dock', 'chiliad' }) local w = shift(2).work put(t, { x = w.target.x + 60, y = w.target.y, z = w.target.z }) ok(A(2, 'truck:trailer', {}), 'schnell') w = shift(2).work put(t, W.cars[w.trailer + 5000].coords) ok(A(2, 'truck:coupled'), 'dran') w = shift(2).work put(w.trailer + 5000, w.target, w.target.h) put(t, w.target) ok(A(2, 'truck:deliver'), 'da') end
ok(shift(2).earned <= (C.PaceBuffer + (FX.now - start) / 1000 * C.MaxPace + 30) / 3600 * 2000, 'gebremst: ' .. shift(2).earned)
-- Feierabend: Rückweg bezahlt, Auflieger weg, zwei Fahrer an verschiedenen Rampen
secs(1500) A(2, 'menu') haul = accept(2, { 'building', 'elysian', 'paleto' }) at(1, depot) ok(A(1, 'begin', { account = 'bank' }), 'zweiter') A(1, 'menu') local h1 = accept(1, { 'building', 'elysian', 'paleto' }) ok(h1.to.key ~= haul.to.key and h1.from.key ~= haul.from.key, 'verschiedene Plätze') tr = fetch(2) go(2, tr) ok(A(2, 'truck:deliver'), 'da') err('nur am Depot', 'vehicle_missing', A(2, 'close', false)) put(t, depot) eq(A(2, 'menu').atDepot, true, 'am Depot') local e2 = shift(2).earned b2 = bank(2) ok(A(2, 'close', false), 'Ende') FX.run(1000) ok(bank(2) > b2 + 250 + 500, 'Rückweg: ' .. bank(2) - b2)
ok(A(1, 'close', true), 'abbrechen') FX.run(500) eq(count(), 0, 'leer') at(1, depot) ok(A(1, 'begin', { account = 'bank' }), 'noch mal') applyAll() FX.players[1].vehicle, FX.players[1].driving = truck(1), true A(1, 'menu') accept(1, { 'groceries', 'terminal', 'harmony' }) fetch(1) FX.trigger('onResourceStop', 'rp_jobs') FX.run(100) eq(count(), 0, 'Skriptstopp räumt auf')
-- Verdienst je Stunde und Angebote in allen Rängen
if os.getenv 'LAUT' then for _, f in ipairs(T.freights) do local lo, hi = 1e9, 0 for _, a in ipairs(f.from) do for _, b in ipairs(f.to) do local r_ = a ~= b and H.road(a, b) if r_ and r_ >= T.road[1] and r_ <= T.road[2] then lo, hi = math.min(lo, r_), math.max(hi, r_) end end end print(f.id, lo, hi, 'Std-Lohn Rang 1/5', 2000 * f.factor, 3500 * f.factor) end end
at(1, depot) rank(c1, 5) leave(1) join(1) play(1) FX.run(500) at(1, depot) ok(A(1, 'begin', { account = 'bank' }), 'Rang 5') applyAll() FX.players[1].vehicle, FX.players[1].driving = truck(1), true
local goodsSeen = {} for try = 1, 150 do if try == 75 then put(truck(1), H.Places.grain.spots[1]) end jobs.Shift.of(c1).board = nil A(1, 'menu') for _, o in ipairs(jobs.Shift.of(c1).board.offers) do goodsSeen[o.good] = true
    if o.good == 'Mehl' then eq(o.from, 'grain', 'Mehl') end if o.good == 'Altmetall' then eq(o.from, 'scrap', 'Altmetall') end if o.good == 'Laborgeräte' then eq(o.to, 'humane', 'Labor') end
    if o.good == 'Tunnelbohrer' then ok(o.to == 'quarry' or o.to == 'burro', 'Bohrer nach ' .. o.to) end eq(type(o.good), 'string', 'Ware') end end
for _, name in ipairs { 'Tunnelbohrer', 'Mehl', 'Neuwagen' } do ok(goodsSeen[name], name .. ' kommt nie') end
eq(FX.errors or 0, 0, 'Fehler im Hintergrund') print('OK Trucker', pass)
