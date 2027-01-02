-- Beweismittel: Was in der Asservatenkammer liegt, hat eine Nummer. Sie klebt am Gegenstand (meta.evidence) und steht im Polizeicomputer.
Evidence = {}
local STASH = 'dienst:police'

local function number(id) return ('BW-%05d'):format(id) end
local function idOf(text) return math.tointeger(tonumber(tostring(text or ''):upper():match('^%s*BW%W*(%d+)%s*$') or tostring(text or ''):match('^%s*(%d+)%s*$'))) end

-- Woran man den Gegenstand erkennt
local function info(item)
    local meta = item.meta
    if meta.serial then return 'Seriennummer ' .. meta.serial end
    if meta.plate then return 'Kennzeichen ' .. meta.plate end
    if meta.number then return 'Nummer ' .. meta.number end
    return meta.name and tostring(meta.name) or ''
end

local function note(id, src, change)
    DB.run('insert', 'INSERT INTO police_evidence_log (evidence_id, character_id, change_count) VALUES (?, NULLIF(?, 0), ?)', { id, src ~= 0 and CharacterId(src) or 0, change })
end

-- Vergleicht die Kammer mit der Liste: Neues bekommt eine Nummer, Fehlendes gilt als entnommen.
local function compare(src)
    local items = exports.rp_inventory:GetStashItems(STASH)
    local ok, rows = DB.run('query', 'SELECT id, count FROM police_evidence WHERE stored = 1')
    if not items or not ok then return end
    local there, fresh = {}, {}
    for _, item in ipairs(items) do
        local id = item.meta.evidence and idOf(item.meta.evidence)
        if id then there[id] = (there[id] or 0) + item.count else fresh[#fresh + 1] = item end
    end
    local known = {}
    for _, row in ipairs(rows or {}) do
        known[row.id] = true
        local now = there[row.id] or 0
        if now ~= row.count then
            DB.run('update', 'UPDATE police_evidence SET stored = ?, count = ? WHERE id = ?', { now > 0 and 1 or 0, now > 0 and now or row.count, row.id })
            note(row.id, src, now - row.count)
        end
    end
    for id, count in pairs(there) do
        if not known[id] and DB.run('update', 'UPDATE police_evidence SET stored = 1, count = ? WHERE id = ?', { count, id }) then note(id, src, count) end
    end
    for _, item in ipairs(fresh) do
        local made, id = DB.run('insert', 'INSERT INTO police_evidence (name, label, count, info) VALUES (?, ?, ?, ?)', { item.name, Trim(item.label, 80), item.count, Trim(info(item), 80) })
        if made then
            -- Inzwischen wieder herausgenommen: Dann gibt es auch keine Nummer.
            if exports.rp_inventory:SetStashItemMeta(STASH, item.id, { evidence = number(id) }) then
                note(id, src, item.count)
                if src ~= 0 then Notice(src, ('%s hat die Beweisnummer %s.'):format(item.label, number(id))) end
            else
                DB.run('update', 'DELETE FROM police_evidence WHERE id = ?', { id })
            end
        end
    end
end

-- Immer nur ein Vergleich gleichzeitig. Kommt währenddessen etwas dazu, läuft er danach noch einmal.
local running, again
function Evidence.sync(src)
    if not DB.ready then return end
    if running then again = { src } return end
    running = true
    repeat
        again = nil
        local ok, err = pcall(compare, src)
        if not ok then print('^1[rp_emergency] Beweismittel: ' .. tostring(err) .. '^7') end
        if again then src = again[1] end
    until not again
    running = false
end

AddEventHandler('rp_inventory:server:stashChanged', function(src, stash)
    if stash == STASH then CreateThread(function() Evidence.sync(src) end) end
end)
-- Was schon vor dieser Version in der Kammer lag, bekommt beim Start eine Nummer.
CreateThread(function()
    while not DB.ready or GetResourceState('rp_inventory') ~= 'started' do Wait(500) end
    Evidence.sync(0)
end)

local SELECT = "SELECT e.id, e.name, e.label, e.count, e.info, e.note, e.stored, DATE_FORMAT(e.created_at, '%d.%m.%Y, %H:%i') AS day FROM police_evidence e"
local function view(row)
    return { id = row.id, number = number(row.id), item = row.name, label = row.label, count = row.count, info = row.info, note = row.note, stored = tonumber(row.stored) == 1 or row.stored == true, day = row.day }
end

function Evidence.find(text, limit)
    text = Trim(text, 60)
    local sql, params = SELECT, {}
    if text ~= '' then
        local like = Records.like(text)
        sql, params = sql .. ' WHERE e.id = ? OR e.label LIKE ? OR e.info LIKE ? OR e.note LIKE ?', { idOf(text) or 0, like, like, like }
    end
    local ok, rows = DB.run('query', sql .. ' ORDER BY e.id DESC LIMIT ' .. (limit or 40), params)
    if not ok then return false, 'database_error' end
    local list = {}
    for index, row in ipairs(rows or {}) do list[index] = view(row) end
    return list
end

Do.on('police', 'mdt:evidence', function(_, _, _, text) return Evidence.find(text) end)

local function one(id)
    id = math.tointeger(tonumber(id))
    local ok, row = DB.run('single', SELECT .. ' WHERE e.id = ?', { id or 0 })
    if not ok then return nil, 'database_error' end
    if not row then return nil, 'evidence_gone' end
    return view(row)
end

Do.on('police', 'mdt:evidence:view', function(_, _, _, id)
    local result, err = one(id)
    if not result then return false, err end
    local _, log = DB.run('query', "SELECT l.change_count AS count, CONCAT(c.firstname, ' ', c.lastname) AS name, DATE_FORMAT(l.created_at, '%d.%m.%Y, %H:%i') AS day FROM police_evidence_log l LEFT JOIN characters c ON c.id = l.character_id WHERE l.evidence_id = ? ORDER BY l.id DESC LIMIT 20", { result.id })
    local _, reports = DB.run('query', "SELECT r.id, r.title, DATE_FORMAT(r.created_at, '%d.%m.%Y') AS day FROM police_report_evidence p JOIN police_reports r ON r.id = p.report_id WHERE p.evidence_id = ? AND r.deleted_at IS NULL ORDER BY r.id DESC LIMIT 20", { result.id })
    result.log, result.reports = type(log) == 'table' and log or {}, type(reports) == 'table' and reports or {}
    return result
end)

Do.on('police', 'mdt:evidence:note', function(_, _, _, id, text)
    local result, err = one(id)
    if not result then return false, err end
    if not DB.run('update', 'UPDATE police_evidence SET note = ? WHERE id = ?', { Trim(text, 300), result.id }) then return false, 'database_error' end
    return true
end)

function Evidence.ofReport(reportId)
    local ok, rows = DB.run('query', SELECT .. ' JOIN police_report_evidence p ON p.evidence_id = e.id WHERE p.report_id = ? ORDER BY e.id', { reportId })
    local list = {}
    for index, row in ipairs(ok and rows or {}) do list[index] = view(row) end
    return list
end

function Evidence.link(reportId, ids)
    DB.run('update', 'DELETE FROM police_report_evidence WHERE report_id = ?', { reportId })
    local count, seen = 0, {}
    for _, value in ipairs(type(ids) == 'table' and ids or {}) do
        local id = math.tointeger(tonumber(value))
        if id and not seen[id] and count < 20 then
            seen[id], count = true, count + 1
            DB.run('query', 'INSERT INTO police_report_evidence (report_id, evidence_id) SELECT ?, id FROM police_evidence WHERE id = ?', { reportId, id })
        end
    end
end
