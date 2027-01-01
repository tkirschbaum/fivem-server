-- Firmenkasse je Beruf mit account = true. Konten in rp_bank gehören immer einem Charakter, deshalb liegt sie hier.
Company = {}

function Company.has(job) return Jobs.defs[job] ~= nil and Jobs.defs[job].account end

function Company.balance(job)
    if not Company.has(job) then return false, 'no_account' end
    local ok, balance = DB.run('scalar', 'SELECT balance FROM job_accounts WHERE job = ?', { job })
    if not ok then return false, 'database_error' end
    return tonumber(balance) or 0
end

-- delta kann negativ sein. Unter 0 geht die Kasse nie.
function Company.change(job, delta, reason, characterId)
    delta = math.tointeger(tonumber(delta))
    if not Company.has(job) then return false, 'no_account' end
    if not delta or delta == 0 or math.abs(delta) > 1000000000 then return false, 'invalid_amount' end
    if type(reason) ~= 'string' or reason == '' or #reason > 100 then return false, 'invalid_reason' end
    return DB.serial('account' .. job, function()
        if not DB.run('query', 'INSERT IGNORE INTO job_accounts (job) VALUES (?)', { job }) then return false, 'database_error' end
        local ok, changed
        if delta > 0 then
            ok, changed = DB.run('update', 'UPDATE job_accounts SET balance = balance + ? WHERE job = ?', { delta, job })
        else
            ok, changed = DB.run('update', 'UPDATE job_accounts SET balance = balance - ? WHERE job = ? AND balance >= ?', { -delta, job, -delta })
        end
        if not ok then return false, 'database_error' end
        if changed ~= 1 then return false, 'insufficient_funds' end
        DB.run('query', 'INSERT INTO job_account_log (job, delta, balance, reason, character_id) SELECT job, ?, balance, ?, NULLIF(?, 0) FROM job_accounts WHERE job = ?', { delta, reason, characterId or 0, job })
        return true
    end)
end

function Company.log(job, count)
    if not Company.has(job) then return false, 'no_account' end
    count = math.max(1, math.min(100, math.tointeger(tonumber(count)) or 20))
    local ok, rows = DB.run('query', 'SELECT id, delta, balance, reason, character_id, UNIX_TIMESTAMP(created_at) AS time FROM job_account_log WHERE job = ? ORDER BY id DESC LIMIT ' .. count, { job })
    if not ok then return false, rows end
    return rows or {}
end

-- Einzahlen und Abheben durch einen Mitarbeiter. Abheben braucht das Recht 'funds'.
function Company.deposit(src, account, amount)
    local member = Jobs.of(src)
    if not member or not Company.has(member.job) then return false, 'no_account' end
    local ok, err = Core.RemoveMoney(src, account, amount, 'Firmenkasse: Einzahlung')
    if not ok then return false, err end
    ok, err = Company.change(member.job, amount, 'Einzahlung', member.id)
    if not ok then Core.AddMoneyTo(member.id, account, amount, 'Erstattung: Firmenkasse') end
    return ok, err
end

function Company.withdraw(src, account, amount)
    local member = Jobs.of(src)
    if not member or not Company.has(member.job) then return false, 'no_account' end
    if not Jobs.hasRight(member, 'funds') then return false, 'no_right' end
    if account ~= 'cash' and account ~= 'bank' then return false, 'invalid_account' end
    amount = math.tointeger(tonumber(amount))
    if not amount or amount <= 0 then return false, 'invalid_amount' end
    local job = member.job
    local ok, err = Company.change(job, -amount, 'Auszahlung', member.id)
    if not ok then return false, err end
    ok, err = Core.AddMoneyTo(member.id, account, amount, 'Firmenkasse: Auszahlung')
    if not ok then Company.change(job, amount, 'Auszahlung zurück', member.id) end
    return ok, err
end
