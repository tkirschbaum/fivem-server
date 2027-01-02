-- Client der Fraktionen mit nachgebauten Funktionen. Unbekannte Natives liefern nichts und stehen am Ende.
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
local notices = {} function TriggerEvent(n, d) if n == 'rp_inventory:client:notice' then notices[#notices + 1] = d.text end end function TriggerServerEvent(n) sent[#sent + 1] = { n } end function GetCurrentResourceName() return 'rp_gangs' end function GetResourceState() return 'missing' end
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
-- Ab hier: rp_gangs
GetResourceState = function() return 'started' end
local wheel, app, sentApp exports = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return function(_, id, def) if k == 'RegisterApp' then app = id.id elseif k == 'RemoveApp' then app = nil elseif k == 'SendAppMessage' then sentApp = def else assert(k == 'Register') wheel = def end return true end end }) end, __call = function() end })
function IsPedInAnyVehicle() return false end function HasModelLoaded() return true end
for _, f in ipairs { 'shared/config', 'client/main', 'client/window', 'client/places', 'client/phone', 'client/fight', 'client/wheel' } do local h = assert(io.open('../rp_gangs/' .. f .. '.lua')) local code = h:read 'a':gsub('`([^`]*)`', 'joaat("%1")') h:close() assert(load(code, f))() end
local function eq(a, b, m) if a ~= b then error(m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b), 2) end end
local function last(action) for i = #ui, 1, -1 do if ui[i].action == action then return ui[i].data end end end
local function press() CreateThread(cmds.fraktionsort) run(200) end
local function nui(n, d) local r CreateThread(function() cbs[n](d or {}, function(x) r = x end) end) run(300) return r end
run(1500) eq(wheel ~= nil, true, 'Rad') eq(wheel.entries({}), false, 'ohne Fraktion nichts') nui('ready')
local L = { { id = 1, x = 300.0, y = 0.0, z = 0.0 } }
fire('rp_gangs:client:state', { lockers = L }) E[ME].pos = vector3(300, 0, 0) run(700) eq(last('hint').text, 'Spinde', 'Fremder an den Spinden')
answers['rp_gangs:lockers'] = { { faction = 1, others = {}, picks = 0, own = false, repair = 150 } } press() eq(focus, true, 'Fenster offen') eq(last('lockers').faction, 1, 'Spinde')
answers['rp_gangs:locker:open'] = { true } eq(nui('ask', { name = 'locker:open', a = 1 }).ok, true, 'öffnen') eq(focus, false, 'Maus frei fürs Inventar') eq(nui('ask', { name = 'locker:open', a = 1 }).ok, false, 'Fenster zu, keine Anfrage')
fire('rp_gangs:client:state', { lockers = L, faction = { id = 1, name = 'Ballas', color = 'purple', invite = true, war = true, stash = true, places = { stash = { x = 100.0, y = 0.0, z = 0.0 }, desk = { x = 200.0, y = 0.0, z = 0.0 }, lockers = { x = 300.0, y = 0.0, z = 0.0 }, control = { x = 400.0, y = 0.0, z = 0.0 } } } })
local count = 0 for _ in pairs(blips) do count = count + 1 end eq(count, 1, 'ein Punkt auf der Karte')
E[ME].pos = vector3(100, 0, 0) run(700) eq(last('hint').text, 'Lager', 'Lager') answers['rp_gangs:stash'] = { false, 'no_right' } press() eq(notices[#notices], 'Das darf dein Rang nicht.', 'Hinweis')
local function props() local n = 0 for e in pairs(E) do if e > 200 then n = n + 1 end end return n end
answers['rp_gangs:control'] = { { faction = {} } } answers['rp_gangs:desk'] = { { faction = {} } } E[ME].pos = vector3(400, 0, 0) run(700) press() eq(last('panel').mode, 'control', 'Kontrollzentrum') eq(#last('panel').map.tiles, 6, 'Karte') run(500) eq(props(), 0, 'kein Tablet')
eq(nui('ask', { name = 'admin:geheim' }).error, 'invalid_data', 'nur Erlaubtes') nui('close') run(300) eq(focus, false, 'frei') E[ME].pos = vector3(200, 0, 0) run(700) press() eq(last('panel').mode, 'desk', 'Cheftisch') nui('close') run(300)
answers['rp_gangs:admin:list'] = { { factions = {} } } fire('rp_gangs:client:open', 'admin') run(500) eq(last('panel').mode, 'admin', 'Verwaltung') eq(props(), 1, 'Tablet in der Hand') nui('close') run(300) eq(props(), 0, 'Tablet weg')
eq(app, 'crew', 'App da') answers['rp_gangs:app'] = { { alias = 'x' } } eq(nui('phone', { name = 'app' }).data.alias, 'x', 'App fragt') eq(nui('phone', { name = 'stash' }).ok, false, 'sonst nichts') fire('rp_gangs:client:chat', { id = 1 }) eq(sentApp, 'chat', 'Nachricht weiter')
local w = wheel.entries({ person = false }) eq(#w, 2, 'Aufnehmen und Gebiet') eq(w[1].off, 'Niemand steht neben dir', 'niemand da') answers['rp_gangs:invite'] = { true } CreateThread(function() wheel.select('invite', { person = 3 }) end) run(200) eq(notices[#notices]:match '^Du hast gefragt' ~= nil, true, 'gefragt')
fire('rp_gangs:client:offer', { name = 'Vagos' }) eq(focus, true, 'Einladung') run(62000) eq(focus, false, 'Einladung abgelaufen')
local function dots() local n = 0 for _ in pairs(blips) do n = n + 1 end return n end
local F = { id = 5, name = 'X', points = { { 0, 0 }, { 400, 0 }, { 400, 400 }, { 0, 400 } }, we = 3, they = 1, share = .5, left = 600 } E[ME].pos = vector3(200, 200, 0) fire('rp_gangs:client:fight', F) eq(last('fight').inside, true, 'drin') eq(dots(), 41, 'Grenze und Versteck') fire('rp_gangs:client:fight', F) eq(dots(), 41, 'nicht doppelt') E[ME].pos = vector3(900, 0, 0) fire('rp_gangs:client:fight', F) eq(last('fight').inside, false, 'draußen') fire('rp_gangs:client:fight', false) eq(dots(), 1, 'weg') fire('rp_gangs:client:fight', F) run(20000) eq(dots(), 1, 'Server weg')
answers['rp_gangs:take'] = { false, 'too_few' } CreateThread(function() wheel.select('take', {}) end) run(200) eq(notices[#notices]:match '3 von euch' ~= nil, true, 'zu wenige')
fire('rp_core:client:characterUnloaded') run(700) eq(next(blips), nil, 'Karte leer') eq(last('hint'), false, 'kein Hinweis') eq(app, nil, 'App weg')
local names = {} for k in pairs(unknown) do names[#names + 1] = k end table.sort(names) print('OK. Nicht nachgebaut: ' .. table.concat(names, ' '))
