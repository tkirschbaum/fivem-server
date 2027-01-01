-- Was man von den Verletzungen merkt: bluten, humpeln, zittern, schwindlig sein
Effects = {}
local CLIPSET = 'move_m@injured'
local limping, shaking = false, nil

function Effects.set(data)
    local wasBleeding = State.bleed > 0
    State = { bleed = data.bleed or 0, count = data.count or 0, limp = data.limp, shaky = data.shaky, dizzy = data.dizzy, painUntil = GetGameTimer() + (data.pain or 0) }
    SendNUIMessage({ action = 'bleed', data = State.bleed })
    if State.bleed > 0 and not wasBleeding then Notice('Du blutest. Leg einen Verband an.') end
end

local function shake(kind, strength)
    if shaking == kind then return end
    if shaking then StopGameplayCamShaking(true) end
    shaking = kind
    if kind then ShakeGameplayCam(kind, strength) end
end

local function limp(on)
    if on == limping then return end
    local ped = PlayerPedId()
    if on then
        RequestClipSet(CLIPSET)
        local deadline = GetGameTimer() + 2000
        while not HasClipSetLoaded(CLIPSET) and GetGameTimer() < deadline do Wait(0) end
        if not HasClipSetLoaded(CLIPSET) then return end
        SetPedMovementClipset(ped, CLIPSET, 0.5)
    else
        ResetPedMovementClipset(ped, 0.5)
        RemoveClipSet(CLIPSET)
    end
    limping = on
end

CreateThread(function()
    local ped
    while true do
        Wait(250)
        local awake = IsPlaying() and not IsEntityDead(PlayerPedId())
        local feels = awake and GetGameTimer() >= State.painUntil
        if ped ~= PlayerPedId() then ped, limping = PlayerPedId(), false end -- neue Figur, neuer Gang
        limp(feels and State.limp == true)
        if feels and State.shaky and IsPlayerFreeAiming(PlayerId()) then shake('HAND_SHAKE', 2.5)
        elseif feels and State.dizzy then shake('DRUNK_SHAKE', 0.6)
        else shake(nil) end
    end
end)

CreateThread(function()
    while true do
        if limping then
            DisableControlAction(0, 21, true) -- rennen
            DisableControlAction(0, 22, true) -- springen
        end
        Wait(limping and 0 or 300)
    end
end)

CreateThread(function()
    while true do
        Wait(10000)
        local ped = PlayerPedId()
        if State.bleed > 0 and IsPlaying() and not IsEntityDead(ped) then
            local health = GetEntityHealth(ped) - State.bleed
            IgnoreHealth(health)
            SetEntityHealth(ped, health <= 100 and 0 or health)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if limping then ResetPedMovementClipset(PlayerPedId(), 0.0) end
    if shaking then StopGameplayCamShaking(true) end
end)
