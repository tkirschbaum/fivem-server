-- Der Server legt fest, wer mit wem verbunden ist. Schnittstelle: README.md
local MAX_CHANNEL = 2048
local channels = {} -- [Kanal] = src: jeder Spieler hat einen eigenen Sprachkanal
local calls = {}    -- [id] = { owner = Skript, members = { [src] = true } }
local callOf = {}   -- [src] = id
local lastCall = 0

-- Ohne diese Einstellungen klingen Stimmen nicht räumlich und Telefone nicht nach Telefon.
SetConvarReplicated('voice_useNativeAudio', 'true')
SetConvarReplicated('voice_useSendingRangeOnly', 'false')

local function channelFor(src)
    local free
    for channel = 1, MAX_CHANNEL do
        if channels[channel] == src then return channel end
        if not channels[channel] and not free then free = channel end
    end
    if free then channels[free] = src end
    return free
end

local function sync(id)
    local call = calls[id]
    for src in pairs(call.members) do
        local others = {}
        for other in pairs(call.members) do if other ~= src then others[#others + 1] = other end end
        TriggerClientEvent('rp_voice:client:call', src, others)
    end
end

local function leave(src)
    local id = callOf[src]
    if not id then return false, 'not_in_call' end
    callOf[src] = nil
    calls[id].members[src] = nil
    if GetPlayerName(src) then TriggerClientEvent('rp_voice:client:call', src, false) end
    if next(calls[id].members) then sync(id) else calls[id] = nil end
    return true
end

local function endCall(id)
    local call = calls[id]
    if not call then return false, 'unknown_call' end
    for src in pairs(call.members) do
        callOf[src] = nil
        TriggerClientEvent('rp_voice:client:call', src, false)
    end
    calls[id] = nil
    return true
end

local function join(id, src)
    src = tonumber(src)
    if not calls[id] then return false, 'unknown_call' end
    if not src or not GetPlayerName(src) then return false, 'unknown_player' end
    if callOf[src] == id then return true end
    if callOf[src] then leave(src) end
    callOf[src] = id
    calls[id].members[src] = true
    sync(id)
    return true
end

exports('StartCall', function(players)
    lastCall = lastCall + 1
    calls[lastCall] = { owner = GetInvokingResource(), members = {} }
    local id = lastCall
    for _, src in ipairs(players) do join(id, src) end
    return calls[id] and id or false
end)
exports('JoinCall', join)
exports('LeaveCall', function(src) return leave(tonumber(src)) end)
exports('EndCall', endCall)
exports('GetCall', function(src) return callOf[tonumber(src)] or false end)

-- Kanal und, nach einem Neustart des Clients, das laufende Gespräch
Core.RegisterCallback('rp_voice:start', function(src)
    local channel = channelFor(src)
    if callOf[src] then sync(callOf[src]) end
    return channel or false
end)

AddEventHandler('playerDropped', function()
    local src = source
    leave(src)
    for channel, owner in pairs(channels) do if owner == src then channels[channel] = nil end end
end)

AddEventHandler('onResourceStop', function(resource)
    local ended = {}
    for id, call in pairs(calls) do if call.owner == resource then ended[#ended + 1] = id end end
    for _, id in ipairs(ended) do endCall(id) end
end)
