-- Verwaltung: Orte im Spiel ansehen und richtig setzen, Wohnungen räumen
local KINDS = { door = { 'door' }, room = { 'exit', 'stash', 'wardrobe' } }

Do.read('admin', 'admin:list', function()
    local doors, rooms = {}, {}
    local function add(door)
        local taken = {}
        for _, home in ipairs(door.homes) do if home.tenure then taken[#taken + 1] = { place = home.place, label = home.label, owner = home.tenure.name } end end
        doors[#doors + 1] = { id = door.id, label = door.label, units = #door.homes, taken = taken, room = door.homes[1].room, moved = Homes.moved['door:' .. door.id] ~= nil }
    end
    for _, list in ipairs({ Config.Buildings, Config.Houses }) do for _, entry in ipairs(list) do add(Homes.doors[entry.id]) end end
    for id, room in pairs(Config.Interiors) do rooms[#rooms + 1] = { id = id, label = room.label, moved = Homes.moved['room:' .. id] ~= nil } end
    table.sort(rooms, function(a, b) return a.label < b.label end)
    return { doors = doors, rooms = rooms }
end)

local function tellPoints(owner)
    local door = owner:sub(1, 5) == 'door:' and Homes.doors[owner:sub(6)]
    for _, home in ipairs(door and door.homes or {}) do Homes.garage(home) end
    for _, other in ipairs(Core.GetActiveSources()) do Homes.hello(other) end
end

-- Dorthin stellen, wo der Admin gerade steht
Do.change('admin', 'admin:point', function(src, _, owner, kind)
    local what = type(owner) == 'string' and owner:match('^(%a+):')
    local allowed = false
    for _, name in ipairs(KINDS[what] or {}) do allowed = allowed or name == kind end
    local at, ped = Position(src)
    if not allowed or not at then return false, 'invalid_data' end
    local entry = Inside.people[src]
    if what == 'room' and not (entry and owner == 'room:' .. entry.room) then return false, 'not_in_room' end
    if what == 'door' and GetPlayerRoutingBucket(src) ~= 0 then return false, 'not_outside' end
    local pos = { x = at.x, y = at.y, z = at.z, h = GetEntityHeading(ped) }
    if what == 'door' and not Homes.doors[owner:sub(6)] then return false, 'invalid_data' end
    if not DB.run('query', 'REPLACE INTO housing_points (owner, kind, x, y, z, h) VALUES (?, ?, ?, ?, ?, ?)', { owner, kind, pos.x, pos.y, pos.z, pos.h }) then return false, 'database_error' end
    Homes.setPoint(owner, kind, pos)
    tellPoints(owner)
    return true
end)

-- Alle versetzten Punkte dieses Ortes zurück auf shared/places.lua
Do.change('admin', 'admin:reset', function(_, _, owner)
    if type(owner) ~= 'string' or not Homes.moved[owner] then return false, 'invalid_data' end
    if not DB.run('query', 'DELETE FROM housing_points WHERE owner = ?', { owner }) then return false, 'database_error' end
    Homes.resetPoints(owner)
    tellPoints(owner)
    return true
end)

Do.read('admin', 'admin:goto', function(src, _, id)
    local door = Homes.doors[id]
    if not door then return false, 'invalid_data' end
    Inside.forget(src)
    return door.door
end)

Do.read('admin', 'admin:room', function(src, _, id)
    if not Config.Interiors[id] then return false, 'invalid_data' end
    local at = Position(src)
    local door = Inside.people[src] and Inside.people[src].door or { x = at.x, y = at.y, z = at.z, h = 0.0 }
    return Inside.visit(src, id, door)
end)

Do.change('admin', 'admin:evict', function(_, _, place)
    local home = Homes.list[place]
    if not home or not home.tenure then return false, 'not_taken' end
    if not Deals.evict(home) then return false, 'database_error' end
    return true
end)
