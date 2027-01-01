-- Zustand der eigenen Fahrzeuge in der Nähe: Farbe, Schäden, Schloss, Kofferraumklappe.
-- Der Server gibt alles über State Bags vor, hier wird es nur angewendet.
World = { near = {} } -- near: Liste { entity, info, distance }
local reported = {} -- [entity] = zuletzt gemeldete Schäden
local working = {}  -- [entity] = token, der gerade angewendet wird

function World.label(entity) local info = Entity(entity).state.rpVehicle return info and info.label or 'Fahrzeug' end

local function applyProps(vehicle, props)
    if props.color1 or props.color2 then
        local first, second = GetVehicleColours(vehicle)
        SetVehicleColours(vehicle, props.color1 or first, props.color2 or second)
    end
    if props.pearl or props.wheelColor then
        local pearl, wheel = GetVehicleExtraColours(vehicle)
        SetVehicleExtraColours(vehicle, props.pearl or pearl, props.wheelColor or wheel)
    end
    if props.rgb1 then SetVehicleCustomPrimaryColour(vehicle, props.rgb1[1], props.rgb1[2], props.rgb1[3]) end
    if props.rgb2 then SetVehicleCustomSecondaryColour(vehicle, props.rgb2[1], props.rgb2[2], props.rgb2[3]) end
    if props.windowTint then SetVehicleWindowTint(vehicle, props.windowTint) end
    if props.livery then SetVehicleLivery(vehicle, props.livery) end
    if props.wheelType then SetVehicleWheelType(vehicle, props.wheelType) end
    for _, mod in ipairs(props.mods or {}) do SetVehicleMod(vehicle, mod[1], mod[2], false) end -- { { Art, Stufe }, ... }
    for _, toggle in ipairs(props.toggles or {}) do ToggleVehicleMod(vehicle, toggle, true) end -- z. B. 18 = Turbo
end

local function applyCondition(vehicle, c)
    SetVehicleFixed(vehicle)
    SetVehicleDeformationFixed(vehicle)
    SetVehicleEngineHealth(vehicle, c.engine + 0.0)
    SetVehicleBodyHealth(vehicle, c.body + 0.0)
    SetVehiclePetrolTankHealth(vehicle, c.tank + 0.0)
    SetVehicleDirtLevel(vehicle, c.dirt + 0.0)
    for _, wheel in ipairs(c.tyres or {}) do SetVehicleTyreBurst(vehicle, wheel, true, 1000.0) end
    for _, door in ipairs(c.doors or {}) do SetVehicleDoorBroken(vehicle, door, true) end
    for _, window in ipairs(c.windows or {}) do SmashVehicleWindow(vehicle, window) end
end

-- Farbe, Schäden und Kennzeichen, sobald der Boden unter dem Fahrzeug geladen ist
local function setup(vehicle, data)
    if working[vehicle] == data.token then return end
    working[vehicle] = data.token
    CreateThread(function()
        FreezeEntityPosition(vehicle, true)
        local deadline = GetGameTimer() + 8000
        RequestCollisionAtCoord(GetEntityCoords(vehicle))
        while DoesEntityExist(vehicle) and not HasCollisionLoadedAroundEntity(vehicle) and GetGameTimer() < deadline do Wait(50) end
        if DoesEntityExist(vehicle) and NetworkHasControlOfEntity(vehicle) then
            SetVehicleModKit(vehicle, 0)
            SetVehicleHasBeenOwnedByPlayer(vehicle, true)
            SetVehicleNeedsToBeHotwired(vehicle, false)
            SetVehRadioStation(vehicle, 'OFF')
            SetVehicleNumberPlateText(vehicle, data.plate)
            applyProps(vehicle, data.props or {})
            applyCondition(vehicle, data.condition)
            if IsVehicleSeatFree(vehicle, -1) then SetVehicleOnGroundProperly(vehicle) end
            FreezeEntityPosition(vehicle, false)
            ActivatePhysics(vehicle)
            reported[vehicle] = nil
            TriggerServerEvent('rp_vehicles:server:applied', NetworkGetNetworkIdFromEntity(vehicle), data.token)
        end
        Wait(3000) -- kam die Meldung nicht an, geht es danach noch einmal von vorn
        working[vehicle] = nil
    end)
end

local TYRES = { 0, 1, 2, 3, 4, 5, 45, 47 }
local function readDamage(vehicle)
    local damage = { tyres = {}, doors = {}, windows = {} }
    for _, wheel in ipairs(TYRES) do if IsVehicleTyreBurst(vehicle, wheel, false) then table.insert(damage.tyres, wheel) end end
    for door = 0, 5 do if GetIsDoorValid(vehicle, door) and IsVehicleDoorDamaged(vehicle, door) then table.insert(damage.doors, door) end end
    if not IsThisModelABike(GetEntityModel(vehicle)) then
        for window = 0, 3 do
            -- Heruntergelassene Scheiben gelten auch als kaputt, deshalb nur bei schon beschädigter Karosserie.
            if GetVehicleBodyHealth(vehicle) < 950.0 and not IsVehicleWindowIntact(vehicle, window) then table.insert(damage.windows, window) end
        end
    end
    return damage
end

local function report(vehicle)
    local damage = readDamage(vehicle)
    local text = json.encode(damage)
    if reported[vehicle] == nil then reported[vehicle] = json.encode({ tyres = {}, doors = {}, windows = {} }) end
    if reported[vehicle] == text then return end
    reported[vehicle] = text
    TriggerServerEvent('rp_vehicles:server:damage', NetworkGetNetworkIdFromEntity(vehicle), damage)
end

CreateThread(function()
    while true do
        Wait(400)
        local own, near = GetEntityCoords(PlayerPedId()), {}
        for _, vehicle in ipairs(GetGamePool('CVehicle')) do
            local state = Entity(vehicle).state
            local info = state.rpVehicle
            if info then
                local gap = #(own - GetEntityCoords(vehicle))
                local locked = state.rpLocked and 2 or 1
                if GetVehicleDoorLockStatus(vehicle) ~= locked then SetVehicleDoorsLocked(vehicle, locked) end
                if NetworkHasControlOfEntity(vehicle) then
                    if state.rpSetup then
                        if gap < 150.0 then setup(vehicle, state.rpSetup) else FreezeEntityPosition(vehicle, true) end
                    else
                        report(vehicle)
                        local open = GetVehicleDoorAngleRatio(vehicle, 5) > 0.1
                        if state.rpTrunk and not open then SetVehicleDoorOpen(vehicle, 5, false, false)
                        elseif state.rpTrunk == false and open and not IsVehicleDoorDamaged(vehicle, 5) then SetVehicleDoorShut(vehicle, 5, false) end
                    end
                end
                if gap < 25.0 then near[#near + 1] = { entity = vehicle, info = info, distance = gap } end
            end
        end
        table.sort(near, function(a, b) return a.distance < b.distance end)
        World.near = near
        for vehicle in pairs(reported) do if not DoesEntityExist(vehicle) then reported[vehicle] = nil end end
    end
end)

-- Blinken und Ton beim Auf- und Zuschließen
RegisterNetEvent('rp_vehicles:client:blink', function(netId, locked)
    if not NetworkDoesNetworkIdExist(netId) then return end
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not DoesEntityExist(vehicle) then return end
    PlaySoundFromEntity(-1, locked and 'Remote_Control_Close' or 'Remote_Control_Open', vehicle, 'PI_Menu_Sounds', false, 0)
    for _ = 1, locked and 1 or 2 do
        SetVehicleLights(vehicle, 2)
        Wait(180)
        SetVehicleLights(vehicle, 0)
        Wait(150)
    end
end)
