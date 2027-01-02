-- Client der Minispiele mit nachgebauten Funktionen. Unbekannte Natives liefern nichts und stehen am Ende.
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
local notices = {} function TriggerEvent(n, d) if n == 'rp_inventory:client:notice' then notices[#notices + 1] = d.text end end function TriggerServerEvent(n) sent[#sent + 1] = { n } end function GetCurrentResourceName() return 'rp_minigames' end function GetResourceState() return 'missing' end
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
-- Ab hier: rp_minigames
local made = {} exports = setmetatable({}, { __call = function(_, n, f) made[n] = f end }) promise = { new = function() return { resolve = function(self, v) self.done, self.value = true, v end } end } Citizen = { Await = function(p) while not p.done do Wait(0) end return p.value end }
local inputs = {} local notice = TriggerEvent TriggerEvent = function(n, d) if n == 'rp_minigames:client:input' then inputs[#inputs + 1] = d else notice(n, d) end end
local dead, rag = false, false IsEntityDead = function() return dead end IsPedRagdoll = function() return rag end
local h = assert(io.open('../rp_minigames/client/main.lua')) assert(load(h:read 'a', 'main'))() h:close()
local function eq(a, b, m) if a ~= b then error(m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b), 2) end end
local function cb(n, d) cbs[n](d or {}, function() end) run(100) end
local got local function play() got = nil CreateThread(function() got = made.Play({ title = 'x', steps = { { game = 'water' } } }) end) run(200) end
play() eq(got, false, 'Oberfläche noch nicht da') cb('ready') play() eq(got, nil, 'läuft') eq(focus, true, 'Maus') eq(made.IsPlaying(), true, 'spielt') eq(ui[#ui].data.steps[1].game, 'water', 'Daten')
local second CreateThread(function() second = made.Play({}) end) run(100) eq(second, false, 'nur eines zugleich') cb('done', { ok = true, count = 2 }) eq(got.count, 2, 'Ergebnis') eq(focus, false, 'Maus frei') eq(ui[#ui].action, 'close', 'zu')
play() cb('cancel') eq(got, false, 'abgebrochen') play() dead = true run(200) eq(got, false, 'tot') eq(focus, false, 'frei') play() eq(got, false, 'Tote spielen nicht') dead = false play() rag = true run(200) eq(got, false, 'umgefallen') rag = false
play() cb('input', { level = 3 }) eq(inputs[1].level, 3, 'Eingabe') made.State({ temp = 1 }) eq(ui[#ui].action, 'state', 'Zustand') made.Finish({ ok = true }) run(200) eq(got.ok, true, 'Ende vom Skript') cb('input', { level = 9 }) eq(#inputs, 1, 'danach nichts mehr') cb('done', { ok = true })
play() made.Stop() run(100) eq(got, false, 'gestoppt') play() fire('onResourceStop', 'rp_minigames') eq(focus, false, 'Stopp räumt auf')
local list = {} for k in pairs(unknown) do list[#list + 1] = k end table.sort(list) print('OK. Nicht nachgebaut: ' .. table.concat(list, ' '))
