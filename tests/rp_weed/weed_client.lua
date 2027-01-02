-- Client des Hanfanbaus mit nachgebauten Funktionen. Unbekannte Natives liefern nichts und stehen am Ende.
local V = {} V.__sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, (a.z or 0) - (b.z or 0)) end V.__len = function(a) return math.sqrt(a.x ^ 2 + a.y ^ 2 + a.z ^ 2) end
V.__index = function(t, k) if k == 'xy' then return vector3(t.x, t.y, 0) end end function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
local threads, ui, cbs, ev, cmds, sent, now, focus = {}, {}, {}, {}, {}, {}, 0, false
function CreateThread(f) threads[#threads + 1] = { co = coroutine.create(f), at = now } end function Wait(ms) coroutine.yield(math.max(ms or 0, 1)) end GetGameTimer = function() return now end
local function run(ms) local stop = now + (ms or 1500) while now < stop do now = now + 50 for i = 1, #threads do local t = threads[i] if t.at <= now and coroutine.status(t.co) ~= 'dead' then local ok, w = coroutine.resume(t.co) if not ok then error(debug.traceback(t.co, w)) end t.at = now + (w or 0) end end end end
local answers = {}
Core = { IsCharacterLoaded = function() return true end, Await = function(n, ...) sent[#sent + 1] = { n, ... } local a = answers[n] if type(a) == 'function' then a = a(...) end return table.unpack(a or { false, 'timeout' }) end }
function joaat(s) local h = 0 for i = 1, #s do h = (h * 31 + s:byte(i)) % 2 ^ 31 end return math.tointeger(h) end
function RegisterNUICallback(n, f) cbs[n] = f end function RegisterNetEvent(n, f) if f then ev[n] = ev[n] or {} table.insert(ev[n], f) end end AddEventHandler = RegisterNetEvent function fire(n, ...) for _, f in ipairs(ev[n] or {}) do local a = { ... } CreateThread(function() f(table.unpack(a)) end) end run(100) end
function RegisterCommand(n, f) cmds[n] = f end function SendNUIMessage(m) ui[#ui + 1] = m end function SetNuiFocus(a) focus = a end function IsNuiFocused() return focus end function RegisterKeyMapping() end
local notices = {} function TriggerEvent(n, d) if n == 'rp_inventory:client:notice' then notices[#notices + 1] = d.text end end function TriggerServerEvent(n) sent[#sent + 1] = { n } end function GetCurrentResourceName() return 'rp_weed' end function GetResourceState() return 'missing' end
-- kleine Welt: 1 = Spieler, 100 = Arbeitsfahrzeug
local ME, CAR, E, nextE = 1, 100, {}, 200 E[ME] = { pos = vector3(0, 0, 0) }
local no = function() return false end for _, n in ipairs { 'DoesCamExist','IsPauseMenuActive','IsEntityDead' } do _G[n] = no end
function PlayerPedId() return ME end function GetEntityCoords(e) return assert(E[e], 'Entity fehlt').pos end function DoesEntityExist(e) return E[e] ~= nil end function GetEntityModel(e) return E[e].model end function DeleteEntity(e) E[e] = nil end
function GetVehiclePedIsIn(p) return E[p].inCar or 0 end function IsPedInAnyVehicle(p) return E[p].inCar ~= nil end function IsPedInVehicle(p, c) return E[p].inCar == c end function GetEntitySpeed(e) return E[e].speed or 0 end function GetPedInVehicleSeat(c, s) for e, d in pairs(E) do if d.inCar == c and d.seat == s then return e end end return 0 end
function NetworkDoesNetworkIdExist(i) return i == 7 and E[CAR] ~= nil end function NetworkGetEntityFromNetworkId() return CAR end function IsVehicleSeatFree(c, s) return GetPedInVehicleSeat(c, s) == 0 end function IsPedAPlayer(p) return E[p].player == true end
function GetModelDimensions() return vector3(-1, -4, -1), vector3(1, 4, 1) end function GetOffsetFromEntityInWorldCoords(e, x, y, z) local p = E[e].pos return vector3(p.x + x, p.y + y, p.z + z) end
local function make(model, x, y, z) nextE = nextE + 1 E[nextE] = { pos = vector3(x, y, z), model = model } return nextE end function CreateObject(m, x, y, z) return make(m, x, y, z) end function CreatePed(_, m, x, y, z) return make(m, x, y, z) end function IsEntityAttached() return false end
function TaskEnterVehicle(p, c, _, s) E[p].inCar, E[p].seat = c, s end function TaskLeaveVehicle(p) E[p].inCar, E[p].seat = nil, nil end function SetPedIntoVehicle(p, c, s) TaskEnterVehicle(p, c, 0, s) end
local objects = {} function GetGamePool() return objects end function HasModelLoaded() return true end HasAnimDictLoaded = HasModelLoaded IsScreenFadedIn = HasModelLoaded function IsEntityPlayingAnim() return true end function GetSafeCoordForPed() return false end
local blips, nb = {}, 0 function AddBlipForCoord(x, y, z) nb = nb + 1 blips[nb] = { x = x } return nb end function RemoveBlip(b) assert(blips[b], 'Blip doppelt weg') blips[b] = nil end function GetStreetNameFromHashKey() return 'Teststraße' end function GetNthClosestVehicleNodeWithHeading(x, y, z) return true, vector3(x, y, z), 0.0 end
local unknown = {} setmetatable(_G, { __index = function(_, k) if type(k) == 'string' and k:match '^[A-Z][a-z]+[A-Z]' then unknown[k] = true return function() end end end })
-- Ab hier: rp_weed
GetResourceState = function() return 'started' end
local wheel, played local outcome = function(d) return { ok = true, count = d.steps[1].count or 0, scores = {} } end exports = setmetatable({}, { __index = function(_, res) if res == 'rp_minigames' then return { Play = function(_, d) played = d Wait(500) return outcome(d) end } end return setmetatable({}, { __index = function(_, k) return function(_, id, def) assert(k == 'Register' and id == 'weed') wheel = def end end }) end, __call = function() end })
function IsPedInAnyVehicle() return false end function IsModelInCdimage(m) return m ~= joaat('bkr_prop_weed_bucket_open_01a') end CreateObjectNoOffset = function(m, x, y, z) return CreateObject(m, x, y, z) end SetEntityCoordsNoOffset = function(e, x, y, z) E[e].pos = vector3(x, y, z) end
V.__add = function(a, b) return vector3(a.x + b.x, a.y + b.y, a.z + b.z) end V.__mul = function(a, n) return vector3(a.x * n, a.y * n, a.z * n) end
GetGameplayCamRot = function() return vector3(-45, 0, 0) end GetGameplayCamCoord = function() return E[ME].pos end local ground, flat = vector3(0, 0, 0), 1.0 StartExpensiveSynchronousShapeTestLosProbe = function() return 1 end GetShapeTestResult = function() return 2, ground and 1 or 0, ground, vector3(0, 0, flat), 0 end GetEntityHeading = function() return 90.0 end
for _, f in ipairs { 'shared/config', 'shared/plant', 'client/main', 'client/pots', 'client/place', 'client/wheel' } do local h = assert(io.open('../rp_weed/' .. f .. '.lua')) local code = h:read 'a' h:close() assert(load(code, f))() end
local function eq(a, b, m) if a ~= b then error(m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b), 2) end end
local function hint() for i = #ui, 1, -1 do if ui[i].action == 'hint' then return ui[i].data end end end
local function press(c) CreateThread(cmds[c or 'pflanze']) run(150) end
local function models() local t = {} for e, d in pairs(E) do if e > 200 then t[#t + 1] = d.model end end return t end
cbs.ready({}, function() end) E[ME].pos = vector3(0, 0, 1) run(1500) eq(sent[1][1], 'rp_weed:server:hello', 'meldet sich') eq(wheel.entries(), false, 'kein Topf, kein Rad')
-- Aufstellen: mehrere hintereinander
answers['rp_weed:place'] = { true, 1 } ground = vector3(1, 1, 0) fire('rp_weed:client:use', 'place', 3) run(300) eq(hint().text, 'Abstellen', 'Hinweis') eq(#models(), 1, 'Vorschau') eq(models()[1], joaat('prop_bucket_02a'), 'Ersatzmodell, wenn es das erste nicht gibt') press() eq(sent[#sent][2], 1, 'x') eq(sent[#sent][4], 0, 'Boden') eq(State.mode, 'place', 'es geht weiter')
flat = 0.1 run(200) eq(hint().text, nil, 'Wand') local n = #sent press() eq(#sent, n, 'keine Anfrage') flat = 1.0 ground = vector3(9, 0, 0) run(200) press() eq(#sent, n, 'zu weit') ground = vector3(1, 1, 0) run(200) answers['rp_weed:place'] = { true, 0 } press() run(300) eq(State.mode, nil, 'letzter Topf') eq(#models(), 0, 'Vorschau weg')
fire('rp_weed:client:use', 'place', 3) run(300) press 'pflanze_abbrechen' run(300) eq(State.mode, nil, 'abgebrochen') eq(#models(), 0, 'weg') eq(hint(), false, 'Hinweis weg')
-- Topf vor einem, wachsen, gießen, ernten
local function pot(t) local p = { id = 7, x = 1, y = 0, z = 0, h = 0, planted = false, goal = 0, grown = 0, water = 0, dry = 0, lost = 0, idle = 0 } for k, v in pairs(t or {}) do p[k] = v end return p end
fire('rp_weed:client:view', { pot(), pot { id = 8, x = 40 }, pot { id = 9, x = 100 } }, 0) run(1500) eq(#models(), 2, 'nur die nahen') eq(hint().text, 'Einpflanzen', 'leer') eq(wheel.entries()[1].id, 'take', 'mitnehmen') eq(#wheel.entries(), 1, 'kein Polizist') fire('rp_jobs:client:job', { name = 'police', duty = true }) eq(wheel.entries()[2].id, 'seize', 'Polizei')
answers['rp_weed:begin'] = { false, 'no_soil' } press() run(500) eq(notices[#notices], 'Dir fehlt Blumenerde. Die gibt es im Baumarkt.', 'Erde') answers['rp_weed:begin'] = { true, { buds = 4, big = false } } answers['rp_weed:do'] = { true } press() eq(sent[#sent][3], 'plant', 'einpflanzen') eq(#played.steps, 3, 'drei Minispiele') local before = #sent press() eq(#sent, before, 'nicht doppelt') run(2500) eq(State.mode, nil, 'fertig')
fire('rp_weed:client:pot', pot { planted = true, goal = 7200, water = 3600 }) run(500) eq(hint().text, nil, 'nichts zu tun') eq(hint().status, 'Reif in 2 Std.', 'Zustand') eq(wheel.entries()[1].id, 'clear', 'herausreißen') local m1 = {} for _, m in ipairs(models()) do m1[m] = true end eq(m1[joaat('bkr_prop_weed_01_small_01c')], true, 'klein') run(1900000) eq(hint().text, 'Gießen', 'halb leer') run(1800000) eq(hint().status, 'Braucht Wasser', 'trocken') m1 = {} for _, m in ipairs(models()) do m1[m] = true end eq(m1[joaat('bkr_prop_weed_01_small_01a')], true, 'gewachsen')
fire('rp_weed:client:pot', pot { planted = true, goal = 7200, grown = 7200 }) run(1200) eq(hint().text, 'Ernten', 'reif') answers['rp_weed:do'] = { true, 4 } press() run(700) eq(sent[#sent][4].count, 4, 'Ergebnis gemeldet') eq(notices[#notices], '4 Blüten geerntet.', 'Ernte') run(2500)
fire('rp_weed:client:gone', 7) run(500) eq(hint(), false, 'weg') eq(#models(), 1, 'Objekt weg')
-- andere Dimension
fire('rp_weed:client:view', {}, 4) run(1200) eq(#models(), 0, 'andere Dimension')
-- Abpacken, bis nichts mehr da ist, und Kanne füllen
answers['rp_weed:pack'] = { true, 3 } answers['rp_weed:packed'] = { true, 3 } fire('rp_weed:client:use', 'pack', 1) run(1500) eq(notices[#notices], '3 Tütchen abgepackt.', 'Meldung') eq(State.mode, nil, 'fertig') local was = #sent outcome = function() return false end fire('rp_weed:client:use', 'pack', 1) run(1500) eq(#sent, was + 1, 'abgebrochen, nichts gemeldet') eq(State.mode, nil, 'wieder frei')
answers['rp_weed:fill'] = { true, 20 } fire('rp_weed:client:use', 'fill', 5) eq(notices[#notices], 'Die Gießkanne reicht jetzt für 20 Pflanzen.', 'Kanne')
-- Abmelden und Stoppen räumen auf
fire('rp_weed:client:view', { pot() }, 0) run(1200) eq(#models(), 1, 'da') fire('onResourceStop', 'rp_weed') eq(#models(), 0, 'aufgeräumt')
-- Große Pflanzen: Die Maße reichen 3 Meter unter den Topf (Nullpunkt = Unterkante), oder der Topf hängt 3,5 Meter über dem Nullpunkt
local SIZE, REAL = {}, {} local lrg = joaat('bkr_prop_weed_lrg_01b')
GetModelDimensions = function(m) return vector3(-1, -1, SIZE[m] or -0.2), vector3(1, 1, 2) end
StartExpensiveSynchronousShapeTestLosProbe = function(_, _, _, _, _, _, flags) return flags end
local solid = true GetShapeTestResult = function() if solid then for e, d in pairs(E) do if REAL[d.model] then return 2, 1, vector3(0, 0, d.pos.z + REAL[d.model]), vector3(0, 0, -1), e end end end return 2, 0, vector3(0, 0, 0), vector3(0, 0, 0), 0 end
local function height(m) for e, d in pairs(E) do if e > 200 and d.model == m then return d.pos.z end end end
local function grown(id, x) return pot { id = id, x = x, planted = true, goal = 7200, grown = 7200 } end
local function fresh() fire('rp_weed:client:view', {}, 0) run(1200) end
for _, case in ipairs { { -3.0, 0.0, true, 0.0 }, { 0.0, 3.5, true, -3.5 }, { -3.0, nil, false, 0.0 } } do
    fresh() fire('onResourceStop', 'rp_weed') local h = assert(io.open('../rp_weed/client/pots.lua')) local code = h:read 'a' h:close() assert(load(code, 'pots'))()
    SIZE[lrg], REAL[lrg], solid = case[1], case[2], case[3] fire('rp_weed:client:view', { grown(21, 1) }, 0) run(2500) eq(height(lrg), case[4], 'steht am Boden') run(3000) eq(height(lrg), case[4], 'bleibt dort') end
local list = {} for k in pairs(unknown) do list[#list + 1] = k end table.sort(list) print('OK. Nicht nachgebaut: ' .. table.concat(list, ' '))
