-- Aufnehmen, Ränge, Rauswerfen, Einstellungen
local offers = {} -- [charakterId] = { faction, by, expires }

local function event(faction, name, text) Factions.log(faction, 'event', name, text) end
local function other(faction, id) return faction.members[math.tointeger(tonumber(id))] end
local function tell(characterId, text)
    local src = Core.GetSourceByCharacterId(characterId)
    if src then Notice(src, text) end
end

Do.read('member', 'invite', function(src, id, faction, member, target)
    if not Factions.has(faction, member, 'invite') then return false, 'no_right' end
    target = math.tointeger(tonumber(target))
    local targetId = target and target ~= src and CharacterId(target)
    if not targetId or not Near(src, Position(target), Config.PersonReach) or GetPlayerRoutingBucket(target) ~= 0 then return false, 'nobody_near' end
    if Factions.of(targetId) then return false, 'has_faction' end
    if Factions.size(faction) >= Config.MaxMembers then return false, 'faction_full' end
    offers[targetId] = { faction = faction.id, by = id, expires = GetGameTimer() + Config.OfferSeconds * 1000 }
    TriggerClientEvent('rp_gangs:client:offer', target, { name = faction.name, color = faction.color, by = member.name, rank = Factions.ranks(faction)[1].label })
    return true
end)

Do.change('any', 'answer', function(_, id, accept)
    local offer = offers[id]
    offers[id] = nil
    local faction = offer and GetGameTimer() <= offer.expires and Factions.list[offer.faction]
    if not faction then return false, 'offer_expired' end
    local _, name = CharacterId(Core.GetSourceByCharacterId(id))
    if accept ~= true then
        tell(offer.by, name .. ' hat abgelehnt.')
        return true
    end
    local by = faction.members[offer.by]
    if not by or not Factions.has(faction, by, 'invite') then return false, 'offer_expired' end
    local ok, err = Factions.join(faction, id, name, Factions.ranks(faction)[1].id)
    if not ok then return false, err end
    event(faction, by.name, ('hat %s aufgenommen.'):format(name))
    tell(offer.by, name .. ' gehört jetzt zu euch.')
    return true
end)

Do.change('member', 'leave', function(_, id, faction, member)
    if Factions.rankOf(faction, member).boss then return false, 'boss_stays' end
    local ok, err = Factions.remove(faction, member)
    if not ok then return false, err end
    event(faction, member.name, 'ist ausgestiegen.')
    return true
end)

-- Alles Weitere geht nur am Cheftisch.
local function desk(name, right, fn)
    Do.change('member', name, function(src, _, faction, member, ...)
        if right and not Factions.has(faction, member, right) or not right and not Factions.rankOf(faction, member).boss then return false, 'no_right' end
        local ok, err = Factions.at(src, faction, 'desk')
        if not ok then return false, err end
        return fn(faction, member, ...)
    end)
end

-- Wer Ränge vergibt, bestimmt nur über Leute und Ränge unter sich. Der Chef kann auch den Chefposten abgeben.
desk('member:rank', 'members', function(faction, member, target, rankId)
    target = other(faction, target)
    local own, rank = Factions.rankOf(faction, member), faction.ranks[math.tointeger(tonumber(rankId))]
    if not target or not rank then return false, 'member_gone' end
    if target == member or Factions.rankOf(faction, target).level >= own.level or rank.level >= own.level and not own.boss then return false, 'rank_too_high' end
    if target.rank == rank.id then return true end
    local ok, err = Factions.setRank(faction, target, rank)
    if not ok then return false, err end
    event(faction, member.name, ('hat %s den Rang %s gegeben.'):format(target.name, rank.label))
    tell(target.id, ('Dein Rang bei %s ist jetzt: %s.'):format(faction.name, rank.label))
    return true
end)

desk('member:remove', 'members', function(faction, member, target)
    target = other(faction, target)
    if not target then return false, 'member_gone' end
    if target == member or Factions.rankOf(faction, target).level >= Factions.rankOf(faction, member).level then return false, 'rank_too_high' end
    local ok, err = Factions.remove(faction, target)
    if not ok then return false, err end
    event(faction, member.name, ('hat %s rausgeworfen.'):format(target.name))
    tell(target.id, ('Du gehörst nicht mehr zu %s.'):format(faction.name))
    return true
end)

-- data = { id oder nil, label, rights = { recht = true } }
desk('rank:save', nil, function(faction, member, data)
    if type(data) ~= 'table' then return false, 'invalid_data' end
    local label = CleanText(data.label, 2, 24)
    if not label then return false, 'rank_label' end
    local rights, set = {}, {}
    for _, right in ipairs(Config.Rights) do if type(data.rights) == 'table' and data.rights[right.id] == true then rights[#rights + 1] = right.id set[right.id] = true end end
    local rank = faction.ranks[math.tointeger(tonumber(data.id))]
    if data.id and not rank then return false, 'rank_gone' end
    if rank then
        if rank.boss then rights, set = {}, {} end
        if not DB.run('update', 'UPDATE faction_ranks SET label = ?, rights = ? WHERE id = ?', { label, table.concat(rights, ','), rank.id }) then return false, 'database_error' end
        rank.label, rank.rights = label, set
    else -- Ein neuer Rang steht ganz unten.
        local ranks = Factions.ranks(faction)
        if #ranks >= Config.MaxRanks then return false, 'too_many_ranks' end
        if not DB.run('update', 'UPDATE faction_ranks SET level = level + 1 WHERE faction_id = ?', { faction.id }) then return false, 'database_error' end
        for _, entry in ipairs(ranks) do entry.level = entry.level + 1 end
        local ok, id = DB.run('insert', 'INSERT INTO faction_ranks (faction_id, level, label, rights) VALUES (?, 1, ?, ?)', { faction.id, label, table.concat(rights, ',') })
        if not ok then return false, 'database_error' end
        Factions.addRank(faction, { id = id, level = 1, label = label, rights = table.concat(rights, ','), boss = 0 })
    end
    event(faction, member.name, ('hat den Rang %s geändert.'):format(label))
    for id in pairs(faction.members) do Factions.sync(id) end
    return true
end)

desk('rank:up', nil, function(faction, _, rankId)
    local rank, above = faction.ranks[math.tointeger(tonumber(rankId))], nil
    if not rank then return false, 'rank_gone' end
    for _, entry in ipairs(Factions.ranks(faction)) do if entry.level > rank.level then above = entry break end end
    if not above or above.boss then return false, 'rank_too_high' end
    if not DB.run('update', 'UPDATE faction_ranks SET level = CASE id WHEN ? THEN ? ELSE ? END WHERE id IN (?, ?)', { rank.id, above.level, rank.level, rank.id, above.id }) then return false, 'database_error' end
    rank.level, above.level = above.level, rank.level
    return true
end)

desk('rank:delete', nil, function(faction, member, rankId)
    local rank = faction.ranks[math.tointeger(tonumber(rankId))]
    if not rank or rank.boss then return false, 'rank_gone' end
    if #Factions.ranks(faction) <= 2 then return false, 'last_rank' end
    for _, entry in pairs(faction.members) do if entry.rank == rank.id then return false, 'rank_used' end end
    if not DB.run('update', 'DELETE FROM faction_ranks WHERE id = ?', { rank.id }) then return false, 'database_error' end
    faction.ranks[rank.id] = nil
    event(faction, member.name, ('hat den Rang %s gelöscht.'):format(rank.label))
    return true
end)

desk('settings', nil, function(faction, member, data)
    if type(data) ~= 'table' then return false, 'invalid_data' end
    local message, color = CleanText(data.message, 0, 200), nil
    if not message then return false, 'message_long' end
    for _, entry in ipairs(Config.Colors) do if entry.id == data.color then color = entry.id end end
    if not color then return false, 'invalid_data' end
    if not DB.run('update', 'UPDATE factions SET message = ?, color = ? WHERE id = ?', { message, color, faction.id }) then return false, 'database_error' end
    faction.message, faction.color = message, color
    event(faction, member.name, 'hat die Einstellungen geändert.')
    for id in pairs(faction.members) do Factions.sync(id) end
    return true
end)

AddEventHandler('rp_core:server:characterUnloaded', function(_, characterId) offers[characterId] = nil end)
