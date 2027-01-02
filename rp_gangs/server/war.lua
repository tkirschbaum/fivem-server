-- Angriffe auf Gebiete. Angekündigt wird am Nachmittag, gekämpft am Abend. Freie Gebiete nimmt man ohne Ankündigung ein.
-- attack = { id, area = gebietsId, attacker, defender = fraktionsIds (defender nil: freies Gebiet), starts, fight = { ours, theirs, ready } }
War = { list = {} }
local W = Config.War
local LENGTH = W.minutes * 60

local function clock(time) return os.date('%H:%M', time) end
local function atHour(hour)
    local now = os.date('*t')
    return os.time({ year = now.year, month = now.month, day = now.day, hour = hour, min = 0, sec = 0 })
end

local function online(faction)
    local list = {}
    for id in pairs(faction and faction.members or {}) do list[#list + 1] = Core.GetSourceByCharacterId(id) end
    return list
end

-- Hinweis am Bildschirm und am Handy
function War.tell(faction, text)
    for _, src in ipairs(online(faction)) do
        Notice(src, text)
        Factions.ring(src, text)
    end
end

function War.of(area) for _, attack in pairs(War.list) do if attack.area == area.id then return attack end end end

function War.load()
    local ok, rows = DB.run('query', "SELECT id, area_id, attacker_id, defender_id, starts_at FROM faction_attacks WHERE result = ''")
    if not ok then return false end
    for _, row in ipairs(rows) do
        local area = Areas.list[row.area_id]
        local valid = area and Factions.list[row.attacker_id] and area.owner == row.defender_id and os.time() < row.starts_at + LENGTH
        if valid then War.list[row.id] = { id = row.id, area = row.area_id, attacker = row.attacker_id, defender = row.defender_id, starts = row.starts_at }
        else DB.run('update', "UPDATE faction_attacks SET result = 'void' WHERE id = ?", { row.id }) end
    end
    return true
end

local function finish(attack, result)
    DB.run('update', 'UPDATE faction_attacks SET result = ? WHERE id = ?', { result, attack.id })
    War.list[attack.id] = nil
    for _, id in ipairs({ attack.attacker, attack.defender }) do
        for _, src in ipairs(online(Factions.list[id])) do TriggerClientEvent('rp_gangs:client:fight', src, false) end
    end
end

-- Fällt aus, zum Beispiel weil es die Fraktion nicht mehr gibt. test(attack)
function War.cancel(test)
    for _, attack in pairs(War.list) do
        if test(attack) then
            local text = ('Der Kampf um %s fällt aus.'):format(Areas.list[attack.area].name)
            finish(attack, 'void')
            War.tell(Factions.list[attack.attacker], text)
            War.tell(Factions.list[attack.defender or 0], text)
        end
    end
end

-- Uhrzeiten, die man jetzt noch wählen kann
local function times()
    local list, now = {}, os.time()
    if now < atHour(W.announce[1]) or now >= atHour(W.announce[2]) then return list end
    for start = atHour(W.fight[1]), atHour(W.fight[2]) - LENGTH, W.step * 60 do
        if start >= now + W.prepare * 60 then list[#list + 1] = start end
    end
    return list
end

-- Darf diese Fraktion noch ein Gebiet angreifen, das um start umkämpft wäre?
local function may(faction, area, start)
    if War.of(area) then return false, 'area_attacked' end
    if area.protected > start then return false, 'area_protected' end
    local planned = 0
    for _, attack in pairs(War.list) do
        if attack.attacker == faction.id then planned = planned + 1 end
        for _, side in ipairs({ attack.attacker, attack.defender }) do
            if (side == faction.id or side == area.owner) and math.abs(attack.starts - start) < LENGTH then return false, 'time_taken' end
        end
    end
    if planned > 0 then return false, 'already_attacking' end
    if Areas.count(faction) >= W.maxAreas then return false, 'too_many_areas' end
    return true
end

local function start(area, faction, at)
    local ok, id = DB.run('insert', 'INSERT INTO faction_attacks (area_id, attacker_id, defender_id, starts_at) VALUES (?, ?, NULLIF(?, 0), ?)', { area.id, faction.id, area.owner or 0, at })
    if not ok then return nil end
    local attack = { id = id, area = area.id, attacker = faction.id, defender = area.owner, starts = at }
    War.list[id] = attack
    return attack
end

-- Ankündigen im Kontrollzentrum. time: '18:30'
Do.change('member', 'attack', function(src, _, faction, member, areaId, time)
    local ok, err = Factions.at(src, faction, 'control')
    if not ok then return false, err end
    if not Factions.has(faction, member, 'war') then return false, 'no_right' end
    local area = Areas.list[math.tointeger(tonumber(areaId))]
    if not area then return false, 'area_gone' end
    local owner = Factions.list[area.owner or 0]
    if not owner then return false, 'area_free' end
    if owner == faction then return false, 'own_area' end
    local at = nil
    for _, entry in ipairs(times()) do if clock(entry) == time then at = entry end end
    if not at then return false, 'announce_time' end
    ok, err = may(faction, area, at)
    if not ok then return false, err end
    if not start(area, faction, at) then return false, 'database_error' end
    Factions.log(faction, 'event', member.name, ('hat einen Angriff auf %s um %s Uhr angekündigt.'):format(area.name, time))
    Factions.log(owner, 'event', faction.name, ('will um %s Uhr %s angreifen.'):format(time, area.name))
    War.tell(faction, ('Heute um %s Uhr greift ihr %s an.'):format(time, area.name))
    War.tell(owner, ('%s will heute um %s Uhr %s angreifen.'):format(faction.name, time, area.name))
    return true
end)

-- Freies Gebiet: Man steht darin und fängt sofort an.
Do.change('member', 'take', function(src, _, faction, member)
    if not Factions.has(faction, member, 'war') then return false, 'no_right' end
    local at, now = Position(src), os.time()
    local area = at and GetPlayerRoutingBucket(src) == 0 and Areas.at(at.x, at.y)
    if not area or area.owner then return false, 'no_free_area' end
    if now < atHour(W.fight[1]) or now > atHour(W.fight[2]) - LENGTH then return false, 'fight_time' end
    if Areas.present(area, faction.id) < W.attackers then return false, 'too_few' end
    local ok, err = may(faction, area, now)
    if not ok then return false, err end
    if not start(area, faction, now) then return false, 'database_error' end
    Factions.log(faction, 'event', member.name, ('nimmt mit euch %s ein.'):format(area.name))
    War.tell(faction, ('Ihr nehmt %s ein. Haltet es %d Minuten.'):format(area.name, W.minutes))
    return area.name
end)

local function decide(attack, area, attacker, defender)
    local won = attack.fight.ours > attack.fight.theirs
    local protected = os.time() + W.protectDays * 86400
    -- In der Zwischenzeit kann ein Gebiet dazugekommen sein.
    if won and Areas.count(attacker) >= W.maxAreas then won = false end
    if won then
        if not Areas.setOwner(area, attacker, protected) then return end -- gleich noch einmal
    elseif defender then
        if not DB.run('update', 'UPDATE faction_areas SET protected_until = ?, active_at = ? WHERE id = ?', { protected, os.time(), area.id }) then return end
        area.protected, area.active = protected, os.time()
    end
    finish(attack, won and 'won' or 'lost')
    if won then
        Factions.log(attacker, 'event', area.name, 'gehört jetzt euch.')
        War.tell(attacker, ('%s gehört jetzt euch.'):format(area.name))
        if defender then
            Factions.log(defender, 'event', area.name, ('gehört jetzt %s.'):format(attacker.name))
            War.tell(defender, ('Ihr habt %s an %s verloren.'):format(area.name, attacker.name))
        end
    else
        Factions.log(attacker, 'event', area.name, 'habt ihr nicht bekommen.')
        War.tell(attacker, ('Ihr habt %s nicht bekommen.'):format(area.name))
        if defender then
            Factions.log(defender, 'event', area.name, 'habt ihr verteidigt.')
            War.tell(defender, ('Ihr habt %s verteidigt.'):format(area.name))
        end
    end
end

-- Nach Areas.tick, seconds: Zeit seit dem letzten Aufruf
function War.tick(seconds)
    local now = os.time()
    for _, attack in pairs(War.list) do
        local area, attacker, defender = Areas.list[attack.area], Factions.list[attack.attacker], Factions.list[attack.defender or 0]
        if now >= attack.starts then
            if not attack.fight then
                attack.fight = { ours = 0, theirs = 0, ready = false }
                if defender then
                    War.tell(attacker, ('Der Kampf um %s hat begonnen.'):format(area.name))
                    War.tell(defender, ('Der Kampf um %s hat begonnen.'):format(area.name))
                end
            end
            local fight = attack.fight
            local ours = Areas.present(area, attacker.id)
            local theirs = defender and Areas.present(area, defender.id) or Areas.strongest(area, attacker.id)
            if ours >= W.attackers then fight.ready = true end
            -- Gleichstand zählt für die Besitzer.
            if fight.ready and ours > theirs then fight.ours = fight.ours + seconds else fight.theirs = fight.theirs + seconds end
            local left = attack.starts + LENGTH - now
            if left <= 0 then
                decide(attack, area, attacker, defender)
            else
                local share = fight.ours / (fight.ours + fight.theirs)
                for _, src in ipairs(online(attacker)) do TriggerClientEvent('rp_gangs:client:fight', src, { id = attack.id, name = area.name, points = area.points, attack = true, we = ours, they = theirs, share = share, left = left, need = not fight.ready and W.attackers or nil }) end
                for _, src in ipairs(online(defender)) do TriggerClientEvent('rp_gangs:client:fight', src, { id = attack.id, name = area.name, points = area.points, we = theirs, they = ours, share = 1 - share, left = left }) end
            end
        elseif not attack.warned and attack.starts - now <= 600 then
            attack.warned = true
            War.tell(attacker, ('In 10 Minuten beginnt euer Angriff auf %s.'):format(area.name))
            War.tell(defender, ('In 10 Minuten greift %s %s an.'):format(attacker.name, area.name))
        end
    end
end

-- Was ansteht, aus Sicht einer Fraktion
function War.lines(faction)
    local list = {}
    for _, attack in pairs(War.list) do
        if attack.attacker == faction.id or attack.defender == faction.id then
            local other = Factions.list[attack.attacker == faction.id and attack.defender or attack.attacker]
            list[#list + 1] = {
                id = attack.id, area = attack.area, name = Areas.list[attack.area].name, time = clock(attack.starts), at = attack.starts, attack = attack.attacker == faction.id,
                with = attack.attacker == faction.id and not attack.defender and '' or other and other.name or '',
            }
        end
    end
    table.sort(list, function(a, b) return a.at < b.at end)
    return list
end

function War.times()
    local list = {}
    for index, time in ipairs(times()) do list[index] = clock(time) end
    return list
end

CreateThread(function()
    local STEP = 5
    while true do
        Wait(STEP * 1000)
        if DB.ready then
            Do.alone(Areas.tick, STEP)
            Do.alone(War.tick, STEP)
        end
    end
end)
