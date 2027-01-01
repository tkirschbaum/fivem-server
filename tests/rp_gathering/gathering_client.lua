-- Client mit nachgebauten Funktionen: Felsen, Abbauen, Abbruch, Verkauf
local V = {} V.__index = function(a, k) if k == 'xy' then return setmetatable({ x = a.x, y = a.y, z = 0 }, V) end return V[k] end
V.__sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, a.z - b.z) end V.__add = function(a, b) return vector3(a.x + b.x, a.y + b.y, a.z + b.z) end V.__mul = function(a, k) return vector3(a.x * k, a.y * k, a.z * k) end V.__len = function(a) return math.sqrt(a.x ^ 2 + a.y ^ 2 + a.z ^ 2) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
local threads, now, ui, cbs, ev, cmds, sent, timers = {}, 0, {}, {}, {}, {}, {}, {}
function CreateThread(f) threads[#threads + 1] = { co = coroutine.create(f), at = now } end function Wait(ms) coroutine.yield(ms or 0) end function SetTimeout(ms, f) timers[#timers + 1] = { now + ms, f } end
local function run(ms) local stop = now + ms while now < stop do now = now + 10 for i = #timers, 1, -1 do if timers[i][1] <= now then table.remove(timers, i)[2]() end end
  for _, t in ipairs(threads) do if coroutine.status(t.co) ~= 'dead' and t.at <= now then local ok, w = coroutine.resume(t.co) assert(ok, w) t.at = now + (w or 0) end end end end
local answers, lag = {}, 50
Core = { IsCharacterLoaded = function() return true end, Await = function(n, ...) sent[#sent + 1] = { n, ... } Wait(lag) return table.unpack(answers[n] or { false, 'timeout' }) end }
local pos, focus, objects, made, cam, frozen, blocked, hud, dead = vector3(0, 0, 0), false, {}, 0, false, false, false, false, false
local base = {
  joaat = function(s) return s == 'arbeiten' and 5 or s end, GetGameTimer = function() return now end, PlayerPedId = function() return 1 end, GetCurrentResourceName = function() return 'rp_gathering' end, GetResourceState = function() return 'started' end,
  GetEntityCoords = function(e) return e == 1 and pos or objects[e].pos end, IsNuiFocused = function() return focus end, SetNuiFocus = function(a) focus = a end, SendNUIMessage = function(m) ui[m.action] = m.data end,
  IsEntityDead = function() return dead end, IsModelInCdimage = function() return true end, HasModelLoaded = function() return true end, HasAnimDictLoaded = function() return true end, HasNamedPtfxAssetLoaded = function() return true end,
  GetModelDimensions = function(m) local s = (#m + m:byte(-1)) % 5 * .5 + .5 return vector3(-s / 2, -s / 2, 0), vector3(s / 2, s / 2, s * .7) end, GetGroundZFor_3dCoord = function(_, _, z) return true, z - 2.4 end,
  DoesEntityExist = function(e) return e == 1 or objects[e] ~= nil end, DeleteEntity = function(e) assert(objects[e], 'doppelt gelöscht') objects[e] = nil end, GetOffsetFromEntityInWorldCoords = function(_, x, y, z) return pos + vector3(x, y, z) end,
  StartExpensiveSynchronousShapeTestLosProbe = function() return 1 end, GetShapeTestResult = function() return 2, 1, pos end, CreateCamWithParams = function() cam = true return 9 end, DestroyCam = function() cam = false end, GetRenderingCam = function() return cam and 9 or -1 end, DoesCamExist = function(c) return c == 9 end,
  FreezeEntityPosition = function(e, f) if e == 1 then frozen = f end end, RegisterNUICallback = function(n, f) cbs[n] = f end, RegisterNetEvent = function(n, f) ev[n] = f end, AddEventHandler = function(n, f) ev[n] = ev[n] and (function(a) return function(...) a(...) f(...) end end)(ev[n]) or f end,
  RegisterCommand = function(n, f) cmds[n] = f end, TriggerEvent = function(_, d) ui.notice = d end, TriggerServerEvent = function(n) sent[#sent + 1] = { n } end, GetControlInstructionalButton = function() return 't_E' end, AddBlipForCoord = function() return 1 end, GetPedBoneIndex = function() return 1 end,
}
local function object(m, x, y, z) made = made + 1 objects[made + 100] = { model = m, pos = vector3(x, y, z) } return made + 100 end base.CreateObject = object base.CreateObjectNoOffset = object base.CreatePed = function(_, m, x, y, z) return object(m, x, y, z) end
exports = { rp_inventory = { SetWeaponsBlocked = function(_, v) blocked = v end }, rp_hud = { SetHidden = function(_, v) hud = v end } }
for k, v in pairs(base) do _G[k] = v end setmetatable(_G, { __index = function(_, k) if k:match '^%u%l' then return function() return false end end end })
dofile '../rp_gathering/shared/config.lua' for _, f in ipairs { 'main', 'world', 'work', 'sale' } do dofile('../rp_gathering/client/' .. f .. '.lua') end
local function call(f, ...) local a, got = { ... }, nil CreateThread(function() f(a[1], function(r) got = r end) end) return function() return got end end
local function count(pattern) local n = 0 for _, o in pairs(objects) do if o.model:find(pattern) then n = n + 1 end end return n end
call(cbs.ready) run(600) assert(count '.' == 0)
pos = vector3(2980.0, 2743.0, 44.0) run(3000) assert(count 'prop_rock' >= 8, count 'prop_rock') pos = vector3(2979.3, 2741.62, 44.0) run(600) assert(ui.hint.text == 'Fels abbauen' and ui.hint.key == 'E')
-- Hacke fehlt
answers['rp_gathering:start'] = { false, 'missing', 'Du brauchst X' } cmds.arbeiten() run(400) assert(ui.notice.text == 'Du brauchst X' and not focus and not State.open)
-- ganzer Ablauf
answers['rp_gathering:start'] = { { hits = {} } } run(300) cmds.arbeiten() run(1500) assert(focus and cam and frozen and blocked and hud and ui.work.title == 'Fels abbauen' and count 'pickaxe' == 1 and count 'bucket' == 1 and ui.hint == false)
call(cbs.swing, { result = 2 }) run(600) local rocks = count 'prop_rock' answers['rp_gathering:finish'] = { { count = 2, flawless = false, rest = 5000 } } call(cbs.finish, { clicks = {} }) call(cbs.finish, { clicks = {} }) run(300)
local f = 0 for _, s in ipairs(sent) do if s[1] == 'rp_gathering:finish' then f = f + 1 end end assert(f == 1)
local function clean() return not focus and not cam and not frozen and not blocked and not hud and not State.open and count 'pickaxe' == 0 and count 'bucket' == 0 and ui.work == false end
assert(clean() and count 'prop_rock' == rocks - 1) run(6000) assert(count 'prop_rock' == rocks - 1, 'nicht in den Spieler hinein') pos = vector3(2979.9, 2741.62, 44.0) run(600) assert(count 'prop_rock' == rocks)
-- Abbruch zu jedem Zeitpunkt: durch Esc, Tod und Abmelden
for t = 0, 1500, 70 do for _, how in ipairs { 'esc', 'tot', 'weg' } do pos = vector3(2979.9, 2741.62, 44.0) run(600) cmds.arbeiten() run(t) if how == 'esc' then call(cbs.cancel) elseif how == 'tot' then dead = true else ev['rp_core:client:characterUnloaded']() end run(2500) assert(clean(), how .. t) dead = false if how == 'weg' then assert(count '.' <= 0, 'Felsen weg') ev['rp_characters:client:spawned']() run(1500) end end end
-- gesperrte Felsen vom Server
answers['rp_gathering:resting'] = { { { place = 'quarry', index = 6, rest = 60000 } } } ev['rp_characters:client:spawned']() run(1500) assert(count 'prop_rock' == rocks - 1 and ui.hint == false)
-- Verkauf
pos = vector3(1076.5, -1988.2, 30.9) run(1500) assert(count 'prop_rock' == 0 and count 'construct' == 1 and ui.hint.text == 'Erzankauf') answers['rp_gathering:offer'] = { { label = 'x' } } cmds.arbeiten() run(400) assert(focus and ui.sale.label == 'x')
answers['rp_gathering:sell'] = { { total = 5 } } local got = call(cbs.sell, { names = { 'coal' } }) run(200) assert(got().ok and got().data.total == 5) answers['rp_gathering:sell'] = { false, 'nothing' } got = call(cbs.sell, {}) run(200) assert(not got().ok and got().error == 'nothing' and got().data == nil)
answers['rp_gathering:sell'] = { false, 'price_changed', { stamp = 7 } } got = call(cbs.sell, { names = {}, stamp = 6 }) run(200) assert(got().offer.stamp == 7 and sent[#sent][4] == 6) pos = vector3(1090.0, -1988.2, 30.9) run(700) assert(not focus and ui.sale == false) pos = vector3(0, 0, 0) run(1200) assert(count '.' == 0) ev.onResourceStop('rp_gathering') print 'OK Client'
