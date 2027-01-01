-- Start, Fenster am Depot und im Jobcenter
for name, settings in pairs(Config.Jobs) do
    Jobs.register(name, { label = settings.label, description = settings.description, kind = 'free', grades = Config.Ranks, service = settings.service, resource = GetCurrentResourceName() })
end

CreateThread(function()
    DB.start()
    for _, src in ipairs(Core.GetActiveSources()) do
        local character = Core.GetCharacter(src)
        if character then Jobs.load(src, character.id) end
    end
    print('^5[rp_jobs]^7 ^2Bereit.^7')
end)

AddEventHandler('rp_core:server:characterLoaded', function(src, character) Jobs.load(src, character.id) end)
AddEventHandler('rp_core:server:characterUnloaded', function(src) Jobs.unload(src) end)

local function centerNear(src)
    local coords = Shift.onFoot(src)
    return coords and Shift.distance(coords, Config.JobCenter.pos) <= 6.0
end

local function rankView(member, name)
    local def, index = Jobs.defs[name], Jobs.gradeOf(member, name)
    local grade, following = def.grades[index], def.grades[index + 1]
    local hours = (member.experience[name] or 0) / 3600
    return {
        rank = index, ranks = #def.grades, rankLabel = grade.label, wage = grade.wage, best = def.grades[#def.grades].wage,
        nextLabel = following and following.label or nil, nextWage = following and following.wage or nil,
        progress = following and math.floor((hours - grade.hours) / (following.hours - grade.hours) * 100) or 100,
        minutesLeft = following and math.max(1, math.ceil((following.hours - hours) * 60)) or nil,
    }
end

Work.on('center', function(member)
    if not centerNear(member.src) then return false, 'too_far' end
    local list = {}
    for name, def in pairs(Jobs.defs) do
        if def.kind == 'free' then
            local entry = rankView(member, name)
            entry.name, entry.label, entry.description = name, def.label, def.description
            local settings = Config.Jobs[name]
            if settings then entry.group, entry.depot, entry.depotLabel = settings.group, settings.depot.pos, settings.depot.label end
            list[#list + 1] = entry
        end
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return { jobs = list, current = Jobs.public(member) }
end)

Work.on('take', function(member, name)
    if not centerNear(member.src) then return false, 'too_far' end
    local def = Jobs.defs[name]
    if not def or def.kind ~= 'free' then return false, 'unknown_job' end
    if Shift.of(member.id) then return false, 'on_shift' end
    if member.job == name then return true end
    return Jobs.set(member.id, name, 1)
end)

Work.on('quit', function(member)
    if not centerNear(member.src) then return false, 'too_far' end
    if Shift.of(member.id) then return false, 'on_shift' end
    return Jobs.set(member.id, nil, 1)
end)

local function groups(member)
    local list = {}
    for _, shift in pairs(Shift.all) do
        if shift.job == member.job and shift.open and Shift.count(shift) < Config.MaxGroup then
            list[#list + 1] = { id = shift.id, name = shift.members[shift.leader].name, count = Shift.count(shift), max = Config.MaxGroup }
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

-- Schichtfenster: am Depot vollständig, unterwegs nur mit laufender Schicht
Work.on('menu', function(member)
    local settings = Config.Jobs[member.job]
    if not settings then return false, 'no_job' end
    local shift = Shift.of(member.id)
    local atDepot = Shift.atDepot(member.job, Shift.position(member.src), shift and 60 or 6)
    if not shift and not atDepot then return false, 'no_shift' end
    if shift and shift.starting then return false, 'busy' end
    local data = rankView(member, member.job)
    data.name, data.label, data.atDepot, data.group, data.deposit, data.depotLabel = member.job, settings.label, atDepot, settings.group, Config.Deposit, settings.depot.label
    if shift then data.shift = Shift.view(shift, shift.members[member.id]) else data.groups, data.vehicles = groups(member), settings.vehicles end
    if shift and Shift.work[member.job].menu then for key, value in pairs(Shift.work[member.job].menu(shift, member) or {}) do data[key] = value end end
    return data
end)

Work.on('begin', function(member, account, suggestions) return Shift.begin(member, account, suggestions) end)
Work.on('join', function(member, id) return Shift.join(member, id) end)

local function inShift(name, fn)
    Work.on(name, function(member, ...)
        local shift = Shift.of(member.id)
        if not shift or shift.starting then return false, 'no_shift' end
        return fn(shift, member, ...)
    end)
end

inShift('tour', Shift.nextTour)
inShift('close', function(shift, member, abort) return Shift.close(shift, member, abort == true) end)
inShift('skip', Shift.skip)
inShift('leave', function(shift, member)
    if Shift.count(shift) <= 1 then return false, 'not_leader' end
    Shift.leave(member, 'left')
    return true
end)
inShift('open', function(shift, member, open)
    if shift.leader ~= member.id then return false, 'not_leader' end
    if not Config.Jobs[shift.job].group then return false, 'invalid_data' end
    shift.open = open == true
    Shift.sync(shift)
    return true
end)
inShift('kick', function(shift, member, id)
    if shift.leader ~= member.id then return false, 'not_leader' end
    local worker = shift.members[math.tointeger(tonumber(id)) or 0]
    if not worker or worker.member.id == member.id then return false, 'invalid_data' end
    Jobs.notice(worker.member.src, 'Du arbeitest nicht mehr in dieser Gruppe.')
    Shift.leave(worker.member, 'kicked')
    return true
end)

-- Der Client ist (wieder) da und fragt nach dem Stand.
RegisterNetEvent('rp_jobs:server:hello', function()
    local member = Jobs.of(source)
    if not member then return end
    Jobs.sync(member)
    local shift = Shift.of(member.id)
    if shift and not shift.starting then TriggerClientEvent('rp_jobs:client:shift', member.src, Shift.view(shift, shift.members[member.id])) end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    -- Lohn und Kaution stehen in der Datenbank und kommen beim nächsten Start. Die Fahrzeuge räumt rp_vehicles weg.
    for _, shift in pairs(Shift.all) do pcall(Shift.work[shift.job].stop, shift) end
end)
