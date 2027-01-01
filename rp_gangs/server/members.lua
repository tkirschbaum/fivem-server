local db, security = GangDB, GangSecurity
local register, statement = security.register, db.statement
local validId = function(value) return security.int(value, 1, 2147483647) end

local function profile(data)
    local name = security.text(data.name, 3, 40)
    local tag = security.text(data.tag, 2, 8)
    local description = security.text(data.description or '', 0, 400)
    local color = security.text(data.color, 7, 7)
    local secondary = security.text(data.secondary, 7, 7)
    local logo = security.text(data.logo, 1, 24)
    if not name or not tag or not tag:match('^[a-zA-Z0-9]+$') or not description or not color
        or not color:match('^#%x%x%x%x%x%x$') or not secondary or not secondary:match('^#%x%x%x%x%x%x$')
        or not GangRules.logos[logo] then return end
    return { name, tag:upper(), description, color, secondary, logo }
end

local function activate(gangId, actor, reason)
    local gang = db.one('SELECT status FROM gang_gangs WHERE id = ?', { gangId })
    if not gang or gang.status ~= 'pending' then return false, 'not_found' end
    if db.scalar('SELECT COUNT(*) FROM gang_members WHERE gang_id = ?', { gangId }) < GangRules.founding.minMembers then
        return false, 'min_members'
    end
    return db.commit({
        statement("UPDATE gang_gangs SET status = 'active' WHERE id = ?", { gangId }),
        db.log(gangId, actor, 'approved', reason),
    })
end

local function found(ctx, data, adminReason, owner)
    local rules = GangRules.founding
    owner = owner or ctx.char
    if not rules.enabled and not ctx.admin then return false, 'forbidden' end
    if owner.id == ctx.char.id and ctx.member then return false, 'duplicate' end
    if owner.id ~= ctx.char.id and db.scalar('SELECT character_id FROM gang_members WHERE character_id = ?', { owner.id }) then
        return false, 'duplicate'
    end
    local fields = profile(data)
    if not fields then return false, 'invalid' end
    if db.scalar("SELECT COUNT(*) FROM gang_gangs WHERE status <> 'archived'") >= rules.maxGangs then
        return false, 'limit'
    end
    if db.scalar('SELECT id FROM gang_gangs WHERE name = ? OR tag = ? LIMIT 1', { fields[1], fields[2] }) then
        return false, 'duplicate'
    end
    local seconds = db.scalar('SELECT seconds FROM gang_playtime WHERE character_id = ?', { owner.id }) or 0
    if not ctx.admin and seconds < rules.minMinutes * 60 then return false, 'playtime' end
    local status = (adminReason or not rules.approval) and rules.minMembers <= 1 and 'active' or 'pending'
    local now = os.time()
    fields[7], fields[8], fields[9], fields[10] = owner.id, owner.id, status, now
    return db.commit({
        statement([[
            INSERT INTO gang_gangs (name, tag, description, color, secondary, logo, founder_id, leader_id, status, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ]], fields),
        statement("INSERT INTO gang_ranks (gang_id, label, priority) SELECT id, 'Recruit', 0 FROM gang_gangs WHERE tag = ?", { fields[2] }),
        statement([[
            INSERT INTO gang_members (character_id, gang_id, display_name, joined_at, last_seen)
            SELECT ?, id, ?, ?, ? FROM gang_gangs WHERE tag = ?
        ]], { owner.id, owner.name, now, now, fields[2] }),
        statement([[
            INSERT INTO gang_activity_logs (gang_id, actor_id, action, details, created_at)
            SELECT id, ?, 'founded', ?, ? FROM gang_gangs WHERE tag = ?
        ]], { ctx.char.id, adminReason and ('Admin / ' .. adminReason) or status, now, fields[2] }),
    })
end

register('found', nil, found)

register('admin_found', 'admin', function(ctx, data)
    local sourceId = security.int(data.source, 1, 65535)
    local reason = security.text(data.reason, 3, 250)
    if not sourceId or not reason then return false, 'invalid' end
    local target = GangBridge.character(sourceId)
    if not target then return false, 'not_found' end
    return found(ctx, data, reason, target)
end)

register('activate', nil, function(ctx)
    if GangRules.founding.approval or not ctx.leader or ctx.member.status ~= 'pending' then return false, 'forbidden' end
    return activate(ctx.member.gang_id, ctx.char.id, 'self-service')
end)

register('admin_approve', 'admin', function(ctx, data)
    local id = validId(data.id)
    local reason = security.text(data.reason, 3, 300)
    if not id or not reason then return false, 'invalid' end
    return activate(id, ctx.char.id, reason)
end)

register('admin_archive', 'admin', function(ctx, data)
    local id = validId(data.id)
    local reason = security.text(data.reason, 3, 300)
    if not id or not reason then return false, 'invalid' end
    if not db.scalar("SELECT id FROM gang_gangs WHERE id = ? AND status <> 'archived'", { id }) then return false, 'not_found' end
    local members = db.query('SELECT character_id FROM gang_members WHERE gang_id = ?', { id })
    local ok, err = db.commit({
        statement("UPDATE gang_gangs SET status = 'archived' WHERE id = ?", { id }),
        statement('DELETE FROM gang_members WHERE gang_id = ?', { id }),
        statement('DELETE FROM gang_invitations WHERE gang_id = ?', { id }),
        statement('DELETE FROM gang_headquarters WHERE gang_id = ?', { id }),
        statement('DELETE FROM gang_businesses WHERE gang_id = ?', { id }),
        statement('DELETE FROM gang_diplomacy WHERE gang_a = ? OR gang_b = ?', { id, id }),
        statement([[
            INSERT INTO gang_territory_history (district, old_owner, reason, created_at)
            SELECT district, owner_id, 'archive', ? FROM gang_territories WHERE owner_id = ?
        ]], { os.time(), id }),
        statement('UPDATE gang_territories SET owner_id = NULL, influence = 0, changed_at = ? WHERE owner_id = ?', { os.time(), id }),
        statement("UPDATE gang_missions SET state = 'cancelled', ended_at = ? WHERE gang_id = ? AND state = 'active'", { os.time(), id }),
        db.log(id, ctx.char.id, 'archived', reason),
    })
    if ok then
        GangGarage.refresh(id)
        for key, contest in pairs(GangTerritories.contests) do
            if contest.gangId == id or contest.ownerId == id then GangTerritories.contests[key] = nil end
        end
        for _, member in ipairs(members) do
            local src = GangBridge.sourceFor(member.character_id)
            if src then GangBridge.closeStash(src, 'rp_gangs:' .. id .. ':') end
        end
    end
    return ok, err
end)

register('invite', nil, function(ctx, data)
    if not ctx.member or (not ctx.leader and (ctx.member.status ~= 'active' or not ctx.permissions.invite)) then
        return false, 'forbidden'
    end
    local targetSrc = security.int(data.source, 1, 65535)
    local target = targetSrc and GangBridge.character(targetSrc)
    if not target then return false, 'not_found' end
    if db.scalar('SELECT character_id FROM gang_members WHERE character_id = ?', { target.id }) then return false, 'duplicate' end
    local gangId = ctx.member.gang_id
    local expiry = os.time() + GangRules.invitationHours * 3600
    local ok, err = db.commit({
        statement([[
            INSERT INTO gang_invitations (character_id, gang_id, actor_id, expires_at) VALUES (?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE actor_id = VALUES(actor_id), expires_at = VALUES(expires_at)
        ]], { target.id, gangId, ctx.char.id, expiry }),
        db.log(gangId, ctx.char.id, 'invited', tostring(target.id)),
    })
    local current = GangBridge.character(targetSrc)
    if ok and current and current.id == target.id then
        local message = GangSettings.locale == 'en' and 'Gang invitation received. Open the gang tablet.'
            or 'Du hast eine Gang-Einladung erhalten. Öffne das Gang-Tablet.'
        GangBridge.notice(targetSrc, message)
    end
    return ok, err
end)

register('answer_invite', nil, function(ctx, data)
    local gangId = validId(data.id)
    if not gangId or type(data.accept) ~= 'boolean' then return false, 'invalid' end
    local request = db.one([[
        SELECT i.gang_id FROM gang_invitations i JOIN gang_gangs g ON i.gang_id = g.id
        WHERE i.character_id = ? AND i.gang_id = ? AND i.expires_at > ? AND g.status <> 'archived'
    ]], { ctx.char.id, gangId, os.time() })
    if not request then return false, 'not_found' end
    local changes = {
        statement('DELETE FROM gang_invitations WHERE character_id = ? AND gang_id = ?', { ctx.char.id, gangId }),
        db.log(gangId, ctx.char.id, data.accept and 'joined' or 'declined', ''),
    }
    if data.accept then
        if ctx.member then return false, 'duplicate' end
        if db.scalar('SELECT COUNT(*) FROM gang_members WHERE gang_id = ?', { gangId }) >= GangRules.maxMembers then
            return false, 'limit'
        end
        local rankId = db.scalar('SELECT id FROM gang_ranks WHERE gang_id = ? AND priority = 0', { gangId })
        if not rankId then return false, 'not_found' end
        local now = os.time()
        changes[#changes + 1] = statement([[
            INSERT INTO gang_members (character_id, gang_id, rank_id, display_name, joined_at, last_seen)
            VALUES (?, ?, ?, ?, ?, ?)
        ]], { ctx.char.id, gangId, rankId, ctx.char.name, now, now })
    end
    return db.commit(changes)
end)

local function targetMember(ctx, target)
    if not target or target == ctx.char.id or target == ctx.member.leader_id then return end
    local row = db.one([[
        SELECT m.character_id, r.priority FROM gang_members m
        LEFT JOIN gang_ranks r ON r.id = m.rank_id WHERE m.character_id = ? AND m.gang_id = ?
    ]], { target, ctx.member.gang_id })
    if row and (ctx.leader or (row.priority and ctx.member.priority > row.priority)) then return row end
end

local function closeStash(characterId, gangId)
    local src = GangBridge.sourceFor(characterId)
    if src then GangBridge.closeStash(src, 'rp_gangs:' .. gangId .. ':') end
end

for _, action in ipairs({ 'remove', 'note', 'warning', 'assign_rank', 'transfer' }) do
    register(action, 'members', function(ctx, data)
        local target = targetMember(ctx, validId(data.target))
        if not target then return false, 'forbidden' end
        local gangId, charId = ctx.member.gang_id, target.character_id
        local changes = {}
        local details = tostring(charId)
        if action == 'remove' then
            changes[1] = statement('DELETE FROM gang_members WHERE character_id = ?', { charId })
        elseif action == 'note' or action == 'warning' then
            local body = security.text(data.body, 1, 400)
            if not body then return false, 'invalid' end
            changes[1] = statement([[
                INSERT INTO gang_member_notes (gang_id, character_id, actor_id, kind, body, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
            ]], { gangId, charId, ctx.char.id, action, body, os.time() })
        elseif action == 'assign_rank' then
            local rankId = validId(data.rank)
            if not rankId then return false, 'invalid' end
            local rank = db.one('SELECT priority FROM gang_ranks WHERE gang_id = ? AND id = ?', { gangId, rankId })
            if not rank or (not ctx.leader and rank.priority >= ctx.member.priority) then return false, 'forbidden' end
            if not ctx.leader then
                for _, row in ipairs(db.query('SELECT permission FROM gang_permissions WHERE rank_id = ?', { rankId })) do
                    if not ctx.permissions[row.permission] then return false, 'forbidden' end
                end
            end
            changes[1] = statement('UPDATE gang_members SET rank_id = ? WHERE character_id = ?', { rankId, charId })
            details = details .. '/' .. rankId
        else
            if not ctx.leader or data.confirm ~= true then return false, 'forbidden' end
            local rankId = db.scalar('SELECT id FROM gang_ranks WHERE gang_id = ? ORDER BY priority DESC LIMIT 1', { gangId })
            if not rankId then return false, 'not_found' end
            changes[1] = statement('UPDATE gang_gangs SET leader_id = ? WHERE id = ?', { charId, gangId })
            changes[2] = statement('UPDATE gang_members SET rank_id = ? WHERE character_id = ?', { rankId, ctx.char.id })
            changes[3] = statement('UPDATE gang_members SET rank_id = NULL WHERE character_id = ?', { charId })
        end
        changes[#changes + 1] = db.log(gangId, ctx.char.id, action, details)
        local ok, err = db.commit(changes)
        if ok and (action == 'remove' or action == 'assign_rank' or action == 'transfer') then
        GangGarage.refresh(gangId)
            closeStash(charId, gangId)
            if action == 'transfer' then closeStash(ctx.char.id, gangId) end
        end
        return ok, err
    end)
end

register('leave', nil, function(ctx)
    if not ctx.member or ctx.leader then return false, 'forbidden' end
    local id = ctx.member.gang_id
    local ok, err = db.commit({
        statement('DELETE FROM gang_members WHERE character_id = ?', { ctx.char.id }),
        db.log(id, ctx.char.id, 'left', ''),
    })
    if ok then
        closeStash(ctx.char.id, id)
        GangGarage.refresh(id)
    end
    return ok, err
end)

register('set_rank', 'ranks', function(ctx, data)
    local id = data.id == nil and 0 or security.int(data.id, 0, 2147483647)
    local label = security.text(data.label, 1, 32)
    local priority = security.int(data.priority, 1, 999)
    if not id or not label or not priority or type(data.permissions) ~= 'table' or #data.permissions > 20 then return false, 'invalid' end
    local gangId = ctx.member.gang_id
    local current = id > 0 and db.one('SELECT priority FROM gang_ranks WHERE gang_id = ? AND id = ?', { gangId, id })
    if id > 0 and not current then return false, 'not_found' end
    if current and current.priority == 0 then return false, 'forbidden' end
    if not ctx.leader and (priority >= ctx.member.priority or (current and current.priority >= ctx.member.priority)) then
        return false, 'forbidden'
    end
    local permitted = {}
    for _, permission in ipairs(data.permissions) do
        if type(permission) ~= 'string' or not GangRules.permissions[permission] or not ctx.permissions[permission] then
            return false, 'forbidden'
        end
        permitted[permission] = true
    end
    if db.scalar('SELECT id FROM gang_ranks WHERE gang_id = ? AND id <> ? AND (label = ? OR priority = ?) LIMIT 1',
        { gangId, id, label, priority }) then return false, 'duplicate' end
    local changes
    if id > 0 then
        changes = {
            statement('UPDATE gang_ranks SET label = ?, priority = ? WHERE id = ?', { label, priority, id }),
            statement('DELETE FROM gang_permissions WHERE rank_id = ?', { id }),
        }
    else
        if db.scalar('SELECT COUNT(*) FROM gang_ranks WHERE gang_id = ?', { gangId }) >= GangRules.maxRanks then return false, 'limit' end
        changes = { statement('INSERT INTO gang_ranks (gang_id, label, priority) VALUES (?, ?, ?)', { gangId, label, priority }) }
    end
    for permission in pairs(permitted) do
        changes[#changes + 1] = statement([[
            INSERT INTO gang_permissions (rank_id, permission) SELECT id, ? FROM gang_ranks WHERE gang_id = ? AND priority = ?
        ]], { permission, gangId, priority })
    end
    changes[#changes + 1] = db.log(gangId, ctx.char.id, 'rank_saved', label)
    local ok, err = db.commit(changes)
    if ok and id > 0 then
        GangGarage.refresh(gangId)
        for _, member in ipairs(db.query('SELECT character_id FROM gang_members WHERE rank_id = ?', { id })) do
            closeStash(member.character_id, gangId)
        end
    end
    return ok, err
end)

register('delete_rank', 'ranks', function(ctx, data)
    local id, gangId = validId(data.id), ctx.member.gang_id
    if not id then return false, 'invalid' end
    local row = db.one('SELECT priority FROM gang_ranks WHERE gang_id = ? AND id = ?', { gangId, id })
    if row and row.priority == 0 then return false, 'forbidden' end
    if not row or (not ctx.leader and row.priority >= ctx.member.priority) then return false, 'forbidden' end
    if db.scalar('SELECT character_id FROM gang_members WHERE rank_id = ? LIMIT 1', { id })
        or db.scalar('SELECT COUNT(*) FROM gang_ranks WHERE gang_id = ?', { gangId }) <= 1 then
        return false, 'rank_in_use'
    end
    return db.commit({ statement('DELETE FROM gang_ranks WHERE id = ?', { id }), db.log(gangId, ctx.char.id, 'rank_deleted', tostring(id)) })
end)

local function setProfile(ctx, data, id, reason)
    local values = profile(data)
    if not values then return false, 'invalid' end
    if db.scalar('SELECT id FROM gang_gangs WHERE id <> ? AND (name = ? OR tag = ?) LIMIT 1', { id, values[1], values[2] }) then
        return false, 'duplicate'
    end
    values[7] = id
    return db.commit({
        statement('UPDATE gang_gangs SET name=?, tag=?, description=?, color=?, secondary=?, logo=? WHERE id=?', values),
        db.log(id, ctx.char.id, 'profile_saved', reason and ('Admin / ' .. reason) or values[1]),
    })
end

register('profile', 'profile', function(ctx, data) return setProfile(ctx, data, ctx.member.gang_id) end)

register('admin_profile', 'admin', function(ctx, data)
    local id = validId(data.id)
    local reason = security.text(data.reason, 3, 250)
    if not id or not reason then return false, 'invalid' end
    if not db.scalar("SELECT id FROM gang_gangs WHERE id = ? AND status <> 'archived'", { id }) then return false, 'not_found' end
    return setProfile(ctx, data, id, reason)
end)

register('admin_member', 'admin', function(ctx, data)
    local id, reason = validId(data.id), security.text(data.reason, 3, 250)
    local mode = data.mode
    if not id or not reason or (mode ~= 'add' and mode ~= 'remove' and mode ~= 'rank') then return false, 'invalid' end
    local gang = db.one("SELECT leader_id FROM gang_gangs WHERE id = ? AND status <> 'archived'", { id })
    if not gang then return false, 'not_found' end
    local sql, charId
    if mode == 'add' then
        local src = security.int(data.target, 1, 65535)
        local char = src and GangBridge.character(src)
        if not char then return false, 'not_found' end
        charId = char.id
        if db.scalar('SELECT character_id FROM gang_members WHERE character_id = ?', { charId }) then return false, 'duplicate' end
        if db.scalar('SELECT COUNT(*) FROM gang_members WHERE gang_id = ?', { id }) >= GangRules.maxMembers then return false, 'limit' end
        local rankId = db.scalar('SELECT id FROM gang_ranks WHERE gang_id = ? AND priority = 0', { id })
        if not rankId then return false, 'not_found' end
        sql = statement([[
            INSERT INTO gang_members (character_id, gang_id, rank_id, display_name, joined_at, last_seen) VALUES (?, ?, ?, ?, ?, ?)
        ]], { charId, id, rankId, char.name, os.time(), os.time() })
    else
        charId = validId(data.target)
        if not charId or gang.leader_id == charId then return false, 'forbidden' end
        if not db.scalar('SELECT character_id FROM gang_members WHERE character_id = ? AND gang_id = ?', { charId, id }) then
            return false, 'not_found'
        end
        if mode == 'remove' then
            sql = statement('DELETE FROM gang_members WHERE character_id = ?', { charId })
        else
            local rankId = validId(data.rank)
            if not rankId or not db.scalar('SELECT id FROM gang_ranks WHERE id = ? AND gang_id = ?', { rankId, id }) then
                return false, 'not_found'
            end
            sql = statement('UPDATE gang_members SET rank_id = ? WHERE character_id = ?', { rankId, charId })
        end
    end
    local ok, err = db.commit({ sql, db.log(id, ctx.char.id, 'admin_member', mode .. '/' .. charId .. '/' .. reason) })
    if ok and mode ~= 'add' then
        closeStash(charId, id)
        GangGarage.refresh(id)
    end
    return ok, err
end)
