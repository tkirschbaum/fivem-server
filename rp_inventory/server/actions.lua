-- Anfragen aus dem Menü. Der Client schickt nur Plätze und Mengen, alles andere prüft der Server.
Cash = {}
local Actions = {}
local busy = {}

local function amountOf(value)
    value = math.tointeger(tonumber(value))
    return value and value >= 1 and value or nil
end

local function resolve(root, place)
    if type(place) ~= 'table' then return nil, 'invalid' end
    local session = Inv.open[root.src]
    local zone, err = Inv.zone(root, place.zone, session)
    if not zone then return nil, err end
    -- Hat inzwischen jemand die offene Tasche genommen, darf nichts in einer anderen landen.
    if zone.bag and zone.bag.id ~= place.bag then return nil, 'not_found' end
    local slot = zone.slots and math.tointeger(tonumber(place.slot)) or place.slot
    if not Inv.validSlot(zone, slot) then return nil, 'invalid' end
    return zone, slot
end

local function origin(root, place)
    local zone, slot = resolve(root, place)
    if not zone then return nil, slot end
    local item = zone.list[slot]
    -- Die ID verhindert, dass ein inzwischen getauschter Platz getroffen wird.
    if not item or place.id and item.id ~= place.id then return nil, 'not_found' end
    if zone.root ~= root and Inv.locked(Inv.open[root.src], item) then return nil, 'not_allowed' end
    return zone, slot, item
end

local function inVehicle(src) return GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 end

local function changed(...)
    local done = {}
    for _, root in ipairs({ ... }) do
        if not done[root] then done[root] = true Inv.changed(root) end
    end
end

function Actions.move(src, root, data)
    local from, fromSlot = origin(root, data.from)
    if not from then return false, fromSlot end
    if type(data.to) ~= 'table' then return false, 'invalid' end
    -- Loses Geld auf das Portemonnaie gezogen
    if data.to.zone == 'wallet' and from.list[fromSlot].name == 'cash' then
        if from.root ~= root then return false, 'take_first' end
        return Cash.deposit(root, data.from.zone, fromSlot)
    end
    local session = Inv.open[src]
    if data.to.zone == 'other' and not (session and session.other) then return Actions.drop(src, root, { from = data.from, count = data.count }) end
    local to, toSlot = resolve(root, data.to)
    if not to then return false, toSlot end
    if data.count and not amountOf(data.count) then return false, 'invalid' end
    if from.root == root and to.root ~= root then -- beim Tauschen käme das andere Item heraus
        local item, there = from.list[fromSlot], to.list[toSlot]
        if there and there.name ~= item.name and Inv.locked(session, there) then return false, 'not_allowed' end
    end
    local ok, err = Inv.move(from, fromSlot, to, toSlot, amountOf(data.count))
    if not ok then return false, err end
    changed(from.root, to.root)
    return true
end

function Actions.drop(src, root, data)
    local from, slot, item = origin(root, data.from)
    if not from then return false, slot end
    if from.root ~= root then return false, 'invalid' end
    if Inv.def(item.name).fixed then return false, 'fixed' end
    if inVehicle(src) then return false, 'in_vehicle' end
    local position = Drops.position(src)
    if not position then return false, 'invalid' end
    local session = Inv.open[src]
    local other = session and session.other
    local taken = Inv.take(from, slot, data.count and amountOf(data.count) or item.count)
    if other and other.kind == 'drop' then
        Inv.put(other, taken)
        changed(root, other)
    else
        Drops.add(position, { taken })
        Inv.changed(root)
    end
    return true
end

-- Aufheben bzw. herausnehmen, der Platz wird selbst gesucht
function Actions.take(_, root, data)
    local from, slot, item = origin(root, data.from)
    if not from then return false, slot end
    if from.root == root then return false, 'invalid' end
    local def = Inv.def(item.name)
    if def.slots and def.equip and root.equip[def.equip] then -- Tasche gegen die getragene tauschen
        local ok, err = Inv.move(from, slot, Inv.zone(root, 'equip'), def.equip)
        if not ok then return false, err end
        changed(root, from.root)
        return true
    end
    local count = math.min(data.count and amountOf(data.count) or item.count, item.count)
    local copy = Inv.clone(item)
    copy.count = count
    if count < item.count then copy = Inv.newItem(item.name, count, item.meta) end
    local ok, err = Inv.insert(root, { copy })
    if not ok then return false, err == 'too_big_pockets' and 'no_bag' or err end
    Inv.take(from, slot, count)
    changed(root, from.root)
    return true
end

-- In ein geöffnetes Lager legen (Kofferraum usw.)
function Actions.store(src, root, data)
    local session = Inv.open[src]
    local other = session and session.other
    if not other or other.kind ~= 'stash' then return Actions.drop(src, root, data) end
    local from, slot, item = origin(root, data.from)
    if not from then return false, slot end
    if from.root ~= root then return false, 'invalid' end
    if Inv.def(item.name).fixed then return false, 'fixed' end
    local count = math.min(data.count and amountOf(data.count) or item.count, item.count)
    local copy = count < item.count and Inv.newItem(item.name, count, item.meta) or item
    local left, err = Inv.put(other, copy == item and Inv.clone(item) or copy)
    if left > 0 then return false, err == 'no_space' and 'other_full' or err end
    Inv.take(from, slot, count)
    changed(root, other)
    return true
end

-- Zeigt den Inhalt einer Tasche, die am Boden oder im Lager liegt.
function Actions.open(src, root, data)
    local from, slot, item = origin(root, data.from)
    if not from then return false, slot end
    if from.root == root or not item.items then return false, 'invalid' end
    Inv.open[src].inner = item.id
    Inv.push(src)
    return true
end

-- Umpacken zwischen der getragenen und der offenen Tasche. from: nur dieses Item, sonst alles.
function Actions.repack(src, root, data)
    local inner, err = resolve(root, { zone = 'inner', slot = 1, bag = data.bag })
    if not inner then return false, err end
    local from, slot
    if data.from and not data.take then
        from, slot = origin(root, data.from)
        if not from then return false, slot end
        if from.root ~= root or not from.slots then return false, 'invalid' end
        if Inv.def(from.list[slot].name).fixed then return false, 'fixed' end
    end
    local own = not from and Inv.zone(root, 'bag')
    if not from and not own then return false, 'no_bag' end
    if data.take then
        for _, item in pairs(inner.list) do if Inv.locked(Inv.open[src], item) then return false, 'not_allowed' end end
    end
    local moved, reason
    if data.take then moved, reason = Inv.transfer(inner, own) else moved, reason = Inv.transfer(from or own, inner, slot) end
    if moved then changed(root, inner.root) end
    if reason then
        if not moved or from then return false, reason == 'no_space' and 'other_full' or reason end
        Inv.notice(src, 'some_left')
    end
    return true
end

function Actions.split(_, root, data)
    local from, slot, item = origin(root, data.from)
    if not from then return false, slot end
    local count = amountOf(data.count)
    if not count or count >= item.count or not from.slots then return false, 'invalid' end
    for free = 1, from.slots do
        if not from.list[free] then
            from.list[free] = Inv.take(from, slot, count)
            Inv.changed(from.root)
            return true
        end
    end
    return false, 'no_space'
end

function Actions.sort(_, root)
    Inv.sort(root)
    Inv.changed(root)
    return true
end

function Actions.quick(_, root, data)
    local slot = math.tointeger(tonumber(data.slot))
    if not slot or slot < 1 or slot > Config.QuickSlots then return false, 'invalid' end
    if not data.from then
        root.quick[slot] = nil
    else
        local from, fromSlot, item = origin(root, data.from)
        if not from then return false, fromSlot end
        if from.root ~= root then return false, 'take_first' end
        local def = Inv.def(item.name)
        if not def.weapon and not def.use and not def.equip or def.slots then return false, 'not_usable' end
        for other, entry in pairs(root.quick) do if entry.id == item.id then root.quick[other] = nil end end
        root.quick[slot] = { id = item.id, name = item.name }
    end
    Inv.changed(root)
    return true
end

function Actions.use(_, root, data)
    local from, slot, item = origin(root, data.from)
    if not from then return false, slot end
    if from.root ~= root then return false, 'take_first' end
    return Use.start(root, item, data.from.zone, slot)
end

-- Wen der Client vorschlägt, muss wirklich daneben stehen.
local function receiver(src, target)
    target = tonumber(target)
    local root = target and target ~= src and Inv.players[target]
    if not root or GetPlayerRoutingBucket(src) ~= GetPlayerRoutingBucket(target) then return nil end
    local a, b = Drops.position(src), Drops.position(target)
    if not a or not b or Drops.distance(a, b) > 3.0 or GetEntityHealth(GetPlayerPed(target)) <= 0 then return nil end
    return root
end

function Actions.give(src, root, data)
    local target = receiver(src, data.target)
    if not target then return false, 'nobody_near' end
    local from, slot, item = origin(root, data.from)
    if not from then return false, slot end
    if from.root ~= root then return false, 'take_first' end
    if Inv.def(item.name).fixed then return false, 'fixed' end
    local count = math.min(data.count and amountOf(data.count) or item.count, item.count)
    local copy = count < item.count and Inv.newItem(item.name, count, item.meta) or Inv.clone(item)
    if not Inv.insert(target, { copy }, true) then return false, 'target_full' end
    Inv.take(from, slot, count)
    changed(root, target)
    Inv.notice(target.src, 'received', item.name, count)
    Inv.notice(src, 'given', item.name, count)
    return true
end

-- Bargeld im Portemonnaie ist das Konto "cash" von rp_core. Loses Geld ist ein Item.
-- Jeder Dollar steht immer nur an einer der beiden Stellen. root.pending hält das Inventar geladen,
-- bis die Buchung fertig ist.
local function booked(root, fn)
    root.pending = root.pending + 1
    local result = table.pack(pcall(fn))
    root.pending = root.pending - 1
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end

local function putBack(root, item)
    if Inv.insert(root, { item }) then return Inv.changed(root) end
    local position = Drops.position(root.src)
    if position then return Drops.add(position, { item }) end
    -- Kein Platz und niemand mehr da: über die Grenze der Hosentaschen hinaus ablegen
    local slot = Config.PocketSlots + 1
    while root.pockets[slot] do slot = slot + 1 end
    root.pockets[slot] = item
    Inv.changed(root)
end

function Cash.deposit(root, zoneName, slot)
    local item = Inv.zone(root, zoneName).list[slot]
    Inv.zone(root, zoneName).list[slot] = nil
    return booked(root, function()
        Inv.changed(root)
        local ok, err = Core.AddMoney(root.src, 'cash', item.count, 'Bargeld eingesteckt')
        if not ok then putBack(root, item) return false, err end
        Inv.push(root.src)
        return true
    end)
end

-- Holt loses Geld aus den Taschen ins Portemonnaie. rp_core ruft das auf, wenn beim Bezahlen dort zu wenig liegt.
function Cash.collect(root, amount)
    local ok, err = Inv.remove(root, 'cash', amount)
    if not ok then return false, err end
    return booked(root, function()
        Inv.changed(root)
        local added, failed = Core.AddMoney(root.src, 'cash', amount, 'Bargeld aus der Tasche')
        if not added then putBack(root, Inv.newItem('cash', amount)) return false, failed end
        return true
    end)
end

function Actions.cash(src, root, data)
    local amount = amountOf(data.amount)
    if not amount then return false, 'invalid_amount' end
    if data.mode == 'give' then
        local target = receiver(src, data.target)
        if not target then return false, 'nobody_near' end
        local ok, err = Core.TransferMoney(src, target.src, 'cash', amount, 'Bargeld übergeben')
        if not ok then return false, err end
        Inv.push(src)
        Inv.push(target.src)
        Inv.notice(target.src, 'received', 'cash', amount)
        Inv.notice(src, 'given', 'cash', amount)
        return true
    end

    if data.mode == 'drop' and inVehicle(src) then return false, 'in_vehicle' end
    local item = Inv.newItem('cash', amount)
    if amount > Items.cash.stack then return false, 'invalid_amount' end
    if data.mode ~= 'drop' then -- vorher prüfen, damit das Geld nicht unnötig hin und her gebucht wird
        local probe = { equip = root.equip, pockets = root.pockets, keys = root.keys, body = root.body }
        local ok, err = Inv.insert(probe, { item })
        if not ok then return false, err end
    end
    return booked(root, function()
        local ok, err = Core.RemoveMoney(src, 'cash', amount, data.mode == 'drop' and 'Bargeld abgelegt' or 'Bargeld herausgenommen')
        if not ok then return false, err end
        local position = data.mode == 'drop' and Inv.players[src] == root and Drops.position(src)
        if position then Drops.add(position, { item }) else putBack(root, item) end
        Inv.push(src)
        return true
    end)
end

-- Reicht der Spieler noch an das heran, was er offen hat?
local function checkReach(src)
    local session = Inv.open[src]
    local other = session and session.other
    if not other or not other.coords then return end
    local position = Drops.position(src)
    if position and Drops.distance(position, other.coords) <= (other.reach or 3.5) then return end
    session.other = nil
    Inv.push(src)
end

local function alive(src)
    local ped = GetPlayerPed(src)
    return ped and ped ~= 0 and GetEntityHealth(ped) > 0
end

Core.RegisterCallback('rp_inventory:act', function(src, action, data)
    local root, fn = Inv.players[src], type(action) == 'string' and Actions[action]
    if not root then return false, 'not_loaded' end
    if not fn or type(data) ~= 'table' then return false, 'invalid' end
    if not alive(src) then return false, 'dead' end
    if Inv.restrained[src] then return false, 'restrained' end
    if busy[src] then return false, 'busy' end
    checkReach(src)
    busy[src] = true
    local stash = Inv.open[src] and Inv.open[src].other
    local result = table.pack(pcall(fn, src, root, data))
    busy[src] = nil
    if stash and stash.kind == 'stash' then Inv.report(src, stash) end
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end)

Core.RegisterCallback('rp_inventory:open', function(src)
    local root = Inv.players[src]
    if not root then return false, 'not_loaded' end
    if not alive(src) then return false, 'dead' end
    if Inv.restrained[src] then return false, 'restrained' end
    checkReach(src)
    local session = Inv.open[src]
    if not session or not session.other then
        local position = not inVehicle(src) and Drops.position(src)
        Inv.open[src] = { other = position and Drops.nearest(position) or nil }
    end
    return Inv.view(src)
end)

RegisterNetEvent('rp_inventory:server:close', function() Inv.open[source] = nil end)

RegisterNetEvent('rp_inventory:server:quick', function(slot)
    local src = source
    local root = Inv.players[src]
    local entry = root and type(slot) == 'number' and root.quick[slot]
    if not entry or busy[src] or not alive(src) then return end
    if Inv.restrained[src] then return Inv.notice(src, 'restrained') end
    local item, zoneName, at = Inv.findById(root, entry.id)
    if not item then -- Stapel aufgebraucht: den nächsten derselben Sorte nehmen
        Inv.each(root, function(candidate, name, place)
            if candidate.name == entry.name then item, zoneName, at = candidate, name, place return true end
        end)
        if not item then return Inv.notice(src, 'not_with_you', entry.name) end
        entry.id = item.id
    end
    local ok, err = Use.start(root, item, zoneName, at)
    if not ok then Inv.notice(src, err) end
end)
