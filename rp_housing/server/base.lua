-- Gemeinsames: Datenbank, Prüfungen, Anfragen
DB = { ready = false }
local RESOURCE = GetCurrentResourceName()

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
    print('^1[rp_housing] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false, 'database_error'
end

function DB.start()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    for _, sql in ipairs({
        -- Wer welche Wohnung oder welches Haus hat. Nur eine Zeile je Ort ist 'active'.
        -- status: 'pending' wird bezahlt, 'active', 'ended' vorbei, 'evicted' vorbei und Sachen liegen noch bereit
        -- payout: Betrag bei Rückgabe an den Staat, paid: schon überwiesen. previous_id: Vorbesitzer beim Verkauf an Spieler
        [[CREATE TABLE IF NOT EXISTS housing_tenures (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            place VARCHAR(40) NOT NULL,
            character_id INT UNSIGNED NOT NULL,
            kind VARCHAR(4) NOT NULL,
            status VARCHAR(8) NOT NULL DEFAULT 'pending',
            price INT UNSIGNED NOT NULL,
            lock_no INT UNSIGNED NOT NULL DEFAULT 1,
            due_at INT UNSIGNED NOT NULL DEFAULT 0,
            alarm TINYINT UNSIGNED NOT NULL DEFAULT 0,
            robbed_at INT UNSIGNED NOT NULL DEFAULT 0,
            sealed VARCHAR(200) NOT NULL DEFAULT '',
            payout INT UNSIGNED NOT NULL DEFAULT 0,
            paid TINYINT UNSIGNED NOT NULL DEFAULT 1,
            previous_id INT UNSIGNED NULL DEFAULT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            ended_at INT UNSIGNED NOT NULL DEFAULT 0,
            KEY ix_housing_tenures_status (status),
            CONSTRAINT fk_housing_tenures_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS housing_members (
            tenure_id INT UNSIGNED NOT NULL,
            character_id INT UNSIGNED NOT NULL,
            PRIMARY KEY (tenure_id, character_id),
            CONSTRAINT fk_housing_members_tenure FOREIGN KEY (tenure_id) REFERENCES housing_tenures (id),
            CONSTRAINT fk_housing_members_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- Outfits hängen am Charakter. worn: trägt er gerade selbst, hängt also nicht im Schrank
        [[CREATE TABLE IF NOT EXISTS housing_outfits (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            character_id INT UNSIGNED NOT NULL,
            name VARCHAR(40) NOT NULL,
            clothes TEXT NOT NULL,
            worn TINYINT UNSIGNED NOT NULL DEFAULT 0,
            KEY ix_housing_outfits_character (character_id),
            CONSTRAINT fk_housing_outfits_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- kind: 'break' Einbruch (alarm: gemeldet), 'search' Durchsuchung, 'seal', 'unseal'
        [[CREATE TABLE IF NOT EXISTS housing_log (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            tenure_id INT UNSIGNED NOT NULL,
            kind VARCHAR(8) NOT NULL,
            character_id INT UNSIGNED NOT NULL,
            name VARCHAR(100) NOT NULL,
            text VARCHAR(200) NOT NULL DEFAULT '',
            alarm TINYINT UNSIGNED NOT NULL DEFAULT 0,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_housing_log_tenure (tenure_id, id),
            CONSTRAINT fk_housing_log_tenure FOREIGN KEY (tenure_id) REFERENCES housing_tenures (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- Im Spiel korrigierte Orte. owner: 'door:<id>' oder 'room:<id>', kind: 'door', 'exit', 'stash', 'wardrobe'
        [[CREATE TABLE IF NOT EXISTS housing_points (
            owner VARCHAR(40) NOT NULL,
            kind VARCHAR(10) NOT NULL,
            x DOUBLE NOT NULL, y DOUBLE NOT NULL, z DOUBLE NOT NULL, h DOUBLE NOT NULL,
            PRIMARY KEY (owner, kind)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    }) do while not DB.run('query', sql) do Wait(5000) end end
end

function Notice(src, text, isError) TriggerClientEvent('rp_inventory:client:notice', src, { text = text, error = isError == true }) end

function Position(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped), ped
end

function Distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

-- bucket: die Dimension, in der er stehen muss, ohne Angabe draußen
function Near(src, place, reach, bucket)
    local at = Position(src)
    return at ~= nil and place ~= nil and GetPlayerRoutingBucket(src) == (bucket or 0) and Distance(at, place) <= (reach or Config.Reach)
end

function CanAct(src)
    local _, ped = Position(src)
    if not ped or GetEntityHealth(ped) <= 0 or exports.rp_inventory:IsRestrained(src) then return false end
    return GetResourceState('rp_emergency') ~= 'started' or not exports.rp_emergency:IsJailed(src)
end

function CharacterId(src)
    local character = Core.GetCharacter(src)
    return character and character.id or nil, character and character.name
end

-- Text vom Spieler: Leerzeichen außen weg, Länge in Zeichen. Liefert nil, wenn er nicht passt.
function CleanText(text, low, high)
    if type(text) ~= 'string' or #text > high * 4 then return nil end
    text = text:gsub('%c', ' '):gsub('%s+', ' '):match('^%s*(.-)%s*$')
    local length = utf8.len(text)
    return length and length >= low and length <= high and text or nil
end

-- Für die Suche mit LIKE, Platzhalter des Spielers zählen als Text
function Like(text) return '%' .. text:gsub('[\\%%_]', '\\%0') .. '%' end

-- Anfragen vom Client: fn(src, charakterId, ...). Je Spieler läuft immer nur eine.
-- level: 'any' jeder Spieler, 'admin' Verwaltung
Do = {}
local working, changing = {}, false

function IsAdmin(src) return IsPlayerAceAllowed(src, 'command.' .. Config.Command) == true or IsPlayerAceAllowed(src, 'command.' .. Config.Command) == 1 end

-- Änderungen laufen nacheinander. So gilt beim Schreiben noch, was vorher geprüft wurde.
local function alone(fn, ...)
    while changing do Wait(10) end
    changing = true
    local result = table.pack(pcall(fn, ...))
    changing = false
    return result
end

local function register(level, name, fn, run)
    Core.RegisterCallback('rp_housing:' .. name, function(src, ...)
        if not DB.ready then return false, 'not_loaded' end
        if not CharacterId(src) then return false, 'not_loaded' end
        if level == 'admin' then
            if not IsAdmin(src) then return false, 'no_right' end
        elseif not CanAct(src) then
            return false, 'not_now'
        end
        if working[src] then return false, 'busy' end
        working[src] = true
        local result = run(function(...)
            local id = CharacterId(src) -- nach dem Anstellen noch da?
            if not id then return false, 'not_loaded' end
            return fn(src, id, ...)
        end, ...)
        working[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end

function Do.read(level, name, fn) register(level, name, fn, function(call, ...) return table.pack(pcall(call, ...)) end) end
function Do.change(level, name, fn) register(level, name, fn, alone) end
-- Änderung ohne Anfrage, zum Beispiel aus einer Schleife
function Do.alone(fn, ...)
    local result = alone(fn, ...)
    if not result[1] then print('^1[rp_housing] ' .. tostring(result[2]) .. '^7') end
    return table.unpack(result, 2, result.n)
end

AddEventHandler('playerDropped', function() working[source] = nil end)
