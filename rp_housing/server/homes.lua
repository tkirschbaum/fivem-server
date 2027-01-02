-- Alle Wohnungen und Häuser im Speicher: Orte aus shared/places.lua, Bewohner aus der Datenbank
Homes = {
    list = {},   -- [ort] = { place, number, kind = 'rent'/'own', building, label, door, room, size, price, garage, bucket, tenure, open, search }
    order = {},  -- dieselben in fester Reihenfolge
    doors = {},  -- [id] = { id, label, door, homes } Wohnanlage oder Haus
    evicted = {},  -- [tenureId] = { id, place, owner, ended } alte Sachen nach einem Rauswurf
}
-- tenure = { id, place, owner, name, kind, price, lock, due, alarm, robbed, sealed, members = { [charakterId] = name } }
local DAY = 86400

local function addDoor(entry) Homes.doors[entry.id] = { id = entry.id, label = entry.label, door = entry.door, homes = {} } return Homes.doors[entry.id] end
local function addHome(door, home)
    home.door, home.size = door, Config.Sizes[home.sizeName]
    Homes.order[#Homes.order + 1] = home
    home.bucket = Config.FirstBucket + #Homes.order
    Homes.list[home.place], door.homes[#door.homes + 1] = home, home
end

for _, b in ipairs(Config.Buildings) do
    local door = addDoor(b)
    door.building = true
    for number = 1, b.units do
        addHome(door, { place = ('%s:%d'):format(b.id, number), number = number, kind = 'rent', label = ('%s, Nr. %d'):format(b.label, number), room = b.interior, sizeName = b.size, price = b.price })
    end
end
for _, h in ipairs(Config.Houses) do
    addHome(addDoor(h), { place = h.id, kind = 'own', label = h.label, room = h.interior, sizeName = h.size, price = h.price, garage = true })
end

-- Kennung an jeder Buchung, damit sie in money_log wiederzufinden ist
function Homes.booked(characterId, tag)
    local ok, id = DB.run('scalar', 'SELECT id FROM money_log WHERE character_id = ? AND reason LIKE ? LIMIT 1', { characterId, Like(tag):sub(2) })
    return ok, id ~= nil
end

local COLUMNS = "SELECT t.*, CONCAT(c.firstname, ' ', c.lastname) AS owner_name, c.deleted_at IS NOT NULL AS gone FROM housing_tenures t JOIN characters c ON c.id = t.character_id "
function Homes.tenure(row)
    return { id = row.id, place = row.place, owner = row.character_id, name = row.owner_name, kind = row.kind, price = row.price, lock = row.lock_no, due = row.due_at,
        alarm = tonumber(row.alarm) == 1, robbed = row.robbed_at, sealed = row.sealed ~= '' and row.sealed or nil, members = {} }
end

function Homes.load()
    local ok, points = DB.run('query', 'SELECT * FROM housing_points')
    if not ok then return false end
    for _, row in ipairs(points or {}) do Homes.setPoint(row.owner, row.kind, { x = row.x, y = row.y, z = row.z, h = row.h }) end
    if not Deals.settle(true) then return false end
    local active, rows = DB.run('query', COLUMNS .. "WHERE t.status IN ('active', 'evicted')")
    local found, members = DB.run('query', "SELECT m.tenure_id, m.character_id, CONCAT(c.firstname, ' ', c.lastname) AS name FROM housing_members m JOIN characters c ON c.id = m.character_id WHERE c.deleted_at IS NULL")
    if not active or not found then return false end
    local byId = {}
    for _, row in ipairs(rows or {}) do
        local home = Homes.list[row.place]
        if row.status == 'evicted' then
            Homes.evicted[row.id] = { id = row.id, place = row.place, owner = row.character_id, ended = row.ended_at }
        elseif home then
            home.tenure = Homes.tenure(row)
            byId[row.id] = home.tenure
        else
            print(('^3[rp_housing] Mietvertrag %d gehört zu einem Ort, den es nicht mehr gibt: %s^7'):format(row.id, row.place))
        end
    end
    for _, row in ipairs(members or {}) do if byId[row.tenure_id] then byId[row.tenure_id].members[row.character_id] = row.name end end
    for _, home in ipairs(Homes.order) do Homes.garage(home) end
    return true
end

-- Orte -------------------------------------------------------------------------------------------------

-- owner: 'door:<id>' oder 'room:<id>'
Homes.moved = {} -- [owner] = { [kind] = Vorgabe }, im Spiel versetzte Punkte
local function pointOf(what, id)
    if what == 'door' then return Homes.doors[id] end
    return what == 'room' and Config.Interiors[id] or nil
end
function Homes.setPoint(owner, kind, pos)
    local what, id = owner:match('^(%a+):(.+)$')
    local target = pointOf(what, id)
    if target and target[kind] then
        Homes.moved[owner] = Homes.moved[owner] or {}
        Homes.moved[owner][kind] = Homes.moved[owner][kind] or target[kind]
    end
    if what == 'door' and kind == 'door' and Homes.doors[id] then Homes.doors[id].door = pos return true end
    if what == 'room' and Config.Interiors[id] and (kind == 'exit' or kind == 'stash' or kind == 'wardrobe') then Config.Interiors[id][kind] = pos return true end
    return false
end
function Homes.resetPoints(owner)
    local target = pointOf(owner:match('^(%a+):(.+)$'))
    for kind, pos in pairs(Homes.moved[owner] or {}) do target[kind] = pos end
    Homes.moved[owner] = nil
end
function Homes.room(home) return Config.Interiors[home.room] end

-- Alle Orte für die Clients
function Homes.places()
    local doors = {}
    for id, door in pairs(Homes.doors) do doors[#doors + 1] = { id = id, label = door.label, building = door.building, pos = door.door } end
    return { doors = doors, rooms = Config.Interiors }
end

-- Bewohner ---------------------------------------------------------------------------------------------

-- 'owner', 'member' oder nil
function Homes.role(home, characterId)
    local t = home.tenure
    return t and (t.owner == characterId and 'owner' or t.members[characterId] and 'member') or nil
end

function Homes.owned(characterId, kind)
    local count = 0
    for _, home in ipairs(Homes.order) do if home.kind == kind and home.tenure and home.tenure.owner == characterId then count = count + 1 end end
    return count
end
function Homes.limit(characterId, kind)
    if Homes.owned(characterId, kind) < (kind == 'rent' and Config.MaxFlats or Config.MaxHouses) then return true end
    return false, kind == 'rent' and 'has_flat' or 'has_houses'
end

-- Alle Bewohner, die gerade im Spiel sind
function Homes.residents(home)
    local list, t = {}, home.tenure
    if not t then return list end
    for _, src in ipairs(Core.GetActiveSources()) do
        local id = CharacterId(src)
        if id and Homes.role(home, id) then list[#list + 1] = src end
    end
    return list
end

local function lockOf(home) return ('%d-%d'):format(home.tenure.id, home.tenure.lock) end
function Homes.keyMeta(home) return { home = home.place, lock = lockOf(home), label = home.label } end
function Homes.hasKey(src, home)
    if not home.tenure then return false end
    for _, item in ipairs(exports.rp_inventory:GetItems(src, 'home_key') or {}) do
        if item.meta and item.meta.home == home.place and item.meta.lock == lockOf(home) then return true end
    end
    return false
end

function Homes.stashId(tenureId, safe) return ('wohnung:%d:%s'):format(tenureId, safe and 'tresor' or 'lager') end
function Homes.isEmpty(tenureId)
    for _, safe in ipairs({ false, true }) do
        local contents, err = exports.rp_inventory:GetStashContents(Homes.stashId(tenureId, safe))
        if not contents then return false, err or 'database_error' end
        if next(contents) then return false, 'not_empty' end
    end
    return true
end

-- Garage am Haus: nur für Bewohner, versiegelt für niemanden
function Homes.garage(home)
    if not home.garage then return end
    local t, id = home.tenure, 'haus:' .. home.place
    if not t or t.sealed then return exports.rp_vehicles:SetPrivateGarage(id, false) end
    local characters = { t.owner }
    for member in pairs(t.members) do characters[#characters + 1] = member end
    exports.rp_vehicles:SetPrivateGarage(id, { label = home.label, pos = home.door.door, reach = Config.GarageReach }, characters)
end

-- Was der Client wissen muss: die eigenen Wohnungen für Karte und Handy-App
function Homes.hello(src)
    local id = DB.ready and CharacterId(src)
    if not id then return end
    local own = {}
    for _, home in ipairs(Homes.order) do
        local role = Homes.role(home, id)
        if role then own[#own + 1] = { place = home.place, door = home.door.id, label = home.label, kind = home.kind, role = role } end
    end
    TriggerClientEvent('rp_housing:client:state', src, { places = Homes.places(), own = own })
end
function Homes.changed(home, ...)
    Homes.garage(home)
    local tell = {}
    for _, src in ipairs(Homes.residents(home)) do tell[src] = true end
    for _, characterId in ipairs({ ... }) do tell[Core.GetSourceByCharacterId(characterId) or 0] = true end
    tell[0] = nil
    for src in pairs(tell) do Homes.hello(src) end
end

-- Mietvertrag oder Besitz endet. status: 'ended' oder 'evicted'. Alle müssen raus. Die Datenbank ist schon geschrieben.
function Homes.clear(home, status)
    local t = home.tenure
    if not t then return end
    Inside.clear(home)
    local people = { t.owner }
    for member in pairs(t.members) do people[#people + 1] = member end
    home.tenure, home.open, home.search = nil, nil, nil
    if status == 'evicted' then Homes.evicted[t.id] = { id = t.id, place = home.place, owner = t.owner, ended = os.time() } end
    Homes.changed(home, table.unpack(people))
end

function Homes.log(home, kind, src, text, alarm)
    local id, name = CharacterId(src)
    return DB.run('insert', 'INSERT INTO housing_log (tenure_id, kind, character_id, name, text, alarm) VALUES (?, ?, ?, ?, ?, ?)', { home.tenure.id, kind, id, name, text or '', alarm and 1 or 0 })
end

-- Nachricht aufs Handy. Ohne Handy als Hinweis am Bildschirm
function Homes.notify(src, title, text)
    if GetResourceState('rp_phone') == 'started' and exports.rp_phone:GetNumber(src) then exports.rp_phone:Notify(src, { app = 'home', title = title, text = text })
    else Notice(src, title .. ': ' .. text) end
end
function Homes.notifyCharacter(characterId, title, text)
    local src = Core.GetSourceByCharacterId(characterId)
    if src then Homes.notify(src, title, text) end
end
Homes.DAY = DAY
