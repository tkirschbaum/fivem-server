-- Gesten. X beendet sie.
Animations = {}
local current -- { dict, clip, scenario }

function Animations.stop()
    if not current then return end
    local ped, old = PlayerPedId(), current
    current = nil
    if old.scenario then ClearPedTasks(ped) else StopAnimTask(ped, old.dict, old.clip, 2.0) end
end
function Animations.isPlaying() return current ~= nil end

function Animations.play(id)
    local anim
    for _, entry in ipairs(Config.Animations) do if entry.id == id then anim = entry end end
    local ped = PlayerPedId()
    if not anim or IsPedInAnyVehicle(ped, false) then return end
    Animations.stop()
    if anim.scenario then
        TaskStartScenarioInPlace(ped, anim.scenario, 0, true)
    else
        RequestAnimDict(anim.dict)
        local deadline = GetGameTimer() + 2000
        while not HasAnimDictLoaded(anim.dict) and GetGameTimer() < deadline do Wait(0) end
        if not HasAnimDictLoaded(anim.dict) then return Notice('Diese Geste lässt sich gerade nicht laden.') end
        TaskPlayAnim(ped, anim.dict, anim.clip, 6.0, -4.0, -1, (anim.loop and 1 or 0) + (anim.move and 48 or 0), 0.0, false, false, false)
        RemoveAnimDict(anim.dict)
    end
    current = anim
    if anim.loop or anim.scenario then Notice('Mit X beendest du die Geste.', false) end
    Wait(500)
    while current == anim do
        ped = PlayerPedId()
        DisableControlAction(0, 73, true) -- X
        if IsDisabledControlJustPressed(0, 73) or IsEntityDead(ped) or IsPedInAnyVehicle(ped, true) then return Animations.stop() end
        if not anim.scenario and not IsEntityPlayingAnim(ped, anim.dict, anim.clip, 3) then current = nil return end
        Wait(0)
    end
end

AddEventHandler('onResourceStop', function(resource) if resource == GetCurrentResourceName() then Animations.stop() end end)
