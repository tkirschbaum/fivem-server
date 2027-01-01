-- Datenbank. Im Spiel gilt der Stand im Arbeitsspeicher, die Datenbank folgt sofort.
Storage = {}
local dirty, writing = {}, {}
local RESOURCE = GetCurrentResourceName()

function Storage.db(method, sql, params)
    local p = promise.new()
    local called, callError = pcall(function()
        exports.oxmysql[method](nil, sql, params, function(result, err)
            if err then p:reject(err) else p:resolve(result) end
        end, RESOURCE, true)
    end)
    local ok, result = false, callError
    if called then ok, result = pcall(Citizen.Await, p) end
    if ok then return true, result end
    return false, tostring(result)
end

local function report(err) print('^1[rp_vehicles] Datenbankfehler: ' .. tostring(err) .. '^7') end

local function encode(rec)
    return json.encode({
        props = rec.props, condition = rec.condition, fuel = rec.fuel, position = rec.position, idle = rec.idle,
        fee = rec.fee, reason = rec.reason, locked = rec.locked,
    })
end

local function queries(records)
    local list = {}
    for id, rec in pairs(records) do
        list[#list + 1] = {
            query = 'UPDATE vehicles SET character_id = ?, lock_version = ?, state = ?, data = ? WHERE id = ?',
            values = { rec.owner, rec.lock, rec.state, encode(rec), id },
        }
    end
    return list
end

-- later: Position, Tank und Schäden während der Fahrt, wird gesammelt gespeichert
function Storage.touch(rec, later)
    if rec.deleted or rec.service then return end -- Dienstfahrzeuge stehen nicht in der Datenbank
    if later then rec.later = true else rec.later = nil dirty[rec.id] = rec end
end

function Storage.forget(rec) dirty[rec.id], rec.later = nil, nil end

local function writeAll()
    if next(dirty) == nil then return true end
    writing, dirty = dirty, {}
    local ok, committed = Storage.db('transaction', queries(writing), {})
    if not ok or not committed then
        report(ok and 'Speichern abgelehnt' or committed)
        for id, rec in pairs(writing) do if not rec.deleted then dirty[id] = dirty[id] or rec end end
    end
    writing = {}
    return ok and committed
end

function Storage.insert(owner, model, plate, rec)
    return Storage.db('insert', 'INSERT INTO vehicles (character_id, model, plate, state, data) VALUES (?, ?, ?, ?, ?)', { owner, model, plate, rec.state, encode(rec) })
end

function Storage.delete(id)
    return Storage.db('update', 'UPDATE vehicles SET deleted_at = CURRENT_TIMESTAMP WHERE id = ?', { id })
end

-- Wartet, bis alle Fahrzeuge geladen sind. Liefert die Zeilen aus der Datenbank.
function Storage.start()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    while true do
        local ok, err = Storage.db('query', [[CREATE TABLE IF NOT EXISTS vehicles (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            character_id INT UNSIGNED NOT NULL,
            model VARCHAR(40) NOT NULL,
            plate VARCHAR(8) NOT NULL,
            lock_version INT UNSIGNED NOT NULL DEFAULT 1,
            state VARCHAR(10) NOT NULL DEFAULT 'garage',
            data LONGTEXT NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            deleted_at TIMESTAMP NULL DEFAULT NULL,
            UNIQUE KEY uq_vehicles_plate (plate),
            KEY ix_vehicles_character (character_id, deleted_at),
            CONSTRAINT fk_vehicles_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]], {})
        local rows
        if ok then ok, rows = Storage.db('query', 'SELECT id, character_id, model, plate, lock_version, state, data FROM vehicles WHERE deleted_at IS NULL', {}) end
        if ok then return rows end
        report(rows or err)
        Wait(5000)
    end
end

function Storage.loop()
    CreateThread(function()
        while true do Wait(writeAll() and 100 or 5000) end
    end)
    CreateThread(function()
        while true do
            Wait(30000)
            for _, rec in pairs(Vehicles.all) do if rec.later then Storage.touch(rec) end end
        end
    end)
end

-- Beim Stoppen sofort absenden, danach läuft hier nichts mehr weiter.
function Storage.flushNow()
    for id, rec in pairs(Vehicles.all) do if rec.later then dirty[id] = rec end end
    for id, rec in pairs(writing) do if not rec.deleted then dirty[id] = dirty[id] or rec end end
    if next(dirty) == nil then return end
    pcall(function() exports.oxmysql:transaction(queries(dirty), {}, function() end, RESOURCE, true) end)
end
