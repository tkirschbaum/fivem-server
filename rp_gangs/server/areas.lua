-- Gebiete: Grenzen, Besitzer, Einnahmen. Kämpfe: war.lua
-- area = { id, name, income, labs = { 'weed' }, points = { { x, y } }, owner = fraktionsId oder nil, protected, active, paid }
Areas = { list = {} }
local W = Config.War
local here = {}     -- [gebietsId] = { [fraktionsId] = Anzahl lebender Mitglieder }, alle paar Sekunden neu
local presence = {} -- [gebietsId] = Sekunden heute, in denen jemand vom Besitzer da war
local today = os.date('%Y-%m-%d')

local function within(points, x, y)
    local inside, j = false, #points
    for i = 1, #points do
        local a, b = points[i], points[j]
        if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then inside = not inside end
        j = i
    end
    return inside
end

-- Überlappen sich zwei Gebiete, gilt das ältere.
function Areas.at(x, y)
    local found = nil
    for id, area in pairs(Areas.list) do if (not found or id < found.id) and within(area.points, x, y) then found = area end end
    return found
end

function Areas.load()
    local ok, count = DB.run('query', 'SELECT COUNT(*) AS n FROM faction_areas')
    if not ok then return false end
    if count[1].n == 0 then
        for _, area in ipairs(Config.Areas) do
            if not DB.run('insert', 'INSERT INTO faction_areas (name, income, labs, points) VALUES (?, ?, ?, ?)', { area.name, area.income, table.concat(area.labs, ','), json.encode(area.points) }) then return false end
        end
    end
    local read, rows = DB.run('query', 'SELECT id, name, income, labs, points, owner_id, protected_until, active_at, paid_on FROM faction_areas WHERE deleted_at IS NULL')
    if not read then return false end
    for _, row in ipairs(rows) do
        local labs = {}
        for lab in row.labs:gmatch('[^,]+') do labs[#labs + 1] = lab end
        Areas.list[row.id] = {
            id = row.id, name = row.name, income = row.income, labs = labs, points = json.decode(row.points), protected = row.protected_until, active = row.active_at, paid = row.paid_on,
            owner = Factions.list[row.owner_id or 0] and row.owner_id or nil,
        }
    end
    return true
end

function Areas.count(faction)
    local count = 0
    for _, area in pairs(Areas.list) do if area.owner == faction.id then count = count + 1 end end
    return count
end

function Areas.present(area, factionId) return here[area.id] and here[area.id][factionId] or 0 end
-- Die stärkste Gruppe außer dieser
function Areas.strongest(area, except)
    local most = 0
    for id, count in pairs(here[area.id] or {}) do if id ~= except then most = math.max(most, count) end end
    return most
end

-- Nur innerhalb von Do.change oder Do.alone. owner: Fraktion oder nil
function Areas.setOwner(area, owner, protected)
    local now = os.time()
    -- 0 statt nil: Lücken in den Werten verschiebt Lua
    if not DB.run('update', 'UPDATE faction_areas SET owner_id = NULLIF(?, 0), protected_until = ?, active_at = ?, paid_on = ? WHERE id = ?', { owner and owner.id or 0, protected or 0, now, today, area.id }) then return false end
    area.owner, area.protected, area.active, area.paid = owner and owner.id, protected or 0, now, today -- Geld gibt es ab morgen
    presence[area.id] = nil
    Labs.ownerChanged(area)
    return true
end

-- Was das Kontrollzentrum und die Verwaltung zeigen
function Areas.view()
    local list, now = {}, os.time()
    for _, area in pairs(Areas.list) do
        local owner = Factions.list[area.owner or 0]
        list[#list + 1] = {
            id = area.id, name = area.name, income = area.income, labs = area.labs, points = area.points,
            owner = owner and { id = owner.id, name = owner.name, color = owner.color } or false,
            protected = area.protected > now and os.date('%d.%m., %H:%M', area.protected) or false,
        }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- Einmal am Tag, sobald lange genug jemand da war
local function pay(area, faction)
    if area.retry and os.time() < area.retry then return end
    area.active = os.time()
    DB.run('update', 'UPDATE faction_areas SET active_at = ? WHERE id = ?', { area.active, area.id })
    if area.paid == today or area.income < 1 then return end
    -- Erst der Vermerk, dann das Geld: Lieber einmal zu wenig als doppelt.
    if not DB.run('update', 'UPDATE faction_areas SET paid_on = ? WHERE id = ?', { today, area.id }) then return end
    local before = area.paid
    area.paid = today
    local ok = exports.rp_inventory:AddToStash(Factions.stashId(faction), W.item, area.income, Config.Stash.slots)
    if ok then
        area.retry = nil
        Factions.log(faction, 'stash', 'Gebiet ' .. area.name, nil, W.item, area.income)
        Factions.log(faction, 'event', area.name, ('hat %d $ eingebracht.'):format(area.income))
        return
    end
    area.paid, area.retry = before, os.time() + 300
    DB.run('update', 'UPDATE faction_areas SET paid_on = ? WHERE id = ?', { before, area.id })
    for id in pairs(faction.members) do
        local src = Core.GetSourceByCharacterId(id)
        if src then Notice(src, ('Das Geld aus %s passt nicht ins Lager. Macht dort Platz.'):format(area.name), true) end
    end
end

local function scan()
    here = {}
    for _, src in ipairs(Core.GetActiveSources()) do
        local faction = Factions.of(CharacterId(src))
        local at, ped = nil, nil
        if faction then at, ped = Position(src) end
        if at and GetEntityHealth(ped) > 0 and GetPlayerRoutingBucket(src) == 0 then
            local vehicle = GetVehiclePedIsIn(ped, false)
            local kind = vehicle ~= 0 and GetVehicleType(vehicle)
            local area = kind ~= 'heli' and kind ~= 'plane' and Areas.at(at.x, at.y) -- Überfliegen zählt nicht
            if area then
                here[area.id] = here[area.id] or {}
                here[area.id][faction.id] = (here[area.id][faction.id] or 0) + 1
            end
        end
    end
end

-- seconds: Zeit seit dem letzten Aufruf
function Areas.tick(seconds)
    scan()
    local day = os.date('%Y-%m-%d')
    if day ~= today then today, presence = day, {} end
    for _, area in pairs(Areas.list) do
        local faction = Factions.list[area.owner or 0]
        if faction then
            if Areas.present(area, faction.id) > 0 then
                presence[area.id] = (presence[area.id] or 0) + seconds
                if presence[area.id] >= W.presence * 60 and (area.paid ~= today or os.time() - area.active > 600) then pay(area, faction) end
            elseif os.time() - area.active > W.idleDays * 86400 and not War.of(area) and Areas.setOwner(area, nil) then
                Factions.log(faction, 'event', area.name, 'ist wieder frei. Es war zu lange niemand da.')
                War.tell(faction, ('Ihr habt %s verloren. Es war zu lange niemand von euch da.'):format(area.name))
            end
        end
    end
end

-- Verwaltung ----------------------------------------------------------------------------------------

local function crosses(a, b, c, d)
    local function side(p, q, r) return (q[1] - p[1]) * (r[2] - p[2]) - (q[2] - p[2]) * (r[1] - p[1]) end
    return side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0
end

local function cleanPoints(points)
    if type(points) ~= 'table' or #points < 3 or #points > 40 then return nil end
    local list, map = {}, Config.Map
    for index, point in ipairs(points) do
        local x, y = type(point) == 'table' and tonumber(point[1]), type(point) == 'table' and tonumber(point[2])
        if not x or not y or not (x >= map.left and x <= map.left + map.columns * map.tile and y <= map.top and y >= map.top - map.rows * map.tile) then return nil end
        list[index] = { math.floor(x + 0.5), math.floor(y + 0.5) }
    end
    for i = 1, #list do
        for j = i + 1, #list do if crosses(list[i], list[i % #list + 1], list[j], list[j % #list + 1]) then return nil end end
    end
    return list
end

-- data = { id oder nil, name, income, labs = { weed = true }, points, owner = fraktionsId oder false }
Do.change('admin', 'admin:area', function(src, _, data)
    if type(data) ~= 'table' then return false, 'invalid_data' end
    local area = data.id and Areas.list[math.tointeger(tonumber(data.id))]
    if data.id and not area then return false, 'area_gone' end
    local name, income, points = CleanText(data.name, 3, 30), math.tointeger(tonumber(data.income)), cleanPoints(data.points)
    if not name then return false, 'area_name' end
    if not income or income < 0 or income > 100000 then return false, 'area_income' end
    if not points then return false, 'area_points' end
    local labs = {}
    for _, lab in ipairs(Config.Labs) do if type(data.labs) == 'table' and data.labs[lab.id] == true then labs[#labs + 1] = lab.id end end
    local owner = data.owner and Factions.list[math.tointeger(tonumber(data.owner))] or nil
    if data.owner and not owner then return false, 'faction_gone' end
    if owner and (not area or area.owner ~= owner.id) and Areas.count(owner) >= W.maxAreas then return false, 'too_many_areas' end
    if area then
        if not DB.run('update', 'UPDATE faction_areas SET name = ?, income = ?, labs = ?, points = ? WHERE id = ?', { name, income, table.concat(labs, ','), json.encode(points), area.id }) then return false, 'database_error' end
        area.name, area.income, area.labs, area.points = name, income, labs, points
    else
        local ok, id = DB.run('insert', 'INSERT INTO faction_areas (name, income, labs, points) VALUES (?, ?, ?, ?)', { name, income, table.concat(labs, ','), json.encode(points) })
        if not ok then return false, 'database_error' end
        area = { id = id, name = name, income = income, labs = labs, points = points, protected = 0, active = 0, paid = '' }
        Areas.list[id] = area
    end
    if area.owner ~= (owner and owner.id) then
        War.cancel(function(attack) return attack.area == area.id end)
        if not Areas.setOwner(area, owner) then return false, 'database_error' end
    end
    local _, admin = CharacterId(src)
    print(('[rp_gangs] %s hat das Gebiet %s gespeichert.'):format(admin, name))
    return { id = area.id }
end)

Do.change('admin', 'admin:area:delete', function(src, _, id)
    local area = Areas.list[math.tointeger(tonumber(id))]
    if not area then return false, 'area_gone' end
    War.cancel(function(attack) return attack.area == area.id end)
    if not Labs.remove(area.id) then return false, 'database_error' end
    if not DB.run('update', 'UPDATE faction_areas SET deleted_at = NOW(), owner_id = NULL WHERE id = ?', { area.id }) then return false, 'database_error' end
    Areas.list[area.id] = nil
    local _, admin = CharacterId(src)
    print(('[rp_gangs] %s hat das Gebiet %s gelöscht.'):format(admin, area.name))
    return true
end)
