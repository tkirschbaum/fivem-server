-- Konto der Polizei. Strafzettel werden per Überweisung bezahlt: Stimmt der Verwendungszweck, ist er sofort verbucht.
-- Sonst bleibt die Zahlung liegen, bis ein Polizist sie im Polizeicomputer zuordnet. Das Geld ist in beiden Fällen in der Kasse.
Payments = {}
local SELECT = "SELECT p.id, p.character_id, p.amount, p.purpose, p.ticket_id, DATE_FORMAT(p.created_at, '%d.%m.%Y, %H:%i') AS day, CONCAT(c.firstname, ' ', c.lastname) AS name, CONCAT(o.firstname, ' ', o.lastname) AS officer FROM police_payments p JOIN characters c ON c.id = p.character_id LEFT JOIN characters o ON o.id = p.officer_id"

local function view(row) return { id = row.id, characterId = row.character_id, name = row.name, amount = row.amount, purpose = row.purpose, ticket = row.ticket_id or nil, officer = row.officer or nil, day = row.day } end

-- 'SZ-00012', 'sz 12' oder 'Strafzettel SZ12' meinen Strafzettel 12.
local function ticketOf(purpose)
    local id = math.tointeger(tonumber((' ' .. tostring(purpose):upper()):match('%WSZ%W*(%d+)')))
    local ticket = id and Tickets.find(id)
    return ticket and ticket.status == 'open' and ticket or nil
end

-- Ist genug da, ist der Strafzettel bezahlt und die Fahndung deswegen vorbei.
local function settle(id)
    local ok, changed = DB.run('update', "UPDATE police_tickets SET status = 'paid' WHERE id = ? AND status = 'open' AND amount <= (SELECT COALESCE(SUM(amount), 0) FROM police_payments WHERE ticket_id = ?)", { id, id })
    local ticket = Tickets.find(id)
    if not ok or not ticket then return end
    Tickets.changed(ticket)
    local src, purpose = Core.GetSourceByCharacterId(ticket.character_id), Tickets.purpose(id)
    if not src then return end
    if changed == 1 then return Notice(src, ('Strafzettel %s ist bezahlt.'):format(purpose)) end
    local left = Tickets.view(ticket).left
    if left > 0 then Notice(src, ('Bei Strafzettel %s fehlen noch %d $.'):format(purpose, left), true) end
end

-- Kommt von rp_bank. Bei allem außer true bekommt die Person ihr Geld zurück.
function Payments.receive(payment)
    if not DB.ready then return false end
    local ticket = ticketOf(payment.purpose)
    local ok, id = DB.run('insert', 'INSERT INTO police_payments (character_id, amount, purpose, ticket_id) VALUES (?, ?, ?, NULLIF(?, 0))', { payment.characterId, payment.amount, payment.purpose, ticket and ticket.id or 0 })
    if not ok then return false end
    local reason = ticket and ('Strafzettel Nr. %d: %s'):format(ticket.id, ticket.reason) or 'Überweisung ohne passenden Zweck'
    if not exports.rp_jobs:AddFunds('police', payment.amount, reason, payment.characterId) then
        DB.run('update', 'DELETE FROM police_payments WHERE id = ?', { id })
        return false
    end
    if ticket then CreateThread(function() settle(ticket.id) end) end
    return true
end

local function register()
    if GetResourceState('rp_bank') ~= 'started' then return end
    local account = Config.PoliceAccount
    local ok, err = exports.rp_bank:RegisterCompanyAccount(account.number, account.name, Payments.receive)
    if not ok then print(('^1[rp_emergency] Konto der Polizei nicht angemeldet: %s^7'):format(tostring(err))) end
end
register()
AddEventHandler('onResourceStart', function(resource) if resource == 'rp_bank' then register() end end)

-- Polizeicomputer ----------------------------------------------------------------------------------------

local function search(text, ...)
    text = Trim(text, 60)
    local pattern, list = '%' .. text:gsub('[\\%%_]', '\\%0') .. '%', {}
    for index, column in ipairs({ ... }) do list[index] = column .. ' LIKE ?' end
    local params = {}
    for index in ipairs(list) do params[index] = pattern end
    return '(' .. table.concat(list, ' OR ') .. ')', params
end

-- Nicht zugeordnete zuerst
Do.on('police', 'mdt:payments', function(_, _, _, text)
    local where, params = search(text, "CONCAT(c.firstname, ' ', c.lastname)", 'p.purpose')
    local ok, rows = DB.run('query', SELECT .. ' WHERE ' .. where .. ' ORDER BY p.ticket_id IS NULL DESC, p.id DESC LIMIT 40', params)
    if not ok then return false, 'database_error' end
    local list = {}
    for index, row in ipairs(rows or {}) do list[index] = view(row) end
    return list
end)

local function payment(id)
    id = math.tointeger(tonumber(id))
    if not id then return nil, 'invalid_data' end
    local ok, row = DB.run('single', SELECT .. ' WHERE p.id = ?', { id })
    if not ok then return nil, 'database_error' end
    if not row then return nil, 'payment_gone' end
    return view(row)
end

-- Mit den offenen Strafzetteln der Person, die überwiesen hat
Do.on('police', 'mdt:payment', function(_, _, _, id)
    local result, err = payment(id)
    if not result then return false, err end
    if not result.ticket then
        local ok, rows = DB.run('query', Tickets.SELECT .. " WHERE t.character_id = ? AND t.status = 'open' ORDER BY t.id DESC LIMIT 10", { result.characterId })
        if not ok then return false, 'database_error' end
        result.tickets = {}
        for index, row in ipairs(rows or {}) do result.tickets[index] = Tickets.view(row) end
    end
    return result
end)

Do.on('police', 'mdt:payment:assign', function(src, _, _, id, ticketId)
    local entry, err = payment(id)
    if not entry then return false, err end
    local ticket, why = Tickets.find(ticketId)
    if not ticket then return false, why end
    if ticket.status ~= 'open' then return false, 'ticket_closed' end
    local ok, changed = DB.run('update', 'UPDATE police_payments SET ticket_id = ?, officer_id = ? WHERE id = ? AND ticket_id IS NULL', { ticket.id, CharacterId(src), entry.id })
    if not ok then return false, 'database_error' end
    if changed ~= 1 then return false, 'payment_assigned' end
    settle(ticket.id)
    return true
end)

-- Kassenbuch: Jeder Polizist sieht, was hineinkommt und wer etwas herausnimmt.
Do.on('police', 'mdt:funds', function(_, _, _, text)
    local rows, err = exports.rp_jobs:GetFundsLog('police', 100, Trim(text, 60))
    if not rows then return false, err end
    local list = {}
    for index, row in ipairs(rows) do list[index] = { id = row.id, amount = row.delta, balance = row.balance, reason = row.reason, name = row.name or nil, day = os.date('%d.%m.%Y, %H:%M', math.floor(tonumber(row.time) or 0)) } end
    return list
end)
