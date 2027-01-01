-- Zustand, Fenster, Rad und Aufnahme im Krankenhaus
State = { bleed = 0, pain = 0, count = 0, painUntil = 0 }

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_loaded = 'Das wird noch geladen.', not_now = 'Das geht gerade nicht.',
    nobody_near = 'Die Person ist nicht mehr neben dir.', in_vehicle = 'Das geht nur zu Fuß.', already_done = 'Das ist schon erledigt.', need_medic = 'Das kann nur der Rettungsdienst.',
    no_bandage = 'Dafür brauchst du einen Verband.', no_forceps = 'Dafür brauchst du eine Pinzette.', no_suture_kit = 'Dafür brauchst du ein Nahtset.', no_splint = 'Dafür brauchst du eine Schiene.',
    no_burn_gel = 'Dafür brauchst du Brandsalbe.', no_painkillers = 'Dafür brauchst du Schmerztabletten.', too_far = 'Geh näher an die Aufnahme.', medic_there = 'Der Rettungsdienst ist im Dienst. Ruf ihn über das Handy, Nummer 912.',
    healthy = 'Dir fehlt nichts.', insufficient_funds = 'Dafür hast du nicht genug Geld.',
}
function Notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = MESSAGES[text] or text, error = isError ~= false }) end

local uiReady, playing, opened, working = false, false, nil, false
function IsPlaying() return playing end

local function close()
    if not opened then return end
    opened = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function refresh()
    local target = opened
    if not target then return end
    local data, err = Core.Await('rp_injuries:examine', target)
    if opened ~= target then return end
    if not data then
        close()
        return Notice(err)
    end
    SendNUIMessage({ action = 'patient', data = data })
end

-- target: Server-ID oder nichts für sich selbst
function Open(target)
    if not uiReady or not playing or opened or IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return end
    target = target or GetPlayerServerId(PlayerId())
    local data, err = Core.Await('rp_injuries:examine', target)
    if not data then return Notice(err) end
    if opened or IsNuiFocused() then return end
    opened = target
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'patient', data = data })
    CreateThread(function()
        while opened == target do
            Wait(2000)
            if opened ~= target then return end
            if IsEntityDead(PlayerPedId()) then return close() end
            if not working then refresh() end
        end
    end)
end
exports('Open', function(target) CreateThread(function() Open(target) end) end)

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) close() end)
RegisterNUICallback('treat', function(data, cb)
    if not opened or working then return cb({ ok = false, error = 'busy' }) end
    working = true
    local ok, err = Core.Await('rp_injuries:treat', opened, data.id)
    working = false
    cb({ ok = ok == true, error = not ok and (MESSAGES[err] or 'Das hat nicht geklappt. Versuche es noch einmal.') or nil })
    refresh()
end)

local ANIMS = { other = { 'amb@medic@standing@tendtodead@idle_a', 'idle_a', 1 }, own = { 'anim@heists@narcotics@funding@gang_idle', 'gang_chatting_idle01', 49 } }
RegisterNetEvent('rp_injuries:client:work', function(text, time, own)
    local ped, anim = PlayerPedId(), ANIMS[own and 'own' or 'other']
    RequestAnimDict(anim[1])
    local deadline = GetGameTimer() + 1500
    while not HasAnimDictLoaded(anim[1]) and GetGameTimer() < deadline do Wait(0) end
    if HasAnimDictLoaded(anim[1]) then TaskPlayAnim(ped, anim[1], anim[2], 8.0, -8.0, time, anim[3], 0.0, false, false, false) end
    SendNUIMessage({ action = 'work', data = { text = text, time = time } })
    Wait(time)
    StopAnimTask(PlayerPedId(), anim[1], anim[2], 2.0)
    RemoveAnimDict(anim[1])
end)

-- Rad: eigene Kategorie für alle
local function register()
    exports.rp_wheel:Register('health', {
        label = 'Gesundheit', icon = 'heart', order = 35,
        entries = function(context)
            return {
                { id = 'own', label = 'Meine Verletzungen', icon = 'heart' },
                { id = 'examine', label = 'Person untersuchen', icon = 'search', off = context.seated and 'Steig dafür aus' or not context.person and 'Niemand steht neben dir' or nil },
            }
        end,
        select = function(id, context) if id == 'own' then Open() elseif context.person then Open(context.person) end end,
    })
end
AddEventHandler('rp_wheel:client:ready', register)

-- Aufnahme im Krankenhaus ---------------------------------------------------------------------------

local atDesk, shown = false, nil
local function hint(text)
    if text == shown then return end
    shown = text
    SendNUIMessage({ action = 'hint', data = text or false })
end

CreateThread(function()
    while true do
        local pause, ped = 1000, PlayerPedId()
        atDesk = false
        if playing and (State.count > 0 or GetEntityHealth(ped) < 200) and not IsEntityDead(ped) and not IsNuiFocused() and not IsPedInAnyVehicle(ped, false) then
            local own = GetEntityCoords(ped)
            for _, place in ipairs(Config.Reception.places) do
                local gap = #(own - vector3(place.x, place.y, place.z))
                if gap < 30.0 then pause = 300 end
                if gap < Config.Reception.reach then atDesk = true end
            end
        end
        hint(atDesk and not working and ('Behandeln lassen, %d $'):format(Config.Reception.price) or nil)
        Wait(pause)
    end
end)
RegisterCommand('behandlung', function()
    if not atDesk or working or IsNuiFocused() then return end
    working = true
    local ok, err = Core.Await('rp_injuries:reception')
    working = false
    if ok then Notice('Du bist wieder gesund.', false) else Notice(err) end
end, false)
RegisterKeyMapping('behandlung', 'Im Krankenhaus behandeln lassen', 'keyboard', 'E')

-- Kommen und Gehen ------------------------------------------------------------------------------------

local function hello()
    playing = true
    TriggerServerEvent('rp_injuries:server:hello')
end
AddEventHandler('rp_characters:client:spawned', hello)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing = false
    close()
    Effects.set({ bleed = 0, pain = 0, count = 0 })
end)
RegisterNetEvent('rp_injuries:client:state', function(data) Effects.set(data) end)

CreateThread(function()
    Wait(1000)
    if GetResourceState('rp_wheel') == 'started' then register() end
    if not playing and Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam()) then hello() end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    close()
    Effects.set({ bleed = 0, pain = 0, count = 0 })
end)
