local db, rules, security = GangDB, GangRules, GangSecurity
local statement = db.statement
GangMissions = {}

local function active(gangId)
    return db.one("SELECT * FROM gang_missions WHERE gang_id = ? AND state = 'active' ORDER BY id DESC LIMIT 1", { gangId })
end

function GangMissions.weekly(gangId, now)
    local week = math.floor((now + 259200) / 604800) * 604800 - 259200
    local count = db.scalar([[
        SELECT COUNT(*) FROM gang_missions WHERE gang_id = ? AND state = 'completed' AND ended_at >= ?
    ]], { gangId, week })
    local claimed = db.scalar('SELECT claimed_at FROM gang_weeklies WHERE gang_id = ? AND week_start = ?', { gangId, week })
    return { start = week, count = count, target = rules.weekly.count, claimed = claimed ~= nil }
end

local function present(gangId, coords, radius)
    local list = {}
    for _, row in ipairs(db.query('SELECT character_id FROM gang_members WHERE gang_id = ?', { gangId })) do
        local src = GangBridge.sourceFor(row.character_id)
        if src and security.sessions[src] and GangBridge.canAct(src) and security.near(src, coords, radius) then
            list[#list + 1] = row.character_id
        end
    end
    return list
end

security.register('mission_start', 'missions', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    local config = rules.missions[key]
    if not config then return false, 'invalid' end
    local gangId, now = ctx.member.gang_id, os.time()
    if GangProgress.level(ctx.member.xp) < config.level then return false, 'level' end
    if ctx.member.reputation < (config.minReputation or 0) then return false, 'reputation_required' end
    local current = active(gangId)
    if current and current.expires_at > now then return false, 'already_pending' end
    local last = db.scalar('SELECT MAX(started_at) FROM gang_missions WHERE gang_id = ? AND template = ?', { gangId, key })
    if last and now - last < config.cooldown then return false, 'cooldown' end
    if not security.near(ctx.src, config.stops[1], config.radius) then return false, 'distance' end
    if #present(gangId, config.stops[1], config.radius) < config.participants then return false, 'min_members' end
    local changes = {}
    if current then
        changes[#changes + 1] = statement("UPDATE gang_missions SET state = 'expired', ended_at = ? WHERE id = ?", { now, current.id })
    end
    changes[#changes + 1] = statement([[
        INSERT INTO gang_missions (gang_id, template, step_at, started_at, expires_at, state)
        VALUES (?, ?, ?, ?, ?, 'active')
    ]], { gangId, key, now, now, now + config.duration })
    changes[#changes + 1] = db.log(gangId, ctx.char.id, 'mission_started', key)
    return db.commit(changes)
end)

security.register('mission_step', 'member', function(ctx, data)
    local gangId, now = ctx.member.gang_id, os.time()
    local current = active(gangId)
    if not current or current.expires_at <= now or data.id ~= current.id or data.step ~= current.current_step then
        return false, 'not_found'
    end
    local config = rules.missions[current.template]
    if not config then return false, 'not_found' end
    if now - current.step_at < config.minimumStepSeconds then return false, 'cooldown' end
    local coords = config.stops[current.current_step]
    if not coords or not security.near(ctx.src, coords, config.radius) then return false, 'distance' end
    local participants = present(gangId, coords, config.radius)
    if #participants < config.participants then return false, 'min_members' end
    if not security.sameCharacter(ctx) or not security.near(ctx.src, coords, config.radius) then return false, 'distance' end
    if current.current_step < #config.stops then
        return db.commit({ statement('UPDATE gang_missions SET current_step = current_step + 1, step_at = ? WHERE id = ?',
            { now, current.id }) })
    end
    local changes = {
        statement("UPDATE gang_missions SET state = 'completed', ended_at = ? WHERE id = ?", { now, current.id }),
        db.log(gangId, ctx.char.id, 'mission_completed', current.template .. '/' .. current.id),
    }
    for _, charId in ipairs(participants) do
        changes[#changes + 1] = statement('UPDATE gang_members SET contribution = contribution + 1 WHERE character_id = ?', { charId })
    end
    GangEconomy.book(changes, gangId, ctx.char.id, config.money, 'mission', current.template .. '/' .. current.id)
    GangProgress.reward(changes, gangId, config.xp, config.reputation, 1)
    if config.district then
        changes[#changes + 1] = statement([[
            UPDATE gang_territories SET influence = LEAST(100, influence + ?), last_presence = ?
            WHERE district = ? AND owner_id = ?
        ]], { config.districtInfluence, now, config.district, gangId })
    end
    return db.commit(changes)
end)

security.register('weekly_claim', 'missions', function(ctx)
    local id = ctx.member.gang_id
    local now = os.time()
    local week = GangMissions.weekly(id, now)
    if week.claimed or week.count < week.target then return false, 'not_found' end
    local config = rules.weekly
    local changes = {
        statement('INSERT INTO gang_weeklies (gang_id, week_start, claimed_at) VALUES (?, ?, ?)', { id, week.start, now }),
        db.log(id, ctx.char.id, 'weekly_claimed', tostring(week.start)),
    }
    GangEconomy.book(changes, id, ctx.char.id, config.money, 'weekly', tostring(week.start))
    GangProgress.reward(changes, id, config.xp, config.reputation)
    return db.commit(changes)
end)

security.register('mission_cancel', 'missions', function(ctx)
    local gangId = ctx.member.gang_id
    local row = active(gangId)
    if not row then return false, 'not_found' end
    return db.commit({
        statement("UPDATE gang_missions SET state = 'cancelled', ended_at = ? WHERE id = ?", { os.time(), row.id }),
        db.log(gangId, ctx.char.id, 'mission_cancelled', row.template .. '/' .. row.id),
    })
end)

security.register('admin_mission_cancel', 'admin', function(ctx, data)
    local id = security.int(data.id, 1, 2147483647)
    local reason = security.text(data.reason, 3, 250)
    if not id or not reason then return false, 'invalid' end
    local row = active(id)
    if not row then return false, 'not_found' end
    return db.commit({
        statement("UPDATE gang_missions SET state = 'cancelled', ended_at = ? WHERE id = ?", { os.time(), row.id }),
        db.log(id, ctx.char.id, 'admin_mission_cancel', row.template .. '/' .. reason),
    })
end)

function GangMissions.expire(now)
    db.update("UPDATE gang_missions SET state = 'expired', ended_at = ? WHERE state = 'active' AND expires_at <= ?", { now, now })
end
