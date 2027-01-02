dofile 'vehicles_env.lua' FX.quiet = true dropTables() boot() startVehicles()
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
join(1) local c1 = play(1) join(2) local c2 = play(2)
local G = veh.Config.Garages[1]
local function at(src, p, dx) FX.players[src].coords = { x = p.x + (dx or 0), y = p.y, z = p.z } end
local function sit(src, e, driving) FX.players[src].vehicle, FX.players[src].driving = e, driving end
local function out(src) local p = FX.players[src] if p.vehicle then p.coords = FX.copy(W.cars[p.vehicle].coords) end p.vehicle, p.driving = nil, nil end
local function net(e) return e - 5000 end
local function minutes(n) for _ = 1, n * 12 do FX.run(5000) end end
-- Anlegen
err('Modell', 'unknown_model', vex('CreateVehicle', c1, 'quatsch'))
local id = ok(vex('CreateVehicle', c1, 'sultan', { plate = 'TEST 1' }), 'anlegen')
err('Kennzeichen doppelt', 'plate_taken', vex('CreateVehicle', c2, 'blista', { plate = 'test 1' })) err('Kennzeichen', 'invalid_plate', vex('CreateVehicle', c2, 'blista', { plate = 'ÄÖ' }))
eq(ex('GetItemCount', 1, 'keys'), 1, 'Schlüssel') eq(view(1).keys.items[1].meta.plate, 'TEST 1', 'am Schlüsselbund')
local other = ok(vex('CreateVehicle', c2, 'bati'), 'Motorrad')
-- Garage
err('zu weit', 'too_far', ask(1, 'rp_vehicles:garage', 1)) at(1, G.pos) at(2, G.pos)
local g = ok(ask(1, 'rp_vehicles:garage', 1), 'Liste') eq(#g.vehicles, 1, 'nur eigene') eq(g.vehicles[1].state, 'garage', 'drin') ok(g.vehicles[1].hasKey, 'Schlüssel dabei')
err('fremdes', 'not_owner', ask(2, 'rp_vehicles:take', 1, id, 'cash')) err('Garage 99', 'too_far', ask(1, 'rp_vehicles:take', 99, id)) err('kaputte ID', 'not_owner', ask(1, 'rp_vehicles:take', 1, 'x')) err('Abschlepphof: in Garage', 'too_far', ask(1, 'rp_vehicles:take', 'impound', id, 'cash'))
-- Doppelklick und zwei gleichzeitige Anfragen
FX.net(1, 'rp_core:cb:request:rp_vehicles:take', 'a', 1, id) FX.net(1, 'rp_core:cb:request:rp_vehicles:take', 'b', 1, id) FX.run(500)
local e, n = carOf(id) eq(n, 1, 'genau eins') err('noch einmal', 'not_here', ask(1, 'rp_vehicles:take', 1, id)) eq(W.cars[e].orphan, 2, 'bleibt') eq(W.cars[e].kind, 'automobile', 'Typ')
FX.run(1500) eq(sql('SELECT state FROM vehicles WHERE id=' .. id).state, 'world', 'gespeichert')
applyAll() eq(W.cars[e].plate, 'TEST 1', 'Kennzeichen') eq(W.cars[e].state.rpSetup, false, 'fertig')
-- belegte Plätze: zweites Fahrzeug anderer Platz, dann Straße, dann blockiert
for _, s in ipairs(G.spots) do W.nextId = W.nextId + 1 W.cars[W.nextId] = { coords = FX.copy(s), h = 0, state = {}, npc = true } end
err('blockiert', 'blocked', ask(2, 'rp_vehicles:take', 1, other)) err('Vorschlag zu weit', 'blocked', ask(2, 'rp_vehicles:take', 1, other, nil, { { x = 900.0, y = 0.0, z = 30.0, h = 1.0 }, 'x', { x = 'a' } }))
ok(ask(2, 'rp_vehicles:take', 1, other, nil, { { x = 200.0, y = -780.0, z = 31.0, h = 1.0 } }), 'Straße') for k, c in pairs(W.cars) do if c.npc then W.cars[k] = nil end end
local e2 = carOf(other) eq(W.cars[e2].kind, 'bike', 'bike') eq(W.cars[e2].coords.x, 200.0, 'Platz') applyAll()
-- Schlüssel, Schloss
at(1, W.cars[e].coords, 2) at(2, W.cars[e].coords, 2)
err('ohne Schlüssel', 'no_key', ask(2, 'rp_vehicles:lock', net(e))) ok(ask(1, 'rp_vehicles:lock', net(e)), 'zu') eq(W.cars[e].state.rpLocked, true, 'abgeschlossen')
err('Kofferraum zu', 'locked', ask(1, 'rp_vehicles:trunk', net(e))) ok(ask(1, 'rp_vehicles:lock', net(e)), 'auf') err('unbekannt', 'not_found', ask(1, 'rp_vehicles:lock', 'x'))
at(1, W.cars[e].coords, 60) err('Schloss zu weit', 'not_found', ask(1, 'rp_vehicles:lock', net(e))) at(1, W.cars[e].coords, 2)
-- Kofferraum
ok(ask(2, 'rp_vehicles:trunk', net(e)), 'offen für jeden') eq(ex('GetOpenStash', 2), 'kofferraum:' .. id, 'Lager offen') eq(W.cars[e].state.rpTrunk, true, 'Klappe auf')
local v = view(2) eq(v.other.label, 'Kofferraum TEST 1', 'Name') ok(act(2, 'store', { from = P('bag', find(v, 'bag', 'water')) }), 'Wasser hinein')
W.cars[e].coords.x = W.cars[e].coords.x + 2 FX.run(1200) eq(ex('GetOpenStash', 2), false, 'zu beim Wegfahren') eq(W.cars[e].state.rpTrunk, false, 'Klappe zu')
err('Motorrad', 'no_trunk', ask(2, 'rp_vehicles:trunk', net(e2)))
ok(ask(2, 'rp_vehicles:trunk', net(e)), 'wieder') ok(ask(1, 'rp_vehicles:lock', net(e)), 'zu') FX.run(1200) eq(ex('GetOpenStash', 2), false, 'zu beim Abschließen') ask(1, 'rp_vehicles:lock', net(e))
-- Fahren, Tank, Schäden
sit(2, e, true) err('Dieb', 'no_key', ask(2, 'rp_vehicles:drive', net(e))) out(2) err('Fußgänger', 'not_driver', ask(1, 'rp_vehicles:drive', net(e)))
sit(1, e, true) ok(ask(1, 'rp_vehicles:drive', net(e)), 'fahren') eq(W.cars[e].state.rpDriver, 1, 'Fahrer')
for _ = 1, 20 do W.cars[e].coords.x = W.cars[e].coords.x + 150 FX.run(5000) end
local r = vex('GetVehicle', id) ok(r.fuel < 96 and r.fuel > 93, 'Tank ' .. r.fuel) W.cars[e].engine = 700 W.cars[e].body = 820 FX.run(5000) W.cars[e].engine = 1000 FX.run(5000) eq(vex('GetVehicle', id).condition.engine, 700, 'keine Gratisreparatur')
FX.net(1, 'rp_vehicles:server:damage', net(e), { doors = { 1, 1, 99, 'x' }, tyres = 'x' }) FX.run(100) eq(#vex('GetVehicle', id).condition.doors, 1, 'Tür fehlt') FX.net(2, 'rp_vehicles:server:damage', net(e), { doors = { 2 } }) eq(#vex('GetVehicle', id).condition.doors, 1, 'fremde Meldung')
-- leer
vex('SetFuel', id, 0.5) for _ = 1, 4 do W.cars[e].coords.x = W.cars[e].coords.x + 150 FX.run(5000) end eq(W.cars[e].state.fuel, 0, 'leer') err('SetFuel NaN', 'invalid', vex('SetFuel', id, 0/0))
-- Tanken
local s = veh.Config.Stations[1] W.cars[e].coords = FX.copy(s) FX.run(5000) err('im Auto', 'leave_vehicle', ask(1, 'rp_vehicles:pump', net(e))) out(1) FX.run(5000)
local cash = core('GetMoney', 1, 'cash') local p = ok(ask(1, 'rp_vehicles:pump', net(e)), 'Zapfsäule') eq(p.missing, 65, 'leer: 65 Liter')
for _, bad in ipairs { 0, -5, 1.5, 'x' } do err('Menge ' .. bad, 'invalid_amount', ask(1, 'rp_vehicles:fill', net(e), bad, 'cash')) end err('Konto', 'invalid_account', ask(1, 'rp_vehicles:fill', net(e), 5, 'gold'))
FX.net(1, 'rp_core:cb:request:rp_vehicles:fill', 'a', net(e), 30, 'cash') FX.net(1, 'rp_core:cb:request:rp_vehicles:fill', 'b', net(e), 30, 'cash') FX.run(500) eq(core('GetMoney', 1, 'cash'), cash - 60, 'einmal bezahlt') eq(W.cars[e].state.fuel, 46.2, 'halb voll')
ok(ask(1, 'rp_vehicles:fill', net(e), 999, 'bank'), 'voll') eq(W.cars[e].state.fuel, 100, 'voll') eq(core('GetMoney', 1, 'bank'), 5000 - 70, 'Konto') err('voll', 'tank_full', ask(1, 'rp_vehicles:pump', net(e)))
core('RemoveMoney', 1, 'cash', core('GetMoney', 1, 'cash'), 'Test') vex('SetFuel', id, 10) err('pleite', 'insufficient_funds', ask(1, 'rp_vehicles:fill', net(e), 20, 'cash')) eq(W.cars[e].state.fuel, 10, 'nicht getankt')
-- Schlüssel weitergeben: 2 darf fahren, aber nicht einparken
FX.players[2].coords = FX.copy(FX.players[1].coords) v = view(1) ok(act(1, 'give', { from = P('keys', v.keys.items[1]), target = 2 }), 'Schlüssel geben') sit(2, e, true) ok(ask(2, 'rp_vehicles:drive', net(e)), '2 fährt')
W.cars[e].coords = { x = G.pos.x + 5, y = G.pos.y, z = G.pos.z } FX.run(5000) err('fremd einparken', 'not_owner', ask(2, 'rp_vehicles:store', 1)) out(2)
-- Neues Schloss sperrt 2 aus
at(1, G.pos) err('Schlüssel ohne Geld', 'insufficient_funds', ask(1, 'rp_vehicles:key', 1, id, 'cash', true)) ok(ask(1, 'rp_vehicles:key', 1, id, 'bank', true), 'neues Schloss') at(2, W.cars[e].coords, 2) err('alter Schlüssel', 'no_key', ask(2, 'rp_vehicles:lock', net(e))) ok(ask(1, 'rp_vehicles:lock', net(e)), 'neuer Schlüssel') ask(1, 'rp_vehicles:lock', net(e))
ok(ask(1, 'rp_vehicles:key', 1, id, 'bank'), 'Ersatz') eq(ex('GetItemCount', 1, 'keys'), 2, 'zwei')
-- Einparken
sit(1, e, true) W.cars[e].engine = 100 FX.onClient = function(ev, t) if ev == 'rp_vehicles:client:leave' then out(t) end end
do local res n = 0 CreateT(function() FX.net(1, 'rp_core:cb:request:rp_vehicles:store', 'z', 1) end) FX.run(3000) end FX.onClient = nil
eq(vex('GetVehicle', id).state, 'garage', 'eingeparkt') _, n = carOf(id) eq(n, 0, 'weg') eq(vex('GetVehicle', id).condition.engine, 100, 'Schaden bleibt')
at(1, G.pos) ok(ask(1, 'rp_vehicles:take', 1, id), 'raus') eq(vex('GetVehicle', id).condition.engine, 300, 'fahrbar') applyAll() e = carOf(id)
-- Neustart des Skripts: Fahrzeug steht wieder da, genau einmal, auch mit Überbleibsel eines Absturzes
FX.run(35000) W.cars[e].coords = { x = 100.0, y = 100.0, z = 30.0 } FX.run(40000)
local function crash() for name, list in pairs(FX.handlers) do for i = #list, 1, -1 do if list[i].res == 'rp_vehicles' then table.remove(list, i) end end end for _, rec in pairs(veh.Vehicles.all) do rec.deleted = true end veh.Vehicles.all = {} veh.Vehicles.byEntity = {} veh.GetAllVehicles = function() return {} end FX.exportsOf.rp_vehicles = {} end
crash() startVehicles() e, n = carOf(id) eq(n, 1, 'nach Absturz genau eins') eq(W.cars[e].coords.x, 100.0, 'gleiche Stelle') _, n = carOf(other) eq(n, 1, 'zweites auch') applyAll()
FX.exportsOf.rp_vehicles._ = nil for _, h in ipairs(FX.handlers.onResourceStop) do if h.res == 'rp_vehicles' then h.fn('rp_vehicles') end end FX.run(500) _, n = carOf(id) eq(n, 0, 'sauber gestoppt') crash() startVehicles() e, n = carOf(id) eq(n, 1, 'wieder da') applyAll()
-- Verschwunden und durch den Boden gefallen
W.cars[e] = nil FX.run(6000) e, n = carOf(id) eq(n, 1, 'ersetzt') applyAll() W.cars[e].coords.z = -60.0 FX.run(6000) e, n = carOf(id) eq(n, 1, 'eins') eq(W.cars[e].coords.z, 30.0, 'wieder oben') applyAll()
-- Position kommt zurück, wenn der Spieler geht: 2 Stunden bis zum Abschlepphof
sit(1, e, true) FX.run(5000) leave(1) minutes(118) eq(vex('GetVehicle', id).state, 'world', 'nach 118 min noch da') minutes(3) eq(vex('GetVehicle', id).state, 'impound', 'abgeschleppt') _, n = carOf(id) eq(n, 0, 'weg')
eq(vex('GetVehicle', other).state, 'impound', 'anderes auch')
-- Freikaufen
join(1) play(1) local I = veh.Config.Impound at(1, I.pos) FX.run(500) g = ok(ask(1, 'rp_vehicles:garage', 'impound'), 'Hof') eq(g.vehicles[1].fee, 250, 'Gebühr') eq(g.vehicles[1].reason, 'parked', 'Grund')
err('ohne Bargeld', 'insufficient_funds', ask(1, 'rp_vehicles:take', 'impound', id, 'cash')) local bank = core('GetMoney', 1, 'bank') W.failSpawn = true err('Spawn scheitert', 'spawn_failed', ask(1, 'rp_vehicles:take', 'impound', id, 'bank')) eq(core('GetMoney', 1, 'bank'), bank, 'Geld zurück') W.failSpawn = false
FX.net(1, 'rp_core:cb:request:rp_vehicles:take', 'a', 'impound', id, 'bank') FX.net(1, 'rp_core:cb:request:rp_vehicles:take', 'b', 'impound', id, 'bank') FX.run(500) eq(core('GetMoney', 1, 'bank'), bank - 250, 'einmal bezahlt') e, n = carOf(id) eq(n, 1, 'frei') ok(vex('GetVehicle', id).fuel >= 15, 'Sprit') applyAll()
-- selbst abschleppen lassen
at(1, I.pos) err('gerade bewegt', 'too_early', ask(1, 'rp_vehicles:take', 'impound', id, 'bank')) W.cars[e].coords = { x = 0.0, y = 0.0, z = 30.0 } minutes(11) ok(ask(1, 'rp_vehicles:take', 'impound', id, 'bank'), 'gerufen') e, n = carOf(id) eq(n, 1, 'eins') ok(W.cars[e].coords.x > 300, 'am Hof') applyAll()
-- Wrack
W.cars[e].engine = -4000 minutes(6) r = vex('GetVehicle', id) eq(r.state, 'impound', 'Wrack weg') eq(veh.Vehicles.all[id].fee, 500, 'teurer') ok(ask(1, 'rp_vehicles:take', 'impound', id, 'bank'), 'frei') eq(vex('GetVehicle', id).condition.engine, 500, 'fahrbar') applyAll()
-- Schnittstelle
ok(vex('Transfer', id, c2), 'neuer Besitzer') eq(vex('HasKey', id, 1), false, 'alter Schlüssel tot') err('Transfer', 'character_not_found', vex('Transfer', id, 9999)) ok(vex('Repair', id), 'Repair') eq(vex('GetVehicle', id).condition.engine, 1000, 'heil') ok(vex('Impound', id, 'Falsch geparkt', 90), 'Polizei') err('zweimal', 'already_impounded', vex('Impound', id))
ok(vex('DeleteVehicle', id), 'löschen') err('weg', 'not_found', vex('GetVehicle', id)) eq(sql("SELECT COUNT(*) AS n FROM inventories WHERE id='stash:kofferraum:" .. id .. "'").n, '0', 'Kofferraum weg')
FX.dbFail = true vex('SetFuel', other, 42) FX.run(8000) FX.dbFail = false FX.run(8000) ok(sql('SELECT data FROM vehicles WHERE id=' .. other).data:find('42'), 'nach Datenbankausfall gespeichert')
-- Garage an einem Haus: nur für Bewohner
local HP = { x = 3000, y = 3000, z = 50 } err('Kennung', 'invalid', vex('SetPrivateGarage', '5', { pos = HP })) ok(vex('SetPrivateGarage', 'haus:a', { label = 'Haus', pos = HP, reach = 25 }, { c2 }), 'angelegt') at(1, HP) at(2, HP) err('fremd', 'too_far', ask(1, 'rp_vehicles:garage', 'haus:a')) local hg = ok(ask(2, 'rp_vehicles:garage', 'haus:a'), 'Bewohner') eq(hg.label, 'Haus', 'Name')
local hc = ok(vex('CreateVehicle', c2, 'sultan'), 'Auto fürs Haus') eq(vex('GetVehicle', hc).state, 'garage', 'in der Garage') ok(ask(2, 'rp_vehicles:take', 'haus:a', hc, 'cash', { { x = 3010, y = 3000, z = 50, h = 90 } }), 'raus auf die Straße') local he = carOf(hc) ok(he, 'steht da') W.cars[he].coords = { x = 3020, y = 3000, z = 50 } sit(2, he, true) local was = FX.onClient FX.onClient = function(n, s) if n == 'rp_vehicles:client:leave' then out(s) end end FX.net(2, 'rp_core:cb:request:rp_vehicles:store', 'h', 'haus:a') FX.run(6000) FX.onClient = was eq(vex('GetVehicle', hc).state, 'garage', 'eingeparkt am Haus')
ok(vex('SetPrivateGarage', 'haus:a', false), 'entfernt') at(2, HP) err('weg', 'too_far', ask(2, 'rp_vehicles:garage', 'haus:a'))
ok(not FX.errors, 'Fehler in Abläufen') print('OK, ' .. pass .. ' Prüfungen')
