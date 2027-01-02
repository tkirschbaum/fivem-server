-- Handy öffnen und schließen, Anrufe anzeigen, Anfragen weiterreichen
local uiReady, playing, opening, shown, typing = false, false, false, false, false
local call -- laufender Anruf { id, state }
local blockEscUntil = 0

local MESSAGES = {
    restrained = 'Deine Hände sind gefesselt.', no_phone = 'Du hast kein Handy dabei.', not_ready = 'Dein Handy startet gerade noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.',
    not_now = 'Das geht gerade nicht.',
}

local function available()
    return playing and uiReady and not IsPauseMenuActive() and IsScreenFadedIn() and not IsEntityDead(PlayerPedId()) and not DoesCamExist(GetRenderingCam())
end

local function updateHand()
    if call and call.state ~= 'incoming' then Hand.set('call')
    else Hand.set(shown and 'text' or nil) end
end

local function optional(resource, fn) if GetResourceState(resource) == 'started' then fn(exports[resource]) end end

-- Beim Tippen gehen alle Tasten ans Handy, sonst kann man weiterlaufen.
local function setTyping(value)
    typing = value
    if shown then SetNuiFocusKeepInput(not value) end
end

-- Maus, Waffen, Pausenmenü und Chat ruhen, solange das Handy offen ist.
local BLOCKED = { 1, 2, 16, 17, 24, 25, 27, 37, 68, 69, 70, 91, 92, 106, 114, 140, 141, 142, 143, 199, 200, 245, 257, 263, 264, 288, 330, 331, 347 }
local function guard()
    CreateThread(function()
        while shown or GetGameTimer() < blockEscUntil do
            if shown then
                for _, control in ipairs(BLOCKED) do DisableControlAction(0, control, true) end
                DisablePlayerFiring(PlayerId(), true)
            else
                DisableControlAction(0, 199, true)
                DisableControlAction(0, 200, true)
            end
            Wait(0)
        end
    end)
end

-- Ort und Wetter für den Startbildschirm
local WEATHER = {
    EXTRASUNNY = 'clear', CLEAR = 'clear', NEUTRAL = 'clear', CLOUDS = 'clouds', OVERCAST = 'clouds', SMOG = 'fog', FOGGY = 'fog', RAIN = 'rain', CLEARING = 'rain', THUNDER = 'thunder',
    HALLOWEEN = 'thunder', SNOW = 'snow', SNOWLIGHT = 'snow', BLIZZARD = 'snow', XMAS = 'snow',
}
local kinds = {}
for name, kind in pairs(WEATHER) do kinds[joaat(name) & 0xffffffff] = kind end

local function sendWorld()
    local coords, hour = GetEntityCoords(PlayerPedId()), GetClockHours()
    local place = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))
    SendNUIMessage({ action = 'world', data = {
        place = place ~= 'NULL' and place or 'San Andreas', weather = kinds[GetPrevWeatherTypeHashName() & 0xffffffff] or 'clear', night = hour >= 21 or hour < 6,
    } })
end

local function hide()
    if not shown then return end
    shown, typing = false, false
    blockEscUntil = GetGameTimer() + 400
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    TriggerServerEvent('rp_phone:server:closed')
    optional('rp_hud', function(hud) hud:SetCornerHidden(false) end)
    optional('rp_inventory', function(inventory) inventory:SetWeaponsBlocked(false) end)
    updateHand()
end

local function show(item)
    if shown or opening or IsNuiFocused() or not available() then return end
    opening = true
    local data, err = Core.Await('rp_phone:open', { item = item })
    opening = false
    if not data then
        return TriggerEvent('rp_inventory:client:notice', { text = MESSAGES[err] or 'Das hat nicht geklappt. Versuche es gleich noch einmal.', error = true })
    end
    if IsNuiFocused() or not available() then return TriggerServerEvent('rp_phone:server:closed') end
    shown = true
    SetNuiFocus(true, true)
    setTyping(false)
    sendWorld()
    SendNUIMessage({ action = 'open', data = data })
    optional('rp_hud', function(hud) hud:SetCornerHidden(true) end)
    optional('rp_inventory', function(inventory) inventory:SetWeaponsBlocked(true) end)
    guard()
    updateHand()
    CreateThread(function()
        while shown do
            Wait(15000)
            if shown then sendWorld() end
        end
    end)
end

RegisterCommand('handy', function() if shown then hide() else show() end end, false)
RegisterKeyMapping('handy', 'Handy öffnen und weglegen', 'keyboard', Config.Key)

AddEventHandler('rp_phone:client:close', function() if shown then hide() end end) -- z. B. beim Anlegen von Handschellen

RegisterNetEvent('rp_phone:client:open', function(item)
    -- Das Inventar schließt sich erst noch
    local deadline = GetGameTimer() + 1500
    while IsNuiFocused() and GetGameTimer() < deadline do Wait(50) end
    show(item)
end)
RegisterNetEvent('rp_phone:client:close', hide)

-- Von der Oberfläche ------------------------------------------------------------------

local function keyName()
    local text = GetControlInstructionalButton(0, joaat('handy') | 0x80000000, true) or ''
    return text:match('^t_(.+)') or Config.Key
end

RegisterNUICallback('ready', function(_, cb)
    uiReady = true
    cb({ ok = true, data = { key = keyName(), codeSeconds = Config.CodeLockSeconds, messageLength = Config.MessageLength } })
    Apps.publish()
end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) hide() end)
RegisterNUICallback('typing', function(data, cb) cb({ ok = true }) setTyping(data.active == true) end)

-- Name und Werte prüft der Server
RegisterNUICallback('ask', function(data, cb)
    local result, err = Core.Await('rp_phone:' .. tostring(data.name), data.data or {})
    if not result then return cb({ ok = false, error = err or 'internal_error' }) end
    cb({ ok = true, data = result })
end)

RegisterNUICallback('mute', function(data, cb)
    cb({ ok = true })
    optional('rp_voice', function(voice) voice:SetCallMuted(data.active == true) end)
end)

RegisterNUICallback('waypoint', function(data, cb)
    local x, y = tonumber(data.x), tonumber(data.y)
    if x and y then SetNewWaypoint(x + 0.0, y + 0.0) end
    cb({ ok = x ~= nil and y ~= nil })
end)

-- Vom Server --------------------------------------------------------------------------

RegisterNetEvent('rp_phone:client:call', function(data)
    if data.state == 'incoming' then
        call = { id = data.id, state = 'incoming' }
    elseif not call or call.id ~= data.id then
        if data.state == 'ended' then return end
        call = { id = data.id, state = data.state }
    else
        call.state = data.state
        if data.state == 'ended' then call = nil end
    end
    SendNUIMessage({ action = 'call', data = data })
    updateHand()
end)

-- Der eigene Anruf beginnt mit der Antwort des Servers, die Oberfläche meldet ihn hier an.
RegisterNUICallback('dial', function(data, cb)
    local result, err = Core.Await('rp_phone:dial', { number = data.number })
    if not result then return cb({ ok = false, error = err or 'internal_error' }) end
    if not call or call.id ~= result.id then call = { id = result.id, state = 'outgoing' } end
    cb({ ok = true, data = result })
    updateHand()
end)

RegisterNetEvent('rp_phone:client:message', function(data) SendNUIMessage({ action = 'message', data = data }) end)
RegisterNetEvent('rp_phone:client:notify', function(data) SendNUIMessage({ action = 'notify', data = data }) end)
RegisterNetEvent('rp_phone:client:shared', function(data) SendNUIMessage({ action = 'shared', data = data }) end) -- Nummer aus der Nähe
RegisterNetEvent('rp_phone:client:read', function(data) SendNUIMessage({ action = 'read', data = data }) end)     -- Nachricht gelesen

-- Spieler -----------------------------------------------------------------------------

AddEventHandler('rp_characters:client:spawned', function() playing = true end)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing, call = false, nil
    hide()
    updateHand()
    SendNUIMessage({ action = 'reset' })
end)

CreateThread(function()
    playing = playing or Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam())
    while true do
        Wait(300)
        if (shown or call) and IsEntityDead(PlayerPedId()) then
            hide()
            if call then
                Core.Await('rp_phone:hangup')
                Wait(500)
            end
        elseif shown and not available() then
            hide()
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then hide() end
end)
