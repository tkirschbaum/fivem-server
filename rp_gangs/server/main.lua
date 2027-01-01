local db, rules, security = GangDB, GangRules, GangSecurity
local readers = {}

local function copyConfig(config)
    local list = {}
    for key, row in pairs(config) do
        local copy = { id = key }
        for field, value in pairs(row) do copy[field] = value end
        list[#list + 1] = copy
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

local function activeGangs()
    return db.query("SELECT id, name, tag, color FROM gang_gangs WHERE status = 'active' ORDER BY name")
end

function readers.overview(ctx, id)
    local data = { canFound = rules.founding.enabled or ctx.admin, needsApproval = rules.founding.approval }
    data.invitations = db.query([[
        SELECT g.id, g.name, g.tag, i.expires_at FROM gang_invitations i JOIN gang_gangs g ON g.id = i.gang_id
        WHERE i.character_id = ? AND i.expires_at > ? AND g.status <> 'archived' ORDER BY i.expires_at
    ]], { ctx.char.id, os.time() })
    if not id then return data end
    local gang = db.one([[
        SELECT id, name, tag, description, color, secondary, logo, founder_id, leader_id, status, created_at, xp,
        reputation, completed FROM gang_gangs WHERE id = ?
    ]], { id })
    data.gang = gang
    gang.level = GangProgress.level(gang.xp)
    gang.currentXp, gang.nextXp = rules.levels[gang.level], rules.levels[gang.level + 1]
    if ctx.permissions.finances then gang.balance = ctx.member.balance end
    gang.online, gang.memberCount = 0, 0
    for _, member in ipairs(db.query('SELECT character_id FROM gang_members WHERE gang_id = ?', { id })) do
        gang.memberCount = gang.memberCount + 1
        local src = GangBridge.sourceFor(member.character_id)
        if src and security.sessions[src] then gang.online = gang.online + 1 end
    end
    gang.territories = db.scalar('SELECT COUNT(*) FROM gang_territories WHERE owner_id = ?', { id })
    gang.businesses = db.scalar('SELECT COUNT(*) FROM gang_businesses WHERE gang_id = ?', { id })
    gang.missions = db.scalar("SELECT COUNT(*) FROM gang_missions WHERE gang_id = ? AND state = 'active' AND expires_at > ?", { id, os.time() })
    gang.conflicts = 0
    for _, contest in pairs(GangTerritories.contests) do
        if contest.gangId == id or contest.ownerId == id then gang.conflicts = gang.conflicts + 1 end
    end
    if ctx.permissions.logs then
        data.logs = db.query('SELECT * FROM gang_activity_logs WHERE gang_id = ? ORDER BY id DESC LIMIT 6', { id })
    end
    return data
end

function readers.members(ctx, id)
    local rows = db.query([[
        SELECT m.*, r.label, r.priority FROM gang_members m
        LEFT JOIN gang_ranks r ON r.id = m.rank_id WHERE m.gang_id = ? ORDER BY r.priority DESC, m.display_name
    ]], { id })
    for _, member in ipairs(rows) do
        local src = GangBridge.sourceFor(member.character_id)
        member.online = src and security.sessions[src] ~= nil or false
    end
    return {
        rows = rows,
        ranks = db.query('SELECT id, label, priority FROM gang_ranks WHERE gang_id = ? ORDER BY priority DESC', { id }),
        notes = ctx.permissions.members and ctx.member.status == 'active' and db.query([[
            SELECT n.* FROM gang_member_notes n LEFT JOIN gang_members m ON m.character_id = n.character_id AND m.gang_id = n.gang_id
            LEFT JOIN gang_ranks r ON r.id = m.rank_id
            WHERE n.gang_id = ? AND (? = 1 OR r.priority < ?) ORDER BY n.id DESC LIMIT 60
        ]], { id, ctx.leader and 1 or 0, ctx.member.priority or 1000 }) or {},
    }
end

function readers.ranks(_, id)
    return {
        rows = db.query('SELECT id, label, priority FROM gang_ranks WHERE gang_id = ? ORDER BY priority DESC', { id }),
        assigned = db.query([[
            SELECT p.* FROM gang_permissions p JOIN gang_ranks r ON r.id = p.rank_id WHERE r.gang_id = ?
        ]], { id }),
        permissions = rules.permissions,
    }
end

function readers.skills(ctx, id)
    local level = GangProgress.level(ctx.member.xp)
    local entries, points, owned = copyConfig(rules.skills), level - 1, {}
    for _, row in ipairs(db.query('SELECT skill, skill_level FROM gang_skills WHERE gang_id = ?', { id })) do owned[row.skill] = row.skill_level end
    for _, entry in ipairs(entries) do
        entry.current = owned[entry.id] or 0
        points = points - entry.current * entry.cost
    end
    return { entries = entries, points = points, level = level }
end

function readers.headquarters(_, id)
    return { sites = copyConfig(rules.headquarters), hq = db.one('SELECT * FROM gang_headquarters WHERE gang_id = ?', { id }) }
end

function readers.businesses(_, id)
    return { sites = copyConfig(rules.businesses), rows = db.query('SELECT * FROM gang_businesses WHERE gang_id = ?', { id }) }
end

function readers.garage(_, id) return GangGarage.snapshot(id) end

function readers.finances(ctx, id)
    return {
        balance = ctx.member.balance, reserve = ctx.member.reserve, reserveAmounts = rules.reserveAmounts,
        rows = db.query('SELECT * FROM gang_transactions WHERE gang_id = ? ORDER BY id DESC LIMIT 100', { id }),
        totals = db.one([[
            SELECT COALESCE(SUM(IF(amount > 0, amount, 0)), 0) AS income,
            COALESCE(SUM(IF(amount < 0, -amount, 0)), 0) AS expenses FROM gang_transactions WHERE gang_id = ? AND kind <> 'reserve_move'
        ]], { id }),
    }
end

function readers.missions(_, id)
    local current = db.one("SELECT * FROM gang_missions WHERE gang_id = ? AND state = 'active' AND expires_at > ? LIMIT 1", { id, os.time() })
    return { templates = copyConfig(rules.missions), current = current, weekly = GangMissions.weekly(id, os.time()),
        history = db.query("SELECT * FROM gang_missions WHERE gang_id = ? ORDER BY id DESC LIMIT 25", { id }) }
end

function readers.diplomacy(_, id)
    return { gangs = activeGangs(), rows = db.query('SELECT * FROM gang_diplomacy WHERE gang_a = ? OR gang_b = ?', { id, id }),
        districts = db.query('SELECT district FROM gang_territories WHERE owner_id = ? ORDER BY district', { id }),
        now = os.time(), history = db.query([[
            SELECT * FROM gang_activity_logs WHERE gang_id = ? AND action = 'diplomacy' ORDER BY id DESC LIMIT 30
        ]], { id }) }
end

function readers.territories(_, id)
    return { gangs = activeGangs(), zones = copyConfig(rules.territories), rows = db.query('SELECT * FROM gang_territories'),
        contests = GangTerritories.contests, relations = db.query('SELECT * FROM gang_diplomacy WHERE gang_a = ? OR gang_b = ?', { id, id }) }
end

function readers.leaderboard()
    return { rows = db.query([[
        SELECT g.id, g.name, g.tag, g.xp, g.reputation, g.completed,
        COALESCE(s.xp, 0) AS seasonal,
        (SELECT COALESCE(SUM(t.influence), 0) FROM gang_territories t WHERE t.owner_id = g.id) AS influence,
        (SELECT COALESCE(SUM(t.amount), 0) FROM gang_transactions t WHERE t.gang_id = g.id AND t.kind = 'business_income') AS economy
        FROM gang_gangs g LEFT JOIN gang_seasons s ON s.gang_id = g.id AND s.season = ?
        WHERE g.status = 'active' ORDER BY g.xp DESC, g.id
    ]], { GangProgress.season() }) }
end

function readers.logs(_, id)
    return { rows = db.query('SELECT * FROM gang_activity_logs WHERE gang_id = ? ORDER BY id DESC LIMIT 100', { id }) }
end

function readers.settings(_, id)
    return { gang = db.one('SELECT name, tag, description, color, secondary, logo FROM gang_gangs WHERE id = ?', { id }) }
end

function readers.admin()
    return {
        gangs = db.query([[
            SELECT g.id, g.name, g.tag, g.status, g.leader_id, g.balance, g.xp, g.description, g.color, g.secondary, g.logo,
            (SELECT COUNT(*) FROM gang_members m WHERE m.gang_id = g.id) AS members,
            (SELECT COUNT(*) FROM gang_missions m WHERE m.gang_id = g.id AND m.state = 'active') AS missions
            FROM gang_gangs g ORDER BY g.id DESC LIMIT 100
        ]]),
        logs = db.query('SELECT * FROM gang_activity_logs ORDER BY id DESC LIMIT 100'),
        territories = copyConfig(rules.territories),
        contests = GangTerritories.contests,
        businesses = db.query('SELECT business, level, gang_id FROM gang_businesses ORDER BY business'),
        members = db.query('SELECT gang_id, character_id, display_name, rank_id FROM gang_members ORDER BY display_name'),
        ranks = db.query('SELECT id, gang_id, label FROM gang_ranks ORDER BY gang_id, priority DESC'),
    }
end

security.register('read', nil, function(ctx, data)
    local page = security.text(data.page, 1, 24)
    if not page or not readers[page] then return false, 'invalid' end
    if rules.features[page] == false or page == 'garage' and rules.features.headquarters == false then
        return false, 'feature_disabled'
    end
    if (page == 'admin' and not ctx.admin)
        or (page == 'logs' and not ctx.permissions.logs)
        or (page == 'finances' and not ctx.permissions.finances) then return false, 'forbidden' end
    local id = ctx.member and ctx.member.gang_id
    if page ~= 'overview' and page ~= 'admin' and page ~= 'leaderboard' then
        if not id or (ctx.member.status ~= 'active' and page ~= 'members') then return false, 'forbidden' end
    end
    local view = readers[page](ctx, id or 0)
    if not security.sameCharacter(ctx) then return false, 'no_character' end
    return true, { page = page, view = view, permissions = ctx.permissions, gangId = id, features = rules.features,
        active = ctx.member and ctx.member.status == 'active' or false, admin = ctx.admin, leader = ctx.leader == true,
        characterId = ctx.char.id }
end)

GangBridge.callback('request', security.dispatch)

local function startSession(src, char)
    if not char or security.sessions[src] and security.sessions[src].characterId == char.id then return end
    security.sessions[src] = { characterId = char.id, sampledAt = os.time() }
end

GangBridge.onSpawn(startSession)
GangBridge.onUnload(function(src)
    security.sessions[src], security.rate[src] = nil, nil
end)
AddEventHandler('playerDropped', function()
    local src = source
    security.sessions[src], security.rate[src] = nil, nil
end)

local function maintenance(now)
    local changes = {}
    local sampled = {}
    for src, session in pairs(security.sessions) do
        local char = GangBridge.character(src)
        local elapsed = math.max(0, math.min(60, now - session.sampledAt))
        if char and char.id == session.characterId and elapsed > 0 then
            changes[#changes + 1] = db.statement([[
                INSERT INTO gang_playtime (character_id, seconds) VALUES (?, ?)
                ON DUPLICATE KEY UPDATE seconds = seconds + VALUES(seconds)
            ]], { char.id, elapsed })
            changes[#changes + 1] = db.statement('UPDATE gang_members SET last_seen = ? WHERE character_id = ?', { now, char.id })
            sampled[#sampled + 1] = session
        end
    end
    local logged = {}
    for characterId, count in pairs(security.suspicious) do
        changes[#changes + 1] = db.log(nil, characterId, 'rate_limit', tostring(count))
        logged[characterId] = count
    end
    if #changes > 0 and db.commit(changes) then
        for _, session in ipairs(sampled) do session.sampledAt = now end
        for characterId, count in pairs(logged) do
            local remainder = security.suspicious[characterId] - count
            security.suspicious[characterId] = remainder > 0 and remainder or nil
        end
    end
    if rules.features.missions then GangMissions.expire(now) end
    if rules.features.businesses then GangEconomy.tick(now) end
    db.update('DELETE FROM gang_invitations WHERE expires_at <= ?', { now })
end

GangBridge.db.ready(function()
    while not GangBridge.ready() do Wait(500) end
    local ok, err = security.run(function()
        db.migrate()
        GangTerritories.seed()
        for _, src in ipairs(GangBridge.activeSources() or {}) do
            local player = GangBridge.player(src)
            local character = GangBridge.character(src)
            if player and player.ready and player.characterId and GetPlayerRoutingBucket(src) == 0 and GangBridge.position(src) then
                startSession(src, character)
            end
        end
        db.online = true
        return true
    end)
    if not ok then
        print(('[rp_gangs] Datenbankstart fehlgeschlagen: %s'):format(err))
        return
    end
    CreateThread(function()
        local nextMaintenance = os.time() + 30
        while db.online do
            Wait(rules.districtTickSeconds * 1000)
            local now = os.time()
            security.run(function()
                if rules.features.territories then GangTerritories.tick(now) end
                if now >= nextMaintenance then
                    maintenance(now)
                    nextMaintenance = now + 30
                end
                return true
            end)
        end
    end)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src in pairs(security.sessions) do GangBridge.closeStash(src, 'rp_gangs:') end
end)
