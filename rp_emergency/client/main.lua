-- Zustand, Hinweise, Fenster und Tasten
State = { job = { name = false } }

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_loaded = 'Das wird noch geladen.',
    off_duty = 'Du bist nicht im Dienst. Melde dich am Spind an.', no_department = 'Das ist nur für Polizei und Rettungsdienst.', not_now = 'Das geht gerade nicht.',
    too_far = 'Du bist zu weit weg.', not_service = 'Das ist kein Dienstwagen von euch.', help_sent = 'Der Rettungsdienst weiß schon Bescheid.', no_medics = 'Im Moment ist kein Rettungsdienst da.',
}
function Notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = MESSAGES[text] or text, error = isError ~= false }) end

function Dept() return State.job.name and Config.Departments[State.job.name] or nil end
function OnDuty() return Dept() ~= nil and State.job.duty == true end

local uiReady, playing, opened, asking = false, false, false, false
function IsPlaying() return playing end
function UiReady() return uiReady end

local function setHud(hidden)
    if GetResourceState('rp_hud') == 'started' then exports.rp_hud:SetHidden(hidden) end
end

function HideWindow()
    if not opened then return end
    local quiet = opened == 'quiet'
    opened = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    if not quiet then
        TriggerScreenblurFadeOut(200)
        setHud(false)
    end
    SendNUIMessage({ action = 'close' })
    Mdt.closed()
end

-- Umsehen, Schießen, Schlagen, Zielen, Waffenrad, Pausemenü, Figurenrad: gehört der Maus, solange etwas offen ist
local MOUSE = { 1, 2, 24, 25, 68, 69, 70, 91, 92, 106, 114, 140, 141, 142, 257, 263, 264, 14, 15, 16, 17, 37, 99, 100, 199, 200, 19 }
local function keepMoving()
    CreateThread(function()
        while opened == 'quiet' do
            for _, control in ipairs(MOUSE) do DisableControlAction(0, control, true) end
            Wait(0)
        end
        -- Der letzte Klick soll keinen Schlag oder Schuss auslösen.
        local last = GetGameTimer() + 250
        while GetGameTimer() < last do
            for _, control in ipairs(MOUSE) do DisableControlAction(0, control, true) end
            Wait(0)
        end
    end)
end

-- quiet: kein weicher Hintergrund, das HUD bleibt. move: Laufen geht weiter (nur ohne Eingabefelder).
function Show(kind, data, quiet, move)
    if not uiReady or not playing or opened or IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return end
    opened = quiet and 'quiet' or 'window'
    SetNuiFocus(true, true)
    if quiet then
        if move then SetNuiFocusKeepInput(true) end
        keepMoving()
    else
        TriggerScreenblurFadeIn(200)
        setHud(true)
    end
    SendNUIMessage({ action = kind, data = data })
    return true
end
function IsOpen() return opened ~= false end

function OpenLocker(place)
    if asking or opened then return end
    asking = true
    local data, err = Core.Await('rp_emergency:locker', place)
    asking = false
    if not data then return Notice(err) end
    Show('locker', data)
end

RegisterCommand('einsatz', function()
    if opened or IsNuiFocused() or Police.isCuffed() then return end
    if State.job.name ~= 'medic' then return end -- die Polizei nutzt das Rad
    if not OnDuty() then return Notice('off_duty') end
    Show('tools', { job = 'medic', label = Dept().label }, true)
end, false)
RegisterKeyMapping('einsatz', 'Einsatzmenü (Rettungsdienst)', 'keyboard', 'F5')

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) HideWindow() end)

-- Wer und was steht neben mir? Der Server prüft es noch einmal.
function Nearest()
    local ped = PlayerPedId()
    local own, person, personGap = GetEntityCoords(ped), nil, nil
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local other = GetPlayerPed(player)
            local gap = #(own - GetEntityCoords(other))
            if gap < (IsPedInAnyVehicle(other, false) and 6.0 or 3.2) and (not personGap or gap < personGap) then person, personGap = GetPlayerServerId(player), gap end
        end
    end
    local vehicle, vehicleGap
    for _, candidate in ipairs(GetGamePool('CVehicle')) do
        local gap = #(own - GetEntityCoords(candidate))
        if gap < 6.0 and (not vehicleGap or gap < vehicleGap) and NetworkGetEntityIsNetworked(candidate) then vehicle, vehicleGap = candidate, gap end
    end
    return { person = person or false, vehicle = vehicle and NetworkGetNetworkIdFromEntity(vehicle) or false }
end
RegisterNUICallback('nearest', function(_, cb) cb({ ok = true, data = Nearest() }) end)

-- Alles, was die Fenster beim Server anfragen dürfen
local ALLOWED = {}
for _, name in ipairs({ 'locker', 'duty', 'equip', 'person', 'cuff', 'escort', 'seat', 'search', 'take', 'identify', 'license', 'jail', 'free',
    'vehicle:check', 'vehicle:unlock', 'vehicle:impound', 'mdt:people', 'mdt:person', 'mdt:vehicles', 'mdt:weapons', 'mdt:reports', 'mdt:report', 'mdt:report:save', 'mdt:report:delete', 'mdt:units', 'mdt:tickets', 'mdt:ticket', 'mdt:ticket:print', 'mdt:ticket:reprint', 'mdt:ticket:void', 'mdt:payments', 'mdt:payment', 'mdt:payment:assign', 'mdt:funds', 'mdt:wanted', 'mdt:wanted:set', 'mdt:wanted:clear', 'calls', 'calls:take' }) do ALLOWED[name] = true end
-- Hier verschwindet das Fenster zuerst, das Ergebnis kommt als Hinweis.
local CLOSES = { escort = true, seat = true, store = true, revive = true, heal = true }
local RESULTS = {
    no_handcuffs = 'Du hast keine Handschellen dabei. Die gibt es in der Waffenkammer.', has_license = 'Die Person hat schon einen Waffenschein dabei.', rank_locked = 'Dafür ist dein Rang noch zu niedrig.',
    not_jailed = 'Die Person sitzt nicht in Haft.', not_registered = 'Dieses Fahrzeug ist nicht gemeldet.', occupied = 'Im Fahrzeug sitzt noch jemand.', is_service = 'Dienst- und Firmenfahrzeuge kannst du nicht beschlagnahmen.',
    no_space = 'Die Person hat keinen Platz dafür.',
    no_medkit = 'Du brauchst einen Verbandskasten. Den gibt es am Spind.', no_bandage = 'Du brauchst einen Verband. Den gibt es am Spind.', healthy = 'Die Person ist nicht verletzt.',
    not_down = 'Die Person ist bei Bewusstsein.', person_down = 'Die Person ist bewusstlos.', nobody_near = 'Die Person ist nicht mehr neben dir.', in_vehicle = 'Das geht nur zu Fuß.',
    no_vehicle = 'Hier steht kein Fahrzeug.', hands_busy = 'Du führst schon jemanden.', not_cuffed = 'Die Person trägt keine Handschellen.',
}

function Fail(err) Notice(RESULTS[err] or err) end

RegisterNUICallback('ask', function(data, cb)
    local name = tostring(data.name)
    if CLOSES[name] then
        cb({ ok = true })
        HideWindow()
        Wait(300)
        local ok, err = Core.Await('rp_emergency:' .. name, data.a, data.b)
        if not ok then Notice(RESULTS[err] or err) elseif name == 'revive' or name == 'heal' then Notice(name == 'revive' and 'Die Person ist wieder bei Bewusstsein.' or 'Die Person ist versorgt.', false) end
        return
    end
    if not ALLOWED[name] then return cb({ ok = false, error = 'invalid_data' }) end
    local result, err = Core.Await('rp_emergency:' .. name, data.a, data.b)
    cb({ ok = result ~= false and result ~= nil, data = result, error = (result == false or result == nil) and (err or 'internal_error') or nil })
end)

-- Strafzettel aus dem Inventar. Er bleibt ohne Mausfokus am Rand, damit man laufen und in der Bank abschreiben kann.
local slip -- der offene Zettel
function HideTicket()
    if not slip then return end
    slip = nil
    SendNUIMessage({ action = 'ticket', data = false })
end

RegisterNetEvent('rp_emergency:client:ticket', function(ticket)
    if not ticket or slip and slip.id == ticket.id then return HideTicket() end -- noch einmal benutzen legt ihn weg
    local watching = slip ~= nil
    slip = ticket
    SendNUIMessage({ action = 'ticket', data = ticket })
    if watching then return end
    local covered, checkAt = false, 0
    while slip do
        if GetGameTimer() >= checkAt then
            checkAt = GetGameTimer() + 250
            if not playing or IsEntityDead(PlayerPedId()) then return HideTicket() end
            -- Das Inventar braucht den ganzen Bildschirm.
            local now = GetResourceState('rp_inventory') == 'started' and exports.rp_inventory:IsOpen() == true
            if now ~= covered then
                covered = now
                SendNUIMessage({ action = 'ticket', data = not covered and slip })
            end
        end
        if not IsNuiFocused() and (IsControlJustPressed(0, 73) or IsDisabledControlJustPressed(0, 73)) then return HideTicket() end -- X
        Wait(0)
    end
end)
-- Bezahlt, storniert oder ein Teil ist angekommen
RegisterNetEvent('rp_emergency:client:ticketChanged', function(ticket)
    if not slip or slip.id ~= ticket.id then return end
    slip = ticket
    SendNUIMessage({ action = 'ticket', data = ticket })
end)

RegisterNUICallback('route', function(data, cb)
    cb({ ok = true })
    if tonumber(data.x) and tonumber(data.y) then
        SetNewWaypoint(data.x + 0.0, data.y + 0.0)
        HideWindow()
        Notice('Der Ort ist auf deiner Karte markiert.', false)
    end
end)
RegisterNUICallback('vehicle', function(data, cb)
    local result, err = Core.Await('rp_emergency:vehicle', data.model, Station.streetSpots())
    cb({ ok = result and true or false, error = not result and err or nil })
    if not result then return end
    HideWindow()
    SetNewWaypoint(result.x + 0.0, result.y + 0.0)
    Notice(('%s steht bereit: %s. Der Platz ist auf deiner Karte markiert.'):format(result.label, result.plate), false)
end)

-- Karte ---------------------------------------------------------------------------------------

function Blip(pos, settings, scale, short)
    local handle = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(handle, settings.sprite)
    SetBlipColour(handle, settings.colour)
    SetBlipScale(handle, scale or 0.8)
    SetBlipAsShortRange(handle, short ~= false)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(settings.label)
    EndTextCommandSetBlipName(handle)
    return handle
end

-- Kommen und Gehen --------------------------------------------------------------------------------

local function hello()
    playing = true
    TriggerServerEvent('rp_emergency:server:hello')
    TriggerServerEvent('rp_jobs:server:hello') -- schickt den Beruf noch einmal
end
AddEventHandler('rp_characters:client:spawned', hello)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing = false
    HideWindow()
    HideTicket()
    State.job = { name = false }
    Station.reset()
    Police.reset()
    Medic.reset()
end)
RegisterNetEvent('rp_jobs:client:job', function(job)
    local was = OnDuty()
    State.job = job
    if was and not OnDuty() then
        HideWindow()
        Station.reset()
    end
end)

CreateThread(function()
    for _, dept in pairs(Config.Departments) do Blip(dept.locker, dept.blip) end
    Wait(500)
    if not playing and Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam()) then hello() end
    while true do
        Wait(300)
        if opened and (IsEntityDead(PlayerPedId()) or Police.isCuffed() or not IsScreenFadedIn()) then HideWindow() end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    Station.reset()
    Police.reset()
    HideWindow()
end)
