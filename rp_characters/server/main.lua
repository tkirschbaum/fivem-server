-- Ablauf je Spieler: selecting (Menü offen) -> spawning (Charakter geladen) -> playing
local BUCKET = 10000 -- eigene Welt je Spieler während der Auswahl, damit sich dort niemand sieht

local state, clientReady, busy = {}, {}, {}
local onesync = GetConvar('onesync', 'off') ~= 'off'

local function setBucket(src, bucket)
    if not onesync then return end
    if bucket ~= 0 then SetRoutingBucketPopulationEnabled(bucket, false) end
    SetPlayerRoutingBucket(src, bucket)
end

-- Öffnet die Auswahl, sobald Konto und Client bereit sind.
local function open(src)
    if not clientReady[src] or state[src] == 'selecting' then return end
    local player = Core.GetPlayer(src)
    if not player or not player.ready or player.characterId then return end
    state[src] = 'selecting'
    setBucket(src, BUCKET + src)
    TriggerClientEvent('rp_characters:client:open', src)
end

local function sendSpawn(src, character)
    state[src] = 'spawning'
    setBucket(src, BUCKET + src)
    TriggerClientEvent('rp_characters:client:spawn', src, {
        id = character.id,
        gender = character.gender,
        position = character.position or Config.NewSpawn,
        isNew = character.position == nil,
    })
end

RegisterNetEvent('rp_characters:server:clientReady', function()
    local src = source
    if clientReady[src] then return end
    clientReady[src] = true

    local player = Core.GetPlayer(src)
    if player and player.characterId then
        -- Nur dieses Skript wurde neu gestartet. Wer schon spielt, spielt weiter.
        if state[src] == 'loaded' or (onesync and GetPlayerRoutingBucket(src) == BUCKET + src) then
            sendSpawn(src, Core.GetCharacter(src))
        else
            state[src] = 'playing'
            TriggerClientEvent('rp_characters:client:resume', src)
        end
        return
    end
    open(src)
end)

AddEventHandler('rp_core:server:playerReady', function(src) open(src) end)

-- Gilt für die Auswahl im Menü und für /corechar select
AddEventHandler('rp_core:server:characterLoaded', function(src, character)
    -- Vor dem Client geladen (Befehl beim Verbinden): spawnen, sobald er bereit ist
    if clientReady[src] then sendSpawn(src, character) else state[src] = 'loaded' end
end)

AddEventHandler('rp_core:server:characterUnloaded', function(src, _, reason)
    if reason == 'dropped' then return end
    state[src] = nil
    CreateThread(function() open(src) end)
end)

AddEventHandler('playerDropped', function()
    local src = source
    state[src], clientReady[src], busy[src] = nil, nil, nil
end)

-- Anfragen aus dem Menü: nur bei offener Auswahl und immer nur eine gleichzeitig
local function menuCallback(name, fn)
    Core.RegisterCallback('rp_characters:' .. name, function(src, ...)
        if state[src] ~= 'selecting' then return false, 'not_selecting' end
        if busy[src] then return false, 'busy' end
        busy[src] = true
        local result = table.pack(pcall(fn, src, ...))
        busy[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end

menuCallback('list', function(src) return Core.GetCharacters(src) end)
menuCallback('create', function(src, data) return Core.CreateCharacter(src, data) end)
menuCallback('delete', function(src, id) return Core.DeleteCharacter(src, id) end)
menuCallback('play', function(src, id) return Core.SelectCharacter(src, id) end)

-- Gleich geht es im Krankenhaus weiter. Der Server liest den Ort des Todes selbst.
Core.RegisterCallback('rp_characters:respawning', function(src)
    local ped = GetPlayerPed(src)
    if state[src] ~= 'playing' or not ped or ped == 0 then return false, 'not_playing' end
    local coords = GetEntityCoords(ped)
    TriggerEvent('rp_characters:server:respawned', src, { x = coords.x, y = coords.y, z = coords.z })
    return true
end)

-- Der Client steht am Ziel. Ab jetzt wird die Position gespeichert.
Core.RegisterCallback('rp_characters:spawned', function(src)
    if state[src] == 'playing' then return true end
    if state[src] ~= 'spawning' then return false, 'not_spawning' end
    local character = Core.GetCharacter(src)
    if not character then return false, 'no_character' end

    -- Warten, bis auch der Server den Spieler am Ziel sieht. Sonst würde der Ort der Auswahl gespeichert.
    local target = character.position or Config.NewSpawn
    local deadline = GetGameTimer() + 3000
    while GetGameTimer() < deadline do
        local ped = GetPlayerPed(src)
        if ped and ped ~= 0 then
            local coords = GetEntityCoords(ped)
            if math.abs(coords.x - target.x) < 20.0 and math.abs(coords.y - target.y) < 20.0 then break end
        end
        Wait(50)
    end

    -- In der Wartezeit kann der Spieler gegangen oder abgemeldet worden sein.
    if state[src] ~= 'spawning' then return false, 'not_spawning' end
    state[src] = 'playing'
    setBucket(src, 0)
    Core.SetSpawned(src, true)
    TriggerEvent('rp_characters:server:spawned', src, character)
    return true
end)
