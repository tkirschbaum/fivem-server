-- Client von rp_housing mit nachgebauten Funktionen. Unbekannte Natives liefern nichts und stehen am Ende.
local V = {} V.__sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, a.z - b.z) end V.__len = function(a) return math.sqrt(a.x ^ 2 + a.y ^ 2 + a.z ^ 2) end V.__index = V
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
local threads, ui, cbs, ev, cmds, sent, now, focus, net = {}, {}, {}, {}, {}, {}, 0, false, {}
function CreateThread(f) threads[#threads + 1] = { co = coroutine.create(f), at = now } end function Wait(ms) coroutine.yield(math.max(ms or 0, 1)) end GetGameTimer = function() return now end
local function run(ms) local stop = now + (ms or 1500) while now < stop do now = now + 50 for i = 1, #threads do local t = threads[i] if t.at <= now and coroutine.status(t.co) ~= 'dead' then local ok, w = coroutine.resume(t.co) if not ok then error(debug.traceback(t.co, w)) end t.at = now + (w or 0) end end end end
local answers = {}
Core = { IsCharacterLoaded = function() return true end, Await = function(n, ...) sent[#sent + 1] = { n, ... } Wait(50) local a = answers[n] if type(a) == 'function' then a = a(...) end return table.unpack(a or { false, 'timeout' }) end }
function RegisterNUICallback(n, f) cbs[n] = f end function RegisterNetEvent(n, f) if f then ev[n] = ev[n] or {} table.insert(ev[n], f) end end AddEventHandler = RegisterNetEvent
local function fire(n, ...) local a = { ... } for _, f in ipairs(ev[n] or {}) do CreateThread(function() f(table.unpack(a)) end) end run(100) end
function RegisterCommand(n, f) cmds[n] = f end function SendNUIMessage(m) ui[#ui + 1] = m end function SetNuiFocus(a) focus = a end function IsNuiFocused() return focus end
local notices = {} function TriggerEvent(n, d) if n == 'rp_inventory:client:notice' then notices[#notices + 1] = d.text end end function TriggerServerEvent(n) net[#net + 1] = n end function GetCurrentResourceName() return 'rp_housing' end function GetResourceState() return 'started' end
local me, dead, interior, floor, faded, car, key = vector3(0, 0, 30), false, 5, true, false, false, false
function PlayerPedId() return 1 end function GetEntityCoords() return me end function IsEntityDead() return dead end function IsPedInAnyVehicle() return car end function IsPauseMenuActive() return false end function DoesCamExist() return false end
function SetEntityCoords(_, x, y, z) me = vector3(x, y, floor and z + 1 or z - 20) end function HasCollisionLoadedAroundEntity() return true end function GetInteriorAtCoords() return interior end function DoScreenFadeOut() faded = true end function DoScreenFadeIn() faded = false end function IsScreenFadedIn() return not faded end
function IsIplActive() return false end function GetShapeTestResult() return 2, 0, vector3(0, 0, 0) end local cams = 0 function CreateCamWithParams() cams = cams + 1 return 9 end function DestroyCam() cams = cams - 1 end function IsDisabledControlJustPressed(_, c) return key and c == 73 end
local blips, nb = {}, 0 function AddBlipForCoord() nb = nb + 1 blips[nb] = true return nb end function RemoveBlip(b) assert(blips[b], 'Blip doppelt weg') blips[b] = nil end
local unknown = {} setmetatable(_G, { __index = function(_, k) if type(k) == 'string' and k:match '^[A-Z][a-z]+[A-Z]' then unknown[k] = true return function() end end end })
local app, garage exports = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return function(_, a) if k == 'RegisterApp' then app = a.id elseif k == 'RemoveApp' then app = nil elseif k == 'OpenGarage' then garage = a end return true end end }) end })
for _, f in ipairs { 'shared/config', 'shared/places', 'client/main', 'client/inside', 'client/world', 'client/phone' } do local h = assert(io.open('../rp_housing/' .. f .. '.lua')) assert(load(h:read 'a', f))() h:close() end
local function eq(a, b, m) if a ~= b then error(m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b), 2) end end
local function last(action) for i = #ui, 1, -1 do if ui[i].action == action then return ui[i].data end end end
local function press(ms) CreateThread(cmds.wohnung) run(ms or 300) end
local function nui(n, d, ms) local r CreateThread(function() cbs[n](d or {}, function(x) r = x end) end) run(ms or 300) return r end
local function near(p, m) eq(math.abs(me.x - p.x) < 1 and math.abs(me.y - p.y) < 1, true, m) end
local D = Config.Houses[1].door run(1500) eq(net[1], 'rp_housing:server:hello', 'meldet sich') nui('ready')
fire('rp_housing:client:state', { places = { doors = { { id = 'grove1', label = 'Grove Street 1', pos = D }, { id = 'rockford', label = 'South Rockford Drive', building = true, pos = { x = 900.0, y = 0.0, z = 30.0 } } }, rooms = Config.Interiors }, own = { { place = 'grove1', door = 'grove1', label = 'Grove Street 1' } } })
local n = 0 for _ in pairs(blips) do n = n + 1 end eq(n, 2, 'Punkte auf der Karte') eq(app, 'home', 'App')
me = vector3(D.x, D.y, D.z) run(700) eq(last('hint').text, 'Grove Street 1', 'Hinweis') answers['rp_housing:door'] = { { id = 'grove1', homes = {} } } press() eq(focus, true, 'Fenster') eq(last('door').id, 'grove1', 'Tür') eq(nui('ask', { name = 'quatsch' }).error, 'invalid_data', 'nur Erlaubtes')
-- Hinein und hinaus
answers['rp_housing:enter'] = { { room = 'small', label = 'Grove Street 1', place = 'grove1' } } nui('go', { name = 'enter', id = 'grove1' }, 3000) near(Config.Interiors.small.exit, 'drinnen') eq(focus, false, 'Maus frei') eq(faded, false, 'Bild wieder da') run(700) eq(last('hint').text, 'Rausgehen', 'Ausgang')
local S = Config.Interiors.small.stash me = vector3(S.x, S.y, S.z) run(700) eq(last('hint').text, 'Lager', 'Lager') answers['rp_housing:storage'] = { { stash = true, safe = false } } answers['rp_housing:stash'] = { true } press() eq(sent[#sent][1], 'rp_housing:stash', 'gleich offen') answers['rp_housing:storage'] = { { stash = true, safe = true } } press() eq(focus, true, 'Auswahl') eq(nui('ask', { name = 'stash', a = true }).ok, true, 'Tresor') eq(focus, false, 'Maus frei fürs Inventar') answers['rp_housing:storage'] = { { stash = false, safe = false } } press() eq(notices[#notices], 'Das gehört dir nicht.', 'Gast')
fire('rp_housing:client:bell', { from = 2, text = 'Hallo', seconds = 30 }) eq(last('bell').from, 2, 'Klingel') run(32000) eq(focus, false, 'klingelt nicht ewig')
-- Kamera
answers['rp_housing:camera'] = { { pos = D, label = 'x', seconds = 60 } } nui('phone', { name = 'camera', a = 'grove1' }, 2500) eq(cams, 1, 'Kamera an') eq(last('hint').key, 'X', 'beenden mit X') key = true run(200) key = false eq(cams, 0, 'aus') eq(net[#net], 'rp_housing:server:cameraEnd', 'Server weiß es') nui('phone', { name = 'camera', a = 'grove1' }, 2500) run(61000) eq(cams, 0, 'nach 60 Sekunden aus') answers['rp_housing:camera'] = { false, 'no_alarm' } nui('phone', { name = 'camera' }) eq(notices[#notices], 'Hier gibt es keine Alarmanlage.', 'ohne Alarm')
local E = Config.Interiors.small.exit me = vector3(E.x, E.y, E.z) run(700) answers['rp_housing:leave'] = { D } press(1500) near(D, 'draußen') run(700) eq(last('hint').text, 'Grove Street 1', 'wieder an der Tür')
-- Innenraum fehlt oder hat keinen Boden
interior = 0 answers['rp_housing:door'] = { { id = 'grove1' } } press() nui('go', { name = 'enter', id = 'grove1' }, 7000) near(D, 'bleibt draußen') eq(notices[#notices]:match 'Innenraum fehlt' ~= nil, true, 'Hinweis') eq(faded, false, 'kein schwarzes Bild') interior = 5 floor = false CreateThread(function() Inside.enter('enter', 'grove1') end) run(1100) floor = true run(4000) near(D, 'kein Boden, zurück') eq(Inside.current(), nil, 'draußen')
answers['rp_housing:enter'] = { false, 'locked' } CreateThread(function() Inside.enter('enter', 'grove1') end) run(1500) eq(notices[#notices], 'Abgeschlossen.', 'zu') eq(faded, false, 'Bild da')
-- Abgeführt, hinausgeworfen, weggebracht
fire('rp_housing:client:moved', { room = 'motel', label = 'x', place = 'y' }) run(3000) near(Config.Interiors.motel.exit, 'mitgenommen') fire('rp_housing:client:out', D) run(1500) near(D, 'hinaus') fire('rp_housing:client:moved', { room = 'motel', label = 'x', place = 'y' }) run(3000) me = vector3(1700, 2500, 45) run(1500) eq(Inside.current(), nil, 'Gefängnis')
me = vector3(D.x, D.y, D.z) run(500) press() nui('go', { name = 'garage', id = 'grove1' }) eq(garage, 'haus:grove1', 'Garage') dead = true run(700) eq(last('hint'), false, 'tot: kein Hinweis') dead = false
fire('rp_core:client:characterUnloaded') run(500) eq(app, nil, 'App weg') fire('onResourceStop', 'rp_housing') eq(next(blips), nil, 'Karte leer')
local names = {} for k in pairs(unknown) do names[#names + 1] = k end table.sort(names) print('OK. Nicht nachgebaut: ' .. table.concat(names, ' '))
