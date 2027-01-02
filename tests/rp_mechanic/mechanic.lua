-- Werkstatt gegen echte MariaDB. Ausführen wie tests/rp_emergency.
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
FX.con:execute("SET NAMES utf8mb4")
for _, t in ipairs { 'job_account_log','job_accounts','job_experience','job_members','phone_contacts','phone_messages','phone_calls','phones','bank_accounts' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end
GlobalState = {} FX.over.GlobalState = GlobalState dropTables() boot() startVehicles()
local J = { 'rp_core/import.lua','rp_jobs/shared/config.lua','rp_jobs/shared/places.lua','rp_jobs/shared/haulage.lua' } for _, n in ipairs { 'storage','jobs','company','shift','parcel','trash','taxi','truck','boss','main','api' } do J[#J+1] = 'rp_jobs/server/' .. n .. '.lua' end
FX.resource('rp_jobs', J) FX.run(2000)
local sentPhone = {} FX.exportsOf.rp_phone = { RegisterService = function() return true end, SetServiceAgents = function() return true end, SendServiceMessage = function(_, to, text) sentPhone[#sentPhone + 1] = { to, text } end }
local M = { 'rp_core/import.lua','rp_mechanic/shared/config.lua','rp_mechanic/shared/tuning.lua' } for _, n in ipairs { 'base','work','station','calls' } do M[#M+1] = 'rp_mechanic/server/' .. n .. '.lua' end
local me = FX.resource('rp_mechanic', M) FX.run(1000)
local C, T, pass = me.Config, me.Tuning, 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. tostring(m), debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function A(src, n, ...) return ask(src, 'rp_mechanic:' .. n, ...) end
local function X(res, name, ...) local r local a = table.pack(...) CreateT(function() r = table.pack(FX.exportsOf[res][name](table.unpack(a, 1, a.n))) end) for _ = 1, 500 do if r then break end FX.run(10) end return table.unpack(r, 1, r.n) end
local function last(name, src) for i = #FX.clientLog, 1, -1 do local e = FX.clientLog[i] if e.name == name and e.src == src then return e.args[1], i end end end
local function at(src, p, dx) local q = FX.players[src] q.vehicle, q.driving = nil, nil q.coords = { x = p.x + (dx or 0), y = p.y, z = p.z } end
local function close(src) FX.net(src, 'rp_mechanic:server:close') FX.run(100) end
local id = {} for s = 1, 3 do join(s) id[s] = play(s) end
local B, F = C.Bays[1], { x = 0, y = 0, z = 30 }
core('AddMoney', 1, 'bank', 100000, 'Test') core('AddMoney', 2, 'bank', 100000, 'Test')

-- Preise: reine Rechnung
local car = { class = 'Sportwagen', props = { color1 = 5, color2 = 5, mods = { { 1, 2 } }, toggles = { 22 } }, condition = { engine = 1000, body = 1000, tank = 1000, tyres = {}, doors = {}, windows = {} } }
local q = ok(T.quote(car, { mods = { ['11'] = 1, ['1'] = -1 }, turbo = true, paint1 = { finish = 12, rgb = { 1, 2, 3 } }, neon = { 9, 9, 9 }, wheels = { type = 7, index = 3 } }), 'Angebot')
eq(q.total, 4200 + 8400 + 700 + 1260 + 1260, 'Summe') eq(#q.props.mods, 2, 'Motor und Felgen, Stoßstange weg') eq(q.props.pearl, 0, 'Perleffekt weg') eq(#q.props.toggles, 2, 'Turbo und Xenon')
eq(#T.quote(car, { mods = { ['1'] = 2 }, xenon = true, color1 = 7, repair = true }).lines, 0, 'nichts geändert')
for i, bad in ipairs { { mods = { ['11'] = 9 } }, { mods = { ['99'] = 1 } }, { mods = 5 }, { mods = { ['1'] = 1.5 } }, { paint1 = { finish = 12 } }, { paint1 = { finish = 5, rgb = { 1, 2, 3 } } }, { paint2 = { finish = 0, rgb = { 1, 2, 300 } } }, { neon = { 1 } }, { neon = 'x' }, { wheels = { type = 6, index = 1 } }, { wheels = 3 }, { pearl = 999 }, { windowTint = 'x' }, { livery = -3 }, 'x' } do local r, e = T.quote(car, bad) ok(r == nil and e == 'invalid_data', 'falsch ' .. i) end
eq(T.repairPrice(car.condition, 1), nil, 'heil') eq(T.repairPrice({ engine = 0, body = 500, tank = 1000, tyres = { 1 }, doors = {}, windows = {} }, 1), 1260, 'Schaden') ok(C.CompanyShare + C.Commission < 1, 'kein Geld aus dem Nichts')

-- Ohne Mechaniker: selbst am eigenen Auto
local vid = ok(vex('CreateVehicle', id[1], 'sultan', { props = { color1 = 5, color2 = 5, pearl = 5 } }), 'Auto')
ok(vex('Release', vid, { pos = F, spots = { { x = F.x, y = F.y, z = F.z, h = 0.0 } } }, {}), 'steht') applyAll() local ent = carOf(vid) local net = ent - 5000
at(1, F) at(2, F) err('nicht auf der Bühne', 'no_bay', A(1, 'open', net)) W.cars[ent].coords = { x = B.x, y = B.y, z = B.z } err('weit weg', 'too_far', A(1, 'open', net)) err('erfunden', 'not_owned', A(1, 'open', 4)) err('Unsinn', 'not_owned', A(1, 'open', 'x'))
at(1, B, 2) at(2, B, -2) err('fremdes Auto', 'not_yours', A(2, 'open', net)) local o = ok(A(1, 'open', net), 'offen') eq(o.role, 'self', 'selbst') err('zweimal', 'busy', A(1, 'open', net)) err('kein Angebot', 'no_mechanic', A(1, 'offer', {}, 0, 2))
local want = { mods = { ['11'] = 3 }, turbo = true, neon = { 1, 2, 3 } } local price = T.quote({ class = 'Sportwagen', props = {}, condition = {} }, want).total
err('falscher Preis', 'price_changed', A(1, 'pay', want, 1, 'bank')) err('leer', 'nothing_to_do', A(1, 'pay', {}, 0, 'bank')) err('bar reicht nicht', 'insufficient_funds', A(1, 'pay', want, price, 'cash')) err('Konto', 'invalid_account', A(1, 'pay', want, price, 'x')) err('Unsinn', 'invalid_data', A(1, 'pay', { mods = { ['11'] = 99 } }, 0, 'bank'))
local money = core('GetMoney', 1, 'bank') ok(A(1, 'pay', want, price, 'bank'), 'los') err('läuft schon', 'no_session', A(1, 'pay', want, price, 'bank')) eq(core('GetMoney', 1, 'bank'), money, 'erst am Ende') eq(vex('GetVehicle', vid).props.neon, nil, 'noch nicht drin')
close(1) FX.run(21000) eq(core('GetMoney', 1, 'bank'), money - price, 'bezahlt') local props = vex('GetVehicle', vid).props eq(props.neon[3], 3, 'Neon') eq(props.mods[1][2], 3, 'Motor') eq(props.toggles[1], 18, 'Turbo') eq(props.pearl, 5, 'Rest bleibt') eq(W.cars[ent].state.rpSetup.props.neon[1], 1, 'am Auto') ok(last('rp_mechanic:client:done', 1) == nil, 'fertig') applyAll()
FX.run(6000) ok(sql('SELECT data FROM vehicles WHERE id=' .. vid).data:find '"neon":%[1,2,3%]', 'gespeichert') eq(X('rp_jobs', 'GetBalance', 'mechanic'), 0, 'keine Kasse ohne Mechaniker')

-- Abbrüche kosten nichts und stellen das Auto wieder her
local function begin(w) ok(A(1, 'open', net), 'offen') local v = vex('GetVehicle', vid) local p = T.quote(v, w).total ok(A(1, 'pay', w, p, 'bank'), 'los') return p end
money = core('GetMoney', 1, 'bank') begin { mods = { ['12'] = 1 } } FX.run(2000) at(1, F) FX.run(20000) eq(core('GetMoney', 1, 'bank'), money, 'weggelaufen') eq(#vex('GetVehicle', vid).props.mods, 1, 'nichts eingebaut') ok(W.cars[ent].state.rpSetup, 'zurückgesetzt') applyAll()
at(1, B, 2) begin { mods = { ['12'] = 1 } } FX.run(1000) FX.players[1].health = 0 FX.run(20000) eq(core('GetMoney', 1, 'bank'), money, 'gestorben') FX.players[1].health = 200 applyAll()
begin { mods = { ['12'] = 1 } } FX.run(1000) W.cars[ent].coords = { x = 0, y = 0, z = 30 } FX.run(20000) eq(core('GetMoney', 1, 'bank'), money, 'Auto weg') W.cars[ent].coords = { x = B.x, y = B.y, z = B.z } applyAll()
ok(A(1, 'open', net), 'offen') close(1) ok(W.cars[ent].state.rpSetup, 'Vorschau weg') applyAll() ok(A(1, 'open', net), 'wieder frei') close(1) applyAll()
begin { mods = { ['12'] = 1 } } local have = core('GetMoney', 1, 'bank') ok(core('RemoveMoney', 1, 'bank', have, 'Test'), 'ausgegeben') FX.run(21000) eq(core('GetMoney', 1, 'bank'), 0, 'nie unter 0') eq(#vex('GetVehicle', vid).props.mods, 1, 'ohne Geld nichts') core('AddMoney', 1, 'bank', have, 'Test') applyAll()

-- Reparatur
W.cars[ent].engine, W.cars[ent].body = 400, 500 FX.run(6000) money = core('GetMoney', 1, 'bank') local cost = begin { repair = true } ok(cost > 0, 'kostet') FX.run(21000) eq(core('GetMoney', 1, 'bank'), money - cost, 'bezahlt') eq(vex('GetVehicle', vid).condition.engine, 1000, 'heil') applyAll()

-- Mechaniker im Dienst
at(3, C.Locker) err('Zivilist', 'no_mechanic', A(3, 'locker')) ok(X('rp_jobs', 'SetJob', id[3], 'mechanic', 1), 'Aushilfe') eq(A(3, 'locker').duty, false, 'frei') err('Wagen ohne Dienst', 'off_duty', A(3, 'vehicle', 'burrito3', {})) ok(A(1, 'open', net), 'außer Dienst sperrt nicht') close(1) applyAll()
ok(A(3, 'duty', true), 'Dienst') FX.run(3500) eq(GlobalState.rpMechanics, 1, 'Hinweis') err('jetzt macht er es', 'mechanic_on_duty', A(1, 'open', net))
at(3, B, 1) o = ok(A(3, 'open', net), 'Mechaniker') eq(o.role, 'mechanic', 'Rolle') eq(#o.customers, 2, 'Kunden') want = { mods = { ['12'] = 2 }, paint1 = { finish = 12, rgb = { 5, 5, 5 } } } price = T.quote(vex('GetVehicle', vid), want).total
err('sich selbst', 'customer_gone', A(3, 'offer', want, price, 3)) at(2, F) err('weg', 'customer_gone', A(3, 'offer', want, price, 2)) ok(A(3, 'offer', want, price, 1), 'Angebot') local of = last('rp_mechanic:client:offer', 1) eq(of.total, price, 'Preis') eq(#of.lines, 2, 'Posten') err('schon eins', 'offer_open', A(3, 'offer', want, price, 1)) err('nicht seins', 'offer_expired', A(2, 'accept', 'bank'))
FX.net(1, 'rp_mechanic:server:decline') FX.run(50) eq(last('rp_mechanic:client:declined', 3), 'offer_declined', 'abgelehnt') ok(A(3, 'offer', want, price, 1), 'nochmal') FX.run(61000) eq(last('rp_mechanic:client:declined', 3), 'offer_expired', 'abgelaufen') err('zu spät', 'offer_expired', A(1, 'accept', 'bank'))
ok(A(3, 'offer', want, price, 1), 'nochmal') err('bar', 'insufficient_funds', A(1, 'accept', 'cash')) money = core('GetMoney', 1, 'bank') local wage = core('GetMoney', 3, 'bank') ok(A(1, 'accept', 'bank'), 'angenommen') err('doppelt', 'offer_expired', A(1, 'accept', 'bank')) FX.run(21000)
eq(core('GetMoney', 1, 'bank'), money - price, 'Kunde zahlt') eq(X('rp_jobs', 'GetBalance', 'mechanic'), math.floor(price * 0.4), 'Kasse') eq(core('GetMoney', 3, 'bank'), wage + math.floor(price * 0.1), 'Provision') eq(vex('GetVehicle', vid).props.color1, 12, 'matt') applyAll()
ok(A(3, 'open', net), 'offen') want = { turbo = false } eq(T.quote(vex('GetVehicle', vid), want).total, 0, 'Ausbau kostenlos') ok(A(3, 'offer', want, 0, 1), 'kostenloses Angebot') ok(A(1, 'accept', 'cash'), 'ja') FX.run(21000) eq(#vex('GetVehicle', vid).props.toggles, 0, 'raus') applyAll()
ok(A(3, 'open', net), 'offen') ok(A(3, 'offer', { turbo = true }, 8400, 1), 'Angebot') leave(3) FX.run(200) eq(last('rp_mechanic:client:offer', 1), false, 'Angebot weg') ok(W.cars[ent].state.rpSetup, 'zurück') applyAll() FX.run(3500) eq(GlobalState.rpMechanics, 0, 'keiner mehr') ok(A(1, 'open', net), 'wieder selbst') close(1) applyAll()

-- Firmenwagen und Hilfe unterwegs
join(3) play(3) at(3, C.Locker) ok(A(3, 'duty', true), 'Dienst') err('Rang', 'rank_locked', A(3, 'vehicle', 'towtruck', {})) local van = ok(A(3, 'vehicle', 'burrito3', {}), 'Wagen') ok(van.plate:match '^WERK %d%d%d$', 'Kennzeichen') applyAll() err('zweiter', 'has_vehicle', A(3, 'vehicle', 'burrito3', {})) local vanE for e, c in pairs(W.cars) do if c.model == 'burrito3' then vanE = e end end
W.cars[ent].coords = { x = 500, y = 0, z = 30 } W.cars[ent].engine = 300 FX.run(6000) at(3, { x = 502, y = 0, z = 30 }) at(1, { x = 503, y = 0, z = 30 }) err('ohne Werkzeug', 'no_tools', A(3, 'open', net)) W.cars[vanE].coords = { x = 510, y = 0, z = 30 } o = ok(A(3, 'open', net), 'vor Ort') eq(o.repairOnly, true, 'nur Reparatur')
price = T.quote(vex('GetVehicle', vid), { repair = true }, true).total err('Tuning zählt nicht', 'nothing_to_do', A(3, 'offer', { turbo = true }, 8400, 1)) ok(A(3, 'offer', { repair = true, turbo = true }, price, 1), 'Angebot') eq(#last('rp_mechanic:client:offer', 1).lines, 1, 'nur Reparatur') ok(A(1, 'accept', 'bank'), 'ja') FX.run(21000) eq(vex('GetVehicle', vid).condition.engine, 1000, 'heil') applyAll()
FX.players[3].vehicle, FX.players[3].driving = vanE, true W.cars[vanE].coords = { x = C.Garage.x, y = C.Garage.y, z = C.Garage.z } ok(A(3, 'vehicle:return'), 'abgestellt') eq(W.cars[vanE], nil, 'weg')

-- Aufträge aus dem Handy
at(3, C.Locker) FX.trigger('rp_phone:server:serviceMessage', 911, { from = '5', text = 'x', coords = F }) eq(#A(3, 'calls'), 0, 'fremde Nummer') FX.trigger('rp_phone:server:serviceMessage', 4242, { from = '5', text = 'Motor kaputt', coords = F }) FX.trigger('rp_phone:server:serviceMessage', 4242, { from = '5', isLocation = true, coords = B }) local calls = A(3, 'calls') eq(#calls, 1, 'ein Auftrag') eq(calls[1].text, 'Motor kaputt', 'Text') eq(calls[1].x, B.x, 'Ort')
eq(A(3, 'calls:take', calls[1].id).takenBy, 'Max Muster', 'übernommen') ok(sentPhone[#sentPhone][2]:find 'unterwegs', 'Antwort') err('falsch', 'call_gone', A(3, 'calls:take', 99)) ok(A(3, 'duty', false), 'frei') err('ohne Dienst', 'off_duty', A(3, 'calls')) FX.trigger('rp_phone:server:serviceMessage', 4242, { from = '5', text = 'x', coords = F }) ok(sentPhone[#sentPhone][2]:find 'selbst', 'Hinweis')
eq(FX.errors, nil, 'Fehler im Hintergrund') print(pass .. ' Prüfungen bestanden')
