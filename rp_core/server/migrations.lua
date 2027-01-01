-- Legt Tabellen an und aktualisiert sie. Bestehende Einträge nie ändern,
-- sondern für jede Änderung unten eine neue Version anhängen.
local MIGRATIONS = {
    {
        [[CREATE TABLE IF NOT EXISTS users (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            license VARCHAR(80) NOT NULL,
            name VARCHAR(64) NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            last_seen TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            UNIQUE KEY uq_users_license (license)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS characters (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            user_id INT UNSIGNED NOT NULL,
            firstname VARCHAR(40) NOT NULL,
            lastname VARCHAR(40) NOT NULL,
            birthdate DATE NOT NULL,
            gender VARCHAR(10) NOT NULL,
            cash BIGINT UNSIGNED NOT NULL DEFAULT 0,
            bank BIGINT UNSIGNED NOT NULL DEFAULT 0,
            position LONGTEXT NULL,
            metadata LONGTEXT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            last_played TIMESTAMP NULL DEFAULT NULL,
            deleted_at TIMESTAMP NULL DEFAULT NULL,
            KEY ix_characters_user (user_id, deleted_at),
            CONSTRAINT fk_characters_user FOREIGN KEY (user_id) REFERENCES users (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
        [[CREATE TABLE IF NOT EXISTS money_log (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            character_id INT UNSIGNED NOT NULL,
            account VARCHAR(10) NOT NULL,
            delta BIGINT NOT NULL,
            balance BIGINT UNSIGNED NOT NULL,
            reason VARCHAR(100) NOT NULL,
            resource VARCHAR(64) NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY ix_money_log_character (character_id, id),
            CONSTRAINT fk_money_log_character FOREIGN KEY (character_id) REFERENCES characters (id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
    },
}

function RunMigrations()
    local ok = DB.query([[CREATE TABLE IF NOT EXISTS core_migrations (
        version INT UNSIGNED NOT NULL PRIMARY KEY,
        applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    ) ENGINE=InnoDB]])
    if not ok then return false end

    local okVersion, current = DB.scalar('SELECT MAX(version) FROM core_migrations')
    if not okVersion then return false end
    current = tonumber(current) or 0

    for version = current + 1, #MIGRATIONS do
        for _, statement in ipairs(MIGRATIONS[version]) do
            if not DB.query(statement) then
                Util.error('Datenbank-Update %d fehlgeschlagen.', version)
                return false
            end
        end
        if not DB.update('INSERT INTO core_migrations (version) VALUES (?)', { version }) then return false end
        Util.info('Datenbank auf Version %d gebracht.', version)
    end
    return true
end
