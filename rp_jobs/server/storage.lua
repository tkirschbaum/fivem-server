-- Datenbank. Geld, das noch aussteht, steht sofort hier, damit es einen Absturz überlebt.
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
    print('^1[rp_jobs] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false, 'database_error'
end

-- Arbeitet Aufträge mit demselben Schlüssel der Reihe nach ab. Wartet auf das Ergebnis.
local queues = {}
function DB.serial(key, fn)
    while queues[key] do Wait(0) end
    queues[key] = true
    local result = table.pack(pcall(fn))
    queues[key] = nil
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end

local TABLES = {
    [[CREATE TABLE IF NOT EXISTS job_members (
        character_id INT UNSIGNED NOT NULL PRIMARY KEY,
        job VARCHAR(30) NULL,
        grade INT UNSIGNED NOT NULL DEFAULT 1,
        pending INT UNSIGNED NOT NULL DEFAULT 0,
        deposit INT UNSIGNED NOT NULL DEFAULT 0,
        deposit_account VARCHAR(10) NOT NULL DEFAULT 'bank',
        since TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        KEY ix_job_members_job (job),
        CONSTRAINT fk_job_members_character FOREIGN KEY (character_id) REFERENCES characters (id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS job_experience (
        character_id INT UNSIGNED NOT NULL,
        job VARCHAR(30) NOT NULL,
        seconds INT UNSIGNED NOT NULL DEFAULT 0,
        PRIMARY KEY (character_id, job),
        CONSTRAINT fk_job_experience_character FOREIGN KEY (character_id) REFERENCES characters (id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS job_accounts (
        job VARCHAR(30) NOT NULL PRIMARY KEY,
        balance BIGINT UNSIGNED NOT NULL DEFAULT 0
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS job_account_log (
        id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        job VARCHAR(30) NOT NULL,
        delta BIGINT NOT NULL,
        balance BIGINT UNSIGNED NOT NULL,
        reason VARCHAR(100) NOT NULL,
        character_id INT UNSIGNED NULL,
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        KEY ix_job_account_log_job (job, id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
}

-- Wartet, bis alle Tabellen da sind.
function DB.start()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    for _, statement in ipairs(TABLES) do while not DB.run('query', statement) do Wait(5000) end end
    DB.ready = true
end

function DB.member(characterId)
    local ok, row = DB.run('single', 'SELECT job, grade, pending, deposit FROM job_members WHERE character_id = ?', { characterId })
    if not ok then return false, row end
    return row or { grade = 1, pending = 0, deposit = 0 }
end

function DB.setJob(characterId, job, grade)
    return DB.run('query', 'INSERT INTO job_members (character_id, job, grade) VALUES (?, NULLIF(?, \'\'), ?) ON DUPLICATE KEY UPDATE job = VALUES(job), grade = VALUES(grade), since = CURRENT_TIMESTAMP', { characterId, job or '', grade }) -- keine Lücke in der Liste, daher '' statt nil
end

function DB.experience(characterId)
    local ok, rows = DB.run('query', 'SELECT job, seconds FROM job_experience WHERE character_id = ?', { characterId })
    if not ok then return false, rows end
    local result = {}
    for _, row in ipairs(rows or {}) do result[row.job] = tonumber(row.seconds) or 0 end
    return result
end
