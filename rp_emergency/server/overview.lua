-- Übersicht im Computer, Funk und die Suche oben im Fenster
local KEEP = 40
local chats, lastSent, counter = {}, {}, 0 -- chats[beruf] = { ältester zuerst }

Do.on('duty', 'mdt:overview', function(src, _, job)
    local result = { calls = Calls.list(job.name), units = Records.units(src, job), chat = chats[job.name] or {}, rank = job.gradeLabel, name = Core.GetCharacter(src).name }
    local _, reports = DB.run('query', "SELECT r.id, r.title, CONCAT(c.firstname, ' ', c.lastname) AS officer, DATE_FORMAT(r.created_at, '%d.%m.%Y') AS day FROM police_reports r JOIN characters c ON c.id = r.officer_id WHERE r.job = ? AND r.deleted_at IS NULL ORDER BY r.id DESC LIMIT 8", { job.name })
    result.reports = type(reports) == 'table' and reports or {}
    if job.name == 'police' then
        result.wanted = {}
        for index, entry in ipairs(Tickets.wanted() or {}) do if index <= 20 then result.wanted[index] = entry end end
    end
    return result
end)

Do.on('duty', 'mdt:chat:send', function(src, _, job, text)
    text = Trim(tostring(text or ''):gsub('%c', ' '), 200)
    if text == '' then return false, 'invalid_data' end
    if lastSent[src] and GetGameTimer() - lastSent[src] < 700 then return false, 'busy' end
    lastSent[src], counter = GetGameTimer(), counter + 1
    local chat = chats[job.name] or {}
    chats[job.name] = chat
    local entry = { id = counter, name = Core.GetCharacter(src).name, text = text, time = os.date('%H:%M') }
    chat[#chat + 1] = entry
    if #chat > KEEP then table.remove(chat, 1) end
    for _, other in ipairs(exports.rp_jobs:GetOnDuty(job.name)) do TriggerClientEvent('rp_emergency:client:chat', other, entry) end
    return true
end)
AddEventHandler('playerDropped', function() lastSent[source] = nil end)

-- Personen, Kennzeichen, Beweisnummern und Berichte auf einmal
Do.on('police', 'mdt:search', function(_, _, _, text)
    text = Trim(text, 60)
    if #text < 2 then return {} end
    local list = {}
    local function add(kind, id, title, info) list[#list + 1] = { kind = kind, id = id, title = title, info = info } end
    for _, person in ipairs(Records.people(text, 6) or {}) do add('person', person.id, person.name, person.birthdate) end
    for index, vehicle in ipairs(exports.rp_vehicles:FindVehicles(text, 6) or {}) do if index <= 6 then add('vehicle', vehicle.id, vehicle.plate, vehicle.label) end end
    for _, entry in ipairs(Evidence.find(text, 4) or {}) do add('evidence', entry.id, entry.number, entry.label) end
    local ok, rows = DB.run('query', "SELECT id, title FROM police_reports WHERE job = 'police' AND deleted_at IS NULL AND title LIKE ? ORDER BY id DESC LIMIT 4", { Records.like(text) })
    for _, row in ipairs(ok and rows or {}) do add('report', row.id, row.title, 'Bericht Nr. ' .. row.id) end
    return list
end)
