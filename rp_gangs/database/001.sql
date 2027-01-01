CREATE TABLE IF NOT EXISTS gang_gangs (
    id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(40) NOT NULL UNIQUE,
    tag VARCHAR(8) NOT NULL UNIQUE,
    description VARCHAR(400) NOT NULL,
    color CHAR(7) NOT NULL,
    secondary CHAR(7) NOT NULL,
    logo VARCHAR(24) NOT NULL,
    founder_id INT UNSIGNED NOT NULL,
    leader_id INT UNSIGNED NOT NULL,
    status ENUM('pending','active','archived') NOT NULL DEFAULT 'pending',
    created_at BIGINT UNSIGNED NOT NULL,
    xp INT UNSIGNED NOT NULL DEFAULT 0,
    reputation INT NOT NULL DEFAULT 0,
    balance BIGINT UNSIGNED NOT NULL DEFAULT 0,
    reserve BIGINT UNSIGNED NOT NULL DEFAULT 0,
    completed INT UNSIGNED NOT NULL DEFAULT 0,
    KEY (status, xp),
    FOREIGN KEY (founder_id) REFERENCES characters(id),
    FOREIGN KEY (leader_id) REFERENCES characters(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS gang_ranks (
    id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    gang_id INT UNSIGNED NOT NULL,
    label VARCHAR(32) NOT NULL,
    priority SMALLINT UNSIGNED NOT NULL,
    UNIQUE (gang_id, label),
    UNIQUE (gang_id, priority),
    UNIQUE (gang_id, id),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS gang_permissions (
    rank_id INT UNSIGNED NOT NULL,
    permission VARCHAR(32) NOT NULL,
    PRIMARY KEY (rank_id, permission),
    FOREIGN KEY (rank_id) REFERENCES gang_ranks(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_members (
    character_id INT UNSIGNED NOT NULL PRIMARY KEY,
    gang_id INT UNSIGNED NOT NULL,
    rank_id INT UNSIGNED NULL,
    display_name VARCHAR(100) NOT NULL,
    joined_at BIGINT UNSIGNED NOT NULL,
    last_seen BIGINT UNSIGNED NOT NULL,
    contribution INT UNSIGNED NOT NULL DEFAULT 0,
    KEY (gang_id, rank_id),
    FOREIGN KEY (character_id) REFERENCES characters(id),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id),
    FOREIGN KEY (gang_id, rank_id) REFERENCES gang_ranks(gang_id, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS gang_playtime (
    character_id INT UNSIGNED NOT NULL PRIMARY KEY,
    seconds BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (character_id) REFERENCES characters(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_member_notes (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    gang_id INT UNSIGNED NOT NULL,
    character_id INT UNSIGNED NOT NULL,
    actor_id INT UNSIGNED NOT NULL,
    kind ENUM('note','warning') NOT NULL,
    body VARCHAR(400) NOT NULL,
    created_at BIGINT UNSIGNED NOT NULL,
    KEY (gang_id, character_id, id),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gang_invitations (
    character_id INT UNSIGNED NOT NULL,
    gang_id INT UNSIGNED NOT NULL,
    actor_id INT UNSIGNED NOT NULL,
    expires_at BIGINT UNSIGNED NOT NULL,
    PRIMARY KEY (character_id, gang_id),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_transactions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    gang_id INT UNSIGNED NOT NULL,
    actor_id INT UNSIGNED NOT NULL,
    amount BIGINT NOT NULL,
    account ENUM('operating','reserve') NOT NULL DEFAULT 'operating',
    kind VARCHAR(24) NOT NULL,
    description VARCHAR(100) NOT NULL,
    created_at BIGINT UNSIGNED NOT NULL,
    KEY (gang_id, id),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gang_activity_logs (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    gang_id INT UNSIGNED NULL,
    actor_id INT UNSIGNED NOT NULL,
    action VARCHAR(40) NOT NULL,
    details VARCHAR(500) NOT NULL,
    created_at BIGINT UNSIGNED NOT NULL,
    KEY (gang_id, id),
    KEY (actor_id, id),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS gang_skills (
    gang_id INT UNSIGNED NOT NULL,
    skill VARCHAR(32) NOT NULL,
    skill_level SMALLINT UNSIGNED NOT NULL,
    PRIMARY KEY (gang_id, skill),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_headquarters (
    gang_id INT UNSIGNED NOT NULL PRIMARY KEY,
    site VARCHAR(32) NOT NULL UNIQUE,
    level SMALLINT UNSIGNED NOT NULL DEFAULT 1,
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_territories (
    district VARCHAR(32) NOT NULL PRIMARY KEY,
    owner_id INT UNSIGNED NULL,
    influence SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    changed_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
    last_presence BIGINT UNSIGNED NOT NULL DEFAULT 0,
    last_decay BIGINT UNSIGNED NOT NULL DEFAULT 0,
    KEY (owner_id),
    FOREIGN KEY (owner_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_territory_history (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    district VARCHAR(32) NOT NULL,
    old_owner INT UNSIGNED NULL,
    new_owner INT UNSIGNED NULL,
    reason VARCHAR(32) NOT NULL,
    created_at BIGINT UNSIGNED NOT NULL,
    KEY (district, id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_businesses (
    business VARCHAR(32) NOT NULL PRIMARY KEY,
    gang_id INT UNSIGNED NOT NULL,
    level SMALLINT UNSIGNED NOT NULL DEFAULT 1,
    last_settled BIGINT UNSIGNED NOT NULL,
    stock SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    enabled TINYINT UNSIGNED NOT NULL DEFAULT 1,
    KEY (gang_id),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_missions (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    gang_id INT UNSIGNED NOT NULL,
    template VARCHAR(32) NOT NULL,
    current_step SMALLINT UNSIGNED NOT NULL DEFAULT 1,
    step_at BIGINT UNSIGNED NOT NULL,
    started_at BIGINT UNSIGNED NOT NULL,
    expires_at BIGINT UNSIGNED NOT NULL,
    ended_at BIGINT UNSIGNED NULL,
    state ENUM('active','completed','cancelled','expired') NOT NULL,
    KEY (gang_id, state, id),
    KEY (gang_id, template, id),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_diplomacy (
    gang_a INT UNSIGNED NOT NULL,
    gang_b INT UNSIGNED NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'neutral',
    offer_from INT UNSIGNED NULL,
    offer_type VARCHAR(16) NULL,
    offer_district VARCHAR(32) NULL,
    expires_at BIGINT UNSIGNED NULL,
    PRIMARY KEY (gang_a, gang_b),
    KEY (gang_b, gang_a),
    FOREIGN KEY (gang_a) REFERENCES gang_gangs(id),
    FOREIGN KEY (gang_b) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_seasons (
    season INT UNSIGNED NOT NULL,
    gang_id INT UNSIGNED NOT NULL,
    xp INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (season, gang_id),
    KEY (season, xp),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_vehicles (
    id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    gang_id INT UNSIGNED NOT NULL,
    model VARCHAR(32) NOT NULL,
    purchased_at BIGINT UNSIGNED NOT NULL,
    fuel DECIMAL(6,2) UNSIGNED NOT NULL DEFAULT 100,
    KEY (gang_id, id),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS gang_weeklies (
    gang_id INT UNSIGNED NOT NULL,
    week_start BIGINT UNSIGNED NOT NULL,
    claimed_at BIGINT UNSIGNED NOT NULL,
    PRIMARY KEY (gang_id, week_start),
    FOREIGN KEY (gang_id) REFERENCES gang_gangs(id)
) ENGINE=InnoDB;
