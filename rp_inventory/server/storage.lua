-- Speichern und Laden. Im Spiel gilt immer der Stand im Arbeitsspeicher, die Datenbank folgt sofort.
-- Es schreibt immer nur ein Ablauf. Was zusammen geändert wurde, landet zusammen in einer Transaktion,
-- damit ein Item bei einem Absturz weder doppelt noch halb verschoben ist.
Storage = { ready = false }

local dirty, writing = {}, {}
local RESOURCE = GetCurrentResourceName()

local function db(method, sql, params)
    local p = promise.new()
    local called, callError = pcall(function()
        exports.oxmysql[method](nil, sql, params, function(result, err)
            if err then p:reject(err) else p:resolve(result) end
        end, RESOURCE, true)
    end)
    local ok, result = false, callError
    if called then ok, result = pcall(Citizen.Await, p) end
    if ok then return true, result end
    print('^1[rp_inventory] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false
end

-- Plätze mit Lücken als Liste, denn JSON kennt keine Listen mit Lücken.
function Storage.pack(list)
    local result = {}
    for slot, item in pairs(list) do
        result[#result + 1] = {
            slot = slot, id = item.id, name = item.name, count = item.count, meta = item.meta,
            items = item.items and Storage.pack(item.items) or nil,
        }
    end
    return result
end

function Storage.unpack(list)
    local result = {}
    for _, entry in ipairs(list or {}) do
        -- Aus items.lua entfernte Items bleiben gespeichert, solange sie niemand anfasst: siehe Inv.def
        result[math.tointeger(entry.slot) or entry.slot] = {
            id = entry.id, name = entry.name, count = math.tointeger(entry.count) or 1, meta = entry.meta or {},
            items = entry.items and Storage.unpack(entry.items) or Items[entry.name] and Items[entry.name].slots and {} or nil,
        }
    end
    return result
end

local function encode(root)
    if root.kind == 'stash' then return json.encode({ items = Storage.pack(root.items) }) end
    local quick = {}
    for slot, entry in pairs(root.quick) do quick[#quick + 1] = { slot = slot, id = entry.id, name = entry.name } end
    return json.encode({
        equip = Storage.pack(root.equip), pockets = Storage.pack(root.pockets), keys = Storage.pack(root.keys), quick = quick, clothed = root.clothed,
    })
end

local function queries(roots)
    local list = {}
    for _, root in pairs(roots) do
        list[#list + 1] = {
            query = 'INSERT INTO inventories (id, character_id, data) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)',
            -- 0 statt nil, denn eine Lücke in der Liste würde die Werte verschieben
            values = { root.key, root.characterId or 0, encode(root) },
        }
    end
    return list
end

-- later: unwichtige Änderung (Schuss, Weste), wird gesammelt gespeichert
function Storage.touch(root, later)
    if not root.key then return end -- Abgelegtes am Boden wird nicht gespeichert
    if later then root.later = true else dirty[root.key] = root end
end

function Storage.isClean(root) return dirty[root.key] == nil and writing[root.key] == nil end

local function writeAll()
    if next(dirty) == nil then return true end
    writing, dirty = dirty, {}
    local ok, committed = db('transaction', queries(writing), {})
    if not ok or not committed then
        for key, root in pairs(writing) do dirty[key] = dirty[key] or root end
    end
    writing = {}
    return ok and committed
end

function Storage.load(key)
    local ok, text = db('scalar', 'SELECT data FROM inventories WHERE id = ?', { key })
    if not ok then return false end
    if not text then return true, nil end
    local decoded, data = pcall(json.decode, text)
    if not decoded or type(data) ~= 'table' then
        print(('^1[rp_inventory] Inventar %s ist beschädigt und wird nicht überschrieben.^7'):format(key))
        return false
    end
    return true, data
end

function Storage.delete(key)
    dirty[key] = nil
    while writing[key] do Wait(50) end
    dirty[key] = nil
    return (db('update', 'DELETE FROM inventories WHERE id = ?', { key }))
end

CreateThread(function()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    while not db('query', [[CREATE TABLE IF NOT EXISTS inventories (
        id VARCHAR(80) NOT NULL PRIMARY KEY,
        character_id INT UNSIGNED NOT NULL DEFAULT 0,
        data LONGTEXT NOT NULL,
        updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        KEY ix_inventories_character (character_id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]], {}) do Wait(5000) end
    Storage.ready = true
    print('^5[rp_inventory]^7 ^2Bereit.^7')
    while true do
        Wait(writeAll() and 50 or 5000)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= RESOURCE then return end
    for _, root in pairs(Inv.players) do dirty[root.key] = root end
    for key, root in pairs(writing) do dirty[key] = dirty[key] or root end
    if next(dirty) == nil then return end
    -- Sofort absenden, denn nach dem Stopp läuft hier nichts mehr weiter.
    pcall(function() exports.oxmysql:transaction(queries(dirty), {}, function() end, RESOURCE, true) end)
end)
