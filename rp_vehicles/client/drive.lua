-- Fahren und Schlüssel. Ob der Motor laufen darf, entscheidet der Server (state.rpDriver).
local MESSAGES = {
    no_key = 'Du hast keinen passenden Schlüssel dabei.', locked = 'Das Fahrzeug ist abgeschlossen.', not_found = 'Hier ist keines deiner Fahrzeuge.',
    empty = 'Der Tank ist leer.', no_trunk = 'Dieses Fahrzeug hat keinen Kofferraum.', too_far = 'Du bist zu weit weg.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.',
    leave_vehicle = 'Steig zum Tanken aus.', occupied = 'Es sitzt noch jemand darin.', tank_full = 'Der Tank ist voll.', not_owned = 'Dieses Fahrzeug gehört niemandem. Einparken geht nur mit deinem eigenen.',
    not_owner = 'Das ist nicht dein Fahrzeug.', busy = 'Einen Moment noch.', not_loaded = 'Dein Inventar wird noch geladen.', not_driver = 'Setz dich dafür ans Steuer.',
}

function Notice(code, isError)
    TriggerEvent('rp_inventory:client:notice', { text = MESSAGES[code] or code, error = isError ~= false })
end

local function keyFob()
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then return end
    local dict = 'anim@mp_player_intmenu@key_fob@'
    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 1000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < deadline do Wait(0) end
    if not HasAnimDictLoaded(dict) then return end
    TaskPlayAnim(ped, dict, 'fob_click', 8.0, -8.0, 900, 48, 0.0, false, false, false)
    RemoveAnimDict(dict)
end

local locking = false
RegisterCommand('fahrzeugschloss', function()
    if locking or IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return end
    locking = true
    local sitting = GetVehiclePedIsIn(PlayerPedId(), false)
    local tried, done = false, false
    -- Vom nächsten Fahrzeug an, bis ein Schlüssel passt
    for index, entry in ipairs(World.near) do
        if index > 5 or done then break end
        if DoesEntityExist(entry.entity) and (sitting == 0 and entry.distance <= 10.0 or sitting == entry.entity) then
            tried = true
            local ok, result = Core.Await('rp_vehicles:lock', NetworkGetNetworkIdFromEntity(entry.entity))
            if ok then
                done = true
                Notice(('%s %s.'):format(entry.info.label, result and 'abgeschlossen' or 'aufgeschlossen'), false)
                keyFob()
            elseif result ~= 'no_key' then break end
        end
    end
    if not done then Notice(tried and 'no_key' or 'not_found') end
    locking = false
end, false)
RegisterKeyMapping('fahrzeugschloss', 'Fahrzeug auf- und zuschließen', 'keyboard', 'U')

-- Fahrersitz
CreateThread(function()
    local current, allowed, askAt, running, emptyTold = 0, false, 0, false, false
    while true do
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        local driving = vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped
        local state = driving and Entity(vehicle).state
        if not state or not state.rpVehicle then
            current = 0
            Wait(250)
        else
            if vehicle ~= current then current, allowed, askAt, running, emptyTold = vehicle, false, 0, false, false end
            allowed = state.rpDriver == GetPlayerServerId(PlayerId())
            local empty = (state.fuel or 100) <= 0
            if not allowed and GetGameTimer() >= askAt then
                askAt = GetGameTimer() + 5000
                CreateThread(function()
                    local ok, err = Core.Await('rp_vehicles:drive', NetworkGetNetworkIdFromEntity(vehicle))
                    if not ok and (err == 'no_key' or err == 'timeout') and GetVehiclePedIsIn(PlayerPedId(), false) == vehicle then
                        Notice(err)
                        askAt = GetGameTimer() + 20000
                    end
                end)
            end
            if allowed and not empty and not state.rpSetup then
                if not running then
                    running = true
                    SetVehicleEngineOn(vehicle, true, false, false)
                end
                Wait(200)
            else
                if allowed and empty and not emptyTold then emptyTold = true Notice('empty') end
                running = false
                if GetIsVehicleEngineRunning(vehicle) then SetVehicleEngineOn(vehicle, false, true, true) end
                DisableControlAction(0, 71, true) -- Gas
                DisableControlAction(0, 72, true) -- Bremse und rückwärts
                Wait(0)
            end
        end
    end
end)

-- Abgeschlossen: gar nicht erst einsteigen
CreateThread(function()
    while true do
        Wait(100)
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsTryingToEnter(ped)
        if vehicle ~= 0 and Entity(vehicle).state.rpLocked then
            ClearPedTasks(ped)
            Notice('locked')
            Wait(1000)
        end
    end
end)

RegisterNetEvent('rp_vehicles:client:leave', function()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 then TaskLeaveVehicle(ped, vehicle, 0) end
end)
