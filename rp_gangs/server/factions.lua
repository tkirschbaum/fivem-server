-- Alle Fraktionen im Arbeitsspeicher. Jede Änderung geht zuerst in die Datenbank.
-- faction = { id, name, color, message, ranks = { [id] = rank }, members = { [charakterId] = member }, places = { [kind] = { x, y, z } },
--             lockers = { [charakterId] = { number, broken } } }
-- rank    = { id, level, label, boss, rights = { [recht] = true } }
-- member  = { id, name, rank = rankId }
Factions = { list = {} }
local factionOf = {} -- [charakterId] = faction
local reminded = {} -- [charakterId:angriffId] = true, beim Anmelden schon erinnert

function Factions.of(characterId) return factionOf[characterId] end

local function newFaction(row) return { id = row.id, name = row.name, color = row.color, message = row.message or '', ranks = {}, members = {}, places = {}, lockers = {} } end

function Factions.addRank(faction, row)
    local rights = {}
    for right in tostring(row.rights):gmatch('[^,]+') do rights[right] = true end
    faction.ranks[row.id] = { id = row.id, level = row.level, label = row.label, boss = row.boss == 1 or row.boss == true, rights = rights }
end

function Factions.load()
    local results = {}
    for index, sql in ipairs({
        'SELECT id, name, color, message FROM factions WHERE deleted_at IS NULL',
        'SELECT id, faction_id, level, label, rights, boss FROM faction_ranks',
        'SELECT character_id, faction_id, rank_id, name FROM faction_members',
        'SELECT faction_id, kind, x, y, z FROM faction_places',
        'SELECT faction_id, character_id, number, broken FROM faction_lockers',
    }) do
        local ok, rows = DB.run('query', sql)
        if not ok then return false end
        results[index] = rows
    end
    local list = {}
    for _, row in ipairs(results[1]) do list[row.id] = newFaction(row) end
    for _, row in ipairs(results[2]) do if list[row.faction_id] then Factions.addRank(list[row.faction_id], row) end end
    for _, row in ipairs(results[3]) do
        local faction = list[row.faction_id]
        if faction and faction.ranks[row.rank_id] then
            faction.members[row.character_id] = { id = row.character_id, name = row.name, rank = row.rank_id }
            factionOf[row.character_id] = faction
        end
    end
    for _, row in ipairs(results[4]) do if list[row.faction_id] then list[row.faction_id].places[row.kind] = { x = row.x, y = row.y, z = row.z } end end
    for _, row in ipairs(results[5]) do if list[row.faction_id] then list[row.faction_id].lockers[row.character_id] = { number = row.number, broken = row.broken == 1 or row.broken == true } end end
    Factions.list = list
    for _, name in ipairs({ 'faction_log', 'faction_chat' }) do DB.run('update', ('DELETE FROM %s WHERE created_at < NOW() - INTERVAL ? DAY'):format(name), { Config.LogDays }) end
    return true
end

-- Ränge von unten nach oben
function Factions.ranks(faction)
    local list = {}
    for _, rank in pairs(faction.ranks) do list[#list + 1] = rank end
    table.sort(list, function(a, b) return a.level < b.level end)
    return list
end

function Factions.rankOf(faction, member) return faction.ranks[member.rank] end
function Factions.has(faction, member, right)
    local rank = Factions.rankOf(faction, member)
    return rank.boss or rank.rights[right] == true
end
function Factions.boss(faction)
    for _, member in pairs(faction.members) do if Factions.rankOf(faction, member).boss then return member end end
end
function Factions.size(faction)
    local count = 0
    for _ in pairs(faction.members) do count = count + 1 end
    return count
end

-- Protokoll. Der Spieler muss darauf nicht warten.
function Factions.log(faction, kind, name, text, item, amount)
    CreateThread(function()
        DB.run('insert', 'INSERT INTO faction_log (faction_id, kind, name, text, item, amount) VALUES (?, ?, ?, ?, ?, ?)',
            { faction.id, kind, name or '', text or '', item or '', amount or 0 })
    end)
end

-- Ändern. Nur innerhalb von Do.change aufrufen. ---------------------------------------------------

function Factions.create(name, color)
    local ok, id = DB.run('insert', 'INSERT INTO factions (name, color) VALUES (?, ?)', { name, color })
    if not ok then return nil, 'database_error' end
    local marks, values = {}, {}
    for level, rank in ipairs(Config.Ranks) do
        marks[level] = '(?, ?, ?, ?, ?)'
        for _, value in ipairs({ id, level, rank.label, table.concat(rank.rights, ','), level == #Config.Ranks and 1 or 0 }) do values[#values + 1] = value end
    end
    ok = DB.run('query', 'INSERT INTO faction_ranks (faction_id, level, label, rights, boss) VALUES ' .. table.concat(marks, ', '), values)
    local read, rows = ok, nil
    if ok then read, rows = DB.run('query', 'SELECT id, level, label, rights, boss FROM faction_ranks WHERE faction_id = ?', { id }) end
    if not read then
        DB.run('update', 'UPDATE factions SET deleted_at = NOW() WHERE id = ?', { id })
        return nil, 'database_error'
    end
    local faction = newFaction({ id = id, name = name, color = color })
    for _, row in ipairs(rows) do Factions.addRank(faction, row) end
    Factions.list[id] = faction
    return faction
end

function Factions.join(faction, characterId, name, rankId)
    if factionOf[characterId] then return false, 'has_faction' end
    if Factions.size(faction) >= Config.MaxMembers then return false, 'faction_full' end
    if not DB.run('query', 'INSERT INTO faction_members (character_id, faction_id, rank_id, name) VALUES (?, ?, ?, ?)', { characterId, faction.id, rankId, name }) then return false, 'database_error' end
    faction.members[characterId] = { id = characterId, name = name, rank = rankId }
    factionOf[characterId] = faction
    Factions.sync(characterId)
    return true
end

function Factions.setRank(faction, member, rank)
    local ranks, old = Factions.ranks(faction), rank.boss and Factions.boss(faction)
    if old == member then return true end
    if old then -- Übergabe: Der alte Chef rutscht eins herunter.
        local below = ranks[#ranks - 1]
        if not DB.run('update', 'UPDATE faction_members SET rank_id = CASE character_id WHEN ? THEN ? ELSE ? END WHERE character_id IN (?, ?)', { member.id, rank.id, below.id, member.id, old.id }) then return false, 'database_error' end
        old.rank = below.id
        Factions.sync(old.id)
    elseif not DB.run('update', 'UPDATE faction_members SET rank_id = ? WHERE character_id = ?', { rank.id, member.id }) then
        return false, 'database_error'
    end
    member.rank = rank.id
    Factions.sync(member.id)
    return true
end

function Factions.remove(faction, member)
    if not DB.run('update', 'DELETE FROM faction_members WHERE character_id = ?', { member.id }) then return false, 'database_error' end
    faction.members[member.id] = nil
    factionOf[member.id] = nil
    Factions.sync(member.id)
    return true
end

function Factions.dissolve(faction)
    if not DB.run('update', 'UPDATE factions SET deleted_at = NOW() WHERE id = ?', { faction.id }) then return false, 'database_error' end
    DB.run('update', 'DELETE FROM faction_members WHERE faction_id = ?', { faction.id })
    Factions.list[faction.id] = nil
    for id in pairs(faction.members) do factionOf[id] = nil end
    Factions.syncAll()
    return true
end

-- Den Spielern sagen, was sich geändert hat ---------------------------------------------------------

function Factions.stashId(faction) return ('fraktion:%d:lager'):format(faction.id) end

local function sendState(src, characterId)
    local faction, state = factionOf[characterId], { admin = IsAdmin(src), lockers = {} }
    for _, other in pairs(Factions.list) do
        local place = other.places.lockers
        if place then state.lockers[#state.lockers + 1] = { id = other.id, x = place.x, y = place.y, z = place.z } end
    end
    if faction then
        local member = faction.members[characterId]
        state.faction = { id = faction.id, name = faction.name, color = faction.color, places = faction.places, invite = Factions.has(faction, member, 'invite'), war = Factions.has(faction, member, 'war'), stash = Factions.has(faction, member, 'stash') }
    end
    state.labs, state.traders = Labs.places(faction)
    TriggerClientEvent('rp_gangs:client:state', src, state)
end

-- Rechte geändert: Ein offenes Lager geht zu, damit die neuen gleich gelten.
function Factions.sync(characterId)
    local src = Core.GetSourceByCharacterId(characterId)
    if not src then return end
    sendState(src, characterId)
    local open = exports.rp_inventory:GetOpenStash(src)
    if type(open) == 'string' and open:match('^fraktion:%d+:lager$') then exports.rp_inventory:CloseInventory(src) end
end

function Factions.syncAll() for _, src in ipairs(Core.GetActiveSources()) do Factions.sync(CharacterId(src)) end end

-- Nur neue Orte, ohne offene Lager zu schließen
function Factions.refreshAll()
    for _, src in ipairs(Core.GetActiveSources()) do
        local id = CharacterId(src)
        if id then sendState(src, id) end
    end
end

function Factions.hello(src)
    local id, name = CharacterId(src)
    if not id or not DB.ready then return end
    sendState(src, id)
    local faction = factionOf[id]
    if faction then
        faction.members[id].name = name
        DB.run('update', 'UPDATE faction_members SET name = ?, seen_at = NOW() WHERE character_id = ?', { name, id })
        for _, line in ipairs(War.lines(faction)) do
            local key = id .. ':' .. line.id
            if line.with ~= '' and not reminded[key] then
                reminded[key] = true
                Factions.ring(src, line.attack and ('Heute um %s Uhr greift ihr %s an.'):format(line.time, line.name) or ('%s will heute um %s Uhr %s angreifen.'):format(line.with, line.time, line.name))
            end
        end
    end
end
