-- Die Kategorie "Job" von Polizei und Rettungsdienst im Rad (rp_wheel). Der Server prüft jede Aktion selbst.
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
    panic = function() Station.panic() end,
}

local function add(target, id, label, icon, off, children) target[#target + 1] = { id = id, label = label, icon = icon, off = off or nil, entries = children } end

local function policeEntries(context)
    local p, vehicle, list = about(context.person), context.vehicle, {}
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
    add(list, 'panic', Station.inPanic() and 'Panikruf beenden' or 'Panikknopf', 'shield')
    local cell = not context.seated and Cells.near(GetEntityCoords(PlayerPedId()))
    if cell then table.insert(list, 1, { id = 'cell:' .. cell, label = Cells.label(cell), icon = Cells.isLocked(cell) and 'key' or 'lock' }) end
    return list
end

-- Rettungsdienst -------------------------------------------------------------------------------------------

local SHOWN = 6 -- so viele Notrufe passen lesbar ins Rad
local calls, callsAt, callsAsked = nil, -5000, false
local function recentCalls()
    if not callsAsked and GetGameTimer() - callsAt > 2000 then
        callsAsked = true
        CreateThread(function()
            calls = Core.Await('rp_emergency:calls') or calls
            callsAsked, callsAt = false, GetGameTimer()
        end)
    end
    return calls
end

local function medicEntries(context)
    local p, known, list, open = about(context.person), recentCalls(), {}, {}
    local nobody = context.seated and 'Steig dafür aus' or not context.person and 'Niemand steht neben dir' or not p and 'Einen Moment …' or nil
    if GetResourceState('rp_injuries') == 'started' then add(list, 'examine', 'Untersuchen', 'search', context.seated and 'Steig dafür aus' or not context.person and 'Niemand steht neben dir') end
    add(list, 'revive', 'Wiederbeleben', 'heart', nobody or not p.down and 'Die Person ist bei Bewusstsein' or p.bleeding and 'Stopp zuerst die Blutung')
    add(list, 'heal', 'Verletzungen versorgen', 'hand', nobody or p.down and 'Die Person ist bewusstlos' or p.health >= 100 and 'Die Person ist nicht verletzt')
    local sorted = {}
    for _, taken in ipairs({ false, true }) do -- freie Einsätze zuerst
        for _, call in ipairs(known or {}) do if (call.takenBy ~= nil) == taken then sorted[#sorted + 1] = call end end
    end
    for index = 1, math.min(SHOWN, #sorted) do
        local call = sorted[index]
        add(open, 'call:' .. call.id, ('%s, %s%s'):format(Station.street(call), call.minutes < 1 and 'gerade eben' or ('vor %d Min.'):format(call.minutes), call.takenBy and ' (übernommen)' or ''), call.takenBy and 'check' or 'pin')
    end
    add(list, 'calls', 'Notrufe', 'phone', not known and 'Einen Moment …' or #open == 0 and 'Keine Notrufe', open)
    add(list, 'mdt', 'Medic-Computer', 'computer')
    add(list, 'panic', Station.inPanic() and 'Panikruf beenden' or 'Panikknopf', 'shield')
    return list
end

-- Übernehmen und Route setzen. Hat ihn schon jemand, gibt es nur die Route.
local function takeCall(id)
    for _, call in ipairs(calls or {}) do
        if call.id == id then
            if not call.takenBy and run('calls:take', id) == nil then return end
            callsAt = -5000
            SetNewWaypoint(call.x + 0.0, call.y + 0.0)
            return Notice(call.takenBy and 'Der Einsatzort ist auf deiner Karte markiert.' or 'Einsatz übernommen. Der Ort ist auf deiner Karte markiert.', false)
        end
    end
end

ACTIONS.examine = function(id) exports.rp_injuries:Open(id) end
-- Mit rp_injuries erst die Geschicklichkeit, der Server prüft danach alles noch einmal.
local function treat(name, game, title, message, id)
    if GetResourceState('rp_injuries') == 'started' then
        if run(name .. ':start', id) == nil then return end
        local ok, aborted = exports.rp_injuries:Check(game, title)
        if not ok then
            if not aborted then Notice('Das hat nicht geklappt. Versuche es noch einmal.') end
            return
        end
    end
    done(name, message, id)
end
ACTIONS.revive = function(id) treat('revive', 'cpr', 'Herzdruckmassage', 'Die Person ist wieder bei Bewusstsein.', id) end
ACTIONS.heal = function(id) treat('heal', 'bandage', 'Verletzungen versorgen', 'Die Person ist versorgt.', id) end

local VIEWS = { police = policeEntries, medic = medicEntries }
local function entries(context)
    local view = VIEWS[State.job.name]
    if not view then return false end
    if not OnDuty() then return false, 'Du bist nicht im Dienst' end
    return view(context)
end

local function choose(id, context)
    local call = tonumber(id:match('^call:(%d+)$'))
    if call then return takeCall(call) end
    local cell = tonumber(id:match('^cell:(%d+)$'))
    if cell then return Cells.toggle(cell) end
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
