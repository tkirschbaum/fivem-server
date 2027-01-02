-- Datenbank. Die Rufnummer ist überall der Schlüssel.
DB = { ready = false }
local RESOURCE = GetCurrentResourceName()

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
    print('^1[rp_phone] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false
end

-- Alle liefern erst true oder false, dann das Ergebnis.
for _, method in ipairs({ 'query', 'single', 'scalar', 'insert', 'update' }) do
    DB[method] = function(sql, params) return run(method, sql, params) end
end

function DB.int(value) return math.tointeger(tonumber(value)) end

local TABLES = {
    [[CREATE TABLE IF NOT EXISTS phones (
        number INT UNSIGNED NOT NULL PRIMARY KEY,
        device VARCHAR(40) NOT NULL,
        character_id INT UNSIGNED NOT NULL,
        code CHAR(64) NULL,
        settings VARCHAR(500) NOT NULL DEFAULT '{}',
        seen_call BIGINT UNSIGNED NOT NULL DEFAULT 0,
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        KEY ix_phones_character (character_id),
        CONSTRAINT fk_phones_character FOREIGN KEY (character_id) REFERENCES characters (id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS phone_contacts (
        id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        phone INT UNSIGNED NOT NULL,
        name VARCHAR(40) NOT NULL,
        number INT UNSIGNED NOT NULL,
        UNIQUE KEY uq_phone_contacts (phone, number),
        CONSTRAINT fk_phone_contacts_phone FOREIGN KEY (phone) REFERENCES phones (number)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    -- sender und receiver können auch Dienste sein, deshalb kein Verweis auf phones
    [[CREATE TABLE IF NOT EXISTS phone_messages (
        id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        sender INT UNSIGNED NOT NULL,
        receiver INT UNSIGNED NOT NULL,
        text VARCHAR(500) NOT NULL,
        x FLOAT NULL,
        y FLOAT NULL,
        is_read TINYINT UNSIGNED NOT NULL DEFAULT 0,
        sender_deleted TINYINT UNSIGNED NOT NULL DEFAULT 0,
        receiver_deleted TINYINT UNSIGNED NOT NULL DEFAULT 0,
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        KEY ix_phone_messages_sender (sender, receiver, id),
        KEY ix_phone_messages_receiver (receiver, sender, id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS phone_calls (
        id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        caller INT UNSIGNED NOT NULL,
        callee INT UNSIGNED NOT NULL,
        hidden TINYINT UNSIGNED NOT NULL DEFAULT 0,
        answered TINYINT UNSIGNED NOT NULL DEFAULT 0,
        seconds INT UNSIGNED NOT NULL DEFAULT 0,
        caller_deleted TINYINT UNSIGNED NOT NULL DEFAULT 0,
        callee_deleted TINYINT UNSIGNED NOT NULL DEFAULT 0,
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        KEY ix_phone_calls_caller (caller, id),
        KEY ix_phone_calls_callee (callee, id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[ALTER TABLE phone_contacts ADD COLUMN IF NOT EXISTS favorite TINYINT UNSIGNED NOT NULL DEFAULT 0]], -- seit 2.0.0
}

function DB.start()
    while not Core.IsReady() do Wait(200) end
    for _, sql in ipairs(TABLES) do
        while not DB.query(sql) do Wait(10000) end
    end
    DB.ready = true
end
