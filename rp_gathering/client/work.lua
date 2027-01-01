-- Abbauen: Kamera, Werkzeug, Schläge. Die Punkte kommen vom Server, das Spielfeld zeichnet web/app.js.
Work = {}
local job -- { rock, settings, tool, container, cam, ped }

local function deleteObject(object)
    if object and DoesEntityExist(object) then DeleteEntity(object) end
end

local function createObject(name, coords)
    local model = joaat(name)
    if not IsModelInCdimage(model) or not Load(RequestModel, HasModelLoaded, model) then return nil end
    local object = CreateObject(model, coords.x, coords.y, coords.z, true, true, false)
    SetModelAsNoLongerNeeded(model)
    return object
end

local function setHud(hidden)
    if GetResourceState('rp_hud') == 'started' then exports.rp_hud:SetHidden(hidden) end
end

-- Räumt alles auf, egal in welchem Zustand.
function Work.stop()
    local old = job
    if not old then return end
    job = nil
    State.open = nil
    SetNuiFocus(false, false)
    Send('work', false)
    TriggerServerEvent('rp_gathering:server:cancel')
    if old.cam then
        RenderScriptCams(false, true, 400, true, true)
        DestroyCam(old.cam, false)
    end
    deleteObject(old.tool)
    deleteObject(old.container)
    if DoesEntityExist(old.ped) then
        FreezeEntityPosition(old.ped, false)
        StopAnimTask(old.ped, old.settings.anim.dict, old.settings.anim.name, 3.0)
    end
    RemoveAnimDict(old.settings.anim.dict)
    exports.rp_inventory:SetWeaponsBlocked(false)
    setHud(false)
end

-- Kamera schräg hinter der Schulter. Steht dort eine Wand, rückt sie näher.
local function startCamera(mine)
    local target = mine.rock.pos + vector3(0.0, 0.0, 0.5)
    local wanted = GetOffsetFromEntityInWorldCoords(mine.ped, 1.1, -2.2, 1.0)
    local head = GetEntityCoords(mine.ped) + vector3(0.0, 0.0, 0.7)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(head.x, head.y, head.z, wanted.x, wanted.y, wanted.z, 1, mine.ped, 4)
    local _, hit, place = GetShapeTestResult(ray)
    if hit == 1 or hit == true then wanted = head + (place - head) * 0.8 end
    mine.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', wanted.x, wanted.y, wanted.z, 0.0, 0.0, 0.0, 50.0, false, 2)
    PointCamAtCoord(mine.cam, target.x, target.y, target.z)
    SetCamActive(mine.cam, true)
    RenderScriptCams(true, true, 500, true, true)
end

local function effect(mine, scale)
    if not Load(RequestNamedPtfxAsset, HasNamedPtfxAssetLoaded, 'core') then return end
    UseParticleFxAssetNextCall('core')
    StartNetworkedParticleFxNonLoopedAtCoord(mine.settings.effect, mine.rock.pos.x, mine.rock.pos.y, mine.rock.pos.z + 0.6, 0.0, 0.0, 0.0, scale, false, false, false)
end

function Work.start(rock)
    if job or State.open then return end
    local settings = Config.Work[rock.place.work]
    local mine = { rock = rock, settings = settings, ped = PlayerPedId() }
    job, State.open = mine, 'work'
    CreateThread(function()
        local data, err, text = Core.Await('rp_gathering:start', rock.place.id, rock.index)
        if job ~= mine then return TriggerServerEvent('rp_gathering:server:cancel') end
        if not data then
            job, State.open = nil, nil
            return NotifyCode(err, text)
        end
        local ped = mine.ped
        exports.rp_inventory:SetWeaponsBlocked(true)
        setHud(true)
        SetNuiFocus(true, true)
        TaskTurnPedToFaceCoord(ped, rock.pos.x, rock.pos.y, rock.pos.z, 600)
        Wait(600)
        if job ~= mine then return end
        FreezeEntityPosition(ped, true)
        Load(RequestAnimDict, HasAnimDictLoaded, settings.anim.dict)

        -- Zwischen den Ladezeiten kann schon abgebrochen sein, dann gehört das Objekt niemandem mehr.
        local tool = createObject(settings.tool.model, GetEntityCoords(ped))
        if job ~= mine then return deleteObject(tool) end
        mine.tool = tool
        if tool then
            local o, r = settings.tool.offset, settings.tool.rotation
            AttachEntityToEntity(tool, ped, GetPedBoneIndex(ped, 57005), o[1], o[2], o[3], r[1], r[2], r[3], false, true, false, true, 0, true)
        end
        local container = createObject(settings.container.model, GetOffsetFromEntityInWorldCoords(ped, -0.8, 0.2, -0.6))
        if job ~= mine then return deleteObject(container) end
        mine.container = container
        if container then
            PlaceObjectOnGroundProperly(container)
            FreezeEntityPosition(container, true)
        end
        startCamera(mine)
        data.title = settings.text
        Send('work', data)

        -- Gestorben, umgefahren oder weggebeamt: abbrechen
        while job == mine do
            Wait(200)
            if job == mine and (IsEntityDead(ped) or PlayerPedId() ~= ped or #(GetEntityCoords(ped) - rock.pos) > Config.Reach + 2.0) then Work.stop() end
        end
    end)
end

-- result: 2 perfekt, 1 gut, 0 daneben
RegisterNUICallback('swing', function(data, cb)
    cb({ ok = true })
    local mine = job
    if not mine or not mine.cam then return end
    local anim = mine.settings.anim
    TaskPlayAnim(mine.ped, anim.dict, anim.name, 8.0, -8.0, -1, 2, 0.0, false, false, false)
    SetTimeout(anim.impact, function()
        if job == mine and (tonumber(data.result) or 0) > 0 then effect(mine, data.result == 2 and 0.6 or 0.35) end
    end)
end)

RegisterNUICallback('cancel', function(_, cb)
    cb({ ok = true })
    Work.stop()
end)

RegisterNUICallback('finish', function(data, cb)
    cb({ ok = true })
    local mine = job
    if not mine or not mine.cam or mine.finishing then return end
    mine.finishing = true
    local result, err, text = Core.Await('rp_gathering:finish', data.clicks)
    if result then
        if job == mine then effect(mine, 1.2) end
        World.rest(mine.rock.place.id, mine.rock.index, result.rest)
        if result.count == 0 then Notify(mine.settings.nothing)
        elseif result.flawless then Notify('Jeder Schlag perfekt! Dafür gibt es einen Fund extra.') end
    else
        NotifyCode(err, text)
    end
    if job == mine then Work.stop() end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then Work.stop() end
end)
