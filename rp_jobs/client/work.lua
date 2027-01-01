-- Gemeinsame Helfer: Arbeitsfahrzeug, Wegpunkt, Tragen
local routeBlip
local carried -- { kind, object, dict, name }

function Work.vehicle()
    local id = State.shift and State.shift.netId
    if not id or not NetworkDoesNetworkIdExist(id) then return 0 end
    local vehicle = NetworkGetEntityFromNetworkId(id)
    return DoesEntityExist(vehicle) and vehicle or 0
end

function Work.isOwn(vehicle) return vehicle ~= 0 and vehicle == Work.vehicle() end

function Work.finished()
    local work = State.shift and State.shift.work
    return work ~= nil and work ~= false and work.phase == 'return'
end

-- Punkt hinter dem Fahrzeug, an dem man die Ladefläche erreicht
function Work.rear(vehicle)
    local low = GetModelDimensions(GetEntityModel(vehicle))
    return GetOffsetFromEntityInWorldCoords(vehicle, 0.0, low.y - 0.6, 0.0)
end

function Work.route(target, label)
    Work.clearRoute()
    if not target then return end
    routeBlip = AddBlipForCoord(target.x, target.y, target.z)
    SetBlipSprite(routeBlip, 1)
    SetBlipColour(routeBlip, 3)
    SetBlipRoute(routeBlip, true)
    SetBlipRouteColour(routeBlip, 3)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(routeBlip)
end

function Work.clearRoute()
    if routeBlip then RemoveBlip(routeBlip) routeBlip = nil end
end

function Work.marker(pos, size)
    DrawMarker(1, pos.x, pos.y, pos.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size or 1.2, size or 1.2, 0.4, 90, 146, 245, 130, false, false, 2, false, nil, nil, false)
end
-- Pfeil über einer Tonne
function Work.arrow(pos)
    DrawMarker(2, pos.x, pos.y, pos.z + 1.9, 0.0, 0.0, 0.0, 0.0, 180.0, 0.0, 0.35, 0.35, 0.35, 90, 146, 245, 200, true, false, 2, true, nil, nil, false)
end

-- Zeichnen je nach Beruf. Liefert true, wenn etwas zu sehen ist.
function Work.draw()
    local activity = State.shift and Activity[State.shift.job]
    return Work.isPlaying() and activity and activity.draw and activity.draw() or false
end

function Work.load(request, loaded, name)
    request(name)
    local deadline = GetGameTimer() + 5000
    while not loaded(name) and GetGameTimer() < deadline do Wait(0) end
    return loaded(name)
end

function Work.play(dict, name, time, flag)
    if not Work.load(RequestAnimDict, HasAnimDictLoaded, dict) then return end
    TaskPlayAnim(PlayerPedId(), dict, name, 8.0, -8.0, time or -1, flag or 48, 0.0, false, false, false)
    RemoveAnimDict(dict)
end

-- Tragen --------------------------------------------------------------------------------------

local CARRY = {
    parcel = { model = `hei_prop_heist_box`, dict = 'anim@heists@box_carry@', name = 'idle', bone = 60309, offset = vector3(0.025, 0.08, 0.255), rotation = vector3(-145.0, 290.0, 0.0) },
    bag = { model = `prop_cs_rub_binbag_01`, dict = 'missfbi4prepp1', name = '_bag_walk_garbage_man', bone = 57005, offset = vector3(0.12, 0.0, -0.05), rotation = vector3(220.0, 120.0, 0.0) },
}

local function dropObject()
    if carried and carried.object and DoesEntityExist(carried.object) then DeleteEntity(carried.object) end
    if carried then carried.object = nil end
end

-- kind: 'parcel', 'bag' oder false
function Work.carry(kind)
    if (carried and carried.kind or false) == kind then return end
    if carried then
        local old = carried
        dropObject()
        carried = nil
        StopAnimTask(PlayerPedId(), old.dict, old.name, 2.0)
    end
    if not kind then return end
    local settings = CARRY[kind]
    local mine = { kind = kind, dict = settings.dict, name = settings.name }
    carried = mine
    CreateThread(function()
        while carried == mine do
            local ped = PlayerPedId()
            local hidden = IsPedInAnyVehicle(ped, true) or IsEntityDead(ped)
            if hidden then
                dropObject()
            else
                if not mine.object or not DoesEntityExist(mine.object) then
                    if Work.load(RequestModel, HasModelLoaded, settings.model) and carried == mine then
                        local c = GetEntityCoords(ped)
                        mine.object = CreateObject(settings.model, c.x, c.y, c.z, true, true, false)
                        SetModelAsNoLongerNeeded(settings.model)
                        AttachEntityToEntity(mine.object, ped, GetPedBoneIndex(ped, settings.bone), settings.offset.x, settings.offset.y, settings.offset.z,
                            settings.rotation.x, settings.rotation.y, settings.rotation.z, true, true, false, true, 1, true)
                    end
                end
                if carried == mine and not IsEntityPlayingAnim(ped, settings.dict, settings.name, 3) then Work.play(settings.dict, settings.name, -1, 49) end
            end
            Wait(500)
        end
    end)
end
RegisterNetEvent('rp_jobs:client:carry', Work.carry)

CreateThread(function()
    while true do
        if carried and carried.object then
            DisableControlAction(0, 21, true) -- Sprinten
            DisableControlAction(0, 22, true) -- Springen
            DisableControlAction(0, 24, true) -- Angreifen
            DisableControlAction(0, 25, true) -- Zielen
            Wait(0)
        else
            Wait(300)
        end
    end
end)

RegisterNetEvent('rp_core:client:characterUnloaded', function() Work.carry(false) end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    Work.clearRoute()
    Work.carry(false)
end)
