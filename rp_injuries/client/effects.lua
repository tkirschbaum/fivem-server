-- Was man von den Verletzungen merkt. Der Server schickt je Bereich (head, torso, arm, leg) die Stärke 0 bis 2.
Effects = {}
local CLIPSET = 'move_m@injured'
local limping, shaking = false, nil
local NONE = { head = 0, torso = 0, arm = 0, leg = 0 }

function Effects.set(data)
    local wasBleeding = State.bleed > 0
    State = { bleed = data.bleed or 0, count = data.count or 0, levels = data.levels or NONE, painUntil = GetGameTimer() + (data.pain or 0) }
    SendNUIMessage({ action = 'body', data = { bleed = State.bleed, parts = State.count > 0 and data.parts or false } })
    if State.bleed > 0 and not wasBleeding then Notice('Du blutest. Leg einen Verband an.') end
end
Effects.set({})

local function awake() return IsPlaying() and not IsEntityDead(PlayerPedId()) end
local function level(area) return awake() and GetGameTimer() >= State.painUntil and State.levels[area] or 0 end

local function shake(kind, strength)
    local key = kind and kind .. strength
    if shaking == key then return end
    if shaking then StopGameplayCamShaking(true) end
    shaking = key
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

-- Kurzer Stich: rot am Rand, das Bild ruckt. blur: dazu kurz unscharf
local function sting(blur)
    SendNUIMessage({ action = 'sting' })
    if blur and not IsNuiFocused() and not IsPauseMenuActive() then
        TriggerScreenblurFadeIn(300.0)
        SetTimeout(1500, function() if not IsNuiFocused() then TriggerScreenblurFadeOut(600.0) end end)
    end
end

local function stumble(time)
    local ped = PlayerPedId()
    if not IsPedInAnyVehicle(ped, false) and not IsPedRagdoll(ped) and not IsEntityInWater(ped) then SetPedToRagdoll(ped, time, time, 0, false, false, false) end
end

-- Im Moment der Verletzung: sagen, was passiert ist, und umknicken oder taumeln
RegisterNetEvent('rp_injuries:client:new', function(injury)
    if not awake() then return end
    Notice(injury.text)
    sting(injury.area == 'head')
    if injury.level > 1 and injury.area == 'leg' then stumble(2500) elseif injury.level > 1 and injury.area == 'head' then stumble(1500) end
end)

-- Gang und Kamera
CreateThread(function()
    local ped
    while true do
        Wait(250)
        if ped ~= PlayerPedId() then ped, limping = PlayerPedId(), false end -- neue Figur, neuer Gang
        limp(level('leg') > 0)
        local arm, head = level('arm'), level('head')
        if arm > 0 and IsPlayerFreeAiming(PlayerId()) then shake('HAND_SHAKE', arm > 1 and 4.0 or 1.5)
        elseif head > 0 then shake('DRUNK_SHAKE', head > 1 and 1.2 or 0.4)
        else shake(nil) end
    end
end)

-- Langsamer, kein Rennen mit verletztem Bein oder Oberkörper, kein Springen mit schwer verletztem Bein
CreateThread(function()
    while true do
        local leg, torso = level('leg'), level('torso')
        local active = leg > 0 or torso > 0
        if active then
            DisableControlAction(0, 21, true)
            if leg > 1 then DisableControlAction(0, 22, true) end
            SetPedMoveRateOverride(PlayerPedId(), leg > 1 and 0.8 or 0.92)
        end
        Wait(active and 0 or 300)
    end
end)

-- Schmerz kommt in Wellen, schwere Verletzungen öfter. Mit schwer verletztem Bein knickt man beim Laufen manchmal weg.
CreateThread(function()
    while true do
        Wait(1000)
        local worst = math.max(level('head'), level('torso'), level('arm'), level('leg'))
        if worst > 0 then
            Wait(worst > 1 and 12000 or 25000)
            if math.max(level('head'), level('torso'), level('arm'), level('leg')) > 0 then
                sting(level('head') > 0)
                local ped = PlayerPedId()
                if level('leg') > 1 and GetEntitySpeed(ped) > 2.2 and math.random(3) == 1 then stumble(1200) end
            end
        end
    end
end)

CreateThread(function()
    while true do
        Wait(10000)
        local ped = PlayerPedId()
        if State.bleed > 0 and awake() then
            local health = GetEntityHealth(ped) - State.bleed
            IgnoreHealth(health)
            SetEntityHealth(ped, health <= 100 and 0 or health)
        end
    end
end)

-- Beim Behandeln abgerutscht: tut weh, tötet aber nicht.
RegisterNetEvent('rp_injuries:client:slip', function(damage)
    local ped = PlayerPedId()
    local health = GetEntityHealth(ped)
    if IsEntityDead(ped) then return end
    sting(false)
    if health <= 105 then return end
    health = math.max(105, health - damage)
    IgnoreHealth(health)
    SetEntityHealth(ped, health)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if limping then ResetPedMovementClipset(PlayerPedId(), 0.0) end
    if shaking then StopGameplayCamShaking(true) end
    TriggerScreenblurFadeOut(0.0)
end)
