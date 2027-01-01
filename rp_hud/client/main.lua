local uiReady = false
local playing = false -- erst nach dem Spawn
local character = false
local switchedOff = false -- vom Spieler mit /hud
local hiddenBy = {} -- [skript] = true, siehe SetHidden
local cornerTakenBy = {}
local voice
local lastSent
local NO_ROAD = { [14] = true, [15] = true, [16] = true, [21] = true } -- Boote, Hubschrauber, Flugzeuge, Züge

local function start()
    character = Core.GetCharacter()
    playing = character ~= false
end

AddEventHandler('rp_characters:client:spawned', start)
RegisterNetEvent('rp_core:client:characterUnloaded', function() playing, character = false, false end)

RegisterNetEvent('rp_core:client:metadataChanged', function(key, value)
    if character then character.metadata[key] = value end
end)

-- Andere Skripte blenden das HUD samt Karte aus, z. B. für Menüs oder Zwischenszenen.
exports('SetHidden', function(hidden)
    hiddenBy[GetInvokingResource() or GetCurrentResourceName()] = hidden and true or nil
end)
-- Die Ecke unten rechts ist belegt, z. B. vom Handy: Das Feld mit Tacho und Straße rückt solange nach links daneben.
exports('SetCornerHidden', function(hidden)
    cornerTakenBy[GetInvokingResource() or GetCurrentResourceName()] = hidden and true or nil
end)
AddEventHandler('onClientResourceStop', function(resource)
    hiddenBy[resource], cornerTakenBy[resource] = nil, nil
    if resource == 'rp_voice' then voice = nil end
end)

-- Von rp_voice: { label, talking }
AddEventHandler('rp_voice:client:changed', function(data) voice = data end)

RegisterCommand('hud', function() switchedOff = not switchedOff end, false)
TriggerEvent('chat:addSuggestion', '/hud', 'Anzeige im Spiel ein- oder ausblenden')

local function forcedOff() return switchedOff or next(hiddenBy) ~= nil end

-- Eine eigene Kamera heißt: Charakterauswahl, Editor oder Zwischenszene.
local function visible()
    return playing and not forcedOff() and IsScreenFadedIn()
        and not IsPauseMenuActive() and not DoesCamExist(GetRenderingCam())
end

local function percent(value)
    if type(value) ~= 'number' or value ~= value then return nil end
    return math.ceil(math.max(0, math.min(100, value)))
end

-- Fehlt ein Wert, fehlt auch seine Anzeige.
local function collect()
    local ped = PlayerPedId()
    local armour = GetPedArmour(ped)
    local state = {
        visible = true,
        street = Road.street,
        voice = voice and voice.label or nil,
        talking = voice and voice.talking or nil,
        besidePhone = next(cornerTakenBy) ~= nil,
        -- Figuren sterben bei 100, nicht bei 0
        health = percent((GetEntityHealth(ped) - 100) * 100 / math.max(1, GetPedMaxHealth(ped) - 100)),
        armour = armour > 0 and percent(armour) or nil,
    }
    for _, name in ipairs(Config.Needs) do state[name] = percent(character.metadata[name]) end
    if IsPedInAnyVehicle(ped, false) then
        local vehicle = GetVehiclePedIsIn(ped, false)
        state.speed = math.floor(GetEntitySpeed(vehicle) * 3.6 + 0.5)
        state.fuel = percent(Entity(vehicle).state.fuel)
        if not NO_ROAD[GetVehicleClass(vehicle)] then state.limit = Road.limit end
    end
    state.right, state.bottom = Screen.layout()
    return state
end

-- Nur senden, wenn sich etwas geändert hat
local function send(state)
    local changed = lastSent == nil
    if not changed then
        for key, value in pairs(state) do changed = changed or lastSent[key] ~= value end
        for key in pairs(lastSent) do changed = changed or state[key] == nil end
    end
    if not changed then return end
    lastSent = state
    SendNUIMessage({ action = 'update', data = state })
end

RegisterNUICallback('ready', function(_, cb)
    lastSent = nil
    uiReady = true
    cb({ ok = true, data = { critical = Config.Critical } })
end)

CreateThread(function()
    -- Nur dieses Skript wurde neu gestartet, der Spieler ist schon unterwegs.
    if Core.IsCharacterLoaded() then start() end
    if GetResourceState('rp_voice') == 'started' then voice = exports.rp_voice:GetState() end
    while true do
        if uiReady then send(visible() and collect() or { visible = false }) end
        Wait(playing and 100 or 500)
    end
end)

CreateThread(function()
    while true do
        if playing then Road.update() end
        Wait(500)
    end
end)

CreateThread(function()
    while not playing do Wait(500) end
    Screen.prepare()
    while true do
        if not playing then
            Wait(500)
        elseif forcedOff() then
            HideHudAndRadarThisFrame()
        else
            Screen.hideNative()
        end
        Wait(0)
    end
end)
