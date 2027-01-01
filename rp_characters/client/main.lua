local mode = 'waiting' -- waiting, selecting, spawning, playing
local uiReady = false
local previewCount = 0

-- Auswahl, Spawn und Wiederbelebung bewegen alle dieselbe Figur, also immer nacheinander.
local locked = false
local function exclusive(fn)
    while locked do Wait(0) end
    locked = true
    local ok, err = pcall(fn)
    locked = false
    if not ok then print('^1[rp_characters] ' .. tostring(err) .. '^7') end
end

local function closeMenu()
    SendNUIMessage({ action = 'close' })
    SetNuiFocus(false, false)
end

local function openMenu()
    mode = 'selecting'
    exclusive(function()
        while not uiReady or not NetworkIsPlayerActive(PlayerId()) do Wait(50) end
        if mode ~= 'selecting' then return end
        Player.fadeOut()
        Player.setModel('male', nil, true)
        Player.place(Config.Scene.position)
        if mode ~= 'selecting' then return end
        Scene.start()
        SetNuiFocus(true, true)
        SendNUIMessage({ action = 'open', data = {
            maxCharacters = Config.MaxCharacters,
            nameMin = Config.NameMinLength, nameMax = Config.NameMaxLength,
            minAge = Config.MinAge, maxAge = Config.MaxAge,
        } })
        Player.fadeIn()
    end)
end

-- Ein Charakter ohne Aussehen gestaltet es zuerst, noch allein in seiner eigenen Welt.
local function createAppearance(data)
    -- nil heißt nicht geladen: dann lieber ohne Editor spawnen als etwas überschreiben
    if Player.appearance('HasAppearance', data.id) ~= false then return end
    Player.place(Config.Scene.position)
    if mode ~= 'spawning' then return end
    if not Player.appearance('Open', { id = data.id, gender = data.gender, hour = Config.Scene.hour, fadeOut = true }) then return end
    Player.fadeIn()
    while mode == 'spawning' and Player.appearance('IsOpen') do Wait(100) end
    Player.fadeOut()
end

local function finishSpawn()
    Player.freeze(false)
    SetGameplayCamRelativeHeading(0.0)
    SetGameplayCamRelativePitch(0.0, 1.0)
    Player.fadeIn()
end

RegisterNetEvent('rp_characters:client:open', openMenu)

RegisterNetEvent('rp_characters:client:spawn', function(data)
    mode = 'spawning'
    exclusive(function()
        while not NetworkIsPlayerActive(PlayerId()) do Wait(50) end
        Player.fadeOut()
        closeMenu()
        Scene.stop()
        Player.setModel(data.gender, data.id, false)
        createAppearance(data)
        if mode ~= 'spawning' then return end
        Player.place(data.position)

        local ok, err
        for _ = 1, 3 do
            ok, err = Core.Await('rp_characters:spawned')
            if ok or err ~= 'timeout' then break end
        end
        -- Inzwischen abgemeldet: Die Auswahl öffnet sich gleich wieder.
        if mode ~= 'spawning' then return end
        if not ok then print('^1[rp_characters] Spawn nicht bestätigt: ' .. tostring(err) .. '^7') end
        mode = 'playing'
        finishSpawn()
        TriggerEvent('rp_characters:client:spawned', data)
    end)
end)

-- Nur dieses Skript wurde neu gestartet, der Spieler ist schon unterwegs.
RegisterNetEvent('rp_characters:client:resume', function() mode = 'playing' end)

-- Menü -----------------------------------------------------------------------

RegisterNUICallback('ready', function(_, cb)
    uiReady = true
    cb({ ok = true })
end)

local function forward(name, pick)
    RegisterNUICallback(name, function(data, cb)
        local result, err = Core.Await('rp_characters:' .. name, pick(data))
        if result then cb({ ok = true, data = result }) else cb({ ok = false, error = err or 'internal_error' }) end
    end)
end

forward('list', function() end)
forward('play', function(data) return data.id end)
forward('delete', function(data) return data.id end)
forward('create', function(data)
    return { firstname = data.firstname, lastname = data.lastname, birthdate = data.birthdate, gender = data.gender }
end)

RegisterNUICallback('preview', function(data, cb)
    cb({ ok = true })
    previewCount = previewCount + 1
    local current = previewCount
    exclusive(function()
        -- Bei schnellem Durchklicken zählt nur der letzte Klick.
        if mode ~= 'selecting' or current ~= previewCount then return end
        Player.setModel(data.gender, data.id, true)
        Player.freeze(true)
        SetEntityHeading(PlayerPedId(), Config.Scene.position.heading)
    end)
end)

-- Tod ------------------------------------------------------------------------

local function nearestHospital()
    local coords, best, bestDistance = GetEntityCoords(PlayerPedId()), nil, math.huge
    for _, hospital in ipairs(Config.Hospitals) do
        local distance = (coords.x - hospital.x) ^ 2 + (coords.y - hospital.y) ^ 2
        if distance < bestDistance then best, bestDistance = hospital, distance end
    end
    return best
end

local function respawn()
    exclusive(function()
        if mode ~= 'playing' or not IsEntityDead(PlayerPedId()) then return end
        Player.fadeOut()
        local hospital = nearestHospital()
        Core.Await('rp_characters:respawning') -- noch am Ort des Todes, siehe README
        Player.place(hospital)
        SetEntityHealth(PlayerPedId(), 200)
        if mode == 'playing' then finishSpawn() end
    end)
end

-- Ein anderes Skript (Medic) kann bestimmen, wann es weitergeht.
local handledBy
exports('SetDeathHandled', function(value) handledBy = value and GetInvokingResource() or nil end)
exports('Respawn', function() CreateThread(respawn) end)
exports('Revive', function(health)
    health = math.max(101, math.min(200, math.floor(tonumber(health) or 150)))
    CreateThread(function()
        exclusive(function() if mode == 'playing' and IsEntityDead(PlayerPedId()) then Player.revive(health) end end)
    end)
end)
AddEventHandler('onClientResourceStop', function(resource) if resource == handledBy then handledBy = nil end end)

CreateThread(function()
    local diedAt
    while true do
        Wait(500)
        if mode ~= 'playing' or handledBy or not IsEntityDead(PlayerPedId()) then
            diedAt = nil
        elseif not diedAt then
            diedAt = GetGameTimer()
        elseif GetGameTimer() - diedAt > Config.RespawnSeconds * 1000 then
            diedAt = nil
            respawn()
        end
    end
end)

-- Standard-Spawn von basic-gamemode und spawnmanager ablösen -----------------

local function takeOverSpawn()
    if GetResourceState('spawnmanager') ~= 'started' then return end
    exports.spawnmanager:setAutoSpawnCallback(function() end)
end

AddEventHandler('onClientResourceStart', function(resource)
    if resource == 'spawnmanager' then takeOverSpawn() end
end)

-- War der Standard-Spawn schon unterwegs, steht die Figur jetzt falsch. Dann die Szene neu aufbauen.
AddEventHandler('playerSpawned', function()
    if mode ~= 'selecting' then return end
    exclusive(function()
        if mode ~= 'selecting' then return end
        Player.setModel('male', nil, true)
        Player.place(Config.Scene.position)
    end)
    SendNUIMessage({ action = 'refreshPreview' })
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if GetResourceState('spawnmanager') == 'started' then exports.spawnmanager:setAutoSpawn(false) end
    Scene.stop()
    NetworkClearClockTimeOverride()
    if mode ~= 'playing' then
        SetNuiFocus(false, false)
        Player.freeze(false)
        DoScreenFadeIn(0)
    end
end)

takeOverSpawn()
CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(100) end
    TriggerServerEvent('rp_characters:server:clientReady')
end)
