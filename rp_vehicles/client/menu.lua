-- Fenster für Garage, Abschlepphof und Tankstelle
Menu = { open = false }
local uiReady, place, pumpAt = false, nil, nil

local function hideHud(hidden)
    if GetResourceState('rp_hud') == 'started' then exports.rp_hud:SetHidden(hidden) end
end

local function show(action, data)
    if not uiReady or IsNuiFocused() then return end
    Menu.open = true
    SetNuiFocus(true, true)
    TriggerScreenblurFadeIn(200)
    hideHud(true)
    SendNUIMessage({ action = action, data = data })
end

function Menu.hide()
    if not Menu.open then return end
    Menu.open = false
    SetNuiFocus(false, false)
    TriggerScreenblurFadeOut(200)
    hideHud(false)
    SendNUIMessage({ action = 'close' })
end

local loading = false
local function request(name, ...)
    if loading then return end
    loading = true
    local data, err = Core.Await(name, ...)
    loading = false
    if data then return data end
    Notice(err)
end

function Menu.garage(id)
    local data = request('rp_vehicles:garage', id)
    if not data then return end
    place = id
    show('garage', data)
end

function Menu.pump(vehicle)
    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    local data = request('rp_vehicles:pump', netId)
    if not data then return end
    pumpAt = netId
    show('pump', data)
end

function Menu.hint(data) SendNUIMessage({ action = 'hint', data = data or false }) end

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) Menu.hide() end)

-- Freie Stellen auf der Straße neben der Garage, falls alle festen Plätze belegt sind
local function streetSpots()
    local spot = place == 'impound' and Config.Impound or Config.Garages[place] or PrivateGarage(place)
    local list = {}
    for index = 1, 10 do
        local found, coords, heading = GetNthClosestVehicleNodeWithHeading(spot.pos.x, spot.pos.y, spot.pos.z, index, 1, 3.0, 0)
        if found then list[#list + 1] = { x = coords.x, y = coords.y, z = coords.z + 0.5, h = heading } end
    end
    return list
end

RegisterNUICallback('take', function(data, cb)
    local ok, err = Core.Await('rp_vehicles:take', place, data.id, data.account, streetSpots())
    cb({ ok = ok == true, error = err })
    if ok then
        Menu.hide()
        Notice('Dein Fahrzeug steht für dich bereit.', false)
    end
end)

RegisterNUICallback('key', function(data, cb)
    local ok, err = Core.Await('rp_vehicles:key', place, data.id, data.account, data.newLock == true)
    local fresh = ok and Core.Await('rp_vehicles:garage', place) or nil
    cb({ ok = ok == true, error = err, data = fresh or nil })
end)

RegisterNUICallback('mark', function(data, cb)
    cb({ ok = true })
    if tonumber(data.x) and tonumber(data.y) then
        SetNewWaypoint(data.x + 0.0, data.y + 0.0)
        Menu.hide()
        Notice('Der Ort ist auf deiner Karte markiert.', false)
    end
end)
RegisterNUICallback('markImpound', function(_, cb)
    cb({ ok = true })
    SetNewWaypoint(Config.Impound.pos.x, Config.Impound.pos.y)
    Menu.hide()
    Notice('Der Abschlepphof ist auf deiner Karte markiert.', false)
end)

RegisterNUICallback('fill', function(data, cb)
    local ok, err = Core.Await('rp_vehicles:fill', pumpAt, data.liters, data.account)
    cb({ ok = ok == true, error = err })
    if ok then
        Menu.hide()
        Notice(('%d Liter getankt.'):format(data.liters), false)
    end
end)

CreateThread(function()
    while true do
        Wait(300)
        if Menu.open and (IsEntityDead(PlayerPedId()) or not IsScreenFadedIn()) then Menu.hide() end
    end
end)
RegisterNetEvent('rp_core:client:characterUnloaded', Menu.hide)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() or not Menu.open then return end
    SetNuiFocus(false, false)
    TriggerScreenblurFadeOut(0)
end)
