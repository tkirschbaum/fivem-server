-- Die Kategorie "Job" der freien Berufe im Rad (rp_wheel). Der Server prüft jede Aktion selbst.
local function entry(id, label, icon, off, entries) return { id = id, label = label, icon = icon, off = off or nil, entries = entries } end
local function sure(id, label, icon, yes, off) return entry('ask:' .. id, label, icon, off, { entry(id, yes, 'check'), entry('no:' .. id, 'Nein, weiterarbeiten', 'close') }) end

-- Was hier gerade mit E geht, zum Beispiel "Nächster Fahrgast"
local function nearby()
    local ped = PlayerPedId()
    return Activity[State.shift.job].context(ped, GetEntityCoords(ped), GetVehiclePedIsIn(ped, false))
end

local function atDepot(settings, reach)
    return #(GetEntityCoords(PlayerPedId()) - vector3(settings.depot.pos.x, settings.depot.pos.y, settings.depot.pos.z)) <= reach
end

local function group(shift)
    local list = {}
    if shift.leader then list[1] = shift.open and entry('lock', 'Niemanden mehr aufnehmen', 'lock') or entry('open', 'Kollegen dürfen mitarbeiten', 'check') end
    for _, person in ipairs(shift.members) do
        if shift.leader and not person.leader then list[#list + 1] = entry('kick:' .. person.id, person.name .. ' entfernen', 'close') end
    end
    if not shift.leader then list[1] = sure('leave', 'Gruppe verlassen', 'walk', 'Ja, verlassen') end
    return list
end

local function entries()
    local settings = State.job.name and Config.Jobs[State.job.name]
    if not settings then return false, not State.job.name and 'Du hast keinen Beruf. Den gibt es im Jobcenter.' or nil end
    local shift = State.shift
    if not shift then
        return { entry('begin', 'Schicht beginnen', 'badge', not atDepot(settings, 2.5) and 'Das geht am Depot') , entry('depot', 'Weg zum Depot', 'pin') }
    end
    local list, work, action, home = {}, shift.work, nearby(), atDepot(settings, 55.0)
    local returning = work.phase == 'return'
    if action then list[1] = entry('now', action.text, 'hand') end
    if shift.job == 'truck' then
        if work.phase == 'couple' then list[#list + 1] = entry('truck:relocate', 'Auflieger umsetzen', 'tow') end
        if work.phase ~= 'free' then list[#list + 1] = sure('truck:drop', 'Fracht zurückgeben', 'close', 'Ja, ohne Lohn') end
    elseif returning then
        list[#list + 1] = entry('tour', 'Neue Tour', 'next', not home and 'Fahr zuerst zurück zum Depot')
    elseif shift.leader and work.total then
        list[#list + 1] = sure('skip', 'Halt überspringen', 'next', 'Ja, ohne Lohn')
    end
    if settings.group then list[#list + 1] = entry('group', 'Gruppe', 'user', nil, group(shift)) end
    list[#list + 1] = entry('overview', shift.job == 'truck' and work.phase == 'free' and 'Frachtbörse' or 'Übersicht', 'card')
    if not home then list[#list + 1] = entry('depot', 'Weg zum Depot', 'pin') end
    if shift.leader then
        list[#list + 1] = home and entry('close', 'Schicht beenden', 'engine') or sure('abort', 'Schicht abbrechen', 'engine', ('Ja, %d $ Kaution sind weg'):format(Config.Deposit))
    end
    return list
end

local DONE = { skip = 'Halt übersprungen.', open = 'Kollegen können jetzt am Depot einsteigen.', lock = 'Es kommt niemand mehr dazu.', ['truck:relocate'] = 'Der Auflieger steht jetzt an einem anderen Platz.', ['truck:drop'] = 'Fracht zurückgegeben.' }
local SEND = { skip = { 'skip' }, leave = { 'leave' }, tour = { 'tour' }, open = { 'open', true }, lock = { 'open', false }, close = { 'close', false }, abort = { 'close', true }, ['truck:relocate'] = { 'truck:relocate' }, ['truck:drop'] = { 'truck:drop' } }

local function choose(id)
    if id == 'overview' or id == 'begin' then return OpenShift() end
    if id == 'depot' then
        local settings = State.job.name and Config.Jobs[State.job.name]
        if not settings then return end
        SetNewWaypoint(settings.depot.pos.x + 0.0, settings.depot.pos.y + 0.0)
        return Notice('Das Depot ist auf deiner Karte markiert.', false)
    end
    if not State.shift then return end
    if id == 'now' then return Perform(nearby()) end
    local person, send = tonumber(id:match('^kick:(%d+)$')), SEND[id]
    if person then send = { 'kick', person } end
    if not send then return end
    local ok, err = Core.Await('rp_jobs:' .. send[1], send[2])
    if not ok then return Notice(err) end
    if DONE[id] then Notice(DONE[id], false) end
end

local function register()
    exports.rp_wheel:Register('work', { label = 'Job', icon = 'badge', order = 40, entries = entries, select = choose })
end
AddEventHandler('rp_wheel:client:ready', register)
CreateThread(function()
    Wait(1000)
    if GetResourceState('rp_wheel') == 'started' then register() end
end)
