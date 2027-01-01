-- Kurzer Lauf des Clients mit nachgebauten Funktionen
local V = {} V.__index = V V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end V.__len = function(a) return math.sqrt(a.x ^ 2 + a.y ^ 2 + a.z ^ 2) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
local threads, ui, cbs, ev, cmds, atm, pos, focus, sent, scenario = {}, {}, {}, {}, {}, 0, vector3(0, 0, 0), false, {}, nil
function CreateThread(f) threads[#threads + 1] = coroutine.create(f) end function Wait() coroutine.yield() end
local function run(n) for _ = 1, n or 5 do for _, t in ipairs(threads) do if coroutine.status(t) ~= 'dead' then assert(coroutine.resume(t)) end end end end
local answers = {}
Core = { IsCharacterLoaded = function() return true end, Await = function(n, ...) sent[#sent + 1] = { n, ... } return table.unpack(answers[n] or { false, 'timeout' }) end }
function joaat(s) return #s end function RegisterNUICallback(n, f) cbs[n] = f end function RegisterNetEvent(n, f) ev[n] = f end AddEventHandler = RegisterNetEvent
function RegisterCommand(n, f) cmds[n] = f end function SendNUIMessage(m) ui[#ui + 1] = m end function SetNuiFocus(a) focus = a end function IsNuiFocused() return focus end
function PlayerPedId() return 1 end function GetEntityCoords() return pos end function GetClosestObjectOfType() return atm end function TaskStartScenarioInPlace(_, s) scenario = s end
function TriggerEvent(n, d) ui[#ui + 1] = { action = n, data = d } end function TriggerServerEvent(n) sent[#sent + 1] = { n } end
for _, n in ipairs { 'DoesCamExist','IsPauseMenuActive','IsEntityDead','IsPedInAnyVehicle' } do _G[n] = function() return false end end
for _, n in ipairs { 'GetRenderingCam','AddBlipForCoord','SetBlipSprite','SetBlipColour','SetBlipScale','SetBlipAsShortRange','BeginTextCommandSetBlipName','AddTextComponentSubstringPlayerName','EndTextCommandSetBlipName','GetControlInstructionalButton','RegisterKeyMapping','DrawMarker','TriggerScreenblurFadeIn','TriggerScreenblurFadeOut','RequestModel','SetEntityAsMissionEntity','SetEntityInvincible','SetBlockingOfNonTemporaryEvents','SetPedCanRagdoll','SetPedDiesWhenInjured','FreezeEntityPosition','SetModelAsNoLongerNeeded','TaskTurnPedToFaceEntity' } do _G[n] = function() return nil end end
GetGameTimer = function() return 0 end HasModelLoaded = function() return true end DoesEntityExist = function(p) return peds[p] ~= nil end
peds, made = {}, 0 function CreatePed(_, m) made = made + 1 peds[made] = m return made end function DeleteEntity(p) peds[p] = nil end function GetCurrentResourceName() return 'rp_shops' end
dofile '../rp_shops/shared/config.lua' dofile '../rp_shops/client/clerks.lua' dofile '../rp_shops/client/main.lua' cbs.ready({}, function() end)
local function last() return ui[#ui] end local function call(f, ...) local a = { ... } threads[#threads + 1] = coroutine.create(function() f(table.unpack(a)) end) run(3) end
local function count() local n = 0 for _ in pairs(peds) do n = n + 1 end return n end
run() assert(#ui == 0 and count() == 0) pos = vector3(26.0, -1346.6, 29.5) run(10) assert(last().data.text == '24/7 Supermarkt' and last().data.key == 'E' and count() == 1 and made == 1)
answers['rp_shops:open'] = { false, 'closed' } call(cmds.laden) assert(not focus and last().data.error) answers['rp_shops:open'] = { { cash = 1 } } call(cmds.laden) assert(focus and sent[#sent][2] == 'market_strawberry') run()
local got answers['rp_shops:buy'] = { true, { cash = 5 } } call(function() cbs.buy({ cart = { 1 }, payment = { method = 'cash' } }, function(r) got = r end) end) assert(got.ok and got.data.cash == 5 and got.error == nil and sent[#sent][3][1] == 1)
answers['rp_shops:buy'] = { false, 'no_space', 'water' } call(function() cbs.buy({}, function(r) got = r end) end) assert(not got.ok and got.error == 'no_space' and got.item == 'water' and got.data == nil)
ev['rp_core:client:moneyChanged']('cash', 7) assert(last().action == 'cash') pos = vector3(26.0, -1340.0, 29.5) run() assert(not focus)
pos = vector3(26.0, -1346.6, 29.5) run() call(cmds.laden) assert(focus) ev['rp_shops:client:closed']('market_strawberry') assert(not focus)
pos = vector3(500.0, 0.0, 0.0) run(10) assert(count() == 0) print 'OK Client'
