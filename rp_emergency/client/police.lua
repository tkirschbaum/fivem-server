-- Was mit der eigenen Figur passiert: Handschellen, geführt werden, Haft
Police = {}
local cuffed, escortedBy, jail = false, nil, nil
local DICT, CLIP = 'mp_arresting', 'idle'
-- Schießen, Schlagen, Springen, Einsteigen, Aussteigen, Lenken, Deckung, Klettern
local CONTROLS = { 24, 25, 257, 140, 141, 142, 143, 263, 264, 22, 23, 75, 59, 60, 71, 72, 44, 37, 47, 58 }

function Police.isCuffed() return cuffed end

local function weapons(blocked)
    if GetResourceState('rp_inventory') == 'started' then exports.rp_inventory:SetWeaponsBlocked(blocked) end
end

local function wheel(blocked)
    if GetResourceState('rp_wheel') == 'started' then exports.rp_wheel:SetBlocked(blocked) end
end

local function detach()
    if not escortedBy then return end
    escortedBy = nil
    DetachEntity(PlayerPedId(), true, false)
end

local function loadAnim(dict)
    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 3000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < deadline do Wait(0) end
    return HasAnimDictLoaded(dict)
end
Police.loadAnim = loadAnim

local function uncuff()
    if not cuffed then return end
    cuffed = false
    detach()
    weapons(jail ~= nil)
    wheel(false)
    SetEnableHandcuffs(PlayerPedId(), false)
    StopAnimTask(PlayerPedId(), DICT, CLIP, 2.0)
end

RegisterNetEvent('rp_emergency:client:cuffed', function(value)
    if not value then return uncuff() end
    if cuffed then return end
    cuffed = true
    HideWindow()
    wheel(true)
    TriggerEvent('rp_phone:client:close')
    weapons(true)
    SetEnableHandcuffs(PlayerPedId(), true)
    loadAnim(DICT)
    while cuffed do
        local ped = PlayerPedId()
        if not IsEntityDead(ped) and not IsEntityPlayingAnim(ped, DICT, CLIP, 3) then TaskPlayAnim(ped, DICT, CLIP, 8.0, -8.0, -1, 49, 0.0, false, false, false) end
        for _, control in ipairs(CONTROLS) do DisableControlAction(0, control, true) end
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then TaskLeaveVehicle(ped, vehicle, 16) end
        Wait(0)
    end
end)

RegisterNetEvent('rp_emergency:client:escort', function(src)
    detach()
    if not src then return end
    escortedBy = src
    while escortedBy == src do
        local player = GetPlayerFromServerId(src)
        local officer, ped = player ~= -1 and GetPlayerPed(player) or 0, PlayerPedId()
        if officer == 0 or IsEntityDead(officer) or IsEntityDead(ped) or IsPedInAnyVehicle(officer, false) then
            if IsEntityAttached(ped) then DetachEntity(ped, true, false) end
        elseif not IsEntityAttachedToEntity(ped, officer) then
            AttachEntityToEntity(ped, officer, 11816, 0.45, 0.45, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
        end
        Wait(200)
    end
end)

RegisterNetEvent('rp_emergency:client:seat', function(netId)
    local ped = PlayerPedId()
    if not netId then
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 then TaskLeaveVehicle(ped, vehicle, 16) end
        return
    end
    detach()
    if not NetworkDoesNetworkIdExist(netId) then return end
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    for _, seat in ipairs({ 2, 1, 4, 3, 0 }) do
        if seat < GetVehicleModelNumberOfSeats(GetEntityModel(vehicle)) - 1 and IsVehicleSeatFree(vehicle, seat) then return SetPedIntoVehicle(ped, vehicle, seat) end
    end
    Notice('Im Fahrzeug ist kein Platz frei.')
end)

-- Haft ------------------------------------------------------------------------------------------

local function put(place)
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then ClearPedTasksImmediately(ped) end
    RequestCollisionAtCoord(place.x, place.y, place.z)
    SetEntityCoords(ped, place.x, place.y, place.z - 1.0, false, false, false, false)
    SetEntityHeading(ped, place.h)
end

local function showJail() SendNUIMessage({ action = 'jail', data = jail and { seconds = math.max(0, (jail.endsAt - GetGameTimer()) // 1000), reason = jail.reason } or false }) end

RegisterNetEvent('rp_emergency:client:jail', function(data)
    local was = jail
    if not data then
        jail = nil
        weapons(cuffed)
        showJail()
        if was then put(Config.Jail.release) end
        return
    end
    detach()
    local mine = { cell = data.cell, reason = data.reason, endsAt = GetGameTimer() + data.seconds * 1000 }
    jail = mine
    HideWindow()
    weapons(true)
    put(mine.cell)
    showJail()
    local cell = vector3(mine.cell.x, mine.cell.y, mine.cell.z)
    while jail == mine do
        Wait(500)
        local ped = PlayerPedId()
        if jail == mine and not IsEntityDead(ped) and IsScreenFadedIn() and #(GetEntityCoords(ped) - cell) > Config.Jail.radius then put(mine.cell) end
    end
end)

function Police.reset()
    uncuff()
    detach()
    jail = nil
    weapons(false)
    showJail()
end
