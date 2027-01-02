-- Gemeinsames: Datenbank, Anfragen, Prüfungen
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
    print('^1[rp_emergency] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false, 'database_error'
end

function DB.start()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    for _, sql in ipairs({
        [[CREATE TABLE IF NOT EXISTS police_records (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            character_id INT UNSIGNED NOT NULL,
            officer_id INT UNSIGNED NOT NULL,
            kind VARCHAR(10) NOT NULL,
            reason VARCHAR(80) NOT NULL,
            amount INT UNSIGNED NOT NULL DEFAULT 0,
            paid TINYINT UNSIGNED NOT NULL DEFAULT 0,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_police_records_character (character_id),
            CONSTRAINT fk_police_records_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_jail (
            character_id INT UNSIGNED NOT NULL PRIMARY KEY,
            seconds INT UNSIGNED NOT NULL,
            reason VARCHAR(80) NOT NULL,
            CONSTRAINT fk_police_jail_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_reports (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            officer_id INT UNSIGNED NOT NULL,
            title VARCHAR(80) NOT NULL,
            body TEXT NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            deleted_at TIMESTAMP NULL DEFAULT NULL,
            CONSTRAINT fk_police_reports_officer FOREIGN KEY (officer_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_report_people (
            report_id INT UNSIGNED NOT NULL,
            character_id INT UNSIGNED NOT NULL,
            PRIMARY KEY (report_id, character_id),
            KEY ix_police_report_people_character (character_id),
            CONSTRAINT fk_police_report_people_report FOREIGN KEY (report_id) REFERENCES police_reports (id),
            CONSTRAINT fk_police_report_people_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_tickets (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            character_id INT UNSIGNED NOT NULL,
            officer_id INT UNSIGNED NOT NULL,
            reason VARCHAR(80) NOT NULL,
            note VARCHAR(300) NOT NULL DEFAULT '',
            amount INT UNSIGNED NOT NULL,
            status VARCHAR(10) NOT NULL DEFAULT 'open',
            announced TINYINT UNSIGNED NOT NULL DEFAULT 0,
            due_at DATETIME NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_police_tickets_character (character_id),
            KEY ix_police_tickets_due (status, due_at),
            CONSTRAINT fk_police_tickets_character FOREIGN KEY (character_id) REFERENCES characters (id),
            CONSTRAINT fk_police_tickets_officer FOREIGN KEY (officer_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_payments (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            character_id INT UNSIGNED NOT NULL,
            amount INT UNSIGNED NOT NULL,
            purpose VARCHAR(60) NOT NULL DEFAULT '',
            ticket_id INT UNSIGNED NULL,
            officer_id INT UNSIGNED NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_police_payments_ticket (ticket_id),
            CONSTRAINT fk_police_payments_character FOREIGN KEY (character_id) REFERENCES characters (id),
            CONSTRAINT fk_police_payments_ticket FOREIGN KEY (ticket_id) REFERENCES police_tickets (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_wanted (
            character_id INT UNSIGNED NOT NULL PRIMARY KEY,
            officer_id INT UNSIGNED NOT NULL,
            reason VARCHAR(80) NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            CONSTRAINT fk_police_wanted_character FOREIGN KEY (character_id) REFERENCES characters (id),
            CONSTRAINT fk_police_wanted_officer FOREIGN KEY (officer_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        -- Seit 1.9.0 teilen sich beide Berufe Zettel, Zahlungen und Berichte. Jeder sieht nur die eigenen.
        "ALTER TABLE police_tickets ADD COLUMN IF NOT EXISTS job VARCHAR(10) NOT NULL DEFAULT 'police'",
        "ALTER TABLE police_payments ADD COLUMN IF NOT EXISTS job VARCHAR(10) NOT NULL DEFAULT 'police'",
        "ALTER TABLE police_reports ADD COLUMN IF NOT EXISTS job VARCHAR(10) NOT NULL DEFAULT 'police'",
        -- Seit 1.12.0: mehrere Delikte auf einem Zettel, Lizenzen, Notizen, Fahrzeugfahndung, Beweismittel, Schilder
        "ALTER TABLE police_tickets MODIFY reason VARCHAR(200) NOT NULL",
        "ALTER TABLE police_records MODIFY reason VARCHAR(200) NOT NULL",
        "ALTER TABLE police_jail MODIFY reason VARCHAR(200) NOT NULL",
        [[CREATE TABLE IF NOT EXISTS police_licenses (
            character_id INT UNSIGNED NOT NULL PRIMARY KEY,
            issued_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            revoked TINYINT UNSIGNED NOT NULL DEFAULT 0,
            officer_id INT UNSIGNED NULL,
            CONSTRAINT fk_police_licenses_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_notes (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            kind VARCHAR(10) NOT NULL,
            ref INT UNSIGNED NOT NULL,
            officer_id INT UNSIGNED NOT NULL,
            text VARCHAR(300) NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_police_notes_ref (kind, ref),
            CONSTRAINT fk_police_notes_officer FOREIGN KEY (officer_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_wanted_vehicles (
            vehicle_id INT UNSIGNED NOT NULL PRIMARY KEY,
            plate VARCHAR(12) NOT NULL,
            label VARCHAR(60) NOT NULL,
            officer_id INT UNSIGNED NOT NULL,
            reason VARCHAR(80) NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            CONSTRAINT fk_police_wanted_vehicles_officer FOREIGN KEY (officer_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_evidence (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            name VARCHAR(50) NOT NULL,
            label VARCHAR(80) NOT NULL,
            count INT UNSIGNED NOT NULL,
            info VARCHAR(80) NOT NULL DEFAULT '',
            note VARCHAR(300) NOT NULL DEFAULT '',
            stored TINYINT UNSIGNED NOT NULL DEFAULT 1,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_police_evidence_stored (stored)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_evidence_log (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            evidence_id INT UNSIGNED NOT NULL,
            character_id INT UNSIGNED NULL,
            change_count INT NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_police_evidence_log_evidence (evidence_id),
            CONSTRAINT fk_police_evidence_log_evidence FOREIGN KEY (evidence_id) REFERENCES police_evidence (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_report_evidence (
            report_id INT UNSIGNED NOT NULL,
            evidence_id INT UNSIGNED NOT NULL,
            PRIMARY KEY (report_id, evidence_id),
            KEY ix_police_report_evidence_evidence (evidence_id),
            CONSTRAINT fk_police_report_evidence_report FOREIGN KEY (report_id) REFERENCES police_reports (id),
            CONSTRAINT fk_police_report_evidence_evidence FOREIGN KEY (evidence_id) REFERENCES police_evidence (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS police_signs (
            id VARCHAR(40) NOT NULL PRIMARY KEY,
            x FLOAT NOT NULL, y FLOAT NOT NULL, z FLOAT NOT NULL, h FLOAT NOT NULL
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS medic_entries (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            character_id INT UNSIGNED NOT NULL,
            medic_id INT UNSIGNED NOT NULL,
            text VARCHAR(300) NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_medic_entries_character (character_id),
            CONSTRAINT fk_medic_entries_character FOREIGN KEY (character_id) REFERENCES characters (id),
            CONSTRAINT fk_medic_entries_medic FOREIGN KEY (medic_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    }) do while not DB.run('query', sql) do Wait(5000) end end
    DB.ready = true
end

function Notice(src, text, isError) TriggerClientEvent('rp_inventory:client:notice', src, { text = text, error = isError == true }) end

function Position(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped), ped
end

function Distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
function Near(src, place, reach)
    local coords = Position(src)
    return coords ~= nil and Distance(coords, place) <= reach
end
function VehicleOf(src)
    local _, ped = Position(src)
    return ped and GetVehiclePedIsIn(ped, false) or 0
end
function IsDown(src)
    local _, ped = Position(src)
    return ped ~= nil and GetEntityHealth(ped) <= 0
end
function CharacterId(src)
    local character = Core.GetCharacter(src)
    return character and character.id or nil
end

-- Eigener Beruf in diesem Skript: dept, job (siehe rp_jobs GetJob)
function Employment(src)
    local job = exports.rp_jobs:GetJob(src)
    local dept = job and job.name and Config.Departments[job.name]
    if not dept then return nil, 'no_department' end
    return dept, job
end

-- Wen der Client vorschlägt, muss wirklich daneben stehen.
function Person(src, target)
    target = math.tointeger(tonumber(target))
    if not target or target == src or not Core.GetCharacter(target) or GetPlayerRoutingBucket(src) ~= GetPlayerRoutingBucket(target) then return nil, 'nobody_near' end
    local there = Position(target)
    if not there or not Near(src, there, VehicleOf(target) ~= 0 and Config.Reach * 2 or Config.Reach) then return nil, 'nobody_near' end
    return target
end

-- Anfragen vom Client. Je Spieler läuft immer nur eine.
-- level: 'any' jeder Spieler, 'staff' Mitarbeiter, 'police' oder 'medic' nur im Dienst, 'duty' beide im Dienst
Do = {}
local working = {}
function Do.on(level, name, fn)
    Core.RegisterCallback('rp_emergency:' .. name, function(src, ...)
        if not DB.ready or not Core.GetCharacter(src) then return false, 'not_loaded' end
        if working[src] then return false, 'busy' end
        local dept, job
        if level ~= 'any' then
            if IsDown(src) or exports.rp_inventory:IsRestrained(src) then return false, 'not_now' end
            dept, job = Employment(src)
            if not dept then return false, job end
            if level ~= 'staff' and not job.duty then return false, 'off_duty' end
            if (level == 'police' or level == 'medic') and job.name ~= level then return false, 'no_department' end
        end
        working[src] = true
        local result
        if level == 'any' then result = table.pack(pcall(fn, src, ...)) else result = table.pack(pcall(fn, src, dept, job, ...)) end
        working[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end
AddEventHandler('playerDropped', function() working[source] = nil end)
