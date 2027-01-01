-- Probefahrt: allein in einer eigenen Welt (Routing Bucket). Zeit und Ende bestimmt der Server.
TestDrive = {}
local BUCKET = 50000
local running = {} -- [src] = { entity, stop }

function TestDrive.active(src) return running[src] ~= nil end

local function removeCar(test)
    if test.entity and DoesEntityExist(test.entity) then DeleteEntity(test.entity) end
    test.entity = nil
end

local function release(src)
    SetPlayerRoutingBucket(src, 0)
    Core.SetSpawned(src, true)
end

local function toDesk(ped) SetEntityCoords(ped, Config.Desk.x, Config.Desk.y, Config.Desk.z - 1.0, false, false, false, false) end

local function finish(src, test)
    local ped = GetPlayerPed(src)
    local alive = ped and ped ~= 0 and GetEntityHealth(ped) > 0
    TriggerClientEvent('rp_dealer:client:testEnd', src, alive == true)
    if alive then Wait(700) end -- der Bildschirm wird erst schwarz
    if running[src] ~= test then return end
    removeCar(test)
    if alive then
        toDesk(ped)
        local deadline = GetGameTimer() + 5000
        while running[src] == test and not Near(src, Config.Desk, 15.0, true) and GetGameTimer() < deadline do Wait(100) end
    end
    if running[src] ~= test then return end
    running[src] = nil
    release(src)
end

local function watch(src, test)
    local deadline, seated = GetGameTimer() + 20000, false
    while running[src] == test and not test.stop do
        Wait(500)
        if running[src] ~= test then return end
        local ped = GetPlayerPed(src)
        local inside = ped and ped ~= 0 and DoesEntityExist(test.entity) and GetVehiclePedIsIn(ped, false) == test.entity
        if inside and not seated then
            seated, deadline = true, GetGameTimer() + Config.TestSeconds * 1000
            TriggerClientEvent('rp_dealer:client:testClock', src, Config.TestSeconds)
        end
        if GetGameTimer() >= deadline or (seated and not inside) or not ped or ped == 0 or GetEntityHealth(ped) <= 0 then break end
    end
    if running[src] == test then finish(src, test) end
end

function TestDrive.start(src, model, kind, colour)
    if running[src] then return false, 'busy' end
    local test = {}
    running[src] = test
    -- Während der Fahrt wird die Position nicht gespeichert. Wer abbricht, landet dort, wo er vorher war.
    Core.SetSpawned(src, false)
    local bucket = BUCKET + src
    SetRoutingBucketPopulationEnabled(bucket, false)
    SetPlayerRoutingBucket(src, bucket)

    local spot = Config.TestSpawn
    local entity = CreateVehicleServerSetter(joaat(model), kind, spot.x, spot.y, spot.z, spot.h)
    local deadline = GetGameTimer() + 3000
    while entity and entity ~= 0 and not DoesEntityExist(entity) and GetGameTimer() < deadline do Wait(0) end
    local exists = entity and entity ~= 0 and DoesEntityExist(entity)
    if running[src] ~= test then -- inzwischen gegangen
        if exists then DeleteEntity(entity) end
        return false, 'busy'
    end
    if not exists then
        running[src] = nil
        release(src)
        return false, 'spawn_failed'
    end
    test.entity = entity
    SetEntityRoutingBucket(entity, bucket)
    Entity(entity).state:set('fuel', 100, true)
    TriggerClientEvent('rp_dealer:client:testStart', src, NetworkGetNetworkIdFromEntity(entity), colour)
    CreateThread(function() watch(src, test) end)
    return true
end

RegisterNetEvent('rp_dealer:server:testStop', function()
    local test = running[source]
    if test then test.stop = true end
end)

-- Beim Abmelden setzt rp_characters die Welt selbst.
local function gone(src)
    local test = running[src]
    if not test then return end
    running[src] = nil
    removeCar(test)
end
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('rp_core:server:characterUnloaded', function(src) gone(src) end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src, test in pairs(running) do
        removeCar(test)
        local ped = GetPlayerPed(src)
        if ped and ped ~= 0 then toDesk(ped) end
        pcall(release, src)
    end
end)
