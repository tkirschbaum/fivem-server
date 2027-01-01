-- Das Rad der Polizei. Es öffnet sich mit Alt, man kann dabei weiterlaufen. Der Server prüft jede Aktion selbst.
local page, near, person, asking, token = 'root', {}, nil, false, 0
local isOpen = false

local function run(name, ...)
    local result, err = Core.Await('rp_emergency:' .. name, ...)
    if result == false or result == nil then Fail(err or 'internal_error') return nil end
    return result
end
local function done(name, message, ...) if run(name, ...) ~= nil then Notice(message, false) end end

local function window(kind, view) Show('tools', { job = 'police', label = 'Polizei', page = kind, person = person and person.id, view = view, offences = Config.Offences }, true, kind ~= 'penalty') end

-- Jeder Eintrag: id, Text, Zusatz, möglich?, was passiert. Mit go wechselt nur die Seite.
local PAGES = {}
function PAGES.root()
    local p, list = person, {}
    local function add(id, label, can, action, go) list[#list + 1] = { id = id, label = label, can = can and true or false, run = action, go = go } end
    local cuffed = p and p.cuffed
    add('cuff', cuffed and 'Handschellen abnehmen' or 'Handschellen anlegen', p and (cuffed or not (p.inVehicle or p.down)), function(id) run('cuff', id) end)
    add('escort', p and p.escorted and 'Loslassen' or 'Abführen', cuffed and not p.inVehicle and not p.down, function(id) run('escort', id) end)
    add('seat', p and p.inVehicle and 'Aus dem Auto holen' or 'Ins Auto setzen', cuffed and (p.inVehicle or near.vehicle), function(id) run('seat', id, near.vehicle or nil) end)
    add('search', 'Durchsuchen', cuffed, function(id) local result = run('search', id) if result then window('search', result) end end)
    if p and p.license then
        add('papers', 'Papiere', true, nil, 'papers')
    else
        add('identify', 'Personalien', cuffed, function(id) local result = run('identify', id) if result then window('record', result) end end)
    end
    if p and p.jailed then
        add('free', 'Aus der Haft entlassen', true, function(id) done('free', 'Die Person ist frei.', id) end)
    else
        add('penalty', 'Strafe', p, function() window('penalty', person) end)
    end
    add('vehicle', 'Fahrzeug', near.vehicle, nil, 'vehicle')
    add('desk', 'Akten und Notrufe', true, function() Show('tools', { job = 'police', label = 'Polizei' }, true) end)
    return list
end
function PAGES.papers()
    return {
        { id = 'identify', label = 'Personalien', can = person and person.cuffed or false, run = function(id) local result = run('identify', id) if result then window('record', result) end end },
        { id = 'license', label = 'Waffenschein ausstellen', can = person ~= nil, run = function(id) done('license', 'Waffenschein ausgestellt.', id) end },
    }
end
function PAGES.vehicle()
    local can = near.vehicle and true or false
    return {
        { id = 'check', label = 'Halter abfragen', can = can, run = function() local result = run('vehicle:check', near.vehicle) if result then window('vehicle', result) end end },
        { id = 'unlock', label = 'Aufschließen', can = can, run = function() done('vehicle:unlock', 'Das Fahrzeug ist offen.', near.vehicle) end },
        { id = 'impound', label = 'Abschleppen', can = can, go = 'impound' },
    }
end
function PAGES.impound()
    local list = {}
    for index, fee in ipairs(Config.ImpoundFees) do
        list[index] = { id = 'fee' .. index, label = ('Gebühr %d $'):format(fee), can = near.vehicle and true or false, run = function() done('vehicle:impound', 'Das Fahrzeug wurde abgeschleppt.', near.vehicle, { fee = fee }) end }
    end
    return list
end
local PARENT = { papers = 'root', vehicle = 'root', impound = 'vehicle' }
local TITLES = { papers = 'Papiere', vehicle = 'Fahrzeug', impound = 'Abschleppen: Das zahlt der Halter' }

local function push()
    local list = {}
    for index, entry in ipairs(PAGES[page]()) do list[index] = { id = entry.id, label = entry.label, can = entry.can, more = entry.go ~= nil } end
    SendNUIMessage({ action = 'wheel', data = { entries = list, title = TITLES[page] or (person and 'Person neben dir' or near.person and 'Einen Moment …' or 'Niemand neben dir'), back = PARENT[page] ~= nil } })
end

-- Wer daneben steht, kann wechseln, solange das Rad offen ist.
local function watch(mine)
    while isOpen and IsOpen() and token == mine do
        local now = Nearest()
        local changed = now.person ~= near.person or now.vehicle ~= near.vehicle
        if now.person ~= near.person then person = nil end
        near = now
        if near.person and not person then
            asking = true
            local result = Core.Await('rp_emergency:person', near.person)
            asking = false
            if not isOpen or token ~= mine then return end
            person, changed = result or nil, true
        end
        if changed then push() end
        Wait(300)
    end
end

local function close()
    if not isOpen then return end
    isOpen = false
    HideWindow()
end

RegisterCommand('polizeirad', function()
    if isOpen and IsOpen() then return close() end
    if State.job.name ~= 'police' or IsOpen() or Police.isCuffed() then return end
    if not OnDuty() then return Notice('off_duty') end
    page, near, person = 'root', { person = false, vehicle = false }, nil
    if not Show('wheel', { entries = {}, title = '' }, true, true) then return end
    isOpen, token = true, token + 1
    push()
    local mine = token
    CreateThread(function() watch(mine) end)
    while isOpen and IsOpen() and token == mine do
        local player = near.person and GetPlayerFromServerId(near.person) or -1
        if player ~= -1 then
            local pos = GetEntityCoords(GetPlayerPed(player))
            DrawMarker(2, pos.x, pos.y, pos.z + 1.1, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.18, 0.18, 0.18, 90, 146, 245, 200, false, true, 2, false, nil, nil, false)
        end
        Wait(0)
    end
    isOpen = false
end, false)
RegisterKeyMapping('polizeirad', 'Polizei: Rad mit Aktionen', 'keyboard', 'LMENU')

RegisterNUICallback('wheel', function(data, cb)
    cb({ ok = true })
    if not isOpen then return end
    if data.id == 'back' then
        if not PARENT[page] then return close() end
        page = PARENT[page]
        return push()
    end
    for _, entry in ipairs(PAGES[page]()) do
        if entry.id == data.id and entry.can then
            if entry.go then
                page = entry.go
                return push()
            end
            local target = person and person.id
            close()
            while asking do Wait(0) end
            return entry.run(target)
        end
    end
end)
