local db, security = GangDB, GangSecurity
local statement = db.statement
local outcomes = { alliance = 'allied', truce = 'neutral', peace = 'friendly' }
local direct = { war = 'at_war', dissolve = 'neutral', friendly = 'friendly', rival = 'rival', hostile = 'hostile' }

security.register('diplomacy', 'diplomacy', function(ctx, data)
    local other = security.int(data.id, 1, 2147483647)
    local action = security.text(data.action, 1, 24)
    local gangId = ctx.member.gang_id
    if not other or other == gangId or not action then return false, 'invalid' end
    if not db.scalar("SELECT id FROM gang_gangs WHERE id = ? AND status = 'active'", { other }) then return false, 'not_found' end
    local a, b = math.min(gangId, other), math.max(gangId, other)
    local current = db.one('SELECT * FROM gang_diplomacy WHERE gang_a = ? AND gang_b = ?', { a, b })
    local status = current and current.status or 'neutral'
    local now = os.time()
    local changes = {
        statement('INSERT IGNORE INTO gang_diplomacy (gang_a, gang_b) VALUES (?, ?)', { a, b }),
    }
    if action == 'offer_district' then
        local district = security.text(data.district, 1, 32)
        if not GangRules.features.territories or not district or not GangRules.territories[district] then return false, 'invalid' end
        if not ctx.permissions.territory or status ~= 'allied' and status ~= 'friendly' then return false, 'forbidden' end
        if current and current.expires_at and current.expires_at > now then return false, 'already_pending' end
        if GangTerritories.contests[district] or db.scalar('SELECT owner_id FROM gang_territories WHERE district = ?', { district }) ~= gangId then
            return false, 'conflict'
        end
        changes[#changes + 1] = statement([[
            UPDATE gang_diplomacy SET offer_from = ?, offer_type = 'district', offer_district = ?, expires_at = ?
            WHERE gang_a = ? AND gang_b = ?
        ]], { gangId, district, now + GangRules.diplomacyHours * 3600, a, b })
    elseif outcomes[action] then
        if current and current.expires_at and current.expires_at > now then return false, 'already_pending' end
        if action == 'alliance' and (status == 'allied' or status == 'at_war') then return false, 'conflict' end
        if action ~= 'alliance' and status ~= 'at_war' and status ~= 'hostile' then return false, 'conflict' end
        changes[#changes + 1] = statement([[
            UPDATE gang_diplomacy SET offer_from = ?, offer_type = ?, offer_district = NULL, expires_at = ? WHERE gang_a = ? AND gang_b = ?
        ]], { gangId, action, now + GangRules.diplomacyHours * 3600, a, b })
    elseif action == 'accept' or action == 'reject' then
        if not current or current.offer_from ~= other or not current.expires_at or current.expires_at <= now then
            return false, 'not_found'
        end
        if action == 'accept' and current.offer_type == 'district' then
            local district = current.offer_district
            if not GangRules.features.territories or not ctx.permissions.territory or not district
                or not GangRules.territories[district] then return false, 'forbidden' end
            if status ~= 'allied' and status ~= 'friendly' or GangTerritories.contests[district]
                or db.scalar('SELECT owner_id FROM gang_territories WHERE district = ?', { district }) ~= other then return false, 'conflict' end
            if db.scalar('SELECT COUNT(*) FROM gang_territories WHERE owner_id = ?', { gangId })
                >= GangRules.maxDistricts + GangProgress.skill(gangId, 'influence') * GangRules.skills.influence.effect then
                return false, 'limit'
            end
            changes[#changes + 1] = statement([[
                UPDATE gang_territories SET owner_id = ?, changed_at = ?, last_presence = ?, last_decay = ? WHERE district = ?
            ]], { gangId, now, now, now, district })
            changes[#changes + 1] = statement([[
                INSERT INTO gang_territory_history (district, old_owner, new_owner, reason, created_at)
                VALUES (?, ?, ?, 'diplomacy', ?)
            ]], { district, other, gangId, now })
        elseif action == 'accept' then
            status = outcomes[current.offer_type]
            if not status then return false, 'invalid' end
        end
        changes[#changes + 1] = statement([[
            UPDATE gang_diplomacy SET status = ?, offer_from = NULL, offer_type = NULL, offer_district = NULL, expires_at = NULL
            WHERE gang_a = ? AND gang_b = ?
        ]], { status, a, b })
    elseif direct[action] then
        if status == 'at_war' then return false, 'conflict' end
        if action == 'dissolve' and status ~= 'allied' then return false, 'conflict' end
        if status == 'allied' and action ~= 'dissolve' then return false, 'conflict' end
        changes[#changes + 1] = statement([[
            UPDATE gang_diplomacy SET status = ?, offer_from = NULL, offer_type = NULL, offer_district = NULL, expires_at = NULL
            WHERE gang_a = ? AND gang_b = ?
        ]], { direct[action], a, b })
    else
        return false, 'invalid'
    end
    changes[#changes + 1] = db.log(gangId, ctx.char.id, 'diplomacy', action .. '/' .. other)
    changes[#changes + 1] = db.log(other, ctx.char.id, 'diplomacy', action .. '/' .. gangId)
    local ok, err = db.commit(changes)
    if ok then
        local recipients = db.query([[
            SELECT m.character_id FROM gang_members m JOIN gang_gangs g ON g.id = m.gang_id
            LEFT JOIN gang_permissions p ON p.rank_id = m.rank_id AND p.permission = 'diplomacy'
            WHERE m.gang_id = ? AND (m.character_id = g.leader_id OR p.permission IS NOT NULL)
        ]], { other })
        for _, member in ipairs(recipients) do
            local src = GangBridge.sourceFor(member.character_id)
            if src then
                GangBridge.notice(src, GangSettings.locale == 'en' and 'Gang diplomacy updated.' or 'Die Gang-Diplomatie wurde aktualisiert.')
            end
        end
    end
    return ok, err
end)
