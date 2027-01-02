-- Labore: eines je Gebiet, es gehört dem Besitzer des Gebiets und geht mit ihm über.
-- lab = { area = gebietsId, kind, code, locked, guarded, batches = { [platz] = { id, ready, amount, quality } } }
-- Kokain und Meth laufen über server/drugs.lua, hier bleiben Tür, Räume, Lager und die einfachen Ansätze.
Labs = { list = {}, spots = {} } -- spots: von Admins versetzte Orte, sonst gelten die aus shared/labs.lua
local L, H = Config.Lab, Config.Hack
local inside = {}  -- [src] = { lab, at }
local tasks = {}   -- [src] = laufender Handgriff oder Hack
local wrong = {}   -- [gebietsId:charakterId] = { count, ends }

local function spotOf(id, fallback)
    local spot = Labs.spots[id]
    if spot then return spot end
    return fallback and { x = fallback[1], y = fallback[2], z = fallback[3], h = fallback[4] } or nil
end
function Labs.door(area) return Labs.spots['area:' .. area.id] end
function Labs.spot(kind, name) return spotOf(kind .. ':' .. name, Config.Kinds[kind].spots[name]) end
function Labs.trader(id) return spotOf('npc:' .. id, Config.Traders[id].spot) end

local function near(src, place, bucket, reach)
    local at = Position(src)
    return at ~= nil and place ~= nil and GetPlayerRoutingBucket(src) == bucket and GetVehiclePedIsIn(GetPlayerPed(src), false) == 0
        and math.sqrt((at.x - place.x) ^ 2 + (at.y - place.y) ^ 2 + (at.z - place.z) ^ 2) <= (reach or Config.Reach)
end

local function newCode() return ('%04d'):format(math.random(0, 9999)) end
local function areaOf(lab) return Areas.list[lab.area] end
local function ownerOf(lab) local area = areaOf(lab) return area and Factions.list[area.owner or 0] end
local function owns(lab, id) local owner = ownerOf(lab) return owner ~= nil and owner.members[id] ~= nil end

function Labs.load()
    local ok, rows = DB.run('query', 'SELECT area_id, kind, code, locked, guarded_until FROM faction_labs')
    local okay, batches = DB.run('query', 'SELECT id, area_id, slot, ready_at, amount, quality FROM faction_batches')
    local fine, spots = DB.run('query', 'SELECT id, x, y, z, h FROM faction_spots')
    if not ok or not okay or not fine then return false end
    for _, row in ipairs(rows) do
        if Areas.list[row.area_id] and Config.Kinds[row.kind] then
            Labs.list[row.area_id] = { area = row.area_id, kind = row.kind, code = row.code, locked = row.locked == 1 or row.locked == true, guarded = row.guarded_until, batches = {} }
        end
    end
    for _, row in ipairs(batches) do if Labs.list[row.area_id] then Labs.list[row.area_id].batches[row.slot] = { id = row.id, ready = row.ready_at, amount = row.amount, quality = row.quality } end end
    -- Ansätze von früher (Weed bis 1.3, Meth und Kokain bis 1.4): Ihre Ware kommt fertig ins Laborlager.
    for _, lab in pairs(Labs.list) do
        local kind = Config.Kinds[lab.kind]
        local old = kind.free and 'weed_bag' or kind.old
        if old then
            for slot, batch in pairs(lab.batches) do
                if batch.quality == 0 and exports.rp_inventory:AddToStash(Labs.stashId(lab), old, batch.amount, L.stash.slots) and DB.run('update', 'DELETE FROM faction_batches WHERE id = ?', { batch.id }) then lab.batches[slot] = nil end
            end
        end
    end
    for _, row in ipairs(spots) do Labs.spots[row.id] = { x = row.x, y = row.y, z = row.z, h = row.h } end
    -- Die mitgelieferten Eingänge einmal eintragen, damit sie ein neuer Name nicht stört.
    for id, area in pairs(Areas.list) do
        local door = Config.Doors[area.name]
        if door and not Labs.door(area) then
            if not DB.run('query', 'INSERT INTO faction_spots (id, x, y, z, h) VALUES (?, ?, ?, ?, ?)', { 'area:' .. id, table.unpack(door) }) then return false end
            Labs.spots['area:' .. id] = { x = door[1], y = door[2], z = door[3], h = door[4] }
        end
    end
    return true
end

-- Für die Clients: Türen und Händler
function Labs.places(faction)
    local list, traders = {}, {}
    for id, lab in pairs(Labs.list) do
        local door = Labs.door(areaOf(lab))
        if door then list[#list + 1] = { id = id, x = door.x, y = door.y, z = door.z, own = faction ~= nil and areaOf(lab).owner == faction.id, name = Config.LabLabel[lab.kind] } end
    end
    for id in pairs(Config.Traders) do traders[id] = Labs.trader(id) end
    return list, traders
end

local function slots(lab)
    local list, now = {}, os.time()
    local rack = Config.Kinds[lab.kind].rack
    for slot = 1, rack and rack.slots or L.slots do
        local batch = lab.batches[slot]
        list[slot] = batch and { slot = slot, left = math.max(0, batch.ready - now), amount = batch.amount, quality = rack and rack.item == 'meth_tray' and batch.quality or nil } or { slot = slot, free = true }
    end
    return list
end

-- Alle im Labor sehen Pflanzen und Maschinen im gleichen Zustand.
local function refresh(lab)
    for src, entry in pairs(inside) do if entry.lab == lab then TriggerClientEvent('rp_gangs:client:labSlots', src, slots(lab)) end end
end

-- Neuer Ansatz auf einem freien Platz. Wartet auf die Datenbank, aufgerufen in Do.change oder Do.alone
function Labs.addBatch(lab, slot, ready, amount, quality)
    local saved, id = DB.run('insert', 'INSERT INTO faction_batches (area_id, slot, ready_at, amount, quality) VALUES (?, ?, ?, ?, ?)', { lab.area, slot, ready, amount, quality or 0 })
    if not saved then return false end
    lab.batches[slot] = { id = id, ready = ready, amount = amount, quality = quality or 0 }
    refresh(lab)
    return true
end

function Labs.onlineOf(faction)
    local count = 0
    for id in pairs(faction.members) do if Core.GetSourceByCharacterId(id) then count = count + 1 end end
    return count
end

-- Was das Kontrollzentrum zeigt: eigene Gebiete mit Labor. Den Code sieht nur der Chef.
function Labs.view(faction, member)
    local list, boss = {}, Factions.rankOf(faction, member).boss
    for _, area in pairs(Areas.list) do
        if area.owner == faction.id then
            local lab = Labs.list[area.id]
            local entry = { area = area.id, name = area.name, allowed = area.labs, door = Labs.door(area) or false }
            if lab then
                local stock = exports.rp_inventory:GetStashContents(Labs.stashId(lab))
                entry.kind, entry.locked, entry.code, entry.slots, entry.stock = lab.kind, lab.locked, boss and lab.code or nil, slots(lab), {}
                if Config.Kinds[lab.kind].free and GetResourceState('rp_weed') == 'started' then entry.plants = exports.rp_weed:CountPlants(lab.area) end
                for item, count in pairs(stock or {}) do
                    local def = exports.rp_inventory:GetItemDef(item)
                    entry.stock[#entry.stock + 1] = { label = def and def.label or item, count = count }
                end
                table.sort(entry.stock, function(a, b) return a.label < b.label end)
            end
            list[#list + 1] = entry
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function Labs.stashId(lab) return ('fraktion:labor:%d'):format(lab.area) end

-- Hinein und hinaus -----------------------------------------------------------------------------------

-- Nur der Zustand, ohne ihn zu bewegen
local function forget(src)
    local entry = inside[src]
    if not entry then return end
    inside[src], tasks[src] = nil, nil
    if not GetPlayerName(src) then return end
    Core.SetPlace(src)
    if GetPlayerRoutingBucket(src) == entry.lab.area then SetPlayerRoutingBucket(src, 0) end -- sonst hat ihn schon ein anderes Skript versetzt
end

local function out(src)
    local entry = inside[src]
    if not entry then return end
    exports.rp_inventory:CloseInventory(src)
    forget(src)
    TriggerClientEvent('rp_gangs:client:labOut', src, entry.door)
end

local function escorted(src)
    local target = GetResourceState('rp_emergency') == 'started' and exports.rp_emergency:GetEscorted(src)
    return target and GetPlayerName(target) and not inside[target] and target or nil
end

local function put(src, lab)
    local door = Labs.door(areaOf(lab))
    SetPlayerRoutingBucket(src, lab.area)
    Core.SetPlace(src, { x = door.x, y = door.y, z = door.z, heading = door.h })
    inside[src] = { lab = lab, at = GetGameTimer(), door = door }
    local spots = {}
    for name in pairs(Config.Kinds[lab.kind].spots) do spots[name] = Labs.spot(lab.kind, name) end
    return { id = lab.area, kind = lab.kind, spots = spots, slots = slots(lab) }
end

-- Vor der Tür oder drinnen am Ausgang
local function atDoor(src, id)
    local lab = Labs.list[math.tointeger(tonumber(id))]
    if not lab then return nil, 'lab_gone' end
    if near(src, Labs.door(areaOf(lab)), 0) then return lab, false end
    if inside[src] and inside[src].lab == lab and near(src, Labs.spot(lab.kind, 'exit'), lab.area, 4.0) then return lab, true end
    return nil, 'too_far'
end

Do.read('any', 'lab:door', function(src, id, areaId)
    local lab, within = atDoor(src, areaId)
    if not lab then return false, within end
    local own = owns(lab, id)
    return { id = lab.area, name = (own or within) and Config.LabLabel[lab.kind] or nil, locked = lab.locked, own = own, within = within, device = (exports.rp_inventory:GetItemCount(src, H.item) or 0) > 0 }
end)

Do.change('any', 'lab:enter', function(src, id, areaId, code)
    local lab, within = atDoor(src, areaId)
    if not lab then return false, within end
    if within or inside[src] then return false, 'not_now' end
    if lab.locked and not owns(lab, id) then
        local key = lab.area .. ':' .. id
        local try = wrong[key]
        if try and os.time() > try.ends then try = nil end
        if try and try.count >= L.tries then return false, 'keypad_blocked' end
        if code ~= lab.code then
            try = try or { count = 0 }
            try.count, try.ends = try.count + 1, os.time() + L.blockMinutes * 60
            wrong[key] = try
            if try.count == L.tries and ownerOf(lab) then War.tell(ownerOf(lab), ('Jemand probiert Codes an eurem Labor in %s.'):format(areaOf(lab).name)) end
            return false, try.count >= L.tries and 'keypad_blocked' or 'wrong_code'
        end
        wrong[key] = nil
    end
    local target = escorted(src)
    if target then TriggerClientEvent('rp_gangs:client:labMoved', target, put(target, lab)) end
    return put(src, lab)
end)

Do.read('any', 'lab:leave', function(src)
    local entry = inside[src]
    if not entry then return false, 'not_inside' end
    -- Gleich nach dem Betreten immer: Dann hat der Raum nicht geladen.
    if GetGameTimer() - entry.at > 15000 and not near(src, Labs.spot(entry.lab.kind, 'exit'), entry.lab.area, 4.0) then return false, 'too_far' end
    local target = GetResourceState('rp_emergency') == 'started' and exports.rp_emergency:GetEscorted(src)
    if target and inside[target] and inside[target].lab == entry.lab then out(target) end
    forget(src)
    return entry.door
end)

Do.change('any', 'lab:lock', function(src, id, areaId, locked)
    local lab, err = atDoor(src, areaId)
    if not lab then return false, err end
    if not owns(lab, id) then return false, 'no_right' end
    locked = locked == true
    if not DB.run('update', 'UPDATE faction_labs SET locked = ? WHERE area_id = ?', { locked and 1 or 0, lab.area }) then return false, 'database_error' end
    lab.locked = locked
    return true
end)

-- Hacken: Die Besitzer erfahren es schon beim Anfangen. Ob es klappt, meldet der Client, der Server prüft Ort, Zeit und Gerät.
Do.read('any', 'lab:hack', function(src, id, areaId)
    local lab, within = atDoor(src, areaId)
    if not lab then return false, within end
    local owner = ownerOf(lab)
    if within or not lab.locked or owns(lab, id) then return false, 'not_now' end
    if not owner then return false, 'lab_empty' end
    if (exports.rp_inventory:GetItemCount(src, H.item) or 0) < 1 then return false, 'no_device' end
    if os.time() < lab.guarded then return false, 'lab_guarded' end
    if Labs.onlineOf(owner) < H.online then return false, 'owners_away' end
    tasks[src] = { kind = 'hack', lab = lab, at = GetGameTimer() }
    War.tell(owner, ('Alarm! Jemand hackt euer Labor in %s.'):format(areaOf(lab).name))
    return { rounds = H.rounds, seconds = H.seconds }
end)

Do.change('any', 'lab:hacked', function(src, _, success)
    local task = tasks[src]
    tasks[src] = nil
    if not task or task.kind ~= 'hack' then return false, 'invalid_data' end
    local lab, seconds = task.lab, (GetGameTimer() - task.at) / 1000
    if Labs.list[lab.area] ~= lab or not near(src, Labs.door(areaOf(lab)), 0) then return false, 'too_far' end
    if (exports.rp_inventory:GetItemCount(src, H.item) or 0) < 1 then return false, 'no_device' end
    if os.time() < lab.guarded then return false, 'lab_guarded' end
    if success ~= true or seconds < H.minSeconds or seconds > H.rounds * H.seconds + 15 then
        if math.random() < H.breakChance and exports.rp_inventory:RemoveItem(src, H.item, 1) then return false, 'device_broke' end
        return false, 'hack_failed'
    end
    local guarded = os.time() + H.guardMinutes * 60
    if not DB.run('update', 'UPDATE faction_labs SET locked = 0, guarded_until = ? WHERE area_id = ?', { guarded, lab.area }) then return false, 'database_error' end
    lab.locked, lab.guarded = false, guarded
    return true
end)

-- Arbeiten ----------------------------------------------------------------------------------------------

local function working(src, where)
    local entry = inside[src]
    if not entry then return nil, 'not_inside' end
    if not Config.Kinds[entry.lab.kind].spots[where] then return nil, 'invalid_data' end
    if where ~= 'stash' and Config.Kinds[entry.lab.kind].free then return nil, 'invalid_data' end
    if not near(src, Labs.spot(entry.lab.kind, where), entry.lab.area) then return nil, 'too_far' end
    return entry.lab, Config.Kinds[entry.lab.kind]
end

Labs.inside, Labs.working, Labs.owns, Labs.near, Labs.slots, Labs.refresh = inside, working, owns, near, slots, refresh -- für server/drugs.lua

Do.read('any', 'lab:work', function(src, id, where)
    if where ~= 'start' and where ~= 'take' then return false, 'invalid_data' end
    local lab, kind = working(src, where)
    if not lab then return false, kind end
    if kind.rack then return false, 'invalid_data' end
    local needs = {}
    for index, need in ipairs(kind.needs) do
        needs[index] = { label = exports.rp_inventory:GetItemDef(need[1]).label, need = need[2], have = exports.rp_inventory:GetItemCount(src, need[1]) or 0 }
    end
    return { where = where, title = kind[where], name = Config.LabLabel[lab.kind], own = owns(lab, id), needs = needs, minutes = kind.minutes, slots = slots(lab), gives = exports.rp_inventory:GetItemDef(kind.gives).label }
end)

local function checkStart(src, id, lab, kind, slot)
    if not owns(lab, id) then return 'not_yours' end
    if lab.batches[slot] then return 'slot_taken' end
    for _, need in ipairs(kind.needs) do if (exports.rp_inventory:GetItemCount(src, need[1]) or 0) < need[2] then return 'missing_items' end end
end

Do.read('any', 'lab:begin', function(src, id, slot)
    local lab, kind = working(src, 'start')
    if not lab then return false, kind end
    if kind.rack then return false, 'invalid_data' end
    slot = math.tointeger(tonumber(slot))
    if not slot or slot < 1 or slot > L.slots then return false, 'invalid_data' end
    local err = checkStart(src, id, lab, kind, slot)
    if err then return false, err end
    tasks[src] = { kind = 'start', lab = lab, slot = slot, at = GetGameTimer() }
    return { pins = L.pins, seconds = L.maxSeconds }
end)

-- hits: Treffer beim Handgriff. Weniger Treffer, weniger Ware
Do.change('any', 'lab:start', function(src, id, hits)
    local task = tasks[src]
    tasks[src] = nil
    hits = math.tointeger(tonumber(hits))
    if not task or task.kind ~= 'start' or not hits or hits < 0 or hits > L.pins then return false, 'invalid_data' end
    local lab, kind = working(src, 'start')
    if not lab then return false, kind end
    if lab ~= task.lab then return false, 'invalid_data' end
    local seconds = (GetGameTimer() - task.at) / 1000
    if seconds > L.maxSeconds + 5 then return false, 'timeout' end
    if seconds < L.workSeconds then hits = 0 end
    local err = checkStart(src, id, lab, kind, task.slot)
    if err then return false, err end
    local ok, failed = exports.rp_inventory:RemoveItems(src, kind.needs)
    if not ok then return false, failed end
    local amount, ready = math.max(1, math.floor(kind.amount * (0.5 + 0.5 * hits / L.pins) + 0.5)), os.time() + kind.minutes * 60
    if not Labs.addBatch(lab, task.slot, ready, amount) then
        exports.rp_inventory:AddItems(src, kind.needs)
        return false, 'database_error'
    end
    return amount
end)

-- Abholen darf jeder, der drin ist.
Do.change('any', 'lab:take', function(src, _, slot)
    local lab, kind = working(src, 'take')
    if not lab then return false, kind end
    if kind.rack then return false, 'invalid_data' end
    slot = math.tointeger(tonumber(slot))
    local batch = slot and lab.batches[slot]
    if not batch then return false, 'slot_empty' end
    if os.time() < batch.ready then return false, 'not_ready' end
    local ok, err = exports.rp_inventory:CanCarry(src, kind.gives, batch.amount)
    if not ok then return false, err end
    if not DB.run('update', 'DELETE FROM faction_batches WHERE id = ?', { batch.id }) then return false, 'database_error' end
    lab.batches[slot] = nil
    ok, err = exports.rp_inventory:AddItem(src, kind.gives, batch.amount)
    if not ok then -- zurück in die Maschine
        Labs.addBatch(lab, slot, batch.ready, batch.amount)
        return false, err
    end
    refresh(lab)
    return batch.amount
end)

Do.read('any', 'lab:stash', function(src)
    local lab, err = working(src, 'stash')
    if not lab then return false, err end
    if Labs.list[lab.area] ~= lab then return false, 'lab_empty' end -- Admin sieht sich nur um
    local ok, failed = exports.rp_inventory:OpenStash(src, Labs.stashId(lab), { label = 'Laborlager', slots = L.stash.slots, maxWeight = L.stash.maxWeight, coords = Labs.spot(lab.kind, 'stash'), reach = 3.5 })
    if not ok then return false, failed end
    if not inside[src] or inside[src].lab ~= lab then exports.rp_inventory:CloseInventory(src) return false, 'not_inside' end
    return true
end)

-- Kontrollzentrum: nur der Chef -----------------------------------------------------------------------

local function bossArea(src, faction, member, areaId)
    local ok, err = Factions.at(src, faction, 'control')
    if not ok then return nil, err end
    if not Factions.rankOf(faction, member).boss then return nil, 'only_boss' end
    local area = Areas.list[math.tointeger(tonumber(areaId))]
    if not area or area.owner ~= faction.id then return nil, 'area_gone' end
    return area
end

Do.change('member', 'lab:buy', function(src, id, faction, member, areaId, kind)
    local area, err = bossArea(src, faction, member, areaId)
    if not area then return false, err end
    if Labs.list[area.id] then return false, 'has_lab' end
    local allowed = false
    for _, lab in ipairs(area.labs) do allowed = allowed or lab == kind end
    if not allowed or not Config.Kinds[kind] then return false, 'lab_not_here' end
    if not Labs.door(area) or area.id > L.bucketMax then return false, 'no_door' end
    local paid, back = Trade.pay(src, Config.Kinds[kind].price, 'Labor: ' .. Config.LabLabel[kind])
    if not paid then return false, back end
    local code = newCode()
    if not DB.run('query', 'INSERT INTO faction_labs (area_id, kind, code) VALUES (?, ?, ?)', { area.id, kind, code }) then
        back(id)
        return false, 'database_error'
    end
    Labs.list[area.id] = { area = area.id, kind = kind, code = code, locked = true, guarded = 0, batches = {} }
    Factions.log(faction, 'event', member.name, ('hat in %s ein Labor eingerichtet: %s.'):format(area.name, Config.LabLabel[kind]))
    Labs.changed()
    return true
end)

Do.change('member', 'lab:code', function(src, _, faction, member, areaId, code)
    local area, err = bossArea(src, faction, member, areaId)
    if not area then return false, err end
    local lab = Labs.list[area.id]
    if not lab then return false, 'lab_gone' end
    if type(code) ~= 'string' or not code:match('^%d%d%d%d$') then return false, 'code_format' end
    if not DB.run('update', 'UPDATE faction_labs SET code = ? WHERE area_id = ?', { code, area.id }) then return false, 'database_error' end
    lab.code = code
    return true
end)

-- Abreißen, um ein anderes einzurichten. Was im Laborlager liegt, bleibt für das nächste.
Do.change('member', 'lab:drop', function(src, _, faction, member, areaId)
    local area, err = bossArea(src, faction, member, areaId)
    if not area then return false, err end
    local lab = Labs.list[area.id]
    if not lab then return false, 'lab_gone' end
    if next(lab.batches) then return false, 'lab_busy' end
    if not Labs.remove(area.id) then return false, 'database_error' end
    Factions.log(faction, 'event', member.name, ('hat das Labor in %s abgerissen.'):format(area.name))
    return true
end)

-- Änderungen am Gebiet, aufgerufen in Do.change oder Do.alone ------------------------------------------

function Labs.remove(areaId)
    local lab = Labs.list[areaId]
    if not lab then return true end
    if not DB.run('update', 'DELETE FROM faction_batches WHERE area_id = ?', { areaId }) or not DB.run('update', 'DELETE FROM faction_labs WHERE area_id = ?', { areaId }) then return false end
    for src, entry in pairs(inside) do if entry.lab == lab then out(src) end end
    Labs.list[areaId] = nil
    TriggerEvent('rp_gangs:server:labRemoved', areaId) -- rp_weed räumt die Töpfe weg
    Labs.changed()
    return true
end

-- Neuer Besitzer: Labor und Ware gehen mit, der alte Code gilt nicht mehr.
function Labs.ownerChanged(area)
    local lab = Labs.list[area.id]
    if not lab then return end
    local code = newCode()
    if DB.run('update', 'UPDATE faction_labs SET code = ?, locked = 1, guarded_until = 0 WHERE area_id = ?', { code, area.id }) then lab.code, lab.locked, lab.guarded = code, true, 0 end
    local owner = Factions.list[area.owner or 0]
    if owner then War.tell(owner, ('Das Labor in %s gehört jetzt auch euch, samt Ware. Der neue Code steht im Kontrollzentrum.'):format(area.name)) end
    Labs.changed()
end

-- Alle Clients bekommen die neuen Türen. Das offene Lager bleibt dabei offen.
function Labs.changed() Factions.refreshAll() end

-- Verwaltung: Orte ---------------------------------------------------------------------------------------

-- id = 'area:<gebiet>', '<laborart>:<stelle>', 'npc:<händler>'
function Labs.spotList()
    local list = {}
    local function add(id, group, label, spot, moved) list[#list + 1] = { id = id, group = group, label = label, x = spot and spot.x, y = spot and spot.y, moved = moved } end
    local areas = Areas.view()
    for _, area in ipairs(areas) do add('area:' .. area.id, 'doors', area.name, Labs.door(Areas.list[area.id])) end
    for _, trader in ipairs({ 'supplier', 'drugs', 'fakes', 'wash' }) do add('npc:' .. trader, 'traders', Config.Traders[trader].label, Labs.trader(trader)) end
    return list
end

Do.change('admin', 'admin:spot', function(src, _, id)
    local at, ped = Position(src)
    if not at or type(id) ~= 'string' or GetVehiclePedIsIn(ped, false) ~= 0 then return false, 'not_now' end
    local group, name = id:match('^(%l+):(%w+)$')
    if group == 'area' or group == 'npc' then
        if GetPlayerRoutingBucket(src) ~= 0 then return false, 'not_outside' end
        if group == 'npc' and not Config.Traders[name] or group == 'area' and not Areas.list[math.tointeger(tonumber(name))] then return false, 'invalid_data' end
    else
        local entry = inside[src]
        if not Config.Kinds[group] or not Config.Kinds[group].spots[name] then return false, 'invalid_data' end
        if not entry or entry.lab.kind ~= group then return false, 'not_inside' end
    end
    local heading = GetEntityHeading(ped)
    if not DB.run('query', 'INSERT INTO faction_spots (id, x, y, z, h) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE x = VALUES(x), y = VALUES(y), z = VALUES(z), h = VALUES(h)', { id, at.x, at.y, at.z, heading }) then return false, 'database_error' end
    Labs.spots[id] = { x = at.x, y = at.y, z = at.z, h = heading }
    for other, entry in pairs(inside) do
        if entry.lab.kind == group then TriggerClientEvent('rp_gangs:client:labSpot', other, name, Labs.spots[id]) end
    end
    Labs.changed()
    return true
end)

-- Für die Verwaltung: in welchem Labor der Admin gerade steht
function Labs.kindInside(src) return inside[src] and inside[src].lab.kind or false end

-- Ein Admin darf jedes Labor ansehen, auch ohne dass es eines gibt: Die Art reicht.
Do.read('admin', 'admin:lab', function(src, _, kind)
    if not Config.Kinds[kind] then return false, 'invalid_data' end
    local at, ped = Position(src)
    if inside[src] or not at or GetPlayerRoutingBucket(src) ~= 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return false, 'not_now' end
    local lab = { area = L.bucketMax, kind = kind, batches = {}, locked = true, code = '' }
    local door = { x = at.x, y = at.y, z = at.z, h = GetEntityHeading(ped) }
    SetPlayerRoutingBucket(src, lab.area)
    Core.SetPlace(src, { x = door.x, y = door.y, z = door.z, heading = door.h })
    inside[src] = { lab = lab, at = GetGameTimer(), door = door }
    local spots = {}
    for name in pairs(Config.Kinds[kind].spots) do spots[name] = Labs.spot(kind, name) end
    TriggerClientEvent('rp_gangs:client:labMoved', src, { id = 0, kind = kind, spots = spots, slots = slots(lab) })
    return true
end)

-- Aufpassen --------------------------------------------------------------------------------------------

function Labs.check()
    for src, entry in pairs(inside) do
        local at = Position(src)
        if not at then inside[src], tasks[src] = nil, nil
        elseif GetPlayerRoutingBucket(src) ~= entry.lab.area then forget(src)
        -- Weit weg: gefallen oder von einem anderen Skript versetzt, zum Beispiel ins Gefängnis
        elseif GetGameTimer() - entry.at > 15000 then
            local center = Config.Kinds[entry.lab.kind].center
            if math.abs(at.x - center.x) + math.abs(at.y - center.y) + math.abs(at.z - center.z) > 90 then forget(src) end
        end
    end
end
CreateThread(function()
    while true do
        Wait(2000)
        Labs.check()
    end
end)

AddEventHandler('rp_characters:server:respawned', function(src)
    if not inside[src] then return end
    Wait(200)
    forget(src)
end)
AddEventHandler('rp_core:server:characterUnloaded', function(src) forget(src) end)
AddEventHandler('playerDropped', function() inside[source], tasks[source] = nil, nil end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src, entry in pairs(inside) do
        forget(src)
        local _, ped = Position(src)
        if ped then SetEntityCoords(ped, entry.door.x, entry.door.y, entry.door.z - 1.0, false, false, false, false) end
    end
end)
