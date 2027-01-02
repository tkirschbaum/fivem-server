-- Zustand, Hinweise, Fenster
State = { places = { doors = {}, rooms = {} }, own = {} } -- vom Server

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_loaded = 'Das wird noch geladen.', not_now = 'Das geht gerade nicht.',
    too_far = 'Du bist zu weit weg.', database_error = 'Das hat nicht geklappt. Versuche es gleich noch einmal.', locked = 'Abgeschlossen.', sealed = 'Die Polizei hat die Tür versiegelt.',
    taken = 'Hier wohnt schon jemand.', not_taken = 'Hier wohnt niemand.', not_yours = 'Das gehört dir nicht.', not_resident = 'Du wohnst hier nicht.', not_inside = 'Du bist nicht in der Wohnung.',
    no_alarm = 'Hier gibt es keine Alarmanlage.', bell_gone = 'Vor der Tür ist niemand mehr.', interior_missing = 'Dieser Innenraum fehlt gerade. Sag bitte einem Admin Bescheid.', invalid_data = 'Das geht hier nicht.',
}
function Notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = MESSAGES[text] or text, error = isError ~= false }) end

local uiReady, playing, opened = false, false, nil
function IsPlaying() return playing end

-- Umsehen, Schießen, Schlagen, Zielen, Waffenrad, Pausemenü
local MOUSE = { 1, 2, 24, 25, 68, 69, 70, 91, 92, 106, 114, 140, 141, 142, 257, 263, 264, 14, 15, 16, 17, 37, 99, 100, 199, 200, 19 }
local function holdMouse()
    CreateThread(function()
        local last = 0
        while opened or GetGameTimer() < last do -- danach noch kurz, damit der letzte Klick keinen Schlag auslöst
            if opened then last = GetGameTimer() + 250 end
            for _, control in ipairs(MOUSE) do DisableControlAction(0, control, true) end
            Wait(0)
        end
    end)
end

-- kind: 'door', 'storage', 'wardrobe', 'bell', 'offer', 'admin'
function Show(kind, data)
    if not uiReady or not playing or opened or IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) or Inside.moving then return false end
    opened = kind
    SetNuiFocus(true, true)
    holdMouse()
    SendNUIMessage({ action = kind, data = data })
    return true
end

function HideWindow()
    if not opened then return end
    opened = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

-- Fenster, das von außen kommt. Ist gerade ein anderes offen, wartet es.
local function popup(kind, data)
    local deadline = GetGameTimer() + data.seconds * 1000
    while not Show(kind, data) do
        if not playing or GetGameTimer() > deadline then return end
        Wait(500)
    end
    while opened == kind do
        if GetGameTimer() > deadline then return HideWindow() end
        Wait(500)
    end
end
RegisterNetEvent('rp_housing:client:offer', function(data) popup('offer', data) end)
RegisterNetEvent('rp_housing:client:bell', function(data)
    PlaySoundFrontend(-1, 'DOOR_BUZZ', 'MP_PLAYER_APARTMENT', true)
    popup('bell', data)
end)

-- Alles, was die Fenster beim Server anfragen dürfen
local ALLOWED = {}
for _, name in ipairs({ 'door', 'take', 'end', 'rent', 'key', 'lock', 'alarm', 'sell', 'member:add', 'member:remove', 'answer', 'bell', 'bell:open', 'pick', 'picked', 'search', 'seal', 'unseal',
    'stash', 'old', 'wardrobe', 'outfit:save', 'outfit:wear', 'outfit:delete', 'admin:list', 'admin:point', 'admin:reset', 'admin:evict' }) do ALLOWED[name] = true end

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) HideWindow() end)
RegisterNUICallback('ask', function(data, cb)
    local name = tostring(data.name)
    if not opened or not ALLOWED[name] then return cb({ ok = false, error = 'invalid_data' }) end
    local leaves = name == 'stash' or name == 'old' -- das Inventar öffnet sich erst, wenn die Maus frei ist
    if leaves then HideWindow() end
    local result, err = Core.Await('rp_housing:' .. name, data.a, data.b)
    local ok = result ~= false and result ~= nil
    cb({ ok = ok, data = result, error = not ok and (err or 'internal_error') or nil })
    if leaves and not ok then Notice(err) end
end)

-- Durch die Tür, in die Garage, zu einem Ort der Verwaltung
RegisterNUICallback('go', function(data, cb)
    cb({ ok = true })
    HideWindow()
    if data.name == 'enter' or data.name == 'visit' then Inside.enter(data.name, data.id)
    elseif data.name == 'garage' then exports.rp_vehicles:OpenGarage('haus:' .. tostring(data.id))
    elseif data.name == 'admin:room' then Inside.enter(data.name, data.id)
    elseif data.name == 'admin:goto' then Inside.teleport(data.id) end
end)

RegisterNetEvent('rp_housing:client:admin', function()
    local data, err = Core.Await('rp_housing:admin:list')
    if not data then return Notice(err) end
    data.room = Inside.room()
    Show('admin', data)
end)

-- Kommen und Gehen --------------------------------------------------------------------------------

RegisterNetEvent('rp_housing:client:state', function(state)
    State = state
    World.changed()
    PhoneApp.changed()
end)
AddEventHandler('rp_characters:client:spawned', function()
    playing = true
    Inside.reset() -- man startet nie in der Wohnung, auch nicht nach dem Krankenhaus
    TriggerServerEvent('rp_housing:server:hello')
end)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing = false
    HideWindow()
    Inside.reset()
    Camera.stop()
    State.own = {}
    World.changed()
    PhoneApp.changed()
end)

CreateThread(function()
    Wait(500)
    if not playing and Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam()) then
        playing = true
        TriggerServerEvent('rp_housing:server:hello')
    end
    while true do
        Wait(300)
        if opened and (IsEntityDead(PlayerPedId()) or not IsScreenFadedIn()) then HideWindow() end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    HideWindow()
    Camera.stop()
    World.clear()
    if Inside.moving then DoScreenFadeIn(0) end
    FreezeEntityPosition(PlayerPedId(), false)
    -- Vor die Tür stellt ihn der Server.
end)
