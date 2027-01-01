-- Berufe, Ränge, Dienst und Lohn. Alle Skripte fragen hier nach, siehe README.md.
--
-- def    = { name, label, description, kind = 'free' | 'hired', grades = { { label, wage, hours, rights } }, account, payouts, salary, service, office = { x, y, z }, resource }
-- payouts = { 'Geiselnahme', ... }: Aus der Kasse gibt es Geld nur dafür, bar und mit Begründung. Auszahlen darf der ranghöchste Mitarbeiter im Dienst.
-- member = { id, src, job, grade, experience = { [job] = Sekunden }, duty }
Jobs = { defs = {}, members = {} } -- members: [charakterId], nur wer gerade spielt

local bySource = {} -- [src] = member

-- Anfragen vom Client: fn(member, ...). Je Spieler läuft immer nur eine.
Work = {}
local working = {}
function Work.on(name, fn)
    Core.RegisterCallback('rp_jobs:' .. name, function(src, ...)
        local member = Jobs.of(src)
        if not member then return false, 'not_loaded' end
        if working[src] then return false, 'busy' end
        working[src] = true
        local result = table.pack(pcall(fn, member, ...))
        working[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end
AddEventHandler('playerDropped', function() working[source] = nil end)

-- Berufe ---------------------------------------------------------------------------

function Jobs.register(name, def)
    if type(name) ~= 'string' or not name:match('^[a-z0-9_]+$') or #name > 30 or type(def) ~= 'table' or type(def.label) ~= 'string' then return false, 'invalid_data' end
    local existing = Jobs.defs[name]
    if existing and existing.resource ~= def.resource then return false, 'job_taken' end
    local grades = {}
    for index, grade in ipairs(type(def.grades) == 'table' and def.grades or {}) do
        local rights = {}
        for _, right in ipairs(grade.rights or {}) do rights[right] = true end
        grades[index] = { label = tostring(grade.label or index), wage = math.max(0, math.floor(tonumber(grade.wage) or 0)), hours = tonumber(grade.hours) or 0, rights = rights }
    end
    if #grades == 0 then return false, 'invalid_data' end
    local office = type(def.office) == 'table' and tonumber(def.office.x) and tonumber(def.office.y) and tonumber(def.office.z) and { x = def.office.x + 0.0, y = def.office.y + 0.0, z = def.office.z + 0.0 } or nil
    Jobs.defs[name] = {
        name = name, label = def.label, description = def.description or '', kind = def.kind == 'free' and 'free' or 'hired', grades = grades,
        account = def.account == true, payouts = type(def.payouts) == 'table' and #def.payouts > 0 and def.payouts or nil, salary = def.salary == true and (def.salaryFrom == 'account' and 'account' or 'state') or nil,
        service = def.service, office = office, resource = def.resource,
    }
    Jobs.announce(name)
    for _, member in pairs(Jobs.members) do if member.job == name then Jobs.sync(member) end end
    return true
end

function Jobs.get(name) return Jobs.defs[name] end

function Jobs.gradeOf(member, name)
    local def = Jobs.defs[name or member.job]
    if not def then return 1 end
    if def.kind == 'hired' then return math.max(1, math.min(#def.grades, member.grade)) end
    local hours, grade = (member.experience[def.name] or 0) / 3600, 1
    for index, entry in ipairs(def.grades) do if hours >= entry.hours then grade = index end end
    return grade
end

-- Was andere Skripte und der Client sehen
function Jobs.public(member)
    local def = member.job and Jobs.defs[member.job]
    if not def then return { name = false, label = 'Arbeitslos', kind = 'none', grade = 0, gradeLabel = '', duty = false } end
    local index = Jobs.gradeOf(member)
    local grade = def.grades[index]
    return { name = def.name, label = def.label, kind = def.kind, grade = index, gradeLabel = grade.label, wage = grade.wage, duty = member.duty == true, office = (Jobs.isBoss(member) or Jobs.mayPayOut(member)) and def.office or nil }
end

function Jobs.sync(member)
    if member.src then TriggerClientEvent('rp_jobs:client:job', member.src, Jobs.public(member)) end
end

function Jobs.of(src) return bySource[tonumber(src) or 0] end

-- Anmelden und abmelden -----------------------------------------------------------------

local loading = {}
function Jobs.load(src, characterId)
    if loading[src] == characterId or Jobs.members[characterId] then return end
    loading[src] = characterId
    local row, experience
    while loading[src] == characterId do
        row = DB.ready and DB.member(characterId)
        experience = row and DB.experience(characterId)
        if row and experience then break end
        Wait(DB.ready and 5000 or 200)
    end
    if loading[src] ~= characterId then return end
    loading[src] = nil
    local member = { id = characterId, src = src, job = row.job, grade = tonumber(row.grade) or 1, experience = experience, duty = false }
    Jobs.members[characterId], bySource[src] = member, member
    Jobs.sync(member)
    TriggerEvent('rp_jobs:server:loaded', src, characterId)
    Pay.settle(characterId) -- übrig vom letzten Mal, z. B. nach einem Absturz
end

function Jobs.unload(src)
    loading[src] = nil
    local member = bySource[src]
    if not member then return end
    if member.duty then Jobs.setDuty(member, false) end
    Shift.leave(member, 'left')
    Jobs.members[member.id], bySource[src] = nil, nil
end

-- Beruf wechseln. Wartet auf die Datenbank, klappt auch, wenn der Charakter nicht im Spiel ist. job = nil: kein Beruf
function Jobs.set(characterId, job, grade)
    characterId = math.tointeger(tonumber(characterId))
    if not characterId then return false, 'invalid_data' end
    local def = job and Jobs.defs[job]
    if job and not def then return false, 'unknown_job' end
    grade = math.tointeger(tonumber(grade or 1))
    if not grade or grade < 1 or def and grade > #def.grades then return false, 'invalid_grade' end
    return DB.serial('job' .. characterId, function()
        local okFound, found = DB.run('scalar', 'SELECT id FROM characters WHERE id = ? AND deleted_at IS NULL', { characterId })
        if not okFound then return false, 'database_error' end
        if not found then return false, 'character_not_found' end
        local ok, err = DB.setJob(characterId, job, grade)
        if not ok then return false, err end
        local member = Jobs.members[characterId]
        if member then
            if member.job ~= job then
                if member.duty then Jobs.setDuty(member, false) end
                Shift.leave(member, 'job_changed')
            end
            member.job, member.grade = job, grade
            Jobs.sync(member)
            Jobs.syncDuty(job)
        end
        TriggerEvent('rp_jobs:server:jobChanged', member and member.src or false, characterId, job or false, grade)
        return true
    end)
end

-- Setzt bei freien Jobs die Arbeitszeit auf den Anfang eines Rangs. Nur für Admins und nur, wer gerade spielt.
function Jobs.setExperience(member, job, grade)
    local def = Jobs.defs[job]
    local entry = def and def.grades[grade]
    if not entry then return false, 'invalid_grade' end
    local seconds = math.ceil(entry.hours * 3600)
    return DB.serial('pay' .. member.id, function()
        local ok = DB.run('query', 'INSERT INTO job_experience (character_id, job, seconds) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE seconds = VALUES(seconds)', { member.id, job, seconds })
        if not ok then return false, 'database_error' end
        member.experience[job] = seconds
        Jobs.sync(member)
        return true
    end)
end

-- Dienst -------------------------------------------------------------------------------

function Jobs.onDuty(name)
    local list = {}
    for _, member in pairs(Jobs.members) do if member.duty and member.job == name then list[#list + 1] = member.src end end
    table.sort(list)
    return list
end

local function phoneReady() return GetResourceState('rp_phone') == 'started' end

local function setAgents(def)
    if def and def.service and phoneReady() then exports.rp_phone:SetServiceAgents(def.service.number, Jobs.onDuty(def.name)) end
end

-- Meldet die Rufnummer des Berufs im Telefon an
function Jobs.announce(name)
    local def = Jobs.defs[name]
    if not def or not def.service or not phoneReady() then return end
    local ok, err = exports.rp_phone:RegisterService(def.service.number, { label = def.service.label or def.label, messages = def.service.messages, calls = def.service.calls })
    if not ok then return print(('^1[rp_jobs] Rufnummer %s für %s nicht angemeldet: %s^7'):format(def.service.number, name, tostring(err))) end
    setAgents(def)
end

function Jobs.setDuty(member, on)
    on = on == true
    local def = member.job and Jobs.defs[member.job]
    if not def then return false, 'no_job' end
    if member.duty == on then return true end
    member.duty, member.minutes, member.still = on, 0, 0
    setAgents(def)
    Jobs.sync(member)
    Jobs.syncDuty(def.name)
    TriggerEvent('rp_jobs:server:dutyChanged', member.src, def.name, on)
    return true
end

function Jobs.hasRight(member, right)
    local def = member and member.job and Jobs.defs[member.job]
    return def ~= nil and def.grades[Jobs.gradeOf(member)].rights[right] == true
end

-- Kasse mit payouts: Wer im Dienst den höchsten Rang hat. Geht der Chief, ist es der Nächste.
function Jobs.mayPayOut(member)
    local def = member and member.job and Jobs.defs[member.job]
    if not def or not def.account then return false end
    if not def.payouts then return Jobs.hasRight(member, 'funds') end
    if not member.duty then return false end
    local own = Jobs.gradeOf(member)
    for _, other in pairs(Jobs.members) do
        if other.job == def.name and other.duty and Jobs.gradeOf(other) > own then return false end
    end
    return true
end

-- Damit das Chefbüro bei dem auftaucht, der jetzt vertritt
function Jobs.syncDuty(job)
    if not Jobs.defs[job] or not Jobs.defs[job].payouts then return end
    for _, member in pairs(Jobs.members) do if member.job == job and member.duty then Jobs.sync(member) end end
end

-- Wer darf ins Chefbüro?
function Jobs.isBoss(member) return Jobs.hasRight(member, 'hire') or Jobs.hasRight(member, 'funds') end

AddEventHandler('onResourceStart', function(resource)
    if resource ~= 'rp_phone' then return end
    CreateThread(function()
        Wait(1000)
        for name in pairs(Jobs.defs) do Jobs.announce(name) end
    end)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then return end
    for name, def in pairs(Jobs.defs) do
        if def.resource == resource then
            for _, member in pairs(Jobs.members) do if member.job == name and member.duty then Jobs.setDuty(member, false) end end
            Jobs.defs[name] = nil
        end
    end
end)

-- Lohn ---------------------------------------------------------------------------------
Pay = {}

local function notice(src, text, isError) TriggerClientEvent('rp_inventory:client:notice', src, { text = text, error = isError == true }) end
Jobs.notice = notice

-- Schreibt Arbeitszeit und Lohn gut. Ausgezahlt wird mit Pay.settle. factor: z. B. Gruppenbonus
function Pay.credit(member, job, seconds, factor)
    seconds = math.floor(seconds + 0.5)
    if seconds <= 0 or not Jobs.defs[job] then return 0 end
    local before = Jobs.gradeOf(member, job)
    local grade = Jobs.defs[job].grades[before]
    local amount = math.floor(grade.wage * seconds / 3600 * (factor or 1) + 0.5)
    member.experience[job] = (member.experience[job] or 0) + seconds
    local after = Jobs.gradeOf(member, job)
    local id = member.id
    CreateThread(function()
        DB.serial('pay' .. id, function()
            DB.run('query', 'INSERT INTO job_members (character_id, pending) VALUES (?, ?) ON DUPLICATE KEY UPDATE pending = pending + VALUES(pending)', { id, amount })
            DB.run('query', 'INSERT INTO job_experience (character_id, job, seconds) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE seconds = seconds + VALUES(seconds)', { id, job, seconds })
        end)
    end)
    if after ~= before then
        Jobs.sync(member)
        notice(member.src, ('Neuer Rang: %s. Du verdienst jetzt %d $ pro Stunde.'):format(Jobs.defs[job].grades[after].label, Jobs.defs[job].grades[after].wage))
    end
    return amount
end

-- Bucht erst aus der Tabelle aus und dann aufs Konto. Stürzt der Server genau dazwischen ab, fehlt das Geld,
-- es wird aber nie doppelt ausgezahlt.
local function payOut(characterId, column, account, reason)
    local ok, amount = DB.run('scalar', ('SELECT %s FROM job_members WHERE character_id = ?'):format(column), { characterId })
    amount = ok and math.tointeger(tonumber(amount)) or 0
    if amount <= 0 then return 0 end
    local okTaken, taken = DB.run('update', ('UPDATE job_members SET %s = %s - ? WHERE character_id = ? AND %s >= ?'):format(column, column, column), { amount, characterId, amount })
    if not okTaken or taken ~= 1 then return 0 end
    local paid, err = Core.AddMoneyTo(characterId, account, amount, reason)
    if paid then return amount end
    print(('^1[rp_jobs] Auszahlung an Charakter %d fehlgeschlagen: %s^7'):format(characterId, tostring(err)))
    DB.run('update', ('UPDATE job_members SET %s = %s + ? WHERE character_id = ?'):format(column, column), { amount, characterId })
    return 0
end

-- Zahlt offenen Lohn aus. Wartet auf die Datenbank.
function Pay.wages(characterId, reason)
    return DB.serial('pay' .. characterId, function() return payOut(characterId, 'pending', 'bank', reason or 'Lohn') end)
end

function Pay.takeDeposit(src, characterId, account)
    if account ~= 'cash' and account ~= 'bank' then return false, 'invalid_account' end
    local ok, err = Core.RemoveMoney(src, account, Config.Deposit, 'Kaution Arbeitsfahrzeug')
    if not ok then return false, err end
    local saved = DB.serial('pay' .. characterId, function()
        return DB.run('query', 'INSERT INTO job_members (character_id, deposit, deposit_account) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE deposit = VALUES(deposit), deposit_account = VALUES(deposit_account)', { characterId, Config.Deposit, account })
    end)
    if saved then return true end
    Core.AddMoneyTo(characterId, account, Config.Deposit, 'Erstattung: Kaution Arbeitsfahrzeug')
    return false, 'database_error'
end

function Pay.returnDeposit(characterId)
    return DB.serial('pay' .. characterId, function()
        local ok, account = DB.run('scalar', 'SELECT deposit_account FROM job_members WHERE character_id = ?', { characterId })
        if not ok or not account then return 0 end
        return payOut(characterId, 'deposit', account, 'Kaution zurück')
    end)
end

function Pay.loseDeposit(characterId)
    return DB.serial('pay' .. characterId, function() return DB.run('update', 'UPDATE job_members SET deposit = 0 WHERE character_id = ?', { characterId }) end)
end

-- Alles, was dem Charakter noch zusteht. Nur ohne laufende Schicht aufrufen.
function Pay.settle(characterId)
    if Shift.of(characterId) then return end
    local wages, deposit = Pay.wages(characterId, 'Lohn, Nachzahlung'), Pay.returnDeposit(characterId)
    local member = Jobs.members[characterId]
    if member and wages + deposit > 0 then notice(member.src, ('%d $ aus deiner letzten Schicht wurden ausgezahlt.'):format(wages + deposit)) end
end

-- Gehalt für Berufe mit salary. Es zählt nur Zeit im Dienst, in der sich die Figur bewegt.
local function salary(member)
    local def = member.duty and Jobs.defs[member.job]
    if not def or not def.salary then return end
    local ped = GetPlayerPed(member.src)
    if not ped or ped == 0 then return end
    local c, last = GetEntityCoords(ped), member.lastSpot
    member.lastSpot = { x = c.x, y = c.y }
    local moved = not last or math.abs(c.x - last.x) + math.abs(c.y - last.y) > 5
    member.still = moved and 0 or (member.still or 0) + 1
    if member.still >= Config.AfkMinutes then return end
    member.minutes = (member.minutes or 0) + 1
    if member.minutes < Config.SalaryMinutes then return end
    member.minutes = 0
    local amount = math.floor(def.grades[Jobs.gradeOf(member)].wage * Config.SalaryMinutes / 60 + 0.5)
    if amount <= 0 then return end
    if def.salary == 'account' then
        local ok = Company.change(def.name, -amount, 'Gehalt', member.id)
        if not ok then return notice(member.src, 'Dein Gehalt fehlt: Die Firmenkasse ist leer.', true) end
    end
    if Core.AddMoneyTo(member.id, 'bank', amount, 'Gehalt: ' .. def.label) then
        notice(member.src, ('Gehalt: %d $ sind auf deinem Konto.'):format(amount))
    elseif def.salary == 'account' then
        Company.change(def.name, amount, 'Gehalt zurück', member.id)
    end
end

CreateThread(function()
    while true do
        Wait(60000)
        for _, member in pairs(Jobs.members) do
            CreateThread(function()
                local ok, err = pcall(salary, member)
                if not ok then print('^1[rp_jobs] Gehalt: ' .. tostring(err) .. '^7') end
            end)
        end
    end
end)
