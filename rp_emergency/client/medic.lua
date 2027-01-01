-- Bewusstlos sein, wiederbelebt werden, andere versorgen
Medic = {}
local down -- { medics, at, wait, called }
local HOLD_MS = 1500

local function draw(held)
    if not down then return SendNUIMessage({ action = 'down', data = false }) end
    SendNUIMessage({ action = 'down', data = { medics = down.medics, called = down.called, left = math.max(0, math.ceil((down.at + down.wait * 1000 - GetGameTimer()) / 1000)), held = held or 0 } })
end

local function pressed(control) return IsControlPressed(0, control) or IsDisabledControlPressed(0, control) end
local function justPressed(control) return IsControlJustPressed(0, control) or IsDisabledControlJustPressed(0, control) end

local function call()
    local mine = down
    mine.called = true
    draw()
    CreateThread(function()
        local ok, err = Core.Await('rp_emergency:help')
        if ok or err == 'help_sent' then return Notice('Der Rettungsdienst wurde verständigt.', false) end
        mine.called = false
        Notice(err)
    end)
end

local function lie()
    local info = Core.Await('rp_emergency:down')
    if not IsEntityDead(PlayerPedId()) then return end
    down = { medics = info and info.medics or 0, wait = info and info.wait or Config.Down.alone, at = GetGameTimer() }
    local mine, holdFrom, lastDraw = down, nil, -1000
    while down == mine and IsPlaying() and IsEntityDead(PlayerPedId()) do
        local now = GetGameTimer()
        local ready = now >= mine.at + mine.wait * 1000
        if mine.medics > 0 and not mine.called and not IsNuiFocused() and justPressed(47) then call() end
        if ready and not IsNuiFocused() and pressed(38) then
            holdFrom = holdFrom or now
            if now - holdFrom >= HOLD_MS then
                exports.rp_characters:Respawn()
                break
            end
        else
            holdFrom = nil
        end
        if now - lastDraw >= (holdFrom and 100 or 500) then
            lastDraw = now
            draw(holdFrom and math.floor((now - holdFrom) / HOLD_MS * 100) or 0)
        end
        Wait(0)
    end
    if down == mine then down = nil end
    draw()
    local deadline = GetGameTimer() + 10000
    while IsEntityDead(PlayerPedId()) and GetGameTimer() < deadline do Wait(200) end
end

CreateThread(function()
    while GetResourceState('rp_characters') ~= 'started' do Wait(500) end
    exports.rp_characters:SetDeathHandled(true)
    while true do
        Wait(300)
        if IsPlaying() and UiReady() and IsEntityDead(PlayerPedId()) then
            local ok, err = pcall(lie)
            if not ok then print('^1[rp_emergency] ' .. tostring(err) .. '^7') end
        end
    end
end)
AddEventHandler('onClientResourceStart', function(resource)
    if resource == 'rp_characters' then exports.rp_characters:SetDeathHandled(true) end
end)

RegisterNetEvent('rp_emergency:client:revive', function(health) exports.rp_characters:Revive(health) end)

local ANIMS = { revive = { 'mini@cpr@char_a@cpr_str', 'cpr_pumpchest' }, heal = { 'amb@medic@standing@tendtodead@idle_a', 'idle_a' } }
RegisterNetEvent('rp_emergency:client:treat', function(kind, time)
    local anim, ped = ANIMS[kind], PlayerPedId()
    if Police.loadAnim(anim[1]) then TaskPlayAnim(ped, anim[1], anim[2], 8.0, -8.0, time, 1, 0.0, false, false, false) end
    SendNUIMessage({ action = 'progress', data = { time = time, text = kind == 'revive' and 'Wiederbelebung' or 'Verletzungen versorgen' } })
    Wait(time)
    StopAnimTask(PlayerPedId(), anim[1], anim[2], 2.0)
    RemoveAnimDict(anim[1])
end)

function Medic.reset()
    down = nil
    draw()
end
