-- Gemeinsames: Hinweis zur Taste, Meldungen, was der Spieler gerade vor sich hat
State = { playing = false, open = nil } -- open: 'work' oder 'sale', solange ein Fenster offen ist
Contexts = {}                           -- Funktionen, die { text, distance, run } oder nil liefern
local uiReady, current = false, nil

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', too_far = 'Das geht hier gerade nicht.',
    resting = 'Hier ist gerade nichts mehr zu holen.', too_heavy = 'Das wird dir zu schwer. Verkaufe deine Erze oder lege sie in den Kofferraum.',
    full = 'Kübel und Tasche sind voll. Verkaufe deine Erze oder lege sie in den Kofferraum.', cancelled = 'Abgebrochen.',
}

function Notify(text, isError) TriggerEvent('rp_inventory:client:notice', { text = text, error = isError == true }) end
function NotifyCode(code, text) Notify(text or MESSAGES[code] or 'Das hat nicht geklappt. Versuche es gleich noch einmal.', code ~= 'cancelled') end
function UiReady() return uiReady end
function Send(action, data) SendNUIMessage({ action = action, data = data }) end

function Load(request, loaded, name)
    request(name)
    local deadline = GetGameTimer() + 5000
    while not loaded(name) and GetGameTimer() < deadline do Wait(0) end
    return loaded(name)
end

function AddBlip(pos, blip, label)
    local handle = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(handle, blip.sprite)
    SetBlipColour(handle, blip.colour)
    SetBlipScale(handle, 0.8)
    SetBlipAsShortRange(handle, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(handle)
end

-- Kann der Spieler gerade etwas anfangen?
function IsFree()
    local ped = PlayerPedId()
    return State.playing and uiReady and not State.open and not IsEntityDead(ped) and not IsNuiFocused() and not IsPauseMenuActive()
        and not IsPedInAnyVehicle(ped, true) and not IsPedRagdoll(ped) and not IsPedFalling(ped) and not DoesCamExist(GetRenderingCam())
end

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
AddEventHandler('rp_characters:client:spawned', function()
    State.playing = true
    World.sync()
end)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    State.playing = false
    Work.stop()
    Sale.close()
end)

local function keyName()
    local text = GetControlInstructionalButton(0, joaat('arbeiten') | 0x80000000, true) or ''
    return text:match('^t_(.+)') or 'E'
end

CreateThread(function()
    if Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam()) then
        State.playing = true
        World.sync()
    end
    local shown
    while true do
        Wait(250)
        local best
        if IsFree() then
            local own = GetEntityCoords(PlayerPedId())
            for _, find in ipairs(Contexts) do
                local found = find(own)
                if found and (not best or found.distance < best.distance) then best = found end
            end
        end
        current = best
        local text = best and best.text
        if text ~= shown then
            shown = text
            Send('hint', text and { key = keyName(), text = text } or false)
        end
    end
end)

RegisterCommand('arbeiten', function()
    if current and IsFree() then
        local run = current.run
        current = nil
        run()
    end
end, false)
RegisterKeyMapping('arbeiten', 'Abbauen und verkaufen', 'keyboard', 'E')
