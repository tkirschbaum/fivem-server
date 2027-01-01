-- Verkäufer. Jeder Spieler sieht seine eigenen, sie stehen nur in der Nähe eines Ladens.
Clerks = {}
local SHOW, HIDE = 60.0, 80.0
local peds, loading = {}, {} -- [id des Ladens]

local function spawn(shop)
    if loading[shop.id] then return end
    loading[shop.id] = true
    CreateThread(function()
        local model = joaat(shop.ped or Config.Types[shop.type].ped)
        RequestModel(model)
        local deadline = GetGameTimer() + 10000
        while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(50) end
        if HasModelLoaded(model) and loading[shop.id] then
            local ped = CreatePed(4, model, shop.x, shop.y, shop.z - 1.0, shop.h, false, false)
            SetEntityAsMissionEntity(ped, true, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetPedCanRagdoll(ped, false)
            SetPedDiesWhenInjured(ped, false)
            FreezeEntityPosition(ped, true)
            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_IMPATIENT', 0, true)
            peds[shop.id] = ped
        end
        SetModelAsNoLongerNeeded(model)
        loading[shop.id] = nil
    end)
end

local function remove(id)
    loading[id] = nil
    if peds[id] and DoesEntityExist(peds[id]) then DeleteEntity(peds[id]) end
    peds[id] = nil
end

-- Für jeden Laden mit seinem Abstand zum Spieler aufrufen
function Clerks.update(shop, distance)
    if distance < SHOW then
        if not peds[shop.id] or not DoesEntityExist(peds[shop.id]) then spawn(shop) end
    elseif distance > HIDE and (peds[shop.id] or loading[shop.id]) then
        remove(shop.id)
    end
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for id in pairs(peds) do remove(id) end
end)
