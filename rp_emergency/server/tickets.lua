-- Strafzettel aus dem Drucker im Dienstwagen, Zahlungsfrist und Fahndung.
-- Der Zettel ist ein Item. Gültig ist, was in der Datenbank steht: Ein verlorener Zettel lässt sich neu drucken.
Tickets = {}
local ITEM = 'police_ticket'
local OVERDUE = "t.status = 'open' AND t.due_at < NOW()"
local SELECT = "SELECT t.id, t.character_id, t.officer_id, t.reason, t.note, t.amount, t.status, (" .. OVERDUE .. ") AS overdue, DATE_FORMAT(t.due_at, '%d.%m.%Y, %H:%i') AS due, DATE_FORMAT(t.created_at, '%d.%m.%Y') AS day, CONCAT(c.firstname, ' ', c.lastname) AS name, CONCAT(o.firstname, ' ', o.lastname) AS officer FROM police_tickets t JOIN characters c ON c.id = t.character_id JOIN characters o ON o.id = t.officer_id"

local function view(row)
    local overdue = tonumber(row.overdue) == 1 or row.overdue == true
    return { id = row.id, characterId = row.character_id, name = row.name, officer = row.officer, reason = row.reason, note = row.note, amount = row.amount, due = row.due, day = row.day, status = overdue and 'overdue' or row.status }
end

local function find(id)
    id = math.tointeger(tonumber(id))
    if not id then return nil, 'invalid_data' end
    local ok, row = DB.run('single', SELECT .. ' WHERE t.id = ?', { id })
    if not ok then return nil, 'database_error' end
    if not row then return nil, 'ticket_gone' end
    return row
end

-- Für die Akte: Strafzettel, offene Summe, Gründe für eine Fahndung
function Tickets.of(characterId)
    local ok, rows = DB.run('query', SELECT .. " WHERE t.character_id = ? AND t.status <> 'void' ORDER BY t.id DESC LIMIT 25", { characterId })
    local okSum, open = DB.run('scalar', "SELECT COALESCE(SUM(amount), 0) AS n FROM police_tickets WHERE character_id = ? AND status = 'open'", { characterId })
    local okManual, manual = DB.run('query', 'SELECT reason FROM police_wanted WHERE character_id = ?', { characterId })
    local okLate, late = DB.run('query', 'SELECT t.id FROM police_tickets t WHERE t.character_id = ? AND ' .. OVERDUE, { characterId })
    if not ok or not okSum or not okManual or not okLate then return nil end
    local list, wanted = {}, {}
    for index, row in ipairs(rows or {}) do list[index] = view(row) end
    for _, row in ipairs(manual or {}) do wanted[#wanted + 1] = row.reason end
    for _, row in ipairs(late or {}) do wanted[#wanted + 1] = ('Strafzettel Nr. %d nicht bezahlt'):format(row.id) end
    return { list = list, open = math.tointeger(tonumber(open)) or 0, wanted = wanted, manual = #(manual or {}) > 0 }
end

-- Drucken geht nur im eigenen Dienstwagen.
local function atPrinter(src)
    local entity = VehicleOf(src)
    local vehicle = entity ~= 0 and exports.rp_vehicles:GetVehicleByEntity(entity)
    return vehicle and vehicle.service == 'police'
end
local function paper(src, ticket)
    return exports.rp_inventory:AddItem(src, ITEM, 1, { ticket = ticket.id, name = ticket.name })
end

Do.on('police', 'mdt:tickets', function(_, _, _, text)
    text = Trim(text, 60)
    local sql, params = SELECT .. ' WHERE 1 = 1', {}
    if text ~= '' then
        local pattern = '%' .. text:gsub('[\\%%_]', '\\%0') .. '%'
        sql, params = sql .. " AND (CONCAT(c.firstname, ' ', c.lastname) LIKE ? OR t.reason LIKE ? OR t.id = ?)", { pattern, pattern, math.tointeger(tonumber(text)) or 0 }
    end
    local ok, rows = DB.run('query', sql .. ' ORDER BY t.id DESC LIMIT 30', params)
    if not ok then return false, 'database_error' end
    local list = {}
    for index, row in ipairs(rows or {}) do list[index] = view(row) end
    return list
end)

Do.on('police', 'mdt:ticket', function(src, _, _, id)
    local row, err = find(id)
    if not row then return false, err end
    local result = view(row)
    result.edit = row.status == 'open' and (row.officer_id == CharacterId(src) or exports.rp_jobs:HasRight(src, 'hire') == true)
    return result
end)

Do.on('police', 'mdt:ticket:print', function(src, _, _, data)
    data = type(data) == 'table' and data or {}
    local person, amount, days = math.tointeger(tonumber(data.person)), math.tointeger(tonumber(data.amount)), math.tointeger(tonumber(data.days))
    local reason, note = Trim(tostring(data.reason or ''):gsub('%c', ' '), 75), Trim(data.note, 300)
    if not person or not Records.names({ [person] = true })[person] then return false, 'ticket_person' end
    if #reason < 3 then return false, 'invalid_reason' end
    if not amount or amount < 1 or amount > Config.MaxFine then return false, 'invalid_amount' end
    if not days or days < 1 or days > Config.TicketMaxDays then return false, 'ticket_days' end
    if not atPrinter(src) then return false, 'no_printer' end
    local can, why = exports.rp_inventory:CanCarry(src, ITEM, 1)
    if not can then return false, why end
    local ok, id = DB.run('insert', 'INSERT INTO police_tickets (character_id, officer_id, reason, note, amount, due_at) VALUES (?, ?, ?, ?, ?, NOW() + INTERVAL ? DAY)', { person, CharacterId(src), reason, note, amount, days })
    if not ok then return false, 'database_error' end
    local ticket, err = find(id)
    if ticket then ok, err = paper(src, ticket) else ok = false end
    if not ok then
        DB.run('update', "UPDATE police_tickets SET status = 'void' WHERE id = ?", { id })
        return false, err
    end
    return { id = id }
end)

Do.on('police', 'mdt:ticket:reprint', function(src, _, _, id)
    if not atPrinter(src) then return false, 'no_printer' end
    local ticket, err = find(id)
    if not ticket then return false, err end
    if ticket.status ~= 'open' then return false, 'ticket_closed' end
    return paper(src, ticket)
end)

Do.on('police', 'mdt:ticket:void', function(src, _, _, id)
    local ticket, err = find(id)
    if not ticket then return false, err end
    if ticket.officer_id ~= CharacterId(src) and not exports.rp_jobs:HasRight(src, 'hire') then return false, 'not_yours' end
    local ok, changed = DB.run('update', "UPDATE police_tickets SET status = 'void' WHERE id = ? AND status = 'open'", { ticket.id })
    if not ok then return false, 'database_error' end
    if changed ~= 1 then return false, 'ticket_closed' end
    return true
end)

-- Bezahlen: Wer den Zettel in der Hand hat, öffnet ihn im Inventar ------------------------------------

local function held(src, id)
    for _, item in ipairs(exports.rp_inventory:GetItems(src, ITEM) or {}) do if item.meta.ticket == id then return item end end
end

AddEventHandler('rp_inventory:server:use', function(src, item)
    if item.name ~= ITEM or not DB.ready then return end
    local ticket = find(item.meta.ticket)
    if not ticket then return Notice(src, 'Der Zettel ist nicht mehr lesbar.', true) end
    TriggerClientEvent('rp_emergency:client:ticket', src, view(ticket))
end)

-- Erst als bezahlt markieren, dann abbuchen: So wird nie doppelt kassiert.
Do.on('any', 'ticket:pay', function(src, id)
    if IsDown(src) or exports.rp_inventory:IsRestrained(src) then return false, 'not_now' end
    local ticket, err = find(id)
    if not ticket then return false, err end
    if not held(src, ticket.id) then return false, 'ticket_missing' end
    local ok, changed = DB.run('update', "UPDATE police_tickets SET status = 'paid' WHERE id = ? AND status = 'open'", { ticket.id })
    if not ok then return false, 'database_error' end
    if changed ~= 1 then return false, 'ticket_closed' end
    local reason = ('Strafzettel Nr. %d: %s'):format(ticket.id, ticket.reason)
    local paid, why = Core.RemoveMoney(src, 'bank', ticket.amount, reason)
    if not paid then
        DB.run('update', "UPDATE police_tickets SET status = 'open' WHERE id = ?", { ticket.id })
        return false, why
    end
    exports.rp_jobs:AddFunds('police', ticket.amount, reason, ticket.character_id)
    local item = held(src, ticket.id)
    if item then exports.rp_inventory:RemoveItemById(src, item.id) end
    return true
end)

-- Fahndung -----------------------------------------------------------------------------------------------

Do.on('police', 'mdt:wanted', function()
    local ok, rows = DB.run('query', [[SELECT c.id, CONCAT(c.firstname, ' ', c.lastname) AS name, DATE_FORMAT(c.birthdate, '%Y-%m-%d') AS birthdate, w.reason FROM (
        SELECT character_id, reason, created_at AS since FROM police_wanted
        UNION ALL SELECT t.character_id, CONCAT('Strafzettel Nr. ', t.id, ' nicht bezahlt, ', t.amount, ' $'), t.due_at FROM police_tickets t WHERE ]] .. OVERDUE .. [[
        ) w JOIN characters c ON c.id = w.character_id WHERE c.deleted_at IS NULL ORDER BY w.since DESC LIMIT 200]])
    if not ok then return false, 'database_error' end
    local list, byId = {}, {}
    for _, row in ipairs(rows or {}) do
        if not byId[row.id] then
            byId[row.id] = { id = row.id, name = row.name, birthdate = row.birthdate, reasons = {} }
            list[#list + 1] = byId[row.id]
        end
        table.insert(byId[row.id].reasons, row.reason)
    end
    return list
end)

local function tell(text) for _, other in ipairs(exports.rp_jobs:GetOnDuty('police')) do Notice(other, text, true) end end

Do.on('police', 'mdt:wanted:set', function(src, _, _, id, reason)
    id, reason = math.tointeger(tonumber(id)), Trim(tostring(reason or ''):gsub('%c', ' '), 75)
    local name = id and Records.names({ [id] = true })[id]
    if not name then return false, 'nobody_found' end
    if #reason < 3 then return false, 'invalid_reason' end
    if not DB.run('query', 'INSERT INTO police_wanted (character_id, officer_id, reason) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE reason = VALUES(reason), officer_id = VALUES(officer_id)', { id, CharacterId(src), reason }) then return false, 'database_error' end
    tell(('Fahndung: %s wird gesucht. %s'):format(name, reason))
    return true
end)
Do.on('police', 'mdt:wanted:clear', function(_, _, _, id)
    id = math.tointeger(tonumber(id))
    if not id then return false, 'invalid_data' end
    return DB.run('update', 'DELETE FROM police_wanted WHERE character_id = ?', { id })
end)

-- Abgelaufene Fristen melden, sobald jemand im Dienst ist. Gesucht ist die Person schon ab Fristende.
local function announce()
    if #exports.rp_jobs:GetOnDuty('police') == 0 then return end
    local ok, rows = DB.run('query', SELECT .. ' WHERE t.announced = 0 AND ' .. OVERDUE .. ' ORDER BY t.id LIMIT 5')
    for _, row in ipairs(ok and rows or {}) do
        if DB.run('update', 'UPDATE police_tickets SET announced = 1 WHERE id = ?', { row.id }) then
            tell(('Fahndung: %s hat Strafzettel Nr. %d über %d $ nicht bezahlt.'):format(row.name, row.id, row.amount))
            local src = Core.GetSourceByCharacterId(row.character_id)
            if src then Notice(src, ('Strafzettel Nr. %d ist überfällig. Die Polizei sucht dich.'):format(row.id), true) end
        end
    end
end

CreateThread(function()
    while true do
        Wait(30000)
        if DB.ready then
            local ok, err = pcall(announce)
            if not ok then print('^1[rp_emergency] ' .. tostring(err) .. '^7') end
        end
    end
end)
