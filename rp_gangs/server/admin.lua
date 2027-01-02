-- Verwaltung auf dem Tablet, nur mit dem Recht command.fraktionen
local function view(faction)
    local boss = Factions.boss(faction)
    return { id = faction.id, name = faction.name, color = faction.color, members = Factions.size(faction), boss = boss and boss.name or false, places = faction.places }
end

local function pick(id) return Factions.list[math.tointeger(tonumber(id))] end

local function validate(data, own)
    if type(data) ~= 'table' then return nil, 'invalid_data' end
    local name, color = CleanText(data.name, 3, 24), nil
    if not name then return nil, 'faction_name' end
    for _, faction in pairs(Factions.list) do if faction ~= own and faction.name:lower() == name:lower() then return nil, 'name_taken' end end
    for _, entry in ipairs(Config.Colors) do if entry.id == data.color then color = entry.id end end
    if not color then return nil, 'faction_color' end
    return name, color
end

Do.read('admin', 'admin:list', function(src)
    local list = {}
    for _, faction in pairs(Factions.list) do list[#list + 1] = view(faction) end
    table.sort(list, function(a, b) return a.name < b.name end)
    return { factions = list, areas = Areas.view(), spots = Labs.spotList(), lab = Labs.kindInside(src) }
end)

-- data = { id oder nil, name, color }
Do.change('admin', 'admin:save', function(src, _, data)
    local faction = type(data) == 'table' and data.id and pick(data.id)
    if type(data) == 'table' and data.id and not faction then return false, 'faction_gone' end
    local name, color = validate(data, faction)
    if not name then return false, color end
    local _, admin = CharacterId(src)
    if faction then
        if not DB.run('update', 'UPDATE factions SET name = ?, color = ? WHERE id = ?', { name, color, faction.id }) then return false, 'database_error' end
        faction.name, faction.color = name, color
        for id in pairs(faction.members) do Factions.sync(id) end
    else
        local err
        faction, err = Factions.create(name, color)
        if not faction then return false, err end
    end
    print(('[rp_gangs] %s hat die Fraktion %s gespeichert.'):format(admin, name))
    return view(faction)
end)

-- Der Ort ist dort, wo der Admin gerade steht.
Do.change('admin', 'admin:place', function(src, _, id, kind)
    local faction, known = pick(id), false
    if not faction then return false, 'faction_gone' end
    for _, place in ipairs(Config.Places) do known = known or place.kind == kind end
    local at = Position(src)
    if not known or not at then return false, 'invalid_data' end
    if GetPlayerRoutingBucket(src) ~= 0 or GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return false, 'not_now' end
    if not DB.run('query', 'INSERT INTO faction_places (faction_id, kind, x, y, z) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE x = VALUES(x), y = VALUES(y), z = VALUES(z)', { faction.id, kind, at.x, at.y, at.z }) then return false, 'database_error' end
    faction.places[kind] = { x = at.x, y = at.y, z = at.z }
    Factions.syncAll()
    return view(faction)
end)

-- target: Server-ID. Wer noch nicht dabei ist, wird aufgenommen.
Do.change('admin', 'admin:boss', function(src, _, id, target)
    local faction = pick(id)
    if not faction then return false, 'faction_gone' end
    target = math.tointeger(tonumber(target))
    local targetId, name = nil, nil
    if target and GetPlayerName(target) then targetId, name = CharacterId(target) end
    if not targetId then return false, 'player_gone' end
    local current = Factions.of(targetId)
    if current and current ~= faction then return false, 'has_faction' end
    local ranks = Factions.ranks(faction)
    if not current then
        local ok, err = Factions.join(faction, targetId, name, ranks[1].id)
        if not ok then return false, err end
    end
    local ok, err = Factions.setRank(faction, faction.members[targetId], ranks[#ranks])
    if not ok then return false, err end
    Factions.log(faction, 'event', name, 'ist jetzt der Chef.')
    Notice(target, ('Du bist jetzt der Chef von %s.'):format(faction.name))
    return view(faction)
end)

Do.change('admin', 'admin:dissolve', function(src, _, id)
    local faction = pick(id)
    if not faction then return false, 'faction_gone' end
    War.cancel(function(attack) return attack.attacker == faction.id or attack.defender == faction.id end)
    for _, area in pairs(Areas.list) do if area.owner == faction.id and not Areas.setOwner(area, nil) then return false, 'database_error' end end
    local ok, err = Factions.dissolve(faction)
    if not ok then return false, err end
    local _, admin = CharacterId(src)
    print(('[rp_gangs] %s hat die Fraktion %s aufgelöst.'):format(admin, faction.name))
    return true
end)
