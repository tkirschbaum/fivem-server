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

-- Neueste zuerst. text sucht im Grund und im Namen.
function Company.log(job, count, text)
    if not Company.has(job) then return false, 'no_account' end
    count = math.max(1, math.min(100, math.tointeger(tonumber(count)) or 20))
    text = type(text) == 'string' and utf8.len(text) and text:sub(1, 200) or ''
    local like = '%' .. text:gsub('[\\%%_]', '\\%0') .. '%'
    local ok, rows = DB.run('query', [[SELECT l.id, l.delta, l.balance, l.reason, l.character_id, UNIX_TIMESTAMP(l.created_at) AS time, CONCAT(c.firstname, ' ', c.lastname) AS name
        FROM job_account_log l LEFT JOIN characters c ON c.id = l.character_id WHERE l.job = ? AND (? = '' OR l.reason LIKE ? OR CONCAT(c.firstname, ' ', c.lastname) LIKE ?) ORDER BY l.id DESC LIMIT ]] .. count,
        { job, text, like, like })
    if not ok then return false, rows end
    return rows or {}
end

-- Einzahlen und Abheben durch einen Mitarbeiter. Abheben braucht das Recht 'funds', bei payouts den höchsten Rang im Dienst und eine Begründung.
function Company.deposit(src, account, amount)
    local member = Jobs.of(src)
    if not member or not Company.has(member.job) then return false, 'no_account' end
    local ok, err = Core.RemoveMoney(src, account, amount, 'Firmenkasse: Einzahlung')
    if not ok then return false, err end
    ok, err = Company.change(member.job, amount, 'Einzahlung', member.id)
    if not ok then Core.AddMoneyTo(member.id, account, amount, 'Erstattung: Firmenkasse') end
    return ok, err
end

-- 'Auszahlung (Geiselnahme): Lösegeld für ...'
local function payoutReason(def, purpose, note)
    local known = false
    for _, entry in ipairs(def.payouts) do known = known or entry == purpose end
    if not known then return nil, 'payout_purpose' end
    note = type(note) == 'string' and utf8.len(note) and note:gsub('%c', ' '):gsub('^%s+', ''):gsub('%s+$', '') or ''
    if utf8.len(note) < 5 then return nil, 'payout_note' end
    local reason = ('Auszahlung (%s): %s'):format(purpose, note)
    while #reason > 100 do reason = reason:sub(1, utf8.offset(reason, -1) - 1) end
    return reason
end

function Company.withdraw(src, account, amount, purpose, note)
    local member = Jobs.of(src)
    if not member or not Company.has(member.job) then return false, 'no_account' end
    local def, reason = Jobs.defs[member.job], 'Auszahlung'
    if not Jobs.mayPayOut(member) then return false, def.payouts and 'not_highest' or 'no_right' end
    if def.payouts then
        local err
        reason, err = payoutReason(def, purpose, note)
        if not reason then return false, err end
        account = 'cash'
    end
    if account ~= 'cash' and account ~= 'bank' then return false, 'invalid_account' end
    amount = math.tointeger(tonumber(amount))
    if not amount or amount <= 0 then return false, 'invalid_amount' end
    local job = member.job
    local ok, err = Company.change(job, -amount, reason, member.id)
    if not ok then return false, err end
    ok, err = Core.AddMoneyTo(member.id, account, amount, 'Firmenkasse: Auszahlung')
    if not ok then Company.change(job, amount, 'Auszahlung zurück', member.id) return false, err end
    if def.payouts then
        local character = Core.GetCharacter(src)
        for _, other in ipairs(Jobs.onDuty(job)) do
            if other ~= src then Jobs.notice(other, ('Kasse: %s hat %d $ genommen. %s'):format(character and character.name or 'Jemand', amount, reason)) end
        end
    end
    return true
end
