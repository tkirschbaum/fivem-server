-- Beruf, Hinweise und Fenster
State = { job = { name = false } }
Workshop, Camera = {}, {}

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_now = 'Das geht gerade nicht.',
    off_duty = 'Du bist nicht im Dienst. Melde dich in der Umkleide der Werkstatt an.', no_mechanic = 'Das ist nur für Mechaniker.', too_far = 'Du bist zu weit weg.',
    mechanic_on_duty = ('Ein Mechaniker ist im Dienst und macht das für dich. Werkstatt im Handy: %d.'):format(Config.Service.number),
    not_yours = 'Du hast keinen passenden Schlüssel für dieses Fahrzeug dabei.', not_owned = 'Dieses Fahrzeug gehört niemandem. Hier geht das nur mit gekauften Fahrzeugen.', not_found = 'Hier steht kein Fahrzeug.',
    occupied = 'Im Fahrzeug sitzt noch jemand.', in_use = 'An diesem Fahrzeug arbeitet schon jemand.', no_bay = 'Stell das Fahrzeug auf eine Hebebühne.',
    no_tools = 'Dafür brauchst du euren Werkstattwagen in der Nähe oder eine Hebebühne.', nothing_broken = 'An diesem Fahrzeug ist nichts kaputt.',
    no_control = 'Das Fahrzeug reagiert gerade nicht. Versuche es gleich noch einmal.', not_service = 'Das ist kein Firmenwagen der Werkstatt.', call_gone = 'Diesen Auftrag gibt es nicht mehr.',
}
function Notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = MESSAGES[text] or text, error = isError ~= false }) end

function IsMechanic() return State.job.name == Config.Job end
function OnDuty() return IsMechanic() and State.job.duty == true end

local uiReady, playing = false, false
Window = false -- 'tune', 'locker' oder 'offer'
function IsPlaying() return playing end

local function setHud(hidden) if GetResourceState('rp_hud') == 'started' then exports.rp_hud:SetHidden(hidden) end end

function Show(kind, data)
    if not uiReady or not playing or Window or IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return false end
    Window = kind
    SetNuiFocus(true, true)
    if kind ~= 'tune' then TriggerScreenblurFadeIn(200) end
    setHud(true)
    SendNUIMessage({ action = kind, data = data })
    return true
end

function Hide()
    if not Window then return end
    if Window ~= 'tune' then TriggerScreenblurFadeOut(200) end
    Window = false
    SetNuiFocus(false, false)
    setHud(false)
    SendNUIMessage({ action = 'close' })
end

-- Alles, was offen ist, sauber beenden
function CloseAll()
    if Window == 'offer' then TriggerServerEvent('rp_mechanic:server:decline') end
    if Workshop.active() then Workshop.stop() else Hide() end
end

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) CloseAll() end)

local ALLOWED = { duty = true, pay = true, offer = true, withdraw = true, customers = true, accept = true }
RegisterNUICallback('ask', function(data, cb)
    local name = tostring(data.name)
    if not ALLOWED[name] then return cb({ ok = false, error = 'invalid_data' }) end
    local result, err = Core.Await('rp_mechanic:' .. name, data.a, data.b, data.c)
    cb({ ok = result ~= false and result ~= nil, data = result, error = (result == false or result == nil) and (err or 'internal_error') or nil })
    if result and name == 'accept' then Hide() end
end)

-- Umkleide und Firmenwagen -------------------------------------------------------------------------

function OpenLocker()
    local data, err = Core.Await('rp_mechanic:locker')
    if not data then return Notice(err) end
    Show('locker', data)
end

local function streetSpots()
    local list, place = {}, Config.Garage
    for index = 1, 10 do
        local found, coords, heading = GetNthClosestVehicleNodeWithHeading(place.x, place.y, place.z, index, 1, 3.0, 0)
        if found then list[#list + 1] = { x = coords.x, y = coords.y, z = coords.z + 0.5, h = heading } end
    end
    return list
end

RegisterNUICallback('vehicle', function(data, cb)
    local result, err = Core.Await('rp_mechanic:vehicle', data.model, streetSpots())
    cb({ ok = result and true or false, error = not result and err or nil })
    if not result then return end
    Hide()
    SetNewWaypoint(result.x + 0.0, result.y + 0.0)
    Notice(('%s steht bereit: %s. Der Platz ist auf deiner Karte markiert.'):format(result.label, result.plate), false)
end)

-- Angebot vom Mechaniker ------------------------------------------------------------------------------

RegisterNetEvent('rp_mechanic:client:offer', function(offer)
    if not offer then
        if Window == 'offer' then Hide() end
        return
    end
    if not Show('offer', offer) then TriggerServerEvent('rp_mechanic:server:decline', true) end
end)
RegisterNetEvent('rp_mechanic:client:declined', function(reason) SendNUIMessage({ action = 'declined', data = reason }) end)

-- Aufträge aus dem Handy --------------------------------------------------------------------------------

local blips = {}
RegisterNetEvent('rp_mechanic:client:call', function(call)
    if not OnDuty() then return end
    if blips[call.id] then RemoveBlip(blips[call.id]) end
    local handle = AddBlipForCoord(call.x, call.y, call.z)
    SetBlipSprite(handle, 446)
    SetBlipColour(handle, 1)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName('Auftrag')
    EndTextCommandSetBlipName(handle)
    blips[call.id] = handle
    PlaySoundFrontend(-1, 'Event_Message_Purple', 'GTAO_FM_Events_Soundset', true)
    Notice('Neuer Auftrag: ' .. (call.text ~= '' and call.text or 'Jemand braucht einen Mechaniker.') .. ' Annehmen kannst du ihn im Rad unter Job.', false)
    SetTimeout(600000, function() if blips[call.id] == handle then RemoveBlip(handle) blips[call.id] = nil end end)
end)
local function clearCalls() for id, handle in pairs(blips) do RemoveBlip(handle) blips[id] = nil end end

-- Kommen und Gehen -----------------------------------------------------------------------------------------

local function hello()
    playing = true
    TriggerServerEvent('rp_jobs:server:hello') -- schickt den Beruf noch einmal
end
AddEventHandler('rp_characters:client:spawned', hello)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing = false
    CloseAll()
    clearCalls()
    State.job = { name = false }
end)
RegisterNetEvent('rp_jobs:client:job', function(job)
    State.job = job
    if not OnDuty() then clearCalls() end
    if Window == 'locker' and not IsMechanic() then Hide() end
end)

CreateThread(function()
    local place = Config.Blip
    local handle = AddBlipForCoord(place.x, place.y, place.z)
    SetBlipSprite(handle, place.sprite)
    SetBlipColour(handle, place.colour)
    SetBlipScale(handle, 0.8)
    SetBlipAsShortRange(handle, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Config.Label)
    EndTextCommandSetBlipName(handle)

    Wait(500)
    if not playing and Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam()) then hello() end
    while true do
        Wait(300)
        if Window and IsEntityDead(PlayerPedId()) then CloseAll() end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    CloseAll()
    clearCalls()
end)
