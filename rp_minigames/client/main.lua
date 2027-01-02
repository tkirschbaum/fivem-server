-- Spielt Minispiele ab. Andere Skripte rufen Play auf und warten auf das Ergebnis.
-- Der Client meldet nur, wie gut jemand war. Was das wert ist, entscheidet der Server des aufrufenden Skripts.
local uiReady, current = false, nil -- current = { promise, live }

-- Umsehen, Schießen, Schlagen, Zielen, Waffenrad, Pausemenü
local MOUSE = { 1, 2, 24, 25, 68, 69, 70, 91, 92, 106, 114, 140, 141, 142, 257, 263, 264, 14, 15, 16, 17, 37, 99, 100, 199, 200 }

local function finish(result)
    local game = current
    if not game then return end
    current = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    CreateThread(function() -- kurz noch, damit der letzte Klick keinen Schlag auslöst
        local ends = GetGameTimer() + 250
        while GetGameTimer() < ends do
            for _, control in ipairs(MOUSE) do DisableControlAction(0, control, true) end
            Wait(0)
        end
    end)
    game.promise:resolve(result or false)
end

local function watch(game)
    local ped = PlayerPedId()
    while current == game do
        for _, control in ipairs(MOUSE) do DisableControlAction(0, control, true) end
        if IsEntityDead(ped) or PlayerPedId() ~= ped or IsPedRagdoll(ped) then finish() end
        Wait(0)
    end
end

-- data = { title = 'Hanf einpflanzen', steps = { { game = 'soil_cut' }, { game = 'pack', count = 5 } } }
-- Liefert { ok, failed, scores = { 0..1 je Schritt }, count } oder false, wenn abgebrochen wurde.
exports('Play', function(data)
    if current or not uiReady or IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return false end
    local game = { promise = promise.new() }
    current = game
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'play', data = data })
    CreateThread(function() watch(game) end)
    return Citizen.Await(game.promise)
end)
exports('IsPlaying', function() return current ~= nil end)
exports('Stop', function() finish() end)
-- Nur für Spiele, die der Server steuert (Kochen): neuer Zustand, und was der Spieler einstellt, kommt als Event zurück.
exports('State', function(state) if current then SendNUIMessage({ action = 'state', data = state }) end end)
exports('Finish', function(result) finish(result) end)

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
RegisterNUICallback('done', function(data, cb) cb({ ok = true }) finish(data) end)
RegisterNUICallback('cancel', function(_, cb) cb({ ok = true }) finish() end)
RegisterNUICallback('input', function(data, cb)
    cb({ ok = true })
    if current then TriggerEvent('rp_minigames:client:input', data) end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and current then SetNuiFocus(false, false) end
end)
