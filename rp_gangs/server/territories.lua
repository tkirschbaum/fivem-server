local db, rules, security = GangDB, GangRules, GangSecurity
local statement = db.statement
GangTerritories = { contests = {} }

function GangTerritories.seed()
    for key in pairs(rules.territories) do
        db.update('INSERT IGNORE INTO gang_territories (district) VALUES (?)', { key })
    end
end

local function relations(a, b)
    return db.scalar('SELECT status FROM gang_diplomacy WHERE gang_a = ? AND gang_b = ?', { math.min(a,b), math.max(a,b) })
end

local function transfer(row, newOwner, cause, actor, reward, reason)
    local now, key = os.time(), row.district
    local setOwner = newOwner and statement([[
        UPDATE gang_territories SET owner_id = ?, influence = 100, changed_at = ?, last_presence = ?, last_decay = ?
        WHERE district = ?
    ]], { newOwner, now, now, now, key }) or statement([[
        UPDATE gang_territories SET owner_id = NULL, influence = 0, changed_at = ?, last_presence = 0, last_decay = 0
        WHERE district = ?
    ]], { now, key })
    local changes = {
        setOwner,
        statement([[
            INSERT INTO gang_territory_history (district, old_owner, new_owner, reason, created_at)
            SELECT ?, NULLIF(?, 0), NULLIF(?, 0), ?, ?
        ]], { key, row.owner_id or 0, newOwner or 0, cause, now }),
        db.log(newOwner or row.owner_id, actor, 'territory', key .. '/' .. (reason or cause)),
    }
    if reward then GangProgress.reward(changes, newOwner, reward.xp, reward.reputation) end
    local ok, err = db.commit(changes)
    if ok then GangTerritories.contests[key] = nil end
    return ok, err
end

security.register('territory_start', 'territory', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    local config = rules.territories[key]
    if not config then return false, 'invalid' end
    if GangTerritories.contests[key] then return false, 'already_pending' end
    local hour = tonumber(os.date('!%H'))
    if hour < config.hours[1] or hour >= config.hours[2] then return false, 'conflict_window' end
    if GetPlayerRoutingBucket(ctx.src) ~= 0 or not security.contains(GangBridge.position(ctx.src), config) then return false, 'distance' end
    local row = db.one('SELECT * FROM gang_territories WHERE district = ?', { key })
    if not row or row.owner_id == ctx.member.gang_id then return false, 'forbidden' end
    local id = ctx.member.gang_id
    local now = os.time()
    local protection = row.owner_id and (config.protection + GangProgress.skill(row.owner_id, 'security') * rules.skills.security.effect)
        or config.cooldown
    if now - row.changed_at < protection then return false, 'cooldown' end
    if db.scalar('SELECT COUNT(*) FROM gang_territories WHERE owner_id = ?', { id })
        >= rules.maxDistricts + GangProgress.skill(id, 'influence') * rules.skills.influence.effect then
        return false, 'limit'
    end
    local attacking, defending = 0, 0
    if row.owner_id and relations(row.owner_id, id) == 'allied' then return false, 'forbidden' end
    for _, other in ipairs(db.query('SELECT character_id, gang_id FROM gang_members WHERE gang_id = ? OR gang_id = ?',
        { id, row.owner_id or 0 })) do
        local src = GangBridge.sourceFor(other.character_id)
        if src and security.sessions[src] and GangBridge.canAct(src) and GetPlayerRoutingBucket(src) == 0 then
            if other.gang_id == id and security.contains(GangBridge.position(src), config) then attacking = attacking + 1 end
            if other.gang_id == row.owner_id then defending = defending + 1 end
        end
    end
    if attacking < config.minPlayers or (row.owner_id and defending < config.minPlayers) then return false, 'min_members' end
    local changes = { db.log(id, ctx.char.id, 'territory_started', key) }
    if row.owner_id then changes[#changes + 1] = db.log(row.owner_id, ctx.char.id, 'territory_defense', key) end
    local ok, err = db.commit(changes)
    if not ok then return false, err end
    GangTerritories.contests[key] = { gangId = id, ownerId = row.owner_id, progress = 0, actor = ctx.char.id, idle = 0 }
    if row.owner_id then
        for _, member in ipairs(db.query('SELECT character_id FROM gang_members WHERE gang_id = ?', { row.owner_id })) do
            local src = GangBridge.sourceFor(member.character_id)
            if src then GangBridge.notice(src, GangSettings.locale == 'en' and 'A district is contested.' or 'Ein Gebiet ist umkämpft.') end
        end
    end
    return true
end)

function GangTerritories.tick(now)
    local rows = db.query('SELECT * FROM gang_territories')
    local memberships = db.query([[
        SELECT m.character_id, m.gang_id FROM gang_members m JOIN gang_gangs g ON g.id = m.gang_id WHERE g.status = 'active'
    ]])
    local online, positions = {}, {}
    for _, member in ipairs(memberships) do
        local src = GangBridge.sourceFor(member.character_id)
        if src and security.sessions[src] and GangBridge.canAct(src) and GetPlayerRoutingBucket(src) == 0 then
            local id = member.gang_id
            online[id] = (online[id] or 0) + 1
            positions[#positions + 1] = { id = id, pos = GangBridge.position(src) }
        end
    end
    local hour = tonumber(os.date('!%H', now))
    for _, row in ipairs(rows) do
        local config = rules.territories[row.district]
        if config then
            local contest = GangTerritories.contests[row.district]
            local counts = {}
            for _, item in ipairs(positions) do
                if security.contains(item.pos, config) then counts[item.id] = (counts[item.id] or 0) + 1 end
            end
            if row.owner_id and (counts[row.owner_id] or 0) >= config.minPlayers then
                db.update('UPDATE gang_territories SET last_presence = ?, influence = LEAST(100, influence + 1) WHERE district = ?', { now, row.district })
            elseif row.owner_id and now - row.last_presence >= config.inactivity and now - row.last_decay >= config.decayInterval then
                if row.influence <= 1 then
                    transfer(row, nil, 'inactivity', 0)
                    contest = nil
                else
                    db.update('UPDATE gang_territories SET last_decay = ?, influence = influence - 1 WHERE district = ?', { now, row.district })
                end
            end
            if contest then
                local attacker = contest.gangId
                local defending = row.owner_id and (counts[row.owner_id] or 0) or 0
                local valid = contest.ownerId == row.owner_id and hour >= config.hours[1] and hour < config.hours[2]
                    and (not row.owner_id or ((online[row.owner_id] or 0) >= config.minPlayers and relations(row.owner_id, attacker) ~= 'allied'))
                if not valid then
                    GangTerritories.contests[row.district] = nil
                elseif (counts[attacker] or 0) >= config.minPlayers and counts[attacker] > defending then
                    contest.progress = contest.progress + 1
                    contest.idle = 0
                    if contest.progress >= config.ticks then
                        if db.scalar('SELECT COUNT(*) FROM gang_territories WHERE owner_id = ?', { attacker })
                            < rules.maxDistricts + GangProgress.skill(attacker, 'influence') * rules.skills.influence.effect then
                            transfer(row, attacker, 'capture', contest.actor, config)
                        else
                            GangTerritories.contests[row.district] = nil
                        end
                    end
                else
                    contest.progress = math.max(0, contest.progress - 1)
                    contest.idle = contest.idle + 1
                    if contest.idle >= config.ticks then GangTerritories.contests[row.district] = nil end
                end
            end
        end
    end
end

security.register('admin_territory', 'admin', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    local owner = security.int(data.owner, 0, 2147483647)
    local reason = security.text(data.reason, 3, 250)
    if not rules.territories[key] or not owner or not reason then return false, 'invalid' end
    if owner > 0 and not db.scalar("SELECT id FROM gang_gangs WHERE status = 'active' AND id = ?", { owner }) then return false, 'not_found' end
    local row = db.one('SELECT * FROM gang_territories WHERE district = ?', { key })
    if not row then return false, 'not_found' end
    local ownerId = owner > 0 and owner or nil
    return transfer(row, ownerId, 'admin', ctx.char.id, nil, reason)
end)

security.register('admin_conflict', 'admin', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    local reason = security.text(data.reason, 3, 250)
    local contest = key and GangTerritories.contests[key]
    if not reason or not contest then return false, 'not_found' end
    local changes = { db.log(contest.gangId, ctx.char.id, 'conflict_cancelled', key .. '/' .. reason) }
    if contest.ownerId then changes[#changes + 1] = db.log(contest.ownerId, ctx.char.id, 'conflict_cancelled', key .. '/' .. reason) end
    local ok, err = db.commit(changes)
    if ok then GangTerritories.contests[key] = nil end
    return ok, err
end)
