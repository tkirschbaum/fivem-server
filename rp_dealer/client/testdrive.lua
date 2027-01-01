-- Probefahrt. Start, Zeit und Ende gibt der Server vor.
Test = { active = false }
local car

local function protect(on)
    SetPlayerInvincible(PlayerId(), on)
    if GetResourceState('rp_inventory') == 'started' then exports.rp_inventory:SetWeaponsBlocked(on) end
end

local function fadeOut()
    DoScreenFadeOut(300)
    while not IsScreenFadedOut() do Wait(0) end
end

RegisterNetEvent('rp_dealer:client:testStart', function(netId, colour)
    Test.active = true
    Menu.hide()
    fadeOut()
    local deadline = GetGameTimer() + 10000
    while Test.active and not (NetworkDoesNetworkIdExist(netId) and DoesEntityExist(NetworkGetEntityFromNetworkId(netId))) and GetGameTimer() < deadline do Wait(50) end
    if not Test.active then return end
    if not NetworkDoesNetworkIdExist(netId) then return TriggerServerEvent('rp_dealer:server:testStop') end

    car = NetworkGetEntityFromNetworkId(netId)
    local ped = PlayerPedId()
    protect(true)
    SetPedIntoVehicle(ped, car, -1)
    RequestCollisionAtCoord(GetEntityCoords(car))
    while Test.active and not NetworkHasControlOfEntity(car) and GetGameTimer() < deadline do NetworkRequestControlOfEntity(car) Wait(50) end
    if not Test.active then return end
    Showroom.paint(car, colour)
    SetVehicleNumberPlateText(car, 'PROBE')
    SetVehicleDirtLevel(car, 0.0)
    SetVehicleOnGroundProperly(car)
    SetEntityInvincible(car, true)
    SetVehicleNeedsToBeHotwired(car, false)
    SetVehRadioStation(car, 'OFF')
    SetVehicleEngineOn(car, true, true, false)
    DoScreenFadeIn(400)
end)

RegisterNetEvent('rp_dealer:client:testClock', function(seconds)
    if Test.active then SendNUIMessage({ action = 'clock', data = seconds }) end
end)

RegisterNetEvent('rp_dealer:client:testEnd', function(alive)
    if not Test.active then return end
    Test.active, car = false, nil
    SendNUIMessage({ action = 'clock', data = false })
    if not alive then return protect(false) end
    fadeOut()
    -- Der Server stellt die Figur zurück ins Autohaus
    local desk = vector3(Config.Desk.x, Config.Desk.y, Config.Desk.z)
    local deadline = GetGameTimer() + 8000
    while #(GetEntityCoords(PlayerPedId()) - desk) > 10.0 and GetGameTimer() < deadline do Wait(50) end
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    RequestCollisionAtCoord(desk.x, desk.y, desk.z)
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < deadline do Wait(0) end
    SetEntityCoordsNoOffset(ped, desk.x, desk.y, desk.z, false, false, false)
    SetEntityHeading(ped, Config.Desk.h)
    FreezeEntityPosition(ped, false)
    protect(false)
    Wait(300)
    DoScreenFadeIn(400)
end)

local function abort()
    if not Test.active then return end
    Test.active, car = false, nil
    SendNUIMessage({ action = 'clock', data = false })
    protect(false)
end
RegisterNetEvent('rp_core:client:characterUnloaded', abort)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() or not Test.active then return end
    abort()
    DoScreenFadeIn(0)
end)
