-- Die Kategorie "Job" der Polizei im Rad (rp_wheel). Der Server prüft jede Aktion selbst.
local person, asking, askedAt = nil, nil, 0

local function run(name, ...)
    local result, err = Core.Await('rp_emergency:' .. name, ...)
    if result == false or result == nil then Fail(err or 'internal_error') return nil end
    return result
end
local function done(name, message, ...) if run(name, ...) ~= nil then Notice(message, false) end end
local function window(kind, view) Show('tools', { job = 'police', label = 'Polizei', page = kind, person = person and person.id, view = view, offences = Config.Offences }, true, kind ~= 'penalty') end
local function ask(name, kind, id) local result = run(name, id) if result then window(kind, result) end end

-- Was der Server über die Person weiß. Kommt kurz nach dem Öffnen, das Rad zeichnet sich dann von selbst neu.
local function about(id)
    if not id then person = nil return nil end
    if person and person.id ~= id then person = nil end
    if asking ~= id and (not person or GetGameTimer() - askedAt > 2000) then
        asking, askedAt = id, GetGameTimer()
        CreateThread(function()
            local result = Core.Await('rp_emergency:person', id)
            if asking == id then asking, person = nil, result or person end
        end)
    end
    return person
end

local ACTIONS = {
    cuff = function(id) run('cuff', id) end,
    escort = function(id) run('escort', id) end,
    seat = function(id, vehicle) run('seat', id, vehicle or nil) end,
    search = function(id) ask('search', 'search', id) end,
    identify = function(id) ask('identify', 'record', id) end,
    penalty = function() window('penalty', person) end,
    free = function(id) done('free', 'Die Person ist frei.', id) end,
    license = function(id) done('license', 'Waffenschein ausgestellt.', id) end,
    check = function(_, vehicle) ask('vehicle:check', 'vehicle', vehicle) end,
    unlock = function(_, vehicle) done('vehicle:unlock', 'Das Fahrzeug ist offen.', vehicle) end,
    mdt = function() Mdt.open() end,
}

local function entries(context)
    if State.job.name ~= 'police' then return false end
    if not OnDuty() then return false, 'Du bist nicht im Dienst' end
    local p, vehicle, list = about(context.person), context.vehicle, {}
    local function add(target, id, label, icon, off, children) target[#target + 1] = { id = id, label = label, icon = icon, off = off or nil, entries = children } end
    local nobody = not context.person and 'Niemand steht neben dir' or not p and 'Einen Moment …' or nil
    local cuffed = p and p.cuffed
    local free = nobody or not cuffed and 'Erst Handschellen anlegen' or nil

    add(list, 'cuff', cuffed and 'Handschellen abnehmen' or 'Handschellen anlegen', 'cuffs', nobody or not cuffed and (p.inVehicle and 'Die Person sitzt im Auto' or p.down and 'Die Person ist bewusstlos'))
    add(list, 'escort', p and p.escorted and 'Loslassen' or 'Abführen', 'walk', free or p.inVehicle and 'Die Person sitzt im Auto' or p.down and 'Die Person ist bewusstlos')
    add(list, 'seat', p and p.inVehicle and 'Aus dem Auto holen' or 'Ins Auto setzen', 'seat', free or not p.inVehicle and not vehicle and 'Kein Fahrzeug in der Nähe')
    add(list, 'search', 'Durchsuchen', 'search', free)
    if p and p.license then
        local papers = {}
        add(papers, 'identify', 'Personalien', 'card', free)
        add(papers, 'license', 'Waffenschein ausstellen', 'shield', nobody)
        add(list, 'papers', 'Papiere', 'card', nil, papers)
    else
        add(list, 'identify', 'Personalien', 'card', free)
    end
    if p and p.jailed then add(list, 'free', 'Aus der Haft entlassen', 'key') else add(list, 'penalty', 'Einsperren', 'jail', free) end

    local car, fees = {}, {}
    for index, fee in ipairs(Config.ImpoundFees) do add(fees, 'fee:' .. index, ('Halter zahlt %d $'):format(fee), 'cash') end
    add(car, 'check', 'Halter abfragen', 'search')
    add(car, 'unlock', 'Aufschließen', 'key')
    add(car, 'impound', 'Abschleppen', 'tow', nil, fees)
    add(list, 'car', 'Fahrzeug prüfen', 'car', not vehicle and 'Kein Fahrzeug in der Nähe', car)
    add(list, 'mdt', 'Polizeicomputer', 'computer')
    return list
end

local function choose(id, context)
    local fee = Config.ImpoundFees[tonumber(id:match('^fee:(%d+)$'))]
    if fee then return done('vehicle:impound', 'Das Fahrzeug wurde abgeschleppt.', context.vehicle, { fee = fee }) end
    if ACTIONS[id] then ACTIONS[id](context.person, context.vehicle) end
end

local function register()
    exports.rp_wheel:Register('job', { label = 'Job', icon = 'badge', order = 40, entries = entries, select = choose })
    exports.rp_wheel:SetBlocked(Police.isCuffed())
end
AddEventHandler('rp_wheel:client:ready', register)
CreateThread(function()
    Wait(1000)
    if GetResourceState('rp_wheel') == 'started' then register() end
end)
