-- Zustand, Hinweise, Fenster und Tasten. Was bei der Arbeit passiert, steht in parcel.lua, trash.lua, taxi.lua und truck.lua.
State = { job = { name = false }, shift = false }
Activity = {} -- [beruf] = { context(ped, own, vehicle), changed(shift, alt), stop() }

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_loaded = 'Deine Berufe werden noch geladen.',
    too_far = 'Du bist zu weit weg.', vehicle_far = 'Dein Arbeitsfahrzeug steht zu weit weg.', vehicle_missing = 'Stell zuerst dein Arbeitsfahrzeug am Depot ab.',
    hands_full = 'Du trägst schon etwas in den Händen.', no_space = 'Mach zuerst einen Platz in den Hosentaschen frei, sonst kannst du nichts tragen.', too_heavy = 'Das wird dir zu schwer. Leg zuerst etwas ab.',
    no_parcel = 'Hol zuerst das Paket aus dem Transporter.', no_bag = 'Hol zuerst einen Sack.', bin_empty = 'Hier ist nichts mehr drin.', enough_bags = 'Mehr Säcke brauchst du hier nicht.',
    not_driver = 'Setz dich dafür ans Steuer deines Taxis.', no_passenger = 'Im Taxi sitzt kein Fahrgast.', call_gone = 'Den Ruf hat schon jemand angenommen.', open_bill = 'Der Fahrgast hat die letzte Fahrt noch nicht bezahlt.',
    not_driving = 'Setz dich dafür ans Steuer deiner Zugmaschine.', yard_blocked = 'Auf dem Hof ist gerade kein Platz für deinen Auflieger. Warte kurz.', still_moving = 'Halte erst ganz an.',
    not_coupled = 'Der Auflieger ist zu weit weg. Kupple ihn an.', no_freight = 'Du hast gerade keine Fracht.', spawn_failed = 'Der Auflieger konnte nicht bereitgestellt werden. Gleich kommt ein neuer Versuch.',
    no_right = 'Das darfst du mit deinem Rang nicht.', no_shift = 'Du hast gerade keine Schicht.', no_job = 'Für deinen Beruf gibt es hier keine Schicht. Freie Jobs findest du im Jobcenter.',
}
function Notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = MESSAGES[text] or text, error = isError ~= false }) end

function Blip(pos, sprite, colour, label, scale)
    local handle = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(handle, sprite)
    SetBlipColour(handle, colour)
    SetBlipScale(handle, scale or 0.7)
    SetBlipAsShortRange(handle, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(handle)
    return handle
end

-- Fenster ------------------------------------------------------------------------------------

local uiReady, playing, opened, asking = false, false, nil, false

local function setHud(hidden)
    if GetResourceState('rp_hud') == 'started' then exports.rp_hud:SetHidden(hidden) end
end

local function hide()
    if not opened then return end
    opened = nil
    SetNuiFocus(false, false)
    TriggerScreenblurFadeOut(200)
    setHud(false)
    SendNUIMessage({ action = 'close' })
end

local function show(kind, data)
    if not uiReady or not playing or IsNuiFocused() or IsEntityDead(PlayerPedId()) then return false end
    opened = kind
    SetNuiFocus(true, true)
    TriggerScreenblurFadeIn(200)
    setHud(true)
    SendNUIMessage({ action = kind, data = data })
    return true
end

local function openWindow(kind)
    if asking or opened then return end
    asking = true
    local data, err = Core.Await('rp_jobs:' .. kind)
    asking = false
    if not data then return Notice(err) end
    show(kind, data)
end

function OpenShift() openWindow('menu') end

-- Freie Stellen auf der Straße neben dem Depot, falls alle Plätze belegt sind
local function streetSpots(depot)
    local list = {}
    for index = 1, 10 do
        local found, coords, heading = GetNthClosestVehicleNodeWithHeading(depot.pos.x, depot.pos.y, depot.pos.z, index, 1, 3.0, 0)
        if found then list[#list + 1] = { x = coords.x, y = coords.y, z = coords.z + 0.5, h = heading } end
    end
    return list
end

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) TriggerServerEvent('rp_jobs:server:hello') end)
RegisterNUICallback('close', function(_, cb)
    cb({ ok = true })
    if opened == 'bill' then Core.Await('rp_jobs:pay', false) end
    if opened == 'offer' then Core.Await('rp_jobs:answer', false) end
    hide()
end)

-- Alles, was die Fenster beim Server auslösen dürfen. Danach zeigt das Fenster den neuen Stand.
local ACTIONS = { take = 'center', quit = 'center', begin = 'menu', join = 'menu', tour = 'menu', skip = 'menu', open = 'menu', kick = 'menu', leave = 'menu', close = 'menu', ['truck:accept'] = 'menu', ['truck:drop'] = 'menu', ['truck:relocate'] = 'menu',
    ['boss:grade'] = 'boss', ['boss:fire'] = 'boss', ['boss:hire'] = 'boss', ['boss:deposit'] = 'boss', ['boss:withdraw'] = 'boss' }
RegisterNUICallback('act', function(data, cb)
    local window_ = ACTIONS[data.name]
    if not window_ then return cb({ ok = false, error = 'invalid_data' }) end
    local extra = data.name == 'begin' and State.job.name and Config.Jobs[State.job.name] and streetSpots(Config.Jobs[State.job.name].depot) or nil
    local ok, err = Core.Await('rp_jobs:' .. data.name, data.value, extra)
    if ok and data.hide then
        cb({ ok = true })
        return hide()
    end
    local fresh = Core.Await('rp_jobs:' .. window_)
    cb({ ok = ok and true or false, error = not ok and err or nil, data = fresh or nil })
    if ok and not fresh then hide() end
end)

RegisterNUICallback('mark', function(data, cb)
    cb({ ok = true })
    if tonumber(data.x) and tonumber(data.y) then
        SetNewWaypoint(data.x + 0.0, data.y + 0.0)
        hide()
        Notice('Das Depot ist auf deiner Karte markiert.', false)
    end
end)

RegisterNUICallback('pay', function(data, cb)
    local ok, err = Core.Await('rp_jobs:pay', data.account)
    cb({ ok = ok == true, error = err })
    if ok then
        hide()
        Notice('Fahrt bezahlt.', false)
    end
end)

RegisterNUICallback('answer', function(_, cb)
    local ok, err = Core.Await('rp_jobs:answer', true)
    cb({ ok = ok == true, error = err })
    if ok then
        hide()
        Notice('Willkommen im Team.', false)
    end
end)

-- Jobangebot aus dem Chefbüro
RegisterNetEvent('rp_jobs:client:offer', function(offer)
    local deadline = GetGameTimer() + 30000
    while IsNuiFocused() and GetGameTimer() < deadline do Wait(200) end
    if not show('offer', offer) then Core.Await('rp_jobs:answer', false) end
end)

RegisterNetEvent('rp_jobs:client:bill', function(bill)
    local deadline = GetGameTimer() + 90000
    while IsNuiFocused() and GetGameTimer() < deadline do Wait(200) end
    show('bill', bill)
end)

-- Zustand vom Server ---------------------------------------------------------------------------

local depotBlip
local function updateDepotBlip()
    if depotBlip then RemoveBlip(depotBlip) depotBlip = nil end
    local settings = State.job.name and Config.Jobs[State.job.name]
    if settings then depotBlip = Blip(settings.depot.pos, settings.blip.sprite, settings.blip.colour, settings.depot.label) end
end

RegisterNetEvent('rp_jobs:client:job', function(job)
    local before = State.job.name
    State.job = job
    if before ~= job.name then updateDepotBlip() end
end)

RegisterNetEvent('rp_jobs:client:shift', function(shift)
    local before = State.shift
    State.shift = shift
    if before and (not shift or shift.id ~= before.id) then Activity[before.job].stop() end
    if shift then Activity[shift.job].changed(shift, before and before.id == shift.id and before or nil) end
    Panel.update()
end)

CreateThread(function() Blip(Config.JobCenter.pos, 407, 3, Config.JobCenter.label) end)

-- Hinweis und Taste ------------------------------------------------------------------------------

local current, marker
local center = vector3(Config.JobCenter.pos.x, Config.JobCenter.pos.y, Config.JobCenter.pos.z)

local KEYS = { arbeit = 'E', schicht = 'F6' }
function KeyName(command)
    local text = GetControlInstructionalButton(0, joaat(command) | 0x80000000, true) or ''
    return text:match('^t_(.+)') or KEYS[command]
end

local shown
local function setHint(action)
    local text = action and action.text or nil
    if text == shown then return end
    shown = text
    SendNUIMessage({ action = 'hint', data = text and { key = KeyName('arbeit'), text = text } or false })
end

local function place(own, vehicle)
    local settings = State.job.name and Config.Jobs[State.job.name]
    if settings then
        local depot = vector3(settings.depot.pos.x, settings.depot.pos.y, settings.depot.pos.z)
        local gap = #(own - depot)
        if gap < 40.0 then marker = depot end
        if gap < 2.0 and vehicle == 0 or vehicle ~= 0 and gap < 45.0 and State.shift and Work.isOwn(vehicle) and Work.finished() then
            return { text = settings.depot.label .. ': Schicht', drive = vehicle ~= 0, run = function() openWindow('menu') end }
        end
    end
    if State.job.office then
        local office = vector3(State.job.office.x, State.job.office.y, State.job.office.z)
        local gap = #(own - office)
        if gap < 15.0 then marker = office end
        if gap < 1.5 and vehicle == 0 then return { text = 'Chefbüro', run = function() openWindow('boss') end } end
    end
    local gap = #(own - center)
    if gap < 40.0 then marker = center end
    if gap < 2.0 and vehicle == 0 then return { text = Config.JobCenter.label, run = function() openWindow('center') end } end
end

local function isPlaying() return playing end
Work = { isPlaying = isPlaying }

AddEventHandler('rp_characters:client:spawned', function() playing = true TriggerServerEvent('rp_jobs:server:hello') end)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing = false
    hide()
    if State.shift then Activity[State.shift.job].stop() end
    State.job, State.shift = { name = false }, false
    updateDepotBlip()
    Panel.update()
end)

CreateThread(function()
    playing = playing or Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam())
    while true do
        Wait(250)
        current, marker = nil, nil
        local ped = PlayerPedId()
        if opened and (IsEntityDead(ped) or not IsScreenFadedIn()) then hide() end
        if playing and not IsNuiFocused() and not IsPauseMenuActive() and not IsEntityDead(ped) then
            local own, vehicle = GetEntityCoords(ped), GetVehiclePedIsIn(ped, false)
            if vehicle ~= 0 or not IsPedInAnyVehicle(ped, true) then
                current = place(own, vehicle)
                if not current and State.shift then current = Activity[State.shift.job].context(ped, own, vehicle) end
            end
        end
        setHint(current)
    end
end)

CreateThread(function()
    while true do
        local idle = true
        if marker then
            idle = false
            DrawMarker(1, marker.x, marker.y, marker.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.6, 1.6, 0.4, 90, 146, 245, 110, false, false, 2, false, nil, nil, false)
        end
        if current and current.drive then
            idle = false
            DisableControlAction(0, 86, true) -- E ist im Auto die Hupe
        end
        if Work.draw and Work.draw() then idle = false end
        Wait(idle and 300 or 0)
    end
end)

local running = false
RegisterCommand('arbeit', function()
    local action = current
    if not action or running or IsNuiFocused() then return end
    running = true
    local ok, err = pcall(action.run)
    running = false
    if not ok then print('^1[rp_jobs] ' .. tostring(err) .. '^7') end
end, false)
RegisterKeyMapping('arbeit', 'Arbeiten: Jobcenter, Chefbüro, Depot, Pakete, Müll, Taxi, Trucker', 'keyboard', 'E')

RegisterCommand('schicht', function()
    if IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) or not playing then return end
    if not State.shift then return Notice('no_shift') end
    openWindow('menu')
end, false)
RegisterKeyMapping('schicht', 'Laufende Schicht anzeigen', 'keyboard', 'F6')

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if State.shift then Activity[State.shift.job].stop() end
    if opened then
        SetNuiFocus(false, false)
        TriggerScreenblurFadeOut(0)
        setHud(false)
    end
end)

-- Anzeige rechts oben -----------------------------------------------------------------------------
Panel = {}

local function street(target)
    local name = GetStreetNameFromHashKey((GetStreetNameAtCoord(target.x, target.y, target.z)))
    return name ~= '' and name or 'Los Santos'
end
Panel.street = street

function Panel.update()
    local shift = State.shift
    if not shift then return SendNUIMessage({ action = 'panel', data = false }) end
    local lines = Activity[shift.job].panel(shift)
    SendNUIMessage({ action = 'panel', data = {
        title = Config.Jobs[shift.job].label, task = lines.task, detail = lines.detail, step = lines.step, total = lines.total, stats = lines.stats, earned = shift.earned, key = KeyName('schicht'),
    } })
end
