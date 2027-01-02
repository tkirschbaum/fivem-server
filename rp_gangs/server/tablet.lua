-- Was das Tablet zeigt
local function activity(faction, count)
    local ok, rows = DB.run('query', ([[SELECT id, name, text, DATE_FORMAT(created_at, '%%d.%%m., %%H:%%i') AS day FROM faction_log
        WHERE faction_id = ? AND kind = 'event' ORDER BY id DESC LIMIT %d]]):format(count), { faction.id })
    return ok and rows or {}
end

local function rankList(faction)
    local list, counts = {}, {}
    for _, member in pairs(faction.members) do counts[member.rank] = (counts[member.rank] or 0) + 1 end
    for index, rank in ipairs(Factions.ranks(faction)) do
        list[index] = { id = rank.id, level = rank.level, label = rank.label, boss = rank.boss, rights = rank.rights, count = counts[rank.id] or 0 }
    end
    return list
end

local function memberList(faction, own)
    local ok, rows = DB.run('query', [[SELECT character_id AS id, DATE_FORMAT(joined_at, '%d.%m.%Y') AS joined, DATE_FORMAT(seen_at, '%d.%m.%Y') AS seen
        FROM faction_members WHERE faction_id = ?]], { faction.id })
    local dates, list = {}, {}
    for _, row in ipairs(ok and rows or {}) do dates[row.id] = row end
    for id, member in pairs(faction.members) do
        local rank = Factions.rankOf(faction, member)
        list[#list + 1] = {
            id = id, name = member.name, rank = rank.id, rankLabel = rank.label, level = rank.level, boss = rank.boss, me = id == own,
            online = Core.GetSourceByCharacterId(id) and true or false, joined = dates[id] and dates[id].joined, seen = dates[id] and dates[id].seen,
        }
    end
    table.sort(list, function(a, b) if a.level ~= b.level then return a.level > b.level end return a.name < b.name end)
    return list
end

local function cashOf(faction)
    local contents, err = exports.rp_inventory:GetStashContents(Factions.stashId(faction))
    if not contents then return nil, err end
    local total = 0
    for _, item in ipairs(Config.Money) do total = total + (contents[item] or 0) end
    return total
end

-- Alles, was jede Seite braucht. Ohne Fraktion öffnet sich das Tablet nur für Admins.
Do.read('any', 'tablet', function(src, id)
    local faction, admin = Factions.of(id), IsAdmin(src)
    if not faction then return admin and { admin = true } or false, 'no_faction' end
    local member = faction.members[id]
    local rank, rights = Factions.rankOf(faction, member), {}
    for _, right in ipairs(Config.Rights) do rights[right.id] = Factions.has(faction, member, right.id) end
    return {
        admin = admin, me = { id = id, level = rank.level, label = rank.label, boss = rank.boss, rights = rights },
        faction = { id = faction.id, name = faction.name, color = faction.color, message = faction.message, places = faction.places },
        members = memberList(faction, id), ranks = rankList(faction), activity = activity(faction, 15),
        cash = rights.cash and cashOf(faction) or nil,
        desk = Factions.atDesk(src, faction) == true, hasDesk = faction.places.desk ~= nil,
    }
end)

-- what: 'money' Geld im Lager, 'book' ganzes Lagerbuch. search: Name der Person oder des Items
Do.read('member', 'log', function(_, _, faction, member, what, search)
    if not Factions.has(faction, member, what == 'money' and 'cash' or 'logs') then return false, 'no_right' end
    local sql, values = "SELECT id, name, item, amount, DATE_FORMAT(created_at, '%d.%m., %H:%i') AS day FROM faction_log WHERE faction_id = ? AND kind = 'stash'", { faction.id }
    if what == 'money' then
        sql = sql .. (' AND item IN (%s)'):format(('?, '):rep(#Config.Money - 1) .. '?')
        for _, item in ipairs(Config.Money) do values[#values + 1] = item end
    elseif type(search) == 'string' and search ~= '' and #search <= 60 then
        local like = '%' .. search:gsub('[%%_\\]', '\\%0') .. '%'
        sql = sql .. ' AND (name LIKE ? OR item IN ('
        values[#values + 1] = like
        -- Im Protokoll steht der kurze Name, gesucht wird nach dem sichtbaren.
        local found, needle = {}, search:lower()
        local ok, used = DB.run('query', "SELECT DISTINCT item FROM faction_log WHERE faction_id = ? AND kind = 'stash'", { faction.id })
        for _, row in ipairs(ok and used or {}) do
            local def = exports.rp_inventory:GetItemDef(row.item)
            if def and def.label:lower():find(needle, 1, true) then found[#found + 1] = '?' values[#values + 1] = row.item end
        end
        sql = sql .. (#found > 0 and table.concat(found, ', ') or "''") .. '))'
    end
    local ok, rows = DB.run('query', sql .. ' ORDER BY id DESC LIMIT 100', values)
    if not ok then return false, 'database_error' end
    for _, row in ipairs(rows) do
        local def = exports.rp_inventory:GetItemDef(row.item)
        row.label = def and def.label or row.item
        for _, item in ipairs(Config.Money) do if row.item == item then row.money = true end end
    end
    if what ~= 'money' then return { rows = rows } end
    local cash, err = cashOf(faction)
    if not cash then return false, err end
    return { rows = rows, cash = cash }
end)
