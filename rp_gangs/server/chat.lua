-- Die App im Handy: wer ist da, dazu der Gruppenchat unter Decknamen
local C = Config.Chat
local lastSent, reading = {}, {} -- [src] = Zeitpunkt

local function hasPhone(src) return GetResourceState('rp_phone') == 'started' and exports.rp_phone:GetNumber(src) ~= false end

-- Deckname in dieser Fraktion. Der erste wird ausgelost.
local function aliasOf(faction, id)
    local ok, rows = DB.run('query', 'SELECT alias, faction_id FROM faction_aliases WHERE character_id = ?', { id })
    if not ok then return nil, 'database_error' end
    if rows[1] and rows[1].faction_id == faction.id then return rows[1].alias end
    for _ = 1, 10 do
        local alias = ('%s %d'):format(C.names[math.random(#C.names)], math.random(10, 99))
        local read, taken = DB.run('query', 'SELECT 1 AS used FROM faction_aliases WHERE faction_id = ? AND alias = ?', { faction.id, alias })
        if not read then return nil, 'database_error' end
        if not taken[1] then
            if not DB.run('query', 'REPLACE INTO faction_aliases (character_id, faction_id, alias) VALUES (?, ?, ?)', { id, faction.id, alias }) then return nil, 'database_error' end
            return alias
        end
    end
    return nil, 'busy'
end

Do.read('member', 'app', function(src, id, faction)
    if not hasPhone(src) then return false, 'no_phone' end
    local alias, err = aliasOf(faction, id)
    if not alias then return false, err end
    local ok, rows = DB.run('query', ([[SELECT id, character_id, alias, text, DATE_FORMAT(created_at, '%%d.%%m.') AS day, DATE_FORMAT(created_at, '%%H:%%i') AS time
        FROM faction_chat WHERE faction_id = ? ORDER BY id DESC LIMIT %d]]):format(C.shown), { faction.id })
    if not ok then return false, 'database_error' end
    local messages, online = {}, {}
    for index = #rows, 1, -1 do
        local row = rows[index]
        messages[#messages + 1] = { id = row.id, alias = row.alias, text = row.text, day = row.day, time = row.time, mine = row.character_id == id }
    end
    for other, member in pairs(faction.members) do
        local rank = Factions.rankOf(faction, member)
        if Core.GetSourceByCharacterId(other) then online[#online + 1] = { name = member.name, rank = rank.label, level = rank.level, me = other == id } end
    end
    table.sort(online, function(a, b) if a.level ~= b.level then return a.level > b.level end return a.name < b.name end)
    reading[src] = GetGameTimer()
    return { name = faction.name, color = faction.color, message = faction.message, alias = alias, online = online, size = Factions.size(faction), messages = messages, attacks = War.lines(faction) }
end)

Do.read('member', 'chat:send', function(src, id, faction, _, text)
    if not hasPhone(src) then return false, 'no_phone' end
    text = CleanText(text, 1, C.length)
    if not text then return false, 'message_empty' end
    if lastSent[src] and GetGameTimer() - lastSent[src] < C.pause then return false, 'busy' end
    lastSent[src] = GetGameTimer()
    local alias, err = aliasOf(faction, id)
    if not alias then return false, err end
    local ok, number = DB.run('insert', 'INSERT INTO faction_chat (faction_id, character_id, alias, text) VALUES (?, ?, ?, ?)', { faction.id, id, alias, text })
    if not ok then return false, 'database_error' end
    local message = { id = number, alias = alias, text = text, day = os.date('%d.%m.'), time = os.date('%H:%M') }
    for other in pairs(faction.members) do
        local target = other ~= id and Core.GetSourceByCharacterId(other)
        if target then
            TriggerClientEvent('rp_gangs:client:chat', target, message)
            -- Wer den Chat gerade offen hat, braucht keinen Hinweis. Der Inhalt steht nie darin.
            if not reading[target] or GetGameTimer() - reading[target] > 20000 then Factions.ring(target, 'Neue Nachricht') end
        end
    end
    message.mine = true
    return message
end)

Do.change('member', 'chat:name', function(src, id, faction, _, alias)
    if not hasPhone(src) then return false, 'no_phone' end
    alias = CleanText(alias, 2, 20)
    if not alias then return false, 'alias_length' end
    local ok, rows = DB.run('query', 'SELECT character_id FROM faction_aliases WHERE faction_id = ? AND alias = ? AND character_id <> ?', { faction.id, alias, id })
    if not ok then return false, 'database_error' end
    if rows[1] then return false, 'alias_taken' end
    if not DB.run('query', 'REPLACE INTO faction_aliases (character_id, faction_id, alias) VALUES (?, ?, ?)', { id, faction.id, alias }) then return false, 'database_error' end
    return alias
end)

-- Hinweis aufs Handy. Ohne Handy kommt nichts an.
function Factions.ring(src, text)
    if GetResourceState('rp_phone') == 'started' then exports.rp_phone:Notify(src, { app = 'crew', title = 'Crew', text = text }) end
end

AddEventHandler('playerDropped', function() lastSent[source], reading[source] = nil, nil end)
