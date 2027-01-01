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
for _, n in ipairs { 'GetRenderingCam','AddBlipForCoord','SetBlipSprite','SetBlipColour','SetBlipScale','SetBlipAsShortRange','BeginTextCommandSetBlipName','AddTextComponentSubstringPlayerName','EndTextCommandSetBlipName','GetControlInstructionalButton','RegisterKeyMapping','DrawMarker','TriggerScreenblurFadeIn','TriggerScreenblurFadeOut','ClearPedTasks','TaskTurnPedToFaceEntity' } do _G[n] = function() return nil end end
dofile '../rp_bank/shared/config.lua' dofile '../rp_bank/client/main.lua' cbs.ready({}, function() end)
local function last() return ui[#ui] end local function call(f, ...) local a = { ... } threads[#threads + 1] = coroutine.create(function() f(table.unpack(a)) end) run(3) end
run() assert(#ui == 0) pos = vector3(150.0, -1040.0, 29.37) run() assert(last().action == 'hint' and last().data.text == 'Fleeca Bank' and last().data.key == 'E')
answers['rp_bank:open'] = { { bank = 1 } } call(cmds.bank) assert(focus) run() ev['rp_core:client:moneyChanged']('bank', 7) assert(last().action == 'money')
answers['rp_bank:withdraw'] = { true, { bank = 2 } } local got call(function() cbs.withdraw({ amount = 5 }, function(r) got = r end) end) assert(got.ok and got.data.bank == 2 and sent[#sent][2] == 5)
answers['rp_bank:recipient'] = { { name = 'A' } } call(function() cbs.recipient({ number = 5 }, function(r) got = r end) end) assert(got.data.name == 'A')
answers['rp_bank:pin'] = { false, 'x' } call(function() cbs.pin({ pin = '1' }, function(r) got = r end) end) assert(not got.ok and got.error == 'x')
cbs.close({}, function() end) assert(not focus) atm = 9 pos = vector3(500.0, 0.0, 0.0) run() assert(last().data.text == 'Geldautomat')
answers['rp_bank:atm'] = { false, 'no_card' } call(cmds.bank) assert(not focus and last().data.error) answers['rp_bank:atm'] = { { { id = 'a' } } } call(cmds.bank) assert(focus and scenario == 'PROP_HUMAN_ATM')
pos = vector3(510.0, 0.0, 0.0) run() assert(not focus and sent[#sent][1] == 'rp_bank:server:atmClosed') print 'OK Client'
