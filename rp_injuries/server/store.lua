-- Wer welche Verletzungen hat. Steht in der Datenbank, damit Abmelden nicht heilt.
Injuries = { all = {} } -- [src] = { characterId, list = { { id, kind, part, step, count, left } }, painUntil, dirty }
local RESOURCE = GetCurrentResourceName()
local ready, nextId = false, 0

local function run(method, sql, params)
    local p = promise.new()
    local called, callError = pcall(function()
        exports.oxmysql[method](nil, sql, params or {}, function(result, err)
            if err then p:reject(err) else p:resolve(result) end
        end, RESOURCE, true)
    end)
    local ok, result = false, callError
    if called then ok, result = pcall(Citizen.Await, p) end
    if ok then return true, result end
    print('^1[rp_injuries] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false
end

local function characterId(src)
    local character = Core.GetCharacter(src)
    return character and character.id or nil
end

local function save(entry)
    entry.dirty = nil
    local list = {}
    for index, injury in ipairs(entry.list) do list[index] = { kind = injury.kind, part = injury.part, step = injury.step, count = injury.count, left = injury.left } end
    local ok
    if #list == 0 then ok = run('update', 'DELETE FROM injuries WHERE character_id = ?', { entry.characterId })
    else ok = run('query', 'INSERT INTO injuries (character_id, data) VALUES (?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)', { entry.characterId, json.encode(list) }) end
    if not ok then entry.dirty = true end
end

-- Gespeichertes könnte aus einer älteren Fassung stammen.
local function valid(injury)
    local kind = type(injury) == 'table' and Config.Kinds[injury.kind]
    local step = kind and math.tointeger(injury.step)
    return step and Config.Parts[injury.part] and step >= 1 and step <= #kind.steps + 1
end

function Injuries.newId()
    nextId = nextId + 1
    return nextId
end

-- Der Spieler steht in der Welt, auch nach einem Neustart nur dieses Skripts.
RegisterNetEvent('rp_injuries:server:hello', function()
    local src = source
    while not ready do Wait(200) end
    local id = characterId(src)
    if not id then return end
    if Injuries.all[src] and Injuries.all[src].characterId == id then return Injuries.send(src) end
    local ok, row = run('single', 'SELECT data FROM injuries WHERE character_id = ?', { id })
    if not ok or characterId(src) ~= id or Injuries.all[src] and Injuries.all[src].characterId == id then return end
    local entry, decoded, data = { characterId = id, list = {} }, pcall(json.decode, row and row.data or '[]')
    for _, injury in ipairs(decoded and type(data) == 'table' and data or {}) do
        if valid(injury) then
            entry.list[#entry.list + 1] = { id = Injuries.newId(), kind = injury.kind, part = injury.part, step = math.tointeger(injury.step), count = math.tointeger(injury.count) or 1, left = tonumber(injury.left) }
        end
    end
    Injuries.all[src] = entry
    Injuries.send(src)
end)

local function leave(src)
    local entry = Injuries.all[src]
    Injuries.all[src] = nil
    if entry and entry.dirty then CreateThread(function() save(entry) end) end
end
AddEventHandler('rp_core:server:characterUnloaded', leave)
AddEventHandler('playerDropped', function() leave(source) end)

CreateThread(function()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    while not run('query', [[CREATE TABLE IF NOT EXISTS injuries (
        character_id INT UNSIGNED NOT NULL PRIMARY KEY,
        data TEXT NOT NULL,
        CONSTRAINT fk_injuries_character FOREIGN KEY (character_id) REFERENCES characters (id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]) do Wait(5000) end
    ready = true
    print('^5[rp_injuries]^7 ^2Bereit.^7')
    while true do
        Wait(10000)
        for _, entry in pairs(Injuries.all) do if entry.dirty then save(entry) end end
    end
end)
