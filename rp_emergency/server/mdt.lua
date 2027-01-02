-- Computer beider Berufe: Personen, Fahrzeuge, Waffen, Einsatzberichte, Karte. Personen, Autos und gekaufte Waffen stehen von selbst drin.
local LIMIT = 30

function Trim(text, max)
    text = tostring(text or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if #text <= max then return text end
    return text:sub(1, (utf8.offset(text, 0, max + 1) or max + 1) - 1) -- nicht mitten im Umlaut abschneiden
end
local function like(text) return '%' .. text:gsub('[\\%%_]', '\\%0') .. '%' end

local PERSON = "SELECT id, CONCAT(firstname, ' ', lastname) AS name, DATE_FORMAT(birthdate, '%Y-%m-%d') AS birthdate FROM characters WHERE deleted_at IS NULL"

-- Ohne Text die neuesten Bürger
function Records.people(text, limit)
    text = Trim(text, 60)
    local ok, rows
    if text == '' then ok, rows = DB.run('query', PERSON .. ' ORDER BY id DESC LIMIT ' .. (limit or LIMIT))
    else ok, rows = DB.run('query', PERSON .. " AND CONCAT(firstname, ' ', lastname) LIKE ? ORDER BY lastname, firstname LIMIT " .. (limit or LIMIT), { like(text) }) end
    if not ok then return false, 'database_error' end
    return rows or {}
end

Records.like = like

function Records.names(ids)
    local wanted, marks, names = {}, {}, {}
    for id in pairs(ids) do wanted[#wanted + 1], marks[#marks + 1] = id, '?' end
    if #wanted == 0 then return names end
    local ok, rows = DB.run('query', ("SELECT id, CONCAT(firstname, ' ', lastname) AS name FROM characters WHERE id IN (%s)"):format(table.concat(marks, ',')), wanted)
    for _, row in ipairs(ok and rows or {}) do names[row.id] = row.name end
    return names
end

-- Fehlt ein Name, hängt der Halter oder Käufer an characterId.
local function withNames(list)
    local ids = {}
    for _, entry in ipairs(list) do if entry.characterId then ids[entry.characterId] = true end end
    local names = Records.names(ids)
    for _, entry in ipairs(list) do entry.owner = names[entry.characterId] or 'Unbekannt' end
    return list
end

local STATES = { garage = 'In der Garage', impound = 'Beim Abschlepphof' }
local function car(vehicle) return { id = vehicle.id, plate = vehicle.plate, label = vehicle.label, characterId = vehicle.characterId, state = STATES[vehicle.state] or 'Unterwegs' } end

Records.car = car
function Records.vehicles(characterId)
    local list = {}
    for _, vehicle in ipairs(exports.rp_vehicles:GetVehicles(characterId) or {}) do list[#list + 1] = car(vehicle) end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end
function Records.weapons(filter, limit)
    if GetResourceState('rp_shops') ~= 'started' then return {} end
    return exports.rp_shops:FindWeapons(filter, limit) or {}
end

-- Berichte, in denen die Person vorkommt
function Records.reports(id, job)
    local ok, rows = DB.run('query', "SELECT r.id, r.title, DATE_FORMAT(r.created_at, '%d.%m.%Y') AS day FROM police_reports r JOIN police_report_people p ON p.report_id = r.id WHERE p.character_id = ? AND r.job = ? AND r.deleted_at IS NULL ORDER BY r.id DESC LIMIT 20", { id, job })
    return ok and rows or {}
end

Do.on('duty', 'mdt:people', function(_, _, _, text) return Records.people(text) end)

Do.on('police', 'mdt:person', function(src, _, _, id)
    id = math.tointeger(tonumber(id))
    if not id then return false, 'invalid_data' end
    local view, err = Records.view(id)
    if not view then return false, err end
    view.id, view.vehicles, view.weapons = id, Records.vehicles(id), Records.weapons({ characterId = id })
    view.reports, view.notes = Records.reports(id, 'police'), Registry.notes(src, 'person', id)
    view.homes, view.mayLicense = Registry.homes(id, view.name), exports.rp_jobs:HasRight(src, 'license') == true
    return view
end)

Do.on('police', 'mdt:vehicles', function(_, _, _, text)
    text = Trim(text, 60)
    local list, seen = {}, {}
    for _, vehicle in ipairs(exports.rp_vehicles:FindVehicles(text, LIMIT) or {}) do list[#list + 1], seen[vehicle.id] = car(vehicle), true end
    if #text >= 3 then
        for _, person in ipairs(Records.people(text, 8) or {}) do
            for _, vehicle in ipairs(Records.vehicles(person.id)) do if not seen[vehicle.id] and #list < LIMIT * 2 then list[#list + 1] = vehicle end end
        end
    end
    return withNames(list)
end)

-- Bewohnte Wohnungen und Häuser mit Durchsuchungen, aus rp_housing
Do.on('police', 'mdt:homes', function(_, _, _, text)
    if GetResourceState('rp_housing') ~= 'started' then return {} end
    return exports.rp_housing:FindHomes(Trim(text, 60)) or {}
end)
Do.on('police', 'mdt:weapons', function(_, _, _, text)
    text = Trim(text, 60)
    local list, seen = Records.weapons({ text = text }, LIMIT), {}
    for _, weapon in ipairs(list) do seen[weapon.serial] = true end
    if #text >= 3 then
        for _, person in ipairs(Records.people(text, 8) or {}) do
            for _, weapon in ipairs(Records.weapons({ characterId = person.id }, LIMIT)) do if not seen[weapon.serial] then list[#list + 1] = weapon end end
        end
    end
    return withNames(list)
end)

-- Einsatzberichte ---------------------------------------------------------------------------------

Do.on('duty', 'mdt:reports', function(_, _, job, text)
    text = Trim(text, 60)
    local sql = "SELECT r.id, r.title, CONCAT(c.firstname, ' ', c.lastname) AS officer, DATE_FORMAT(r.created_at, '%d.%m.%Y') AS day FROM police_reports r JOIN characters c ON c.id = r.officer_id WHERE r.job = ? AND r.deleted_at IS NULL"
    local params = { job.name }
    if text ~= '' then
        sql = sql .. " AND (r.title LIKE ? OR CONCAT(c.firstname, ' ', c.lastname) LIKE ? OR r.id = ?)"
        params = { job.name, like(text), like(text), math.tointeger(tonumber(text)) or 0 }
    end
    local ok, rows = DB.run('query', sql .. ' ORDER BY r.id DESC LIMIT ' .. LIMIT, params)
    if not ok then return false, 'database_error' end
    return rows or {}
end)

local function mayEdit(src, row) return row.officer_id == CharacterId(src) or exports.rp_jobs:HasRight(src, 'hire') == true end

Records.mayEdit = mayEdit

local function report(id, job)
    id = math.tointeger(tonumber(id))
    if not id then return nil, 'invalid_data' end
    local ok, row = DB.run('single', "SELECT r.id, r.title, r.body, r.officer_id, CONCAT(c.firstname, ' ', c.lastname) AS officer, DATE_FORMAT(r.created_at, '%d.%m.%Y, %H:%i') AS day FROM police_reports r JOIN characters c ON c.id = r.officer_id WHERE r.id = ? AND r.job = ? AND r.deleted_at IS NULL", { id, job.name })
    if not ok then return nil, 'database_error' end
    if not row then return nil, 'report_gone' end
    return row
end

Do.on('duty', 'mdt:report', function(src, _, job, id)
    local row, err = report(id, job)
    if not row then return false, err end
    local ok, people = DB.run('query', "SELECT c.id, CONCAT(c.firstname, ' ', c.lastname) AS name FROM police_report_people p JOIN characters c ON c.id = p.character_id WHERE p.report_id = ? ORDER BY c.lastname", { row.id })
    return { id = row.id, title = row.title, body = row.body, officer = row.officer, day = row.day, people = ok and people or {}, evidence = job.name == 'police' and Evidence.ofReport(row.id) or nil, edit = mayEdit(src, row) }
end)

Do.on('duty', 'mdt:report:save', function(src, _, job, data)
    data = type(data) == 'table' and data or {}
    local title, body = Trim(data.title, 80), Trim(data.body, 6000)
    if #title < 3 then return false, 'report_title' end
    if #body < 10 then return false, 'report_body' end
    local people, seen = {}, {}
    for _, value in ipairs(type(data.people) == 'table' and data.people or {}) do
        local id = math.tointeger(tonumber(value))
        if id and not seen[id] and #people < 10 then people[#people + 1], seen[id] = id, true end
    end
    local known = Records.names(seen)
    local id = data.id
    if id then
        local row, err = report(id, job)
        if not row then return false, err end
        if not mayEdit(src, row) then return false, 'not_yours' end
        id = row.id
        if not DB.run('update', 'UPDATE police_reports SET title = ?, body = ? WHERE id = ?', { title, body, id }) then return false, 'database_error' end
        DB.run('update', 'DELETE FROM police_report_people WHERE report_id = ?', { id })
    else
        local ok
        ok, id = DB.run('insert', 'INSERT INTO police_reports (officer_id, title, body, job) VALUES (?, ?, ?, ?)', { CharacterId(src), title, body, job.name })
        if not ok then return false, 'database_error' end
    end
    for _, person in ipairs(people) do
        if known[person] then DB.run('insert', 'INSERT INTO police_report_people (report_id, character_id) VALUES (?, ?)', { id, person }) end
    end
    if job.name == 'police' then Evidence.link(id, data.evidence) end
    return { id = id }
end)

Do.on('duty', 'mdt:report:delete', function(src, _, job, id)
    local row, err = report(id, job)
    if not row then return false, err end
    if not mayEdit(src, row) then return false, 'not_yours' end
    return DB.run('update', 'UPDATE police_reports SET deleted_at = NOW() WHERE id = ?', { row.id })
end)

-- Karte ---------------------------------------------------------------------------------------------

function Records.units(src, job)
    local units = {}
    for _, other in ipairs(exports.rp_jobs:GetOnDuty(job.name)) do
        local character, coords = Core.GetCharacter(other), Core.GetPlace(other)
        if character and coords then
            local entity = VehicleOf(other)
            local vehicle = entity ~= 0 and exports.rp_vehicles:GetVehicleByEntity(entity)
            local employment = exports.rp_jobs:GetJob(other)
            units[#units + 1] = {
                name = character.name, rank = employment and employment.gradeLabel or nil, x = coords.x, y = coords.y, z = coords.z, me = other == src,
                info = vehicle and vehicle.plate or 'Zu Fuß', down = IsDown(other), panic = Panic.isOn(other), call = Calls.of(job.name, character.id),
            }
        end
    end
    return units
end
Do.on('duty', 'mdt:units', function(src, _, job) return Records.units(src, job) end)
