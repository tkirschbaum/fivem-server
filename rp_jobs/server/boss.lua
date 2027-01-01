-- Chefbüro für Berufe mit office: einstellen, befördern, entlassen, Firmenkasse. Der Server prüft Ort und Rechte bei jedem Klick.
Boss = {}
local REACH = 6.0
local offers = {} -- [charakterId] = { job, by, expires }

local function office(member, right)
    local def = member.job and Jobs.defs[member.job]
    if not def or not def.office or not (Jobs.isBoss(member) or Jobs.mayPayOut(member)) then return nil, 'no_right' end
    if right and not Jobs.hasRight(member, right) and not (right == 'funds' and Jobs.mayPayOut(member)) then return nil, 'no_right' end
    local coords = Shift.onFoot(member.src)
    if not coords or Shift.distance(coords, def.office) > REACH then return nil, 'too_far' end
    return def
end

-- Alle Mitarbeiter eines Berufs, auch wer gerade nicht spielt
function Boss.employees(job)
    if not Jobs.defs[job] then return false, 'unknown_job' end
    local ok, rows = DB.run('query', [[SELECT m.character_id AS id, c.firstname, c.lastname, m.grade FROM job_members m
        JOIN characters c ON c.id = m.character_id AND c.deleted_at IS NULL WHERE m.job = ? ORDER BY m.grade DESC, c.lastname, c.firstname]], { job })
    if not ok then return false, rows end
    local list = {}
    for index, row in ipairs(rows or {}) do
        local member = Jobs.members[row.id]
        local grade = member and Jobs.gradeOf(member) or row.grade
        list[index] = { characterId = row.id, name = row.firstname .. ' ' .. row.lastname, grade = grade, source = member and member.src or false, duty = member ~= nil and member.duty == true }
    end
    return list
end

local function nameOf(src)
    local character = Core.GetCharacter(src)
    return character and character.name or 'Unbekannt'
end

-- Wer gerade im Büro steht und noch nicht hier arbeitet
local function visitors(member)
    local list = {}
    for id, other in pairs(Jobs.members) do
        if id ~= member.id and other.job ~= member.job and GetPlayerRoutingBucket(other.src) == GetPlayerRoutingBucket(member.src) then
            local coords = Shift.onFoot(other.src)
            if coords and Shift.distance(coords, Jobs.defs[member.job].office) <= REACH then list[#list + 1] = { id = id, name = nameOf(other.src) } end
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

Work.on('boss', function(member)
    local def, err = office(member)
    if not def then return false, err end
    local employees, failed = Boss.employees(def.name)
    if not employees then return false, failed end
    local grades = {}
    for index, grade in ipairs(def.grades) do grades[index] = { label = grade.label, wage = grade.wage } end
    local payOut = Jobs.mayPayOut(member)
    local funds = def.account and (payOut or Jobs.hasRight(member, 'funds'))
    return {
        label = def.label, grades = grades, own = member.id, ownGrade = Jobs.gradeOf(member), hire = Jobs.hasRight(member, 'hire'), funds = funds or false,
        employees = employees, visitors = visitors(member), balance = funds and Company.balance(def.name) or 0, log = funds and Company.log(def.name, 12) or {},
        payouts = def.payouts or false, payOut = payOut,
    }
end)

-- Nur wer unter einem steht. Befördern geht höchstens bis knapp unter den eigenen Rang, der höchste darf auch seinen vergeben.
local function employee(member, id)
    local def, err = office(member, 'hire')
    if not def then return nil, err end
    id = math.tointeger(tonumber(id))
    local row = id and DB.member(id)
    if not row or row.job ~= def.name then return nil, 'not_employed' end
    if id == member.id or math.min(row.grade, #def.grades) >= Jobs.gradeOf(member) then return nil, 'rank_too_high' end
    return def, id
end

Work.on('boss:grade', function(member, data)
    if type(data) ~= 'table' then return false, 'invalid_data' end
    local def, id = employee(member, data.id)
    if not def then return false, id end
    local own, grade = Jobs.gradeOf(member), math.tointeger(tonumber(data.grade))
    if not grade or not def.grades[grade] then return false, 'invalid_grade' end
    if grade >= own and not (grade == own and own == #def.grades) then return false, 'rank_too_high' end
    local ok, err = Jobs.set(id, def.name, grade)
    if not ok then return false, err end
    local target = Jobs.members[id]
    if target then Jobs.notice(target.src, ('Dein neuer Rang: %s.'):format(def.grades[grade].label)) end
    return true
end)

Work.on('boss:fire', function(member, id)
    local def, target = employee(member, id)
    if not def then return false, target end
    local ok, err = Jobs.set(target, nil, 1)
    if not ok then return false, err end
    if Jobs.members[target] then Jobs.notice(Jobs.members[target].src, ('Du arbeitest nicht mehr hier: %s.'):format(def.label), true) end
    return true
end)

-- Einstellen ist ein Angebot, die andere Person muss zustimmen.
Work.on('boss:hire', function(member, id)
    local def, err = office(member, 'hire')
    if not def then return false, err end
    id = math.tointeger(tonumber(id))
    local target
    for _, entry in ipairs(visitors(member)) do if entry.id == id then target = Jobs.members[id] end end
    if not target then return false, 'visitor_gone' end
    if Shift.of(id) then return false, 'target_on_shift' end
    offers[id] = { job = def.name, by = member.id, expires = GetGameTimer() + 60000 }
    TriggerClientEvent('rp_jobs:client:offer', target.src, { label = def.label, grade = def.grades[1].label, wage = def.grades[1].wage, by = nameOf(member.src), current = Jobs.public(target).name and Jobs.public(target).label or nil })
    return true
end)

Work.on('answer', function(member, accepted)
    local offer = offers[member.id]
    offers[member.id] = nil
    if not offer or GetGameTimer() > offer.expires or not Jobs.defs[offer.job] then return false, 'offer_expired' end
    local boss = Jobs.members[offer.by]
    if accepted ~= true then
        if boss then Jobs.notice(boss.src, nameOf(member.src) .. ' hat abgelehnt.', true) end
        return true
    end
    if Shift.of(member.id) then return false, 'on_shift' end
    local ok, err = Jobs.set(member.id, offer.job, 1)
    if ok and boss then Jobs.notice(boss.src, nameOf(member.src) .. ' arbeitet jetzt hier.') end
    return ok, err
end)

local function booking(fn)
    return function(member, data)
        local def, err = office(member, 'funds')
        if not def then return false, err end
        if type(data) ~= 'table' then return false, 'invalid_data' end
        local amount = math.tointeger(tonumber(data.amount))
        if not amount or amount <= 0 then return false, 'invalid_amount' end
        return fn(member.src, data.account, amount, data.purpose, data.note)
    end
end
Work.on('boss:deposit', booking(Company.deposit))
Work.on('boss:withdraw', booking(Company.withdraw))
