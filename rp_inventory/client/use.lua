-- Essen, Trinken, Verarzten, Rauchen: Bewegung und Balken. Die Wirkung bestimmt der Server.
UseItem = {}
local running = false
local CANCEL = 73 -- X
local HAND = 60309

local ANIMS = {
    eat = { dict = 'mp_player_inteat@burger', name = 'mp_player_int_eat_burger', offset = vector3(0.02, 0.02, -0.02), rotation = vector3(0.0, 0.0, 0.0) },
    drink = { dict = 'mp_player_intdrink', name = 'loop_bottle', offset = vector3(0.03, 0.03, 0.02), rotation = vector3(0.0, 0.0, -1.5) },
    heal = { dict = 'anim@heists@narcotics@funding@gang_idle', name = 'gang_chatting_idle01' },
}

function UseItem.isRunning() return running end

local function waitFor(loaded, name)
    local deadline = GetGameTimer() + 3000
    while not loaded(name) and GetGameTimer() < deadline do Wait(0) end
    return loaded(name)
end

local function createProp(name, anim)
    local model = joaat(name)
    if not IsModelInCdimage(model) then return nil end
    RequestModel(model)
    if not waitFor(HasModelLoaded, model) then return nil end
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local object = CreateObject(model, coords.x, coords.y, coords.z, true, true, false)
    SetModelAsNoLongerNeeded(model)
    AttachEntityToEntity(object, ped, GetPedBoneIndex(ped, HAND), anim.offset.x, anim.offset.y, anim.offset.z,
        anim.rotation.x, anim.rotation.y, anim.rotation.z, true, true, false, true, 0, true)
    return object
end

RegisterNetEvent('rp_inventory:client:use', function(name, token)
    if running then return end
    running = true
    local def = Items[name]
    local use, ped = def.use, PlayerPedId()
    local anim, prop = ANIMS[use.anim], nil

    if anim then
        RequestAnimDict(anim.dict)
        if waitFor(HasAnimDictLoaded, anim.dict) then
            TaskPlayAnim(ped, anim.dict, anim.name, 8.0, -8.0, -1, 49, 0.0, false, false, false)
            RemoveAnimDict(anim.dict)
        end
        if use.prop then prop = createProp(use.prop, anim) end
    elseif use.scenario and not IsPedInAnyVehicle(ped, false) then
        TaskStartScenarioInPlace(ped, use.scenario, 0, true)
    end

    SendNUIMessage({ action = 'progress', data = { item = name, time = use.time } })
    local endsAt, completed = GetGameTimer() + use.time, true
    while GetGameTimer() < endsAt do
        DisableControlAction(0, CANCEL, true)
        DisablePlayerFiring(PlayerId(), true)
        if IsDisabledControlJustPressed(0, CANCEL) or IsEntityDead(PlayerPedId()) or not Menu.isLoaded() then
            completed = false
            break
        end
        Wait(0)
    end
    SendNUIMessage({ action = 'progress', data = false })

    ped = PlayerPedId()
    if use.scenario then
        ClearPedTasks(ped)
    elseif anim then
        StopAnimTask(ped, anim.dict, anim.name, 2.0)
    end
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    running = false
    TriggerServerEvent('rp_inventory:server:useDone', token, completed)
end)

RegisterNetEvent('rp_inventory:client:heal', function(amount)
    local ped = PlayerPedId()
    if IsEntityDead(ped) then return end
    SetEntityHealth(ped, math.min(GetPedMaxHealth(ped), GetEntityHealth(ped) + amount))
end)

-- Hungern schwächt, tötet aber nicht. Figuren sterben bei 100.
RegisterNetEvent('rp_inventory:client:starving', function(damage)
    local ped = PlayerPedId()
    local health = GetEntityHealth(ped)
    if IsEntityDead(ped) or health <= 110 then return end
    SetEntityHealth(ped, math.max(110, health - damage))
end)
