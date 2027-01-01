-- Rauchtest für die Clients von rp_phone und rp_voice mit nachgestellten GTA-Funktionen
local now, threads = 0, {}
local V = {} V.__index = V V.__sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, a.z - b.z) end V.__len = function(a) return math.sqrt(a.x^2 + a.y^2 + a.z^2) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
local function resume(t) local ok, w = coroutine.resume(t.co) assert(ok, tostring(w) .. debug.traceback(t.co)) if coroutine.status(t.co) ~= 'dead' then t.at = now + math.max(1, w or 0) threads[#threads + 1] = t end end
local function go(fn, ...) local a = table.pack(...) resume { co = coroutine.create(function() fn(table.unpack(a, 1, a.n)) end) } end
local function run(ms) local stop = now + ms while true do local b for i, t in ipairs(threads) do if t.at <= stop and (not b or t.at < threads[b].at) then b = i end end if not b then break end local t = table.remove(threads, b) now = math.max(now, t.at) resume(t) end now = stop end
local pass = 0 local function ok(c, m) if not c then error('FEHLT: ' .. m, 2) end pass = pass + 1 end
local function client(res, files, N)
  local H, S = {}, { nui = {}, server = {}, ex = {}, ev = {} }
  local base = { Wait = function(ms) coroutine.yield(ms) end, CreateThread = function(f) go(f) end, GetGameTimer = function() return now end, joaat = function(s) return s == 'handy' and 5 or s end, PlayerPedId = function() return 1 end, PlayerId = function() return 0 end,
    RegisterCommand = function(n, f) H['cmd:' .. n] = { f } end, RegisterNUICallback = function(n, f) H['nui:' .. n] = { f } end, AddEventHandler = function(n, f) H[n] = H[n] or {} table.insert(H[n], f) end, RegisterNetEvent = function(n, f) if f then H[n] = H[n] or {} table.insert(H[n], f) end end,
    TriggerServerEvent = function(n) S.server[#S.server + 1] = n end, TriggerEvent = function(n, d) S.ev[n] = d end, SendNUIMessage = function(m) S.nui[#S.nui + 1] = m S.last = m end, GetResourceState = function() return 'started' end, GetCurrentResourceName = function() return res end, GetInvokingResource = function() return 'fremd' end }
  for k, v in pairs(N(S)) do base[k] = v end
  local env env = setmetatable({}, { __index = function(_, k) if base[k] then return base[k] end if _G[k] ~= nil then return _G[k] end if k:match('^[A-Z]%u*%l+%u') then return function() end end end })
  env.exports = setmetatable({}, { __call = function(_, n, f) H['ex:' .. n] = { f } end, __index = function(_, r) return setmetatable({}, { __index = function(_, f) return function(_, ...) S.ex[r .. '.' .. f] = { ... } end end }) end })
  env.Core = base.Core
  for _, f in ipairs(files) do assert(loadfile('../' .. res .. '/' .. f .. '.lua', 't', env))() end
  return S, function(n, ...) for _, f in ipairs(assert(H[n], n)) do go(f, ...) end end, H
end
-- Handy
local await = {}
local S, fire = client('rp_phone', { 'shared/config', 'client/animation', 'client/apps', 'client/main' }, function(S) S.health = 200 S.weapon = 'WEAPON_UNARMED' return {
  Core = { IsCharacterLoaded = function() return false end, Await = function(n, d) S.asked = { n, d } local r = await[n] if r then return table.unpack(r) end return true end },
  IsPauseMenuActive = function() return S.pause end, IsScreenFadedIn = function() return true end, IsEntityDead = function() return S.health <= 100 end, DoesCamExist = function() return false end, IsNuiFocused = function() return S.focus end, SetNuiFocus = function(f) S.focus = f end, SetNuiFocusKeepInput = function(k) S.keep = k end,
  GetSelectedPedWeapon = function() return S.weapon end, IsPedInAnyVehicle = function() return S.car end, HasModelLoaded = function() return true end, HasAnimDictLoaded = function() return true end, IsEntityPlayingAnim = function() return true end, TaskPlayAnim = function(_, d, c) S.anim = c end, StopAnimTask = function() S.anim = nil end,
  CreateObject = function() S.prop = true return 9 end, DeleteEntity = function() S.prop = nil end, DoesEntityExist = function() return S.prop end, GetEntityCoords = function() return vector3(0.0, 0.0, 0.0) end, DisableControlAction = function(_, c) S.blocked = S.blocked or {} S.blocked[c] = now end, GetControlInstructionalButton = function() return 't_F1' end, SetNewWaypoint = function(x, y) S.way = { x, y } end } end)
local reply local function cb(r) reply = r end
fire('nui:ready', {}, cb) ok(reply.data.key == 'F1', 'Taste') fire('cmd:handy') run(50) ok(not S.focus, 'vor dem Spawn zu') fire('rp_characters:client:spawned')
await['rp_phone:open'] = { false, 'no_phone' } fire('cmd:handy') run(50) ok(not S.focus and S.ev['rp_inventory:client:notice'].text:match('kein Handy'), 'kein Handy')
await['rp_phone:open'] = { { number = 1 } } fire('cmd:handy') run(300) ok(S.focus and S.keep and S.last.action == 'open' and S.anim == 'cellphone_text_read_base' and S.prop, 'offen, laufen möglich') ok(S.blocked[200] and S.blocked[245] and not S.blocked[249] and not S.blocked[32], 'Sprechen und Laufen frei') ok(S.ex['rp_hud.SetCornerHidden'][1] == true, 'HUD-Ecke')
fire('nui:typing', { active = true }, cb) ok(S.keep == false, 'tippen') fire('nui:typing', { active = false }, cb) ok(S.keep, 'fertig')
await['rp_phone:dial'] = { { id = 4, state = 'outgoing' } } fire('nui:dial', { number = 5 }, cb) run(300) ok(reply.ok and S.anim == 'cellphone_call_listen_base', 'am Ohr') fire('cmd:handy') run(300) ok(not S.focus and not S.keep and S.anim == 'cellphone_call_listen_base', 'zu, telefoniert weiter') ok(S.blocked[200] > now - 700, 'Esc öffnet kein Menü')
fire('rp_phone:client:call', { id = 4, state = 'active' }) fire('rp_phone:client:call', { id = 3, state = 'ended' }) run(300) ok(S.anim, 'fremdes Ende egal') S.weapon = 'WEAPON_PISTOL' run(300) ok(not S.anim and not S.prop, 'Waffe') S.weapon = 'WEAPON_UNARMED' run(300) ok(S.anim, 'wieder') fire('rp_phone:client:call', { id = 4, state = 'ended' }) run(300) ok(not S.anim and not S.prop, 'aufgelegt')
fire('rp_phone:client:call', { id = 5, state = 'incoming' }) run(300) ok(not S.anim, 'klingelt nur') S.health = 90 run(400) ok(S.asked[1] == 'rp_phone:hangup', 'tot legt auf') fire('rp_phone:client:call', { id = 5, state = 'ended' }) S.health = 200 fire('rp_phone:client:open', 'abc') run(100) ok(S.focus and S.asked[2].item == 'abc', 'aus dem Inventar') S.pause = true run(1000) ok(not S.focus, 'Pause') S.pause = false
await['rp_phone:x'] = { false, 'busy' } fire('nui:ask', { name = 'x' }, cb) ok(reply.error == 'busy', 'Fehler') fire('nui:waypoint', { x = 1, y = 2 }, cb) ok(S.way[1] == 1.0, 'Wegpunkt') fire('ex:RegisterApp', { id = 'taxi', label = 'Taxi', url = 'https://cfx-nui-x/' }) ok(#S.last.data == 1, 'App') fire('onClientResourceStop', 'fremd') ok(#S.last.data == 0, 'App weg')
fire('cmd:handy') run(100) fire('rp_core:client:characterUnloaded') run(300) ok(not S.focus and S.last.action == 'reset', 'abgemeldet')
-- Sprache
local M
M, fire = client('rp_voice', { 'shared/config', 'client/main' }, function(S) S.on, S.pos, S.vol, S.fx = false, { 5, 30 }, {}, {} return {
  Core = { Await = function() return 7 end }, MumbleIsConnected = function() return S.on and 1 or false end, MumbleSetVoiceChannel = function(c) S.channel = c end, MumbleGetVoiceChannelFromServerId = function(s) if s == 100 then return S.channel or -1 end return s end,
  GetPlayerServerId = function(p) return p == 0 and 100 or p end, GetActivePlayers = function() return { 0, 1, 2 } end, GetPlayerPed = function(p) return p end, PlayerPedId = function() return 0 end, GetEntityCoords = function(p) return vector3(p == 0 and 0.0 or S.pos[p] + 0.0, 0.0, 0.0) end,
  MumbleClearVoiceTargetChannels = function() S.t = {} end, MumbleAddVoiceTargetChannel = function(_, c) S.t[c] = true end, MumbleSetTalkerProximity = function(r) S.range = r end, MumbleIsPlayerTalking = function() return S.talk and 1 or false end, CreateAudioSubmix = function() return 3 end,
  MumbleSetVolumeOverrideByServerId = function(s, v) S.vol[s] = v end, MumbleSetSubmixForServerId = function(s, v) S.fx[s] = v end } end)
run(500) ok(M.ev['rp_voice:client:changed'].label == 'Kein Sprachchat', 'aus') M.on = true run(500) ok(M.channel == 7 and M.t[1] and not M.t[2], 'nur in der Nähe') ok(M.ev['rp_voice:client:changed'].label == 'Normal', 'Anzeige') M.talk = true run(200) ok(M.ev['rp_voice:client:changed'].talking, 'spricht')
fire('cmd:sprachreichweite') run(200) ok(M.range == 7.0 and M.t[1], 'rufen') fire('cmd:sprachreichweite') run(200) ok(M.range == 1.0 and not M.t[1], 'flüstern')
fire('rp_voice:client:call', { 2, 55 }) run(200) ok(M.t[2] and M.t[55] and M.vol[55] == 0.7 and M.fx[55] == 3, 'Telefon, auch weit weg') M.pos[2] = 2 run(200) ok(M.vol[2] == -1.0 and M.fx[2] == -1, 'daneben normal') fire('ex:SetCallMuted', true) run(200) ok(not M.t[55] and M.t[2], 'stumm nur am Telefon') fire('ex:SetCallMuted', false)
M.on = false fire('mumbleDisconnected') run(300) M.vol = {} M.on = true run(500) ok(M.vol[55] == 0.7, 'nach Neuverbinden') fire('rp_voice:client:call', false) run(200) ok(M.vol[55] == -1.0 and not M.t[55], 'Ende')
print('OK Clients ' .. pass)
