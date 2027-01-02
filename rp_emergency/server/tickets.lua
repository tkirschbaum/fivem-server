-- Strafzettel der Polizei und Rechnungen des Rettungsdienstes: Drucker, Zahlungsfrist und Fahndung.
-- Der Zettel ist ein Item. Gültig ist, was in der Datenbank steht: Ein verlorener Zettel lässt sich neu drucken.
Tickets = {}
local BILLS, ITEMS = {}, {} -- [Beruf] und [Item] = Angaben aus der Config
for job, dept in pairs(Config.Departments) do BILLS[job] = dept.bill ITEMS[dept.bill.item] = dept.bill end
local OVERDUE = "t.status = 'open' AND t.due_at < NOW()"
local PAID = '(SELECT COALESCE(SUM(p.amount), 0) FROM police_payments p WHERE p.ticket_id = t.id)'
local SELECT = "SELECT t.id, t.job, " .. PAID .. " AS paid, t.character_id, t.officer_id, t.reason, t.note, t.amount, t.status, (" .. OVERDUE .. ") AS overdue, DATE_FORMAT(t.due_at, '%d.%m.%Y, %H:%i') AS due, DATE_FORMAT(t.created_at, '%d.%m.%Y') AS day, CONCAT(c.firstname, ' ', c.lastname) AS name, CONCAT(o.firstname, ' ', o.lastname) AS officer FROM police_tickets t JOIN characters c ON c.id = t.character_id JOIN characters o ON o.id = t.officer_id"

-- Den muss man bei der Überweisung angeben, daran erkennt server/payments.lua den Strafzettel.
function Tickets.purpose(row) return ('%s-%05d'):format(BILLS[row.job].prefix, row.id) end

local function view(row)
    local overdue = tonumber(row.overdue) == 1 or row.overdue == true
    local paid = math.tointeger(tonumber(row.paid)) or 0
    return { purpose = Tickets.purpose(row), paid = paid, left = row.status == 'open' and math.max(0, row.amount - paid) or 0, id = row.id, characterId = row.character_id, name = row.name, officer = row.officer, reason = row.reason, note = row.note, amount = row.amount, due = row.due, day = row.day, status = overdue and 'overdue' or row.status }
end

-- Mit job nur, wenn der Zettel von diesem Beruf ist
local function find(id, job)
    id = math.tointeger(tonumber(id))
    if not id then return nil, 'invalid_data' end
    local ok, row = DB.run('single', SELECT .. ' WHERE t.id = ?', { id })
    if not ok then return nil, 'database_error' end
    if not row or job and row.job ~= job then return nil, 'ticket_gone' end
    return row
end
Tickets.find, Tickets.view, Tickets.SELECT = find, view, SELECT

-- Für die Akte: Strafzettel, offene Summe, Gründe für eine Fahndung
function Tickets.of(characterId, job)
    local ok, rows = DB.run('query', SELECT .. " WHERE t.character_id = ? AND t.job = ? AND t.status <> 'void' ORDER BY t.id DESC LIMIT 25", { characterId, job })
    local okSum, open = DB.run('scalar', "SELECT COALESCE(SUM(GREATEST(CAST(t.amount AS SIGNED) - " .. PAID .. ", 0)), 0) AS n FROM police_tickets t WHERE t.character_id = ? AND t.job = ? AND t.status = 'open'", { characterId, job })
    local okManual, manual = DB.run('query', 'SELECT reason FROM police_wanted WHERE character_id = ?', { characterId })
    local okLate, late = DB.run('query', 'SELECT t.id FROM police_tickets t WHERE t.character_id = ? AND t.job = ? AND ' .. OVERDUE, { characterId, job })
    if not ok or not okSum or not okManual or not okLate then return nil end
    local list, wanted = {}, {}
    for index, row in ipairs(rows or {}) do list[index] = view(row) end
    for _, row in ipairs(manual or {}) do wanted[#wanted + 1] = row.reason end
    for _, row in ipairs(late or {}) do wanted[#wanted + 1] = ('Strafzettel Nr. %d nicht bezahlt'):format(row.id) end
    return { list = list, open = math.tointeger(tonumber(open)) or 0, wanted = wanted, manual = #(manual or {}) > 0 }
end

-- Drucken geht nur im eigenen Dienstwagen, beim Rettungsdienst auch im Materialraum.
local function atPrinter(src, dept, job)
    local entity = VehicleOf(src)
    local vehicle = entity ~= 0 and exports.rp_vehicles:GetVehicleByEntity(entity)
    return vehicle and vehicle.service == job.name or job.name == 'medic' and Station.at(src, dept, 'armory')
end
local function paper(src, ticket)
    return exports.rp_inventory:AddItem(src, BILLS[ticket.job].item, 1, { ticket = ticket.id, name = ticket.name })
end

Do.on('duty', 'mdt:tickets', function(_, _, job, text)
    text = Trim(text, 60)
    local sql, params = SELECT .. ' WHERE t.job = ?', { job.name }
    if text ~= '' then
        local pattern = '%' .. text:gsub('[\\%%_]', '\\%0') .. '%'
        sql, params = sql .. " AND (CONCAT(c.firstname, ' ', c.lastname) LIKE ? OR t.reason LIKE ? OR t.id = ?)", { job.name, pattern, pattern, math.tointeger(tonumber(text:match('%d+$'))) or 0 }
    end
    local ok, rows = DB.run('query', sql .. ' ORDER BY t.id DESC LIMIT 30', params)
    if not ok then return false, 'database_error' end
    local list = {}
    for index, row in ipairs(rows or {}) do list[index] = view(row) end
    return list
end)

Do.on('duty', 'mdt:ticket', function(src, _, job, id)
    local row, err = find(id, job.name)
    if not row then return false, err end
    local result = view(row)
    result.edit = row.status == 'open' and (row.officer_id == CharacterId(src) or exports.rp_jobs:HasRight(src, 'hire') == true)
    return result
end)

Do.on('duty', 'mdt:ticket:print', function(src, dept, job, data)
    data = type(data) == 'table' and data or {}
    local person, amount, days = math.tointeger(tonumber(data.person)), math.tointeger(tonumber(data.amount)), math.tointeger(tonumber(data.days))
    local reason, note = Trim(tostring(data.reason or ''):gsub('%c', ' '), 200), Trim(data.note, 300)
    if not person or not Records.names({ [person] = true })[person] then return false, 'ticket_person' end
    if #reason < 3 then return false, 'invalid_reason' end
    if not amount or amount < 1 or amount > dept.bill.max then return false, 'invalid_amount' end
    if not days or days < 1 or days > Config.TicketMaxDays then return false, 'ticket_days' end
    if not atPrinter(src, dept, job) then return false, 'no_printer' end
    local can, why = exports.rp_inventory:CanCarry(src, dept.bill.item, 1)
    if not can then return false, why end
    local ok, id = DB.run('insert', 'INSERT INTO police_tickets (character_id, officer_id, reason, note, amount, job, due_at) VALUES (?, ?, ?, ?, ?, ?, NOW() + INTERVAL ? DAY)', { person, CharacterId(src), reason, note, amount, job.name, days })
    if not ok then return false, 'database_error' end
    local ticket, err = find(id)
    if ticket then ok, err = paper(src, ticket) else ok = false end
    if not ok then
        DB.run('update', "UPDATE police_tickets SET status = 'void' WHERE id = ?", { id })
        return false, err
    end
    return { id = id }
end)

Do.on('duty', 'mdt:ticket:reprint', function(src, dept, job, id)
    if not atPrinter(src, dept, job) then return false, 'no_printer' end
    local ticket, err = find(id, job.name)
    if not ticket then return false, err end
    if ticket.status ~= 'open' then return false, 'ticket_closed' end
    return paper(src, ticket)
end)

Do.on('duty', 'mdt:ticket:void', function(src, _, job, id)
    local ticket, err = find(id, job.name)
    if not ticket then return false, err end
    if ticket.officer_id ~= CharacterId(src) and not exports.rp_jobs:HasRight(src, 'hire') then return false, 'not_yours' end
    local ok, changed = DB.run('update', "UPDATE police_tickets SET status = 'void' WHERE id = ? AND status = 'open'", { ticket.id })
    if not ok then return false, 'database_error' end
    if changed ~= 1 then return false, 'ticket_closed' end
    ticket.status = 'void'
    Tickets.changed(ticket)
    return true
end)

-- Ansehen kann ihn, wer ihn in der Hand hat. Bezahlt wird per Überweisung (server/payments.lua). --------

local viewing = {} -- [src] = id des zuletzt geöffneten Zettels

local function slip(row)
    local result = view(row)
    result.iban, result.medical = BILLS[row.job].iban, row.job == 'medic'
    return result
end

AddEventHandler('rp_inventory:server:use', function(src, item)
    if not ITEMS[item.name] or not DB.ready then return end
    local ticket = find(item.meta.ticket)
    if not ticket then return Notice(src, 'Der Zettel ist nicht mehr lesbar.', true) end
    viewing[src] = ticket.id
    TriggerClientEvent('rp_emergency:client:ticket', src, slip(ticket))
end)

-- Weitergegeben oder weggeworfen: Dann kann man ihn nicht mehr lesen.
AddEventHandler('rp_inventory:server:changed', function(src)
    if not viewing[src] then return end
    for name in pairs(ITEMS) do
        for _, item in ipairs(exports.rp_inventory:GetItems(src, name) or {}) do if item.meta.ticket == viewing[src] then return end end
    end
    viewing[src] = nil
    TriggerClientEvent('rp_emergency:client:ticket', src, false)
end)
AddEventHandler('playerDropped', function() viewing[source] = nil end)

-- Wer den Zettel offen hat, sieht den neuen Stand.
function Tickets.changed(row)
    for src, id in pairs(viewing) do if id == row.id then TriggerClientEvent('rp_emergency:client:ticketChanged', src, slip(row)) end end
end

-- Fahndung -----------------------------------------------------------------------------------------------

function Tickets.wanted()
    local ok, rows = DB.run('query', [[SELECT c.id, CONCAT(c.firstname, ' ', c.lastname) AS name, DATE_FORMAT(c.birthdate, '%Y-%m-%d') AS birthdate, w.reason FROM (
        SELECT character_id, reason, created_at AS since FROM police_wanted
        UNION ALL SELECT t.character_id, CONCAT('Strafzettel Nr. ', t.id, ' nicht bezahlt, ', t.amount, ' $'), t.due_at FROM police_tickets t WHERE t.job = 'police' AND ]] .. OVERDUE .. [[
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
    return Registry.addWanted(list)
end
Do.on('police', 'mdt:wanted', function() return Tickets.wanted() end)

function Tickets.tell(text) for _, other in ipairs(exports.rp_jobs:GetOnDuty('police')) do Notice(other, text, true) end end

Do.on('police', 'mdt:wanted:set', function(src, _, _, id, reason)
    id, reason = math.tointeger(tonumber(id)), Trim(tostring(reason or ''):gsub('%c', ' '), 75)
    local name = id and Records.names({ [id] = true })[id]
    if not name then return false, 'nobody_found' end
    if #reason < 3 then return false, 'invalid_reason' end
    if not DB.run('query', 'INSERT INTO police_wanted (character_id, officer_id, reason) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE reason = VALUES(reason), officer_id = VALUES(officer_id)', { id, CharacterId(src), reason }) then return false, 'database_error' end
    Tickets.tell(('Fahndung: %s wird gesucht. %s'):format(name, reason))
    return true
end)
Do.on('police', 'mdt:wanted:clear', function(_, _, _, id)
    id = math.tointeger(tonumber(id))
    if not id then return false, 'invalid_data' end
    return DB.run('update', 'DELETE FROM police_wanted WHERE character_id = ?', { id })
end)

-- Abgelaufene Fristen melden, sobald jemand im Dienst ist. Gesucht ist die Person schon ab Fristende.
local function announce(job)
    if #exports.rp_jobs:GetOnDuty(job) == 0 then return end
    local ok, rows = DB.run('query', SELECT .. ' WHERE t.job = ? AND t.announced = 0 AND ' .. OVERDUE .. ' ORDER BY t.id LIMIT 5', { job })
    for _, row in ipairs(ok and rows or {}) do
        if DB.run('update', 'UPDATE police_tickets SET announced = 1 WHERE id = ?', { row.id }) then
            local police, src = job == 'police', Core.GetSourceByCharacterId(row.character_id)
            if police then Tickets.tell(('Fahndung: %s hat Strafzettel Nr. %d über %d $ nicht bezahlt.'):format(row.name, row.id, row.amount))
            else for _, medic in ipairs(exports.rp_jobs:GetOnDuty(job)) do Notice(medic, ('%s hat Rechnung Nr. %d über %d $ nicht bezahlt.'):format(row.name, row.id, row.amount), true) end end
            if src then Notice(src, police and ('Strafzettel Nr. %d ist überfällig. Die Polizei sucht dich.'):format(row.id) or ('Deine Rechnung %s vom Krankenhaus ist überfällig.'):format(Tickets.purpose(row)), true) end
        end
    end
end

CreateThread(function()
    while true do
        Wait(30000)
        if DB.ready then
            for job in pairs(BILLS) do
                local ok, err = pcall(announce, job)
                if not ok then print('^1[rp_emergency] ' .. tostring(err) .. '^7') end
            end
        end
    end
end)
