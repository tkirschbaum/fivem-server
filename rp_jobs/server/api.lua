-- Für andere Skripte, siehe README.md. Fehler kommen als false, 'fehlercode'.
local function with(name, fn)
    exports(name, function(src, ...)
        local member = Jobs.of(src)
        if not member then return false, 'not_loaded' end
        return fn(member, ...)
    end)
end

exports('IsReady', function() return DB.ready end)
exports('RegisterJob', function(name, def)
    if type(def) ~= 'table' then return false, 'invalid_data' end
    def.resource = GetInvokingResource() or GetCurrentResourceName()
    return Jobs.register(name, def)
end)
exports('GetJobs', function()
    local list = {}
    for name, def in pairs(Jobs.defs) do
        local grades = {}
        for index, grade in ipairs(def.grades) do grades[index] = { label = grade.label, wage = grade.wage } end
        list[#list + 1] = { name = name, label = def.label, kind = def.kind, grades = grades, account = def.account }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end)

with('GetJob', function(member) return Jobs.public(member) end)
with('HasRight', function(member, right) return Jobs.hasRight(member, right) end)
with('IsOnDuty', function(member, job) return member.duty == true and (job == nil or member.job == job) end)
with('SetDuty', function(member, on)
    if Shift.of(member.id) or Config.Jobs[member.job] then return false, 'on_shift' end -- dort gehört der Dienst zur Schicht
    return Jobs.setDuty(member, on)
end)
exports('GetOnDuty', function(job) return Jobs.onDuty(job) end)
exports('SetJob', function(characterId, job, grade) return Jobs.set(characterId, job or nil, grade) end)

-- Alle Mitarbeiter eines Berufs, auch wer gerade nicht spielt
exports('GetEmployees', Boss.employees)

exports('GetBalance', Company.balance)
exports('AddFunds', function(job, amount, reason, characterId)
    amount = math.tointeger(tonumber(amount))
    if not amount or amount <= 0 then return false, 'invalid_amount' end
    return Company.change(job, amount, reason, characterId)
end)
exports('RemoveFunds', function(job, amount, reason, characterId)
    amount = math.tointeger(tonumber(amount))
    if not amount or amount <= 0 then return false, 'invalid_amount' end
    return Company.change(job, -amount, reason, characterId)
end)
exports('GetFundsLog', Company.log)
exports('DepositFunds', Company.deposit)
exports('WithdrawFunds', Company.withdraw)

-- Admin-Befehl -----------------------------------------------------------------------------------

RegisterCommand('job', function(src, args)
    local function reply(text)
        if src == 0 then return print('[rp_jobs] ' .. text) end
        TriggerClientEvent('chat:addMessage', src, { args = { 'Jobs', text } })
    end
    local member, name = Jobs.of(args[1]), args[2]
    if not member or not name then
        local names = {}
        for _, def in pairs(Jobs.defs) do names[#names + 1] = def.name end
        table.sort(names)
        return reply('/job <SpielerID> <Beruf oder keiner> [Rang]. Berufe: ' .. table.concat(names, ', '))
    end
    local ok, err = Jobs.set(member.id, name ~= 'keiner' and name or nil, args[3])
    local def = ok and args[3] and Jobs.get(name)
    if def and def.kind == 'free' then ok, err = Jobs.setExperience(member, name, math.tointeger(tonumber(args[3]))) end -- dort kommt der Rang aus der Arbeitszeit
    if not ok then return reply('Fehler: ' .. tostring(err)) end
    local job = Jobs.public(member)
    reply(job.name and ('Beruf gesetzt: %s, %s.'):format(job.label, job.gradeLabel) or 'Beruf entfernt.')
end, true)
