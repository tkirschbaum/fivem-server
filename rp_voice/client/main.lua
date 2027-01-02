-- Wer mich hört: alle in Reichweite und die Leute im Gespräch.
-- FiveM schickt die eigene Stimme an die Kanäle, die im "Ziel" stehen. Jeder Spieler hat einen eigenen Kanal.
local TARGET = 1
local NEAR = 4.0 -- so nah klingt die andere Seite normal statt nach Telefon

local mode = Config.DefaultMode
local channel, connected = nil, false
local partners = {} -- [src] = true, wenn die Stimme gerade wie am Telefon klingt
local muted = false
local state = { label = Config.Modes[mode].label, talking = false }

local phoneSound = CreateAudioSubmix('RpTelefon')
SetAudioSubmixEffectRadioFx(phoneSound, 0)
SetAudioSubmixEffectParamInt(phoneSound, 0, joaat('default'), 1)
SetAudioSubmixEffectParamFloat(phoneSound, 0, joaat('freq_low'), 350.0)
SetAudioSubmixEffectParamFloat(phoneSound, 0, joaat('freq_hi'), 5000.0)
SetAudioSubmixEffectParamFloat(phoneSound, 0, joaat('rm_mix'), 0.05)
AddAudioSubmixOutput(phoneSound, 0)

local function publish(label, talking)
    if state.label == label and state.talking == talking then return end
    state = { label = label, talking = talking }
    TriggerEvent('rp_voice:client:changed', state)
end

local function onPhone(src, active)
    if partners[src] == active then return end
    partners[src] = active
    MumbleSetVolumeOverrideByServerId(src, active and Config.CallVolume or -1.0)
    MumbleSetSubmixForServerId(src, active and phoneSound or -1)
end

local function addTarget(src)
    local other = MumbleGetVoiceChannelFromServerId(src)
    if other ~= -1 then MumbleAddVoiceTargetChannel(TARGET, other) end
end

local function refresh()
    local own = GetEntityCoords(PlayerPedId())
    local range = Config.Modes[mode].range * 3
    MumbleClearVoiceTargetChannels(TARGET)
    local near = {}
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local src, distance = GetPlayerServerId(player), #(own - GetEntityCoords(GetPlayerPed(player)))
            if distance < range then addTarget(src) end
            near[src] = distance < NEAR or nil
        end
    end
    for src in pairs(partners) do
        if not muted then addTarget(src) end
        onPhone(src, not near[src])
    end
end

local function connect()
    MumbleSetTalkerProximity(Config.Modes[mode].range)
    MumbleClearVoiceTarget(TARGET)
    MumbleSetVoiceTarget(TARGET)
    MumbleSetVoiceChannel(channel)
    local own = GetPlayerServerId(PlayerId())
    while MumbleIsConnected() and MumbleGetVoiceChannelFromServerId(own) ~= channel do
        Wait(200)
        MumbleSetVoiceChannel(channel)
    end
    -- Lautstärke und Klang gehen beim Neuverbinden verloren
    for src in pairs(partners) do partners[src] = false end
    return MumbleIsConnected()
end

AddEventHandler('mumbleDisconnected', function() connected = false end)

CreateThread(function()
    while not channel do
        channel = Core.Await('rp_voice:start') or nil
        if not channel then Wait(2000) end
    end
    while true do
        -- Manche Rückgaben kommen je nach Version als 1 statt true
        local online = MumbleIsConnected()
        online = online == true or online == 1
        if not online then
            connected = false
            publish('Kein Sprachchat', false)
        elseif not connected then
            connected = connect()
        end
        if connected then
            refresh()
            local talking = MumbleIsPlayerTalking(PlayerId())
            publish(Config.Modes[mode].label, talking == true or talking == 1)
        end
        Wait(200)
    end
end)

RegisterNetEvent('rp_voice:client:call', function(others)
    local now = {}
    for _, src in ipairs(others or {}) do now[src] = true end
    for src in pairs(partners) do
        if not now[src] then
            onPhone(src, false)
            partners[src] = nil
        end
    end
    for src in pairs(now) do if partners[src] == nil then partners[src] = false end end
    if not others then muted = false end
end)

-- Die Taste schaltet weiter, mit Nummer (so macht es das Rad) wird genau diese Reichweite eingestellt.
RegisterCommand('sprachreichweite', function(_, args)
    local wanted = math.tointeger(tonumber(args and args[1]))
    mode = wanted and Config.Modes[wanted] and wanted or mode % #Config.Modes + 1
    MumbleSetTalkerProximity(Config.Modes[mode].range)
    if connected then publish(Config.Modes[mode].label, state.talking) end
end, false)
RegisterKeyMapping('sprachreichweite', 'Flüstern, normal sprechen, rufen', 'keyboard', Config.Key)

exports('GetState', function() return state end)
exports('GetModes', function()
    local list = {}
    for index, entry in ipairs(Config.Modes) do list[index] = { label = entry.label, active = index == mode } end
    return list
end)
-- Stumm am Telefon: Die Leute neben mir hören mich weiter.
exports('SetCallMuted', function(value) muted = value == true end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src in pairs(partners) do onPhone(src, false) end
end)
