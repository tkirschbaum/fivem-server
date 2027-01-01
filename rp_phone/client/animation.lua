-- Handy in der Hand oder am Ohr
Hand = {}
local MODEL = 'prop_npc_phone_02'
local CLIPS = { text = 'cellphone_text_read_base', call = 'cellphone_call_listen_base' }
local wanted, playing, prop -- playing = { dict, clip }

local function waitFor(loaded, name)
    local deadline = GetGameTimer() + 3000
    while not loaded(name) and GetGameTimer() < deadline do Wait(0) end
    return loaded(name)
end

local function removeProp()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
end

local function stop()
    if playing then StopAnimTask(PlayerPedId(), playing.dict, playing.clip, 2.0) end
    playing = nil
    removeProp()
end

local function addProp(ped)
    local model = joaat(MODEL)
    RequestModel(model)
    if not waitFor(HasModelLoaded, model) then return end
    local coords = GetEntityCoords(ped)
    prop = CreateObject(model, coords.x, coords.y, coords.z, true, true, false)
    SetModelAsNoLongerNeeded(model)
    AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 0, true)
end

local function possible(ped)
    return not IsEntityDead(ped) and not IsPedSwimming(ped) and not IsPedRagdoll(ped) and not IsPedClimbing(ped)
        and GetSelectedPedWeapon(ped) == joaat('WEAPON_UNARMED')
end

-- mode: 'text', 'call' oder nil
function Hand.set(mode)
    if wanted == mode then return end
    local idle = wanted == nil
    wanted = mode
    if not idle then return end -- die Schleife unten läuft schon
    CreateThread(function()
        while wanted do
            local ped = PlayerPedId()
            if possible(ped) then
                local dict = IsPedInAnyVehicle(ped, false) and 'anim@cellphone@in_car@ps' or 'cellphone@'
                local clip = CLIPS[wanted]
                if not playing or playing.dict ~= dict or playing.clip ~= clip or not IsEntityPlayingAnim(ped, dict, clip, 3) then
                    RequestAnimDict(dict)
                    if waitFor(HasAnimDictLoaded, dict) and wanted then
                        TaskPlayAnim(ped, dict, clip, 4.0, -4.0, -1, 49, 0.0, false, false, false)
                        RemoveAnimDict(dict)
                        playing = { dict = dict, clip = clip }
                    end
                end
                if wanted and not prop then addProp(ped) end
            elseif playing then
                stop()
            end
            Wait(250)
        end
        stop()
    end)
end

AddEventHandler('onResourceStop', function(resource) if resource == GetCurrentResourceName() then stop() end end)
