-- Kurzer Lauf des Clients mit nachgebauten Funktionen. Unbekannte Natives liefern nichts und werden am Ende geprüft.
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
local notices = {} function TriggerEvent(n, d) if n == 'rp_inventory:client:notice' then notices[#notices + 1] = d.text end end function TriggerServerEvent(n) sent[#sent + 1] = { n } end function GetCurrentResourceName() return 'rp_emergency' end function GetResourceState() return 'missing' end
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
-- Ab hier: rp_emergency
Core.GetCharacter = function() return { id = 1, gender = 'male' } end
GetResourceState = function() return 'started' end
local called = {} exports = setmetatable({}, { __index = function(_, r) return setmetatable({}, { __index = function(_, n) return function(_, ...) called[#called + 1] = { r .. '.' .. n, ... } end end }) end })
local function did(n, v) for i = #called, 1, -1 do if called[i][1] == n then return v == nil or called[i][2] == v end end return false end
local localEv = TriggerEvent TriggerEvent = function(n, ...) localEv(n, ...) if n ~= 'rp_inventory:client:notice' then called[#called + 1] = { n, ... } end end
local dead, attached, keys = false, nil, {} function IsEntityDead(e) return e == ME and dead end function SetTimeout(ms, f) CreateThread(function() Wait(ms) f() end) end
function IsEntityAttached(e) return attached ~= nil end function IsEntityAttachedToEntity(_, o) return attached == o end function AttachEntityToEntity(_, o) attached = o end function DetachEntity() attached = nil end
function IsControlPressed(_, c) return keys[c] == true end IsControlJustPressed = IsControlPressed IsDisabledControlPressed, IsDisabledControlJustPressed = no, no
function PlayerId() return 0 end function GetActivePlayers() return { 0, 7 } end function GetPlayerPed(p) return p == 0 and ME or 2 end function GetPlayerServerId(p) return p end function GetPlayerFromServerId(s) return s end
function SetEntityCoords(e, x, y, z) E[e].pos = vector3(x, y, z + 1) end function GetStreetNameAtCoord() return 5 end function NetworkGetEntityIsNetworked() return true end function NetworkGetNetworkIdFromEntity(e) return e + 1000 end
function GetNumberOfPedDrawableVariations() return 500 end local torso = 0 function SetPedComponentVariation(_, c, s) if c == 11 then torso = s end end function GetPedDrawableVariation() return torso end function GetVehicleModelNumberOfSeats() return 4 end function Entity(e) return { state = E[e].state or {} } end function DoesCamExist() return false end RegisterNUICallback = function(n, f) cbs[n] = f end
E[2] = { pos = vector3(900, 0, 0) } E[CAR] = { pos = vector3(2000, 0, 0), state = { rpVehicle = { id = -5 } } } objects = { CAR }
local src for _, f in ipairs { 'shared/config', 'client/main', 'client/station', 'client/police', 'client/wheel', 'client/mdt', 'client/medic' } do local h = assert(io.open('../rp_emergency/' .. f .. '.lua')) src = h:read 'a':gsub('`([%w_]+)`', 'joaat("%1")') h:close() assert(load(src, '@' .. f))() end
local function last(a) for i = #ui, 1, -1 do if ui[i].action == a then return ui[i].data end end end local function me(x, y, z) E[ME].pos = vector3(x, y, z) run(700) end local function is(a, b) assert(a == b, tostring(a) .. ' statt ' .. tostring(b)) end
local function press(c) CreateThread(cmds[c]) run(700) end local function asked(n) for i = #sent, 1, -1 do if sent[i][1] == n then return sent[i] end end end local function ask(d) local r CreateThread(function() cbs.ask(d, function(x) r = x end) end) run(700) return r end
local function click(n, d) local r CreateThread(function() cbs[n](d or {}, function(x) r = x end) end) run(400) return r end
click 'ready' run(1000) assert(asked 'rp_emergency:server:hello') assert(did('rp_characters.SetDeathHandled', true))
local L = Config.Departments.police.locker me(L.x, L.y, L.z) assert(not last 'hint') local job for _, c in ipairs(called) do if c[1] == 'rp_wheel.Register' then assert(c[2] == 'job') job = c[3] end end assert(job) is(job.entries({}), false)
fire('rp_jobs:client:job', { name = 'police', duty = false }) run(500) is(last('hint').text, 'Polizei: Umkleide') press 'einsatz' assert(not focus) is(select(2, job.entries({})), 'Du bist nicht im Dienst')
answers['rp_emergency:locker'] = { { label = 'Polizei' } } press 'dienst' assert(focus) is(asked('rp_emergency:locker')[2], 'locker') is(last('locker').label, 'Polizei') answers['rp_emergency:duty'] = { true } is(click('outfit', { name = 'uniform' }).ok, true) is(asked('rp_emergency:duty')[2], true) is(click 'uniformState'.data.on, true) click 'close' assert(not focus)
fire('rp_jobs:client:job', { name = 'police', duty = true }) is(click('outfit', { name = 'uniform' }).ok, true) for _, place in ipairs { 'armory', 'desk' } do local P = Config.Departments.police[place] me(P.x, P.y, P.z) press 'dienst' is(asked('rp_emergency:locker')[2], place) click 'close' end me(L.x, L.y, L.z)

-- Rad: öffnen, Person erkennen, laufen, wählen
local ctx = { person = false, vehicle = false } local function wheel(id, list) for _, e in ipairs(list or job.entries(ctx)) do if e.id == id then return e end if e.entries then local found = wheel(id, e.entries) if found then return found end end end end local function choose(id) CreateThread(function() job.select(id, ctx) end) run(400) end
answers['rp_emergency:person'] = { { id = 7, cuffed = true, license = true } } is(wheel 'cuff'.off, 'Niemand steht neben dir') is(wheel 'mdt'.off, nil) is(wheel 'car'.off, 'Kein Fahrzeug in der Nähe') ctx.person = 7 is(wheel 'cuff'.off, 'Einen Moment …') run(100) is(wheel 'cuff'.off, nil) is(wheel 'cuff'.label, 'Handschellen abnehmen') is(wheel 'search'.off, nil) is(wheel 'seat'.off, 'Kein Fahrzeug in der Nähe') assert(wheel 'license' and wheel 'identify')
answers['rp_emergency:cuff'] = { false, 'no_handcuffs' } choose 'cuff' assert(notices[#notices]:find 'Waffenkammer') is(asked('rp_emergency:cuff')[2], 7)
answers['rp_emergency:person'] = { { id = 7, cuffed = false } } run(2500) job.entries(ctx) run(100) is(wheel 'search'.off, 'Erst Handschellen anlegen') is(wheel 'cuff'.off, nil) assert(not wheel 'license')
answers['rp_emergency:search'] = { { items = {}, cash = 5 } } choose 'search' assert(focus) is(last('tools').page, 'search') is(last('tools').person, 7) click 'close'
ctx.vehicle = 1100 is(wheel 'car'.off, nil) answers['rp_emergency:vehicle:impound'] = { true } choose 'fee:2' is(asked('rp_emergency:vehicle:impound')[2], 1100) is(asked('rp_emergency:vehicle:impound')[3].fee, 500)
choose 'mdt' assert(focus) is(#last('mdt').map.tiles, 6) is(last('mdt').map.tiles[6].url, 'https://nui-img/minimap_2_1/minimap_2_1') is(ask({ name = 'mdt:units' }).error, 'timeout') click 'close' assert(not focus)
fire('rp_emergency:client:ticket', { id = 4 }) run(300) assert(focus) is(last('ticket').id, 4) is(ask({ name = 'ticket:pay', a = 4 }).error, 'invalid_data') click 'close' assert(not focus)
fire('rp_emergency:client:ticket', { id = 4 }) run(300) assert(focus) dead = true run(700) assert(not focus) dead = false run(700) E[2].pos = vector3(900, 0, 0) assert(not did 'rp_hud.SetHidden' or called[#called][2] ~= true)
answers['rp_emergency:vehicle'] = { { x = 1, y = 2, label = 'Streifenwagen', plate = 'LSPD 001' } } press 'dienst' click('vehicle', { model = 'police' }) is(#asked('rp_emergency:vehicle')[3], 10) assert(not focus and notices[#notices]:find 'LSPD 001')
-- abstellen
local G = Config.Departments.police.garage E[CAR].pos = vector3(G.x, G.y, G.z) E[ME].inCar, E[ME].seat = CAR, -1 me(G.x, G.y, G.z) is(last('hint').text, 'Dienstwagen abstellen') answers['rp_emergency:vehicle:return'] = { true } press 'dienst' assert(notices[#notices]:find 'abgestellt') E[ME].inCar, E[ME].seat = nil, nil
-- Notruf
fire('rp_emergency:client:call', { id = 1, title = 'Notruf', text = 'Hilfe', x = 5, y = 6, z = 7 }) is(last('call').street, 'Teststraße') press 'notrufroute' is(last 'call', false) fire('rp_emergency:client:call', { id = 1, title = 'Notruf', text = 'Hilfe', x = 5, y = 6, z = 7 })
fire('rp_jobs:client:job', { name = 'police', duty = false }) is(click 'uniformState'.data.on, false) assert(did 'rp_characters:client:modelApplied')
-- Handschellen, führen, einsteigen
fire('rp_emergency:client:cuffed', true) assert(did('rp_inventory.SetWeaponsBlocked', true)) assert(did('rp_wheel.SetBlocked', true)) fire('rp_emergency:client:escort', 7) run(500) is(attached, 2) E[CAR].pos = vector3(0, 0, 0) fire('rp_emergency:client:seat', 7) is(attached, nil) is(E[ME].inCar, CAR) is(E[ME].seat, 2)
fire('rp_emergency:client:seat', false) is(E[ME].inCar, nil) SetPedIntoVehicle(ME, CAR, -1) run(200) is(E[ME].inCar, nil) fire('rp_emergency:client:cuffed', false) assert(did('rp_wheel.SetBlocked', false)) assert(did('rp_inventory.SetWeaponsBlocked', false))
-- Haft
local cell = Config.Jail.cells[1] fire('rp_emergency:client:jail', { cell = cell, seconds = 60, reason = 'Mord' }) run(700) is(E[ME].pos.x, cell.x) me(cell.x + 9, cell.y, cell.z) is(E[ME].pos.x, cell.x) assert(last('jail').seconds > 50) fire('rp_emergency:client:jail', false) is(E[ME].pos.x, Config.Jail.release.x) is(last 'jail', false) run(700) is(E[ME].pos.x, Config.Jail.release.x)
-- Bewusstlos: erst warten, dann halten
answers['rp_emergency:down'] = { { medics = 1, wait = 30 } } answers['rp_emergency:help'] = { true } dead = true run(1500) is(last('down').medics, 1) keys[47] = true run(200) keys[47] = nil run(300) is(last('down').called, true) keys[38] = true run(5000) assert(not did 'rp_characters.Respawn') keys[38] = nil run(27000) is(last('down').left, 0) keys[38] = true run(800) keys[38] = nil run(300) assert(not did 'rp_characters.Respawn') keys[38] = true run(2500) assert(did 'rp_characters.Respawn') keys[38] = nil dead = false run(1000) is(last 'down', false)
dead = true run(1500) assert(last 'down') dead = false run(600) is(last 'down', false) fire('rp_emergency:client:revive', 150) assert(did('rp_characters.Revive', 150)) fire('rp_emergency:client:treat', 'revive', 500) run(800)
fire 'rp_core:client:characterUnloaded' fire('onResourceStop', 'rp_emergency')
local names = {} for k in pairs(unknown) do names[#names + 1] = k end table.sort(names) print(table.concat(names, ' ')) print 'OK Client'
