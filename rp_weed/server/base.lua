-- Gemeinsames: Datenbank, Prüfungen, Anfragen
DB = { ready = false }
local RESOURCE = GetCurrentResourceName()
Tasks = {} -- [src] = { action, pot, at, max } laufendes Minispiel
local busy, rest = {}, {} -- [src]: laufende Anfrage, frühester nächster Handgriff

function DB.run(method, sql, params)
    local p = promise.new()
    local called, callError = pcall(function()
        exports.oxmysql[method](nil, sql, params or {}, function(result, err)
            if err then p:reject(err) else p:resolve(result) end
        end, RESOURCE, true)
    end)
    local ok, result = false, callError
    if called then ok, result = pcall(Citizen.Await, p) end
    if ok then return true, result end
    print('^1[rp_weed] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false, 'database_error'
end

function DB.start()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    -- checked_at: Sekunden seit 1970, für diesen Zeitpunkt gelten die übrigen Werte
    return DB.run('query', [[CREATE TABLE IF NOT EXISTS weed_pots (
        id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        character_id INT UNSIGNED NULL DEFAULT NULL,
        bucket INT UNSIGNED NOT NULL,
        x DOUBLE NOT NULL, y DOUBLE NOT NULL, z DOUBLE NOT NULL, h DOUBLE NOT NULL,
        planted TINYINT UNSIGNED NOT NULL DEFAULT 0,
        goal INT UNSIGNED NOT NULL DEFAULT 0,
        grown INT UNSIGNED NOT NULL DEFAULT 0,
        water INT UNSIGNED NOT NULL DEFAULT 0,
        dry INT UNSIGNED NOT NULL DEFAULT 0,
        lost INT UNSIGNED NOT NULL DEFAULT 0,
        idle INT UNSIGNED NOT NULL DEFAULT 0,
        checked_at INT UNSIGNED NOT NULL,
        KEY ix_weed_pots_bucket (bucket),
        CONSTRAINT fk_weed_pots_character FOREIGN KEY (character_id) REFERENCES characters (id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
end

-- Wo jemand steht und ob er gerade etwas tun darf
function Standing(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetEntityHealth(ped) <= 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return nil end
    if exports.rp_inventory:IsRestrained(src) then return nil end
    if GetResourceState('rp_emergency') == 'started' and exports.rp_emergency:IsJailed(src) then return nil end
    return GetEntityCoords(ped), GetPlayerRoutingBucket(src)
end

function Distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

-- fn(src, charakterId, ...). Je Spieler läuft eine Anfrage, und zwischen zwei Handgriffen vergeht Zeit.
-- quick: ohne Pause danach, zum Beispiel beim Beginn eines Minispiels
function Callback(name, fn, quick)
    Core.RegisterCallback('rp_weed:' .. name, function(src, ...)
        if not DB.ready then return false, 'not_ready' end
        if busy[src] or rest[src] and GetGameTimer() < rest[src] then return false, 'busy' end
        local character = Core.GetCharacter(src)
        if not character then return false, 'no_character' end
        busy[src] = true
        local result = table.pack(pcall(fn, src, character.id, ...))
        busy[src] = nil
        if not result[1] then error(result[2], 0) end
        if result[2] and not quick then rest[src] = GetGameTimer() + Config.WorkSeconds * 1000 - 300 end
        return table.unpack(result, 2, result.n)
    end)
end

AddEventHandler('playerDropped', function() busy[source], rest[source], Tasks[source] = nil, nil, nil end)
