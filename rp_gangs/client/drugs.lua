-- Kokain und Meth: Schritte mit Minispielen, Kochen, Gasmaske
Drugs = {}
local F = Config.Fumes
local WORK = { dict = 'mini@repair', clip = 'fixing_a_ped' }
local COUGH = { dict = 'timetable@gardener@smoking_joint', clip = 'idle_cough' }
local cooking, warned = false, false
local mask -- { ped, drawable, texture, palette, ends } was vorher im Gesicht war

local function play(anim, flag, time)
    RequestAnimDict(anim.dict)
    local limit = GetGameTimer() + 2000
    while not HasAnimDictLoaded(anim.dict) and GetGameTimer() < limit do Wait(0) end
    if HasAnimDictLoaded(anim.dict) then TaskPlayAnim(PlayerPedId(), anim.dict, anim.clip, 4.0, -4.0, time or -1, flag, 0.0, false, false, false) end
end

-- Minispiel mit den Händen an der Arbeit. Liefert das Ergebnis aus rp_minigames oder false.
function Drugs.play(data, anim)
    anim = anim or WORK
    play(anim, 1)
    local result = exports.rp_minigames:Play(data)
    StopAnimTask(PlayerPedId(), anim.dict, anim.clip, 2.0)
    return result
end

local function open(where)
    local data, err = Core.Await('rp_gangs:drug:work', where)
    if data then Show('drugwork', data) else Notice(err) end
end
Drugs.open = open

-- Ein Schritt, gewählt im Fenster. Danach geht das Fenster wieder auf, dann lässt sich gleich weiterarbeiten.
local function run(step)
    HideWindow()
    Wait(100) -- bis die Maus wieder frei ist
    local data, err = Core.Await('rp_gangs:drug:begin', step)
    if not data then return Notice(err) end
    cooking = step == 'cook'
    local result = Drugs.play(data)
    if cooking then
        if not result then TriggerServerEvent('rp_gangs:server:cook', { stop = true }) end
        cooking = false
        return
    end
    if not result then return end
    local text, problem = Core.Await('rp_gangs:drug:done', { ok = result.ok == true, count = result.count })
    Notice(text or problem, not text)
    Wait(300)
    if IsPlaying() and not IsNuiFocused() and not IsEntityDead(PlayerPedId()) then open(Config.Steps[step].at) end
end
RegisterNUICallback('drugStep', function(data, cb)
    cb({ ok = true })
    if IsOpen() and Config.Steps[data.step] then CreateThread(function() run(data.step) end) end
end)

-- Kochen: Der Server rechnet, hier wird nur weitergereicht.
RegisterNetEvent('rp_gangs:client:cook', function(state) if cooking then exports.rp_minigames:State(state) end end)
RegisterNetEvent('rp_gangs:client:cookEnd', function() if cooking then exports.rp_minigames:Finish({ ok = true }) end end)
AddEventHandler('rp_minigames:client:input', function(data)
    if cooking then TriggerServerEvent('rp_gangs:server:cook', { level = data.level, valve = data.valve }) end
end)
RegisterNetEvent('rp_gangs:client:labBoom', function(place, close)
    AddExplosion(place.x, place.y, place.z + 0.3, 9, 0.0, true, false, close and 1.0 or 0.5, true) -- nur zu sehen und zu hören
    if not close then return end
    local ped = PlayerPedId()
    exports.rp_minigames:Stop()
    SetPedToRagdoll(ped, 2500, 2500, 0, false, false, false)
    SetEntityHealth(ped, math.max(F.floor, GetEntityHealth(ped) - Config.Cook.burn))
end)

-- Dämpfe --------------------------------------------------------------------------------------------------

function Drugs.unmask()
    if not mask then return end
    local ped = PlayerPedId()
    if ped == mask.ped and GetPedDrawableVariation(ped, 1) == F.drawable then SetPedComponentVariation(ped, 1, mask.drawable, mask.texture, mask.palette) end
    mask = nil
end

-- Kommt alle paar Sekunden, solange im Labor gekocht wird. safe: Gasmaske dabei
RegisterNetEvent('rp_gangs:client:fumes', function(safe)
    local ped = PlayerPedId()
    if IsEntityDead(ped) then return end
    if safe then
        if not mask then
            mask = { ped = ped, drawable = GetPedDrawableVariation(ped, 1), texture = GetPedTextureVariation(ped, 1), palette = GetPedPaletteVariation(ped, 1) }
            SetPedComponentVariation(ped, 1, F.drawable, 0, 0)
        end
        mask.ends = GetGameTimer() + (F.every * 2 + 2) * 1000
        return
    end
    Drugs.unmask()
    if not warned then
        warned = true
        SetTimeout(120000, function() warned = false end)
        Notice('Der Dampf brennt in der Lunge. Ohne Gasmaske hältst du das nicht lange aus.')
    end
    local health = GetEntityHealth(ped)
    if health > F.floor then SetEntityHealth(ped, math.max(F.floor, health - F.damage)) end
    ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', 0.04)
    if not exports.rp_minigames:IsPlaying() then play(COUGH, 49, 2500) end
end)
CreateThread(function()
    while true do
        Wait(1000)
        if mask and (GetGameTimer() > mask.ends or not Labs.inside()) then Drugs.unmask() end
    end
end)

function Drugs.clear()
    if cooking then exports.rp_minigames:Stop() end
    Drugs.unmask()
end
