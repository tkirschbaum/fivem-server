-- Was in der Welt zu sehen ist: Abgelegtes am Boden und Rucksäcke auf dem Rücken.
-- Alle Objekte bestehen nur auf dem eigenen Rechner, so bleibt nie etwas auf dem Server übrig.
local drops = {}   -- [id] = { coords, model, object }
local backpacks = {} -- [ped] = object
local VISIBLE, REACH = 60.0, 2.0
local BACKPACK = `p_michael_backpack_s`
local BONE = 24818

local function loadModel(model)
    if not IsModelInCdimage(model) then return false end
    RequestModel(model)
    local deadline = GetGameTimer() + 3000
    while not HasModelLoaded(model) do
        if GetGameTimer() > deadline then return false end
        Wait(0)
    end
    return true
end

local function deleteObject(object)
    if object and DoesEntityExist(object) then DeleteEntity(object) end
end

-- Am Boden ----------------------------------------------------------------------

local function clearDrops()
    for _, drop in pairs(drops) do deleteObject(drop.object) end
    drops = {}
end

local function setDrop(data)
    if drops[data.id] then deleteObject(drops[data.id].object) end
    drops[data.id] = { coords = vector3(data.coords.x, data.coords.y, data.coords.z), model = data.model }
end

RegisterNetEvent('rp_inventory:client:drops', function(list)
    clearDrops()
    for _, data in ipairs(list) do setDrop(data) end
end)
RegisterNetEvent('rp_inventory:client:drop', setDrop)
RegisterNetEvent('rp_inventory:client:dropRemoved', function(id)
    if drops[id] then deleteObject(drops[id].object) end
    drops[id] = nil
end)

local function showDrop(id, drop)
    drop.failed = GetGameTimer() + 10000 -- klappt es nicht, erst später wieder versuchen
    local model = joaat(drop.model)
    if not loadModel(model) then model = joaat(Config.DropModel) if not loadModel(model) then return end end
    if drops[id] ~= drop then return end
    local object = CreateObject(model, drop.coords.x, drop.coords.y, drop.coords.z + 0.3, false, false, false)
    SetModelAsNoLongerNeeded(model)
    PlaceObjectOnGroundProperly(object)
    FreezeEntityPosition(object, true)
    SetEntityCollision(object, false, false)
    drop.object = object
end

-- Name der Taste, die der Spieler fürs Inventar eingestellt hat
local function keyName()
    local text = GetControlInstructionalButton(0, joaat('inventar') | 0x80000000, true) or ''
    return text:match('^t_(.+)') or 'Tab'
end

local hint = false
local function setHint(value)
    if value == hint then return end
    hint = value
    SendNUIMessage({ action = 'hint', data = value and { key = keyName() } or false })
end

CreateThread(function()
    while true do
        Wait(400)
        local near = false
        if Menu.isLoaded() then
            local ped = PlayerPedId()
            local own = GetEntityCoords(ped)
            for id, drop in pairs(drops) do
                local distance = #(own - drop.coords)
                if distance < VISIBLE then
                    if not (drop.object and DoesEntityExist(drop.object)) and (drop.failed or 0) < GetGameTimer() then showDrop(id, drop) end
                elseif drop.object then
                    deleteObject(drop.object)
                    drop.object, drop.failed = nil, nil
                end
                near = near or #(own - vector3(0.0, 0.0, 1.0) - drop.coords) <= REACH
            end
            near = near and not Menu.open and not IsPedInAnyVehicle(ped, false) and not IsEntityDead(ped) and not IsPauseMenuActive()
        end
        setHint(near)
    end
end)

-- Rucksäcke -----------------------------------------------------------------------

local function attachBackpack(ped)
    if not loadModel(BACKPACK) or not DoesEntityExist(ped) then return end
    local coords = GetEntityCoords(ped)
    local object = CreateObject(BACKPACK, coords.x, coords.y, coords.z, false, false, false)
    SetEntityCollision(object, false, false)
    AttachEntityToEntity(object, ped, GetPedBoneIndex(ped, BONE), 0.07, -0.11, -0.05, 0.0, 90.0, 175.0, true, true, false, true, 1, true)
    backpacks[ped] = object
end

CreateThread(function()
    while true do
        Wait(500)
        local wanted = {}
        for _, player in ipairs(GetActivePlayers()) do
            local ped = GetPlayerPed(player)
            local wears = Player(GetPlayerServerId(player)).state.rpBackpack
            -- Im Fahrzeug würde er durch den Sitz ragen.
            if wears and DoesEntityExist(ped) and IsEntityVisible(ped) and not IsPedInAnyVehicle(ped, false) then wanted[ped] = true end
        end
        for ped, object in pairs(backpacks) do
            if not wanted[ped] or not DoesEntityExist(object) or not IsEntityAttachedToEntity(object, ped) then
                deleteObject(object)
                backpacks[ped] = nil
            end
        end
        for ped in pairs(wanted) do if not backpacks[ped] then attachBackpack(ped) end end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    clearDrops()
    for _, object in pairs(backpacks) do deleteObject(object) end
end)
