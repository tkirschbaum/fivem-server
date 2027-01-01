local db, rules, security = GangDB, GangRules, GangSecurity
local statement = db.statement
GangProgress = {}

function GangProgress.level(xp)
    for level = #rules.levels, 1, -1 do
        if xp >= rules.levels[level] then return level end
    end
    return 1
end

function GangProgress.season(now)
    return math.floor((now or os.time()) / (rules.seasonDays * 86400))
end

function GangProgress.skill(gangId, skill)
    return db.scalar('SELECT skill_level FROM gang_skills WHERE gang_id = ? AND skill = ?', { gangId, skill }) or 0
end

function GangProgress.reward(changes, gangId, xp, reputation, completed)
    changes[#changes + 1] = statement([[
        UPDATE gang_gangs SET xp = LEAST(xp + ?, 1000000000),
        reputation = LEAST(reputation + ?, 1000000000), completed = completed + ? WHERE id = ?
    ]], { xp, reputation, completed or 0, gangId })
    changes[#changes + 1] = statement([[
        INSERT INTO gang_seasons (season, gang_id, xp) VALUES (?, ?, ?)
        ON DUPLICATE KEY UPDATE xp = LEAST(xp + VALUES(xp), 1000000000)
    ]], { GangProgress.season(), gangId, xp })
end

security.register('skill', 'skills', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    local skill = rules.skills[key]
    if not skill then return false, 'invalid' end
    local gangId = ctx.member.gang_id
    local level = GangProgress.level(ctx.member.xp)
    if level < skill.level then return false, 'level' end
    if skill.requires and GangProgress.skill(gangId, skill.requires) < skill.requiresLevel then return false, 'requires_skill' end
    local used = 0
    local current = 0
    for _, row in ipairs(db.query('SELECT skill, skill_level FROM gang_skills WHERE gang_id = ?', { gangId })) do
        local config = rules.skills[row.skill]
        if config then used = used + config.cost * row.skill_level end
        if row.skill == key then current = row.skill_level end
    end
    if current >= skill.cap or used + skill.cost > level - 1 then return false, 'limit' end
    return db.commit({
        statement([[
            INSERT INTO gang_skills (gang_id, skill, skill_level) VALUES (?, ?, 1)
            ON DUPLICATE KEY UPDATE skill_level = skill_level + 1
        ]], { gangId, key }),
        db.log(gangId, ctx.char.id, 'skill', key .. '/' .. (current + 1)),
    })
end)

security.register('admin_progress', 'admin', function(ctx, data)
    local id = security.int(data.id, 1, 2147483647)
    local xp = security.int(data.xp, 0, 1000000000)
    local reason = security.text(data.reason, 3, 300)
    if not id or not xp or not reason then return false, 'invalid' end
    if not db.scalar("SELECT id FROM gang_gangs WHERE id = ? AND status <> 'archived'", { id }) then return false, 'not_found' end
    local spent = 0
    for _, row in ipairs(db.query('SELECT skill, skill_level FROM gang_skills WHERE gang_id = ?', { id })) do
        local skill = rules.skills[row.skill]
        if skill then spent = spent + skill.cost * row.skill_level end
    end
    if spent > GangProgress.level(xp) - 1 then return false, 'skill_spent' end
    return db.commit({
        statement('UPDATE gang_gangs SET xp = ? WHERE id = ?', { xp, id }),
        db.log(id, ctx.char.id, 'admin_progress', tostring(xp) .. ' / ' .. reason),
    })
end)
