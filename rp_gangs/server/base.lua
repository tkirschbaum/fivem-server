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
    print('^1[rp_gangs] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false, 'database_error'
end

function DB.start()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    for _, sql in ipairs({
        [[CREATE TABLE IF NOT EXISTS factions (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            name VARCHAR(40) NOT NULL,
            color VARCHAR(12) NOT NULL,
            message VARCHAR(300) NOT NULL DEFAULT '',
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            deleted_at TIMESTAMP NULL DEFAULT NULL
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS faction_ranks (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            faction_id INT UNSIGNED NOT NULL,
            level TINYINT UNSIGNED NOT NULL,
            label VARCHAR(40) NOT NULL,
            rights VARCHAR(200) NOT NULL DEFAULT '',
            boss TINYINT UNSIGNED NOT NULL DEFAULT 0,
            CONSTRAINT fk_faction_ranks_faction FOREIGN KEY (faction_id) REFERENCES factions (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS faction_members (
            character_id INT UNSIGNED NOT NULL PRIMARY KEY,
            faction_id INT UNSIGNED NOT NULL,
            rank_id INT UNSIGNED NOT NULL,
            name VARCHAR(100) NOT NULL,
            joined_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            seen_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            CONSTRAINT fk_faction_members_character FOREIGN KEY (character_id) REFERENCES characters (id),
            CONSTRAINT fk_faction_members_faction FOREIGN KEY (faction_id) REFERENCES factions (id),
            CONSTRAINT fk_faction_members_rank FOREIGN KEY (rank_id) REFERENCES faction_ranks (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS faction_places (
            faction_id INT UNSIGNED NOT NULL,
            kind VARCHAR(12) NOT NULL,
            x DOUBLE NOT NULL, y DOUBLE NOT NULL, z DOUBLE NOT NULL,
            PRIMARY KEY (faction_id, kind),
            CONSTRAINT fk_faction_places_faction FOREIGN KEY (faction_id) REFERENCES factions (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS faction_lockers (
            faction_id INT UNSIGNED NOT NULL,
            character_id INT UNSIGNED NOT NULL,
            number SMALLINT UNSIGNED NOT NULL,
            broken TINYINT UNSIGNED NOT NULL DEFAULT 0,
            PRIMARY KEY (faction_id, character_id),
            UNIQUE KEY ux_faction_lockers_number (faction_id, number),
            CONSTRAINT fk_faction_lockers_faction FOREIGN KEY (faction_id) REFERENCES factions (id),
            CONSTRAINT fk_faction_lockers_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- Gebiete. Zeiten in Sekunden seit 1970, paid_on: Tag der letzten Einnahme
        [[CREATE TABLE IF NOT EXISTS faction_areas (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            name VARCHAR(40) NOT NULL,
            income INT UNSIGNED NOT NULL,
            labs VARCHAR(100) NOT NULL DEFAULT '',
            points TEXT NOT NULL,
            owner_id INT UNSIGNED NULL DEFAULT NULL,
            protected_until INT UNSIGNED NOT NULL DEFAULT 0,
            active_at INT UNSIGNED NOT NULL DEFAULT 0,
            paid_on VARCHAR(10) NOT NULL DEFAULT '',
            deleted_at TIMESTAMP NULL DEFAULT NULL,
            CONSTRAINT fk_faction_areas_owner FOREIGN KEY (owner_id) REFERENCES factions (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- result: '' angekündigt oder läuft, 'won', 'lost', 'void' ausgefallen
        [[CREATE TABLE IF NOT EXISTS faction_attacks (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            area_id INT UNSIGNED NOT NULL,
            attacker_id INT UNSIGNED NOT NULL,
            defender_id INT UNSIGNED NULL DEFAULT NULL,
            starts_at INT UNSIGNED NOT NULL,
            result VARCHAR(6) NOT NULL DEFAULT '',
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_faction_attacks_result (result),
            CONSTRAINT fk_faction_attacks_area FOREIGN KEY (area_id) REFERENCES faction_areas (id),
            CONSTRAINT fk_faction_attacks_attacker FOREIGN KEY (attacker_id) REFERENCES factions (id),
            CONSTRAINT fk_faction_attacks_defender FOREIGN KEY (defender_id) REFERENCES factions (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- Labore: eines je Gebiet. Der Besitzer ist der des Gebiets.
        [[CREATE TABLE IF NOT EXISTS faction_labs (
            area_id INT UNSIGNED NOT NULL PRIMARY KEY,
            kind VARCHAR(12) NOT NULL,
            code CHAR(4) NOT NULL,
            locked TINYINT UNSIGNED NOT NULL DEFAULT 1,
            guarded_until INT UNSIGNED NOT NULL DEFAULT 0,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            CONSTRAINT fk_faction_labs_area FOREIGN KEY (area_id) REFERENCES faction_areas (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS faction_batches (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            area_id INT UNSIGNED NOT NULL,
            slot TINYINT UNSIGNED NOT NULL,
            ready_at INT UNSIGNED NOT NULL,
            amount SMALLINT UNSIGNED NOT NULL,
            quality TINYINT UNSIGNED NOT NULL DEFAULT 0,
            UNIQUE KEY ux_faction_batches_slot (area_id, slot),
            CONSTRAINT fk_faction_batches_area FOREIGN KEY (area_id) REFERENCES faction_areas (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        'ALTER TABLE faction_batches ADD COLUMN IF NOT EXISTS quality TINYINT UNSIGNED NOT NULL DEFAULT 0', -- kam mit 1.5.0
        -- Von Admins versetzte Orte: Eingänge, Stellen in den Laboren, Händler
        [[CREATE TABLE IF NOT EXISTS faction_spots (
            id VARCHAR(24) NOT NULL PRIMARY KEY,
            x DOUBLE NOT NULL, y DOUBLE NOT NULL, z DOUBLE NOT NULL, h DOUBLE NOT NULL
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- Gewaschenes Geld je Person und Tag
        [[CREATE TABLE IF NOT EXISTS faction_wash (
            character_id INT UNSIGNED NOT NULL,
            day VARCHAR(10) NOT NULL,
            amount INT UNSIGNED NOT NULL,
            PRIMARY KEY (character_id, day),
            CONSTRAINT fk_faction_wash_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- Deckname im Gruppenchat
        [[CREATE TABLE IF NOT EXISTS faction_aliases (
            character_id INT UNSIGNED NOT NULL PRIMARY KEY,
            faction_id INT UNSIGNED NOT NULL,
            alias VARCHAR(20) NOT NULL,
            UNIQUE KEY ux_faction_aliases (faction_id, alias),
            CONSTRAINT fk_faction_aliases_character FOREIGN KEY (character_id) REFERENCES characters (id),
            CONSTRAINT fk_faction_aliases_faction FOREIGN KEY (faction_id) REFERENCES factions (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- Den Absender kennt nur die Datenbank. An die Spieler geht nur der Deckname.
        [[CREATE TABLE IF NOT EXISTS faction_chat (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            faction_id INT UNSIGNED NOT NULL,
            character_id INT UNSIGNED NOT NULL,
            alias VARCHAR(20) NOT NULL,
            text VARCHAR(300) NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_faction_chat_faction (faction_id, id),
            KEY ix_faction_chat_created (created_at),
            CONSTRAINT fk_faction_chat_faction FOREIGN KEY (faction_id) REFERENCES factions (id),
            CONSTRAINT fk_faction_chat_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- kind: 'stash' Lagerbuch (item, amount), 'event' Aktivität (text)
        [[CREATE TABLE IF NOT EXISTS faction_log (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            faction_id INT UNSIGNED NOT NULL,
            kind VARCHAR(10) NOT NULL,
            name VARCHAR(100) NOT NULL DEFAULT '',
            item VARCHAR(40) NOT NULL DEFAULT '',
            amount INT NOT NULL DEFAULT 0,
            text VARCHAR(200) NOT NULL DEFAULT '',
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_faction_log_faction (faction_id, kind, id),
            KEY ix_faction_log_created (created_at),
            CONSTRAINT fk_faction_log_faction FOREIGN KEY (faction_id) REFERENCES factions (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    }) do while not DB.run('query', sql) do Wait(5000) end end
end

function Notice(src, text, isError) TriggerClientEvent('rp_inventory:client:notice', src, { text = text, error = isError == true }) end

function Position(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped), ped
end

function Near(src, place, reach)
    local at = Position(src)
    return at ~= nil and place ~= nil and GetPlayerRoutingBucket(src) == 0
        and math.sqrt((at.x - place.x) ^ 2 + (at.y - place.y) ^ 2 + (at.z - place.z) ^ 2) <= (reach or Config.Reach)
end

local function canAct(src)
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

-- Anfragen vom Client: fn(src, charakterId, ...). Je Spieler läuft immer nur eine.
-- level: 'any' jeder Spieler, 'member' Mitglied einer Fraktion, 'admin' Verwaltung.
-- Bei 'member' kommt nach der charakterId noch faction, member.
Do = {}
local working, changing = {}, false

function IsAdmin(src) return IsPlayerAceAllowed(src, 'command.' .. Config.Command) == true or IsPlayerAceAllowed(src, 'command.' .. Config.Command) == 1 end

-- Änderungen an Fraktionen laufen nacheinander. So gilt beim Schreiben noch, was vorher geprüft wurde.
local function alone(fn, ...)
    while changing do Wait(10) end
    changing = true
    local result = table.pack(pcall(fn, ...))
    changing = false
    return result
end

local function register(level, name, fn, run)
    Core.RegisterCallback('rp_gangs:' .. name, function(src, ...)
        if not DB.ready then return false, 'not_loaded' end
        if not CharacterId(src) then return false, 'not_loaded' end
        if level == 'admin' then
            if not IsAdmin(src) then return false, 'no_right' end
        elseif not canAct(src) then
            return false, 'not_now'
        end
        if working[src] then return false, 'busy' end
        working[src] = true
        local result = run(function(...)
            local id = CharacterId(src) -- nach dem Anstellen noch da?
            if not id then return false, 'not_loaded' end
            if level ~= 'member' then return fn(src, id, ...) end
            local faction = Factions.of(id)
            if not faction then return false, 'no_faction' end
            return fn(src, id, faction, faction.members[id], ...)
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
    if not result[1] then print('^1[rp_gangs] ' .. tostring(result[2]) .. '^7') end
    return table.unpack(result, 2, result.n)
end

AddEventHandler('playerDropped', function() working[source] = nil end)
