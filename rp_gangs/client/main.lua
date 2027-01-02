-- Zustand, Hinweise, Fenster
State = { lockers = {} } -- vom Server: faction (id, name, color, places, invite, stash), lockers, admin

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_loaded = 'Das wird noch geladen.', not_now = 'Das geht gerade nicht.',
    too_far = 'Du bist zu weit weg.', no_right = 'Das darf dein Rang nicht.', no_faction = 'Du gehörst zu keiner Fraktion.', database_error = 'Das hat nicht geklappt. Versuche es gleich noch einmal.',
    nobody_near = 'Die Person ist nicht mehr neben dir.', has_faction = 'Diese Person gehört schon zu einer Fraktion.', faction_full = 'Eure Fraktion ist voll.',
    no_free_area = 'Hier ist kein freies Gebiet.', fight_time = ('Gebiete nimmt man zwischen %d und %d Uhr ein.'):format(Config.War.fight[1], Config.War.fight[2]), too_few = ('Dafür müssen mindestens %d von euch hier sein.'):format(Config.War.attackers),
    area_protected = 'Hier herrscht gerade Ruhe. Versucht es an einem anderen Tag.', area_attacked = 'Um dieses Gebiet wird schon gekämpft.', time_taken = 'Ihr kämpft gerade schon woanders.',
    lab_gone = 'Dieses Labor gibt es nicht mehr.', lab_missing = 'Der Raum konnte nicht geladen werden.', not_inside = 'Das geht hier nicht.', lab_empty = 'Hier ist nichts.',
    missing_items = 'Dir fehlen Zutaten.', missing_tool = 'Dir fehlt das Werkzeug dafür.', not_yours = 'Hier arbeitet nur die Fraktion, der das Labor gehört.', rack_full = 'Das Gestell ist voll.',
    stove_taken = 'Hier kocht gerade schon jemand.', step_failed = 'Das ging daneben, ein Teil der Zutaten ist hin.', step_again = 'Das ging daneben. Versuch es noch einmal.',
    no_bag = 'Dafür brauchst du einen Rucksack oder eine Dufflebag mit freiem Platz.', no_space = 'Dafür hast du keinen Platz.', too_heavy = 'Das ist dir zu schwer.', hands_full = 'Du trägst schon etwas in den Händen.', not_enough = 'So viel hast du nicht.',
    bush_bare = 'Dieser Strauch ist leer gepflückt.', bush_taken = 'Hier pflückt gerade schon jemand.', invalid_data = 'Das hat nicht geklappt.',
    already_attacking = 'Ihr habt heute schon einen Angriff vor euch.', too_many_areas = ('Mehr als %d Gebiete könnt ihr nicht halten.'):format(Config.War.maxAreas),
}
function Notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = MESSAGES[text] or text, error = isError ~= false }) end

local uiReady, playing, opened = false, false, nil
function IsPlaying() return playing end
function IsOpen() return opened ~= nil end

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

-- kind: 'panel', 'lockers', 'offer'
function Show(kind, data)
    if not uiReady or not playing or opened or IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return false end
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
    Panel.closed()
    Labs.busy(false)
end

-- Alles, was die Fenster beim Server anfragen dürfen
local ALLOWED = {}
for _, name in ipairs({ 'desk', 'control', 'log', 'answer', 'leave', 'member:rank', 'member:remove', 'rank:save', 'rank:up', 'rank:delete', 'settings', 'lockers', 'locker:open', 'locker:repair', 'locker:pick', 'locker:picked',
    'admin:list', 'admin:save', 'admin:place', 'admin:boss', 'admin:dissolve', 'admin:area', 'admin:area:delete', 'attack',
    'lab:door', 'lab:lock', 'lab:hack', 'lab:hacked', 'lab:work', 'lab:begin', 'lab:start', 'lab:take', 'drug:work', 'drug:take', 'lab:buy', 'lab:code', 'lab:drop', 'trade', 'trade:buy', 'trade:sell', 'trade:wash', 'admin:spot', 'admin:lab' }) do ALLOWED[name] = true end

RegisterNUICallback('ready', function(_, cb)
    uiReady = true
    cb({ ok = true, data = { rights = Config.Rights, places = Config.Places, colors = Config.Colors, maxRanks = Config.MaxRanks, labs = Config.Labs, war = Config.War, kinds = Config.Kinds } })
end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) HideWindow() end)
RegisterNUICallback('ask', function(data, cb)
    local name = tostring(data.name)
    if opened and name == 'lab:enter' then
        local entered, problem = Labs.enter(data.a, data.b)
        return cb({ ok = entered, error = problem })
    end
    if not opened or not ALLOWED[name] then return cb({ ok = false, error = 'invalid_data' }) end
    -- Das Inventar öffnet sich erst, wenn die Maus frei ist.
    if name == 'locker:open' then HideWindow() end
    local result, err = Core.Await('rp_gangs:' .. name, data.a, data.b)
    local ok = result ~= false and result ~= nil
    cb({ ok = ok, data = result, error = not ok and (err or 'internal_error') or nil })
    if name == 'locker:open' and not ok then Notice(err) end
end)
RegisterNUICallback('labLeave', function(_, cb)
    cb({ ok = true })
    Labs.leave()
end)
RegisterNUICallback('labBusy', function(data, cb)
    cb({ ok = true })
    Labs.busy(data.on == true)
end)
RegisterNUICallback('route', function(data, cb)
    cb({ ok = true })
    if tonumber(data.x) and tonumber(data.y) then
        SetNewWaypoint(data.x + 0.0, data.y + 0.0)
        Notice('Der Ort ist auf deiner Karte markiert.', false)
    end
end)

RegisterNetEvent('rp_gangs:client:offer', function(offer)
    offer.seconds = Config.OfferSeconds
    local deadline = GetGameTimer() + Config.OfferSeconds * 1000
    while not Show('offer', offer) do -- gerade ist ein anderes Fenster offen
        if not playing or GetGameTimer() > deadline then return end
        Wait(500)
    end
    while opened == 'offer' do
        if GetGameTimer() > deadline then return HideWindow() end
        Wait(500)
    end
end)

-- Kommen und Gehen --------------------------------------------------------------------------------

RegisterNetEvent('rp_gangs:client:state', function(state)
    State = state
    Places.changed()
    PhoneApp.changed()
end)
AddEventHandler('rp_characters:client:spawned', function()
    playing = true
    TriggerServerEvent('rp_gangs:server:hello')
end)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing = false
    HideWindow()
    Fight.clear()
    Labs.clear()
    State = { lockers = {} }
    Places.changed()
    PhoneApp.changed()
end)

CreateThread(function()
    Wait(500)
    if not playing and Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam()) then
        playing = true
        TriggerServerEvent('rp_gangs:server:hello')
    end
    while true do
        Wait(300)
        if opened and (IsEntityDead(PlayerPedId()) or not IsScreenFadedIn()) then HideWindow() end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    HideWindow()
    Fight.clear()
    Labs.clear()
    State = { lockers = {} }
    Places.changed()
end)
