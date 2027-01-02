-- Was der Spieler gerade tun kann: Garage, Abschlepphof, Zapfsäule, Kofferraum. Dazu Karte und Markierungen.
local PUMPS = { `prop_gas_pump_1a`, `prop_gas_pump_1b`, `prop_gas_pump_1c`, `prop_gas_pump_1d`, `prop_gas_pump_old2`, `prop_gas_pump_old3`, `prop_vintage_pump` }
local current      -- { text, command, run }
local marker       -- Punkt in Sichtweite

local places = {}
for index, garage in ipairs(Config.Garages) do places[#places + 1] = { id = index, spot = garage, pos = vector3(garage.pos.x, garage.pos.y, garage.pos.z) } end
places[#places + 1] = { id = 'impound', spot = Config.Impound, pos = vector3(Config.Impound.pos.x, Config.Impound.pos.y, Config.Impound.pos.z) }


-- Garagen am eigenen Haus. Das Menü öffnet das Skript des Hauses, hier geht es nur ums Einparken.
local private = {}
local function privateNear(own)
    for _, garage in ipairs(private) do if #(own - garage.at) < garage.reach then return garage end end
end
function PrivateGarage(id) for _, garage in ipairs(private) do if garage.id == id then return garage end end end
RegisterNetEvent('rp_vehicles:client:privateGarages', function(list)
    private = list
    for _, garage in ipairs(list) do garage.at = vector3(garage.pos.x, garage.pos.y, garage.pos.z) end
end)
CreateThread(function()
    Wait(1500)
    if Core.IsCharacterLoaded() then TriggerServerEvent('rp_vehicles:server:privateGarages') end
end)
exports('OpenGarage', function(id) if PrivateGarage(id) then Menu.garage(id) end end)

local function blip(pos, sprite, colour, label)
    local handle = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(handle, sprite)
    SetBlipColour(handle, colour)
    SetBlipScale(handle, 0.7)
    SetBlipAsShortRange(handle, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(handle)
end

CreateThread(function()
    for _, entry in ipairs(places) do blip(entry.pos, entry.id == 'impound' and 68 or 357, entry.id == 'impound' and 47 or 3, entry.id == 'impound' and 'Abschlepphof' or 'Garage') end
    for _, station in ipairs(Config.Stations) do blip(station, 361, 1, 'Tankstelle') end
end)

local function nearPlace(own)
    local best, gap
    for _, entry in ipairs(places) do
        local distance = #(own - entry.pos)
        if not gap or distance < gap then best, gap = entry, distance end
    end
    return best, gap
end

local function nearSpot(own, entry)
    for _, spot in ipairs(entry.spot.spots) do if #(own - vector3(spot.x, spot.y, spot.z)) < 6.0 then return true end end
    return false
end

local function pumpNear(own)
    local close = false
    for _, station in ipairs(Config.Stations) do close = close or #(own - vector3(station.x, station.y, station.z)) < Config.StationReach end
    if not close then return false end
    for _, model in ipairs(PUMPS) do
        if GetClosestObjectOfType(own.x, own.y, own.z, 3.0, model, false, false, false) ~= 0 then return true end
    end
    return false
end

-- Punkt am Heck, bei Heckmotor vorn
local function trunkPoint(vehicle)
    local bone = GetEntityBoneIndexByName(vehicle, 'boot')
    local low, high = GetModelDimensions(GetEntityModel(vehicle))
    local front = bone ~= -1 and GetOffsetFromEntityGivenWorldCoords(vehicle, GetWorldPositionOfEntityBone(vehicle, bone)).y > 0.5
    return GetOffsetFromEntityInWorldCoords(vehicle, 0.0, front and high.y + 0.3 or low.y - 0.3, 0.0)
end

local function openTrunk(vehicle)
    local ok, err = Core.Await('rp_vehicles:trunk', NetworkGetNetworkIdFromEntity(vehicle))
    if not ok then Notice(err) end
end

local function onFoot(ped, own, entry, gap)
    if gap < 2.0 then
        return { command = 'fahrzeugaktion', text = entry.spot.label, run = function() Menu.garage(entry.id) end }
    end
    local vehicle
    for _, other in ipairs(World.near) do if not other.info.trailer then vehicle = other break end end
    if vehicle and vehicle.distance < 6.0 and pumpNear(own) then
        return { command = 'fahrzeugaktion', text = 'Tanken: ' .. vehicle.info.label, run = function() Menu.pump(vehicle.entity) end }
    end
    for _, other in ipairs(World.near) do
        if other.distance > 6.0 then break end
        if other.info.trunk and DoesEntityExist(other.entity) and not Entity(other.entity).state.rpLocked
            and #(own.xy - trunkPoint(other.entity).xy) < 1.2 then
            return { command = 'kofferraum', text = 'Kofferraum', run = function() openTrunk(other.entity) end }
        end
    end
end

local function inVehicle(ped, own, entry, gap)
    local vehicle, home = GetVehiclePedIsIn(ped, false), privateNear(own)
    if home then entry, gap = home, 0.0 end
    if entry.id == 'impound' or GetPedInVehicleSeat(vehicle, -1) ~= ped then return end
    local info = Entity(vehicle).state.rpVehicle
    if not info or info.service then return end
    if gap > 8.0 and not nearSpot(own, entry) then return end
    return { command = 'fahrzeugaktion', text = 'Einparken', drive = true, run = function()
        if GetEntitySpeed(vehicle) > 3.0 then return end
        local ok, err = Core.Await('rp_vehicles:store', entry.id)
        if ok then Notice('Dein Fahrzeug steht in der Garage.', false) else Notice(err) end
    end }
end

local keyNames = { fahrzeugaktion = 'E', kofferraum = 'K' }
local function keyName(command)
    local text = GetControlInstructionalButton(0, joaat(command) | 0x80000000, true) or ''
    return text:match('^t_(.+)') or keyNames[command]
end

local shown
local function setHint(action)
    local text = action and action.command .. action.text or nil
    if shown == text then return end
    shown = text
    Menu.hint(action and { key = keyName(action.command), text = action.text })
end

local playing = false
AddEventHandler('rp_characters:client:spawned', function() playing = true end)
RegisterNetEvent('rp_core:client:characterUnloaded', function() playing = false end)

CreateThread(function()
    playing = playing or Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam())
    while true do
        Wait(300)
        current, marker = nil, nil
        local ped = PlayerPedId()
        if playing and not IsNuiFocused() and not IsPauseMenuActive() and not IsEntityDead(ped) then
            local own = GetEntityCoords(ped)
            local entry, gap = nearPlace(own)
            if gap < 40.0 then marker = entry.pos end
            if IsPedInAnyVehicle(ped, false) then current = inVehicle(ped, own, entry, gap)
            elseif not IsPedInAnyVehicle(ped, true) then current = onFoot(ped, own, entry, gap) end
        end
        setHint(current)
    end
end)

CreateThread(function()
    while true do
        if marker then
            DrawMarker(1, marker.x, marker.y, marker.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.6, 1.6, 0.4, 90, 146, 245, 110, false, false, 2, false, nil, nil, false)
            if current and current.drive then DisableControlAction(0, 86, true) end -- E ist im Auto die Hupe
            Wait(0)
        else
            Wait(300)
        end
    end
end)

local running = false
local function bind(name, description, key)
    RegisterCommand(name, function()
        local action = current
        if not action or action.command ~= name or running or IsNuiFocused() then return end
        running = true
        local ok, err = pcall(action.run)
        running = false
        if not ok then print('^1[rp_vehicles] ' .. tostring(err) .. '^7') end
    end, false)
    RegisterKeyMapping(name, description, 'keyboard', key)
end
bind('fahrzeugaktion', 'Garage, Abschlepphof und Tanken', 'E')
bind('kofferraum', 'Kofferraum öffnen', 'K')
