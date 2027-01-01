GangDB = GangBridge.db
GangDB.online = false

local migrations = { 'database/001.sql' }

function GangDB.migrate()
    GangDB.query([[
        CREATE TABLE IF NOT EXISTS gang_migrations (
            version INT UNSIGNED NOT NULL PRIMARY KEY,
            applied_at BIGINT UNSIGNED NOT NULL
        ) ENGINE=InnoDB
    ]])
    for version, path in ipairs(migrations) do
        if not GangDB.scalar('SELECT version FROM gang_migrations WHERE version = ?', { version }) then
            local sql = assert(LoadResourceFile(GetCurrentResourceName(), path), path)
            for statement in sql:gmatch('([^;]+);') do
                GangDB.query(statement)
            end
            GangDB.insert('INSERT INTO gang_migrations (version, applied_at) VALUES (?, ?)', { version, os.time() })
        end
    end
end

function GangDB.statement(query, values) return { query = query, values = values or {} } end

function GangDB.log(gangId, actor, action, details)
    if gangId then
        return GangDB.statement([[
            INSERT INTO gang_activity_logs (gang_id, actor_id, action, details, created_at) VALUES (?, ?, ?, ?, ?)
        ]], { gangId, actor, action, details, os.time() })
    end
    return GangDB.statement([[
        INSERT INTO gang_activity_logs (actor_id, action, details, created_at) VALUES (?, ?, ?, ?)
    ]], { actor, action, details, os.time() })
end

function GangDB.commit(statements)
    if not GangSecurity.mutationAllowed() then return false, 'no_character' end
    if not GangDB.transaction(statements) then return false, 'database_error' end
    local url = GetConvar(GangRules.webhookConvar, '')
    if url:match('^https://discord%.com/api/webhooks/%d+/[%w_-]+$') then
        local events = {}
        for _, entry in ipairs(statements) do
            if entry.query:find('INSERT INTO gang_activity_logs', 1, true) and #events < 10 then
                local offset = #entry.values == 5 and 1 or 0
                local action = entry.values[2 + offset]
                if type(action) == 'string' and action:match('^[a-z_]+$') then events[#events + 1] = action end
            end
        end
        if #events > 0 then
            pcall(PerformHttpRequest, url, function() end, 'POST', json.encode({ content = 'rp_gangs · ' .. table.concat(events, ', ') }),
                { ['Content-Type'] = 'application/json' }, { followLocation = false })
        end
    end
    return true
end
