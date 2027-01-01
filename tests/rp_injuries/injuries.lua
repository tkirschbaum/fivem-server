-- Verletzungen: Server gegen echte MariaDB. Ausführen wie tests/rp_emergency.
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
FX.con:execute("SET NAMES utf8mb4") for _, t in ipairs { 'injuries' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end
GlobalState = {} FX.over.GlobalState = GlobalState FX.over.SetConvarReplicated = function() end dropTables() boot() startVehicles()
local duty, job = {}, {} FX.exportsOf.rp_jobs = { GetJob = function(s) return { name = job[s], duty = duty[s] == true } end, GetOnDuty = function() local r = {} for s in pairs(duty) do r[#r + 1] = s end return r end }
local J = { 'rp_core/import.lua', 'rp_injuries/shared/config.lua', 'rp_injuries/server/store.lua', 'rp_injuries/server/main.lua', 'rp_injuries/server/treat.lua' }
local V = {} V.__sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, a.z - b.z) end V.__len = function(a) return math.sqrt(a.x ^ 2 + a.y ^ 2 + a.z ^ 2) end function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end FX.over.vector3 = vector3
local I = FX.resource('rp_injuries', J) local raw = I.GetEntityCoords FX.over.GetEntityCoords = function(e) local c = raw(e) return vector3(c.x, c.y, c.z) end I.GetEntityCoords = FX.over.GetEntityCoords FX.run(2000)
local pass = 0 local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. tostring(m), debug.traceback()) os.exit(1) end end local function eq(a, b, m) ok(a == b, tostring(m) .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function hit(s, ...) FX.net(s, 'rp_injuries:server:hit', ...) FX.run(10) end local function hello(s) FX.net(s, 'rp_injuries:server:hello') FX.run(500) end
local function X(n, ...) return FX.exportsOf.rp_injuries[n](...) end local function T(s, t, id) return ask(s, 'rp_injuries:treat', t, id) end local function E(s, t) return ask(s, 'rp_injuries:examine', t) end
local function at(s, x, y, z) FX.players[s].coords = { x = x, y = y or 0, z = z or 30 } end
for s = 1, 3 do join(s) play(s) at(s, s) end hit(1, 'bullet', 'arm_l', 30) eq(#X('GetInjuries', 1), 0, 'vor dem Laden') for s = 1, 3 do hello(s) end
-- Treffer, erfundene Werte
hit(1, 'quatsch', 'arm_l', 30) hit(1, 'bullet', 'nase', 30) hit(1, 'bullet', 'head', 'x') hit(1, 'bullet', 'head', 1) hit(1, {}, {}, {}) eq(#X('GetInjuries', 1), 0, 'Unsinn') hit(1, 'bullet', 'arm_l', 30) hit(1, 'bullet', 'arm_l', 30) local g = X('GetInjuries', 1)[1] eq(g.label, '2 Schusswunden', 'zwei') ok(g.bleeding, 'blutet') ok(X('IsBleeding', 1), 'blutet')
FX.run(1100) hit(1, 'fall', 'head', 50) eq(#X('GetInjuries', 1), 3, 'Bruch und Kopf') FX.run(1100) hit(2, 'blunt', 'torso', 5) eq(X('GetInjuries', 2)[1].kind, 'bruise', 'Prellung') FX.run(1100) for _ = 1, 50 do hit(3, 'bullet', 'head', 5) end eq(X('GetInjuries', 3)[1].label, '9 Schusswunden', 'begrenzt') X('Heal', 3) eq(#X('GetInjuries', 3), 0, 'geheilt')
-- Untersuchen und Behandeln
local v = E(2, 1) eq(v.medic, false, 'kein Medic') eq(#v.injuries, 3, 'alle') at(2, 50) err('weit weg', 'nobody_near', E(2, 1)) err('weit weg', 'nobody_near', T(2, 1, g.id)) at(2, 2) err('kein Verband', 'no_bandage', T(2, 1, g.id)) ex('AddItem', 2, 'bandage', 2) ok(T(2, 1, g.id), 'Verband') eq(ex('GetItemCount', 2, 'bandage'), 1, 'verbraucht') eq(X('IsBleeding', 1), false, 'gestoppt') eq(X('GetInjuries', 1)[1].action, 'Kugel entfernen', 'Kugel')
err('kein Medic', 'need_medic', T(2, 1, g.id)) job[2], duty[2] = 'medic', true ex('AddItem', 2, 'forceps', 1) ex('AddItem', 2, 'suture_kit', 1) ok(T(2, 1, g.id), 'Kugel') eq(ex('GetItemCount', 2, 'forceps'), 1, 'Pinzette bleibt') ok(T(2, 1, g.id), 'nähen') eq(#X('GetInjuries', 1), 2, 'weg') err('doppelt', 'already_done', T(2, 1, g.id))
local fr, co for _, i in ipairs(X('GetInjuries', 1)) do if i.kind == 'fracture' then fr = i else co = i end end err('Schiene fehlt', 'no_splint', T(2, 1, fr.id)) ex('AddItem', 2, 'splint', 1) ok(T(2, 1, fr.id), 'Schiene') ok(X('GetInjuries', 1)[1].minutes == 10, 'heilt') err('fertig', 'already_done', T(2, 1, fr.id)) ex('AddItem', 1, 'painkillers', 2) ok(T(1, 1, co.id), 'selbst Tablette') FX.run(185000) eq(#X('GetInjuries', 1), 1, 'Kopf gut')
-- Abmelden heilt nicht, Zeit schon
leave(1) FX.run(700000) join(1) play(1) hello(1) at(1, 1) eq(#X('GetInjuries', 1), 1, 'noch da') FX.run(600000) eq(#X('GetInjuries', 1), 0, 'geheilt') eq(tonumber(sql('SELECT COUNT(*) n FROM injuries').n), 0, 'Tabelle leer')
-- weggelaufen, gestorben, Verband aus dem Inventar
hit(1, 'blade', 'leg_l', 9) local c = X('GetInjuries', 1)[1] local r CreateT(function() FX.run(0) end) local res = table.pack(pcall(function() local old = FX.players[1].coords local done CreateT(function() coroutine.yield(2000) at(1, 90) end) return T(2, 1, c.id) end)) eq(res[2], false, 'weggelaufen') eq(ex('GetItemCount', 2, 'bandage'), 1, 'nichts verbraucht') at(1, 1)
I.TriggerEvent('rp_inventory:server:used', 1, 'bandage') FX.run(50) eq(X('IsBleeding', 1), false, 'eigener Verband') I.TriggerEvent('rp_characters:server:respawned', 1, { x = 0, y = 0, z = 30 }) FX.run(50) eq(#X('GetInjuries', 1), 0, 'Krankenhaus')
-- Aufnahme
hit(1, 'vehicle', 'torso', 40) err('zu weit', 'too_far', ask(1, 'rp_injuries:reception')) at(1, 296.3, -583.4, 43.2) err('Medic da', 'medic_there', ask(1, 'rp_injuries:reception')) duty[2] = nil local before = core('GetMoney', 1, 'cash') ok(ask(1, 'rp_injuries:reception'), 'Aufnahme') eq(before - core('GetMoney', 1, 'cash'), 400, 'bezahlt') eq(#X('GetInjuries', 1), 0, 'gesund') FX.players[1].health = 200 err('gesund', 'healthy', ask(1, 'rp_injuries:reception'))
ok(not FX.errors, 'keine Fehler') print('OK Verletzungen', pass)
