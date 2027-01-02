-- Regeln und Änderungen am Inventar. Nichts hier wartet auf etwas, deshalb kann kein zweiter
-- Ablauf dazwischenkommen und Items verdoppeln.
--
-- item  = { id, name, count, meta, items }        items: Inhalt einer Tasche, [Platz] = item
-- root  = { kind = 'player', key, characterId, src, equip, pockets, keys, quick }
--       | { kind = 'stash', key, label, slots, maxWeight, coords, items }
--       | { kind = 'drop', id, coords, items }
-- zone  = { list = [Platz] = item, slots, accepts = fn(item, platz), root }
Inv = {
    players = {}, -- [src] = root
    open = {},    -- [src] = { other = root oder nil, inner = id }: Inventar ist gerade geöffnet, inner: gewählte Tasche darin
    restrained = {}, -- [src] = true: gefesselt, kommt nicht an seine Sachen
}

local UNKNOWN = { label = 'Unbekannt', description = 'Dieses Item gibt es nicht mehr.', weight = 0, size = 'small' }
function Inv.def(name) return Items[name] or UNKNOWN end

-- Items -----------------------------------------------------------------------

local counter = 0
local function newId()
    counter = counter + 1
    return ('%x%x%04x'):format(os.time(), counter, math.random(0, 0xffff))
end

local function serial()
    local letters = {}
    for i = 1, 3 do letters[i] = string.char(math.random(65, 90)) end
    return ('%s-%06d'):format(table.concat(letters), math.random(0, 999999))
end

function Inv.newItem(name, count, meta)
    local def, copy = Inv.def(name), {}
    for key, value in pairs(meta or {}) do copy[key] = value end
    if def.weapon then
        copy.serial = copy.serial or serial()
        if def.clip then copy.ammo = copy.ammo or 0 end
    elseif def.equip == 'vest' then
        copy.armour = copy.armour or 100
    end
    return { id = newId(), name = name, count = count or 1, meta = copy, items = def.slots and {} or nil }
end

function Inv.clone(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Inv.clone(item) end
    return result
end

function Inv.weight(item)
    local total = Inv.def(item.name).weight * item.count
    for _, inner in pairs(item.items or {}) do total = total + Inv.weight(inner) end
    return total
end

function Inv.listWeight(list)
    local total = 0
    for _, item in pairs(list) do total = total + Inv.weight(item) end
    return total
end

function Inv.totalWeight(root) return Inv.listWeight(root.equip) + Inv.listWeight(root.pockets) + Inv.listWeight(root.keys) end

local function stackSize(name) return Inv.def(name).stack or 1 end

-- Nur Items ohne eigene Merkmale lassen sich stapeln. Ware mit Güte (def.graded) stapelt sich, wenn sie gleich gut ist.
local function canStack(a, b)
    if a.name == b.name and Inv.def(a.name).graded then return stackSize(a.name) > 1 and a.meta.quality == b.meta.quality end
    return a.name == b.name and stackSize(a.name) > 1 and next(a.meta) == nil and next(b.meta) == nil
end

-- Fächer ----------------------------------------------------------------------

function Inv.wallet(root)
    for _, item in pairs(root.pockets) do if item.name == 'wallet' then return item end end
end

-- Kübel in den Händen
function Inv.bucket(root)
    for _, item in pairs(root.pockets) do if item.name == 'bucket' then return item end end
end

local ACCEPTS = {
    equip = function(root)
        return function(item, slot)
            local def = Inv.def(item.name)
            if def.equip ~= slot then return false, 'wrong_place' end
            if def.clothing and root.body and item.meta.body ~= root.body then return false, 'wrong_body' end
            return true
        end
    end,
    pockets = function(root)
        return function(item, slot)
            local def = Inv.def(item.name)
            if def.size == 'handgun' then
                local others = 0
                for at, other in pairs(root.pockets) do
                    if at ~= slot and other.id ~= item.id and Inv.def(other.name).size == 'handgun' then others = others + 1 end
                end
                if others >= Config.PocketHandguns then return false, 'one_handgun' end
                return true
            end
            if def.size == 'hands' then
                local others = 0
                for at, other in pairs(root.pockets) do
                    if at ~= slot and other.id ~= item.id and Inv.def(other.name).size == 'hands' then others = others + 1 end
                end
                if others >= Config.HandItems then return false, 'hands_full' end
                return true
            end
            if def.size ~= 'small' then return false, 'too_big_pockets' end
            return true
        end
    end,
    bag = function(bag)
        return function(item)
            local def = Inv.def(item.name)
            if def.size == 'hands' then return false, 'only_hands' end
            if def.slots then return false, 'no_bag_in_bag' end
            if not Inv.def(bag.name).holds[def.size] then return false, 'too_long' end
            return true
        end
    end,
    belt = function()
        return function(item)
            if not Inv.def(item.name).belt then return false, 'not_for_belt' end
            return true
        end
    end,
    bucket = function()
        return function(item)
            if not Inv.def(item.name).bucket then return false, 'not_for_bucket' end
            return true
        end
    end,
    wallet = function()
        return function(item)
            if not Inv.def(item.name).document then return false, 'not_for_wallet' end
            return true
        end
    end,
    keys = function()
        return function(item)
            if not Inv.def(item.name).key then return false, 'not_for_keys' end
            return true
        end
    end,
    other = function()
        return function(item)
            if Inv.def(item.name).fixed then return false, 'fixed' end
            return true
        end
    end,
}

function Inv.otherSlots(root)
    if root.kind == 'stash' then return root.slots end
    -- Am Boden ist immer eine Reihe frei.
    local highest = 0
    for slot in pairs(root.items) do highest = math.max(highest, slot) end
    return math.ceil(highest / 10) * 10 + 10
end

-- Wurde ein Fach in der Config verkleinert, bleibt der alte Inhalt trotzdem erreichbar.
local function slotsFor(list, count)
    for slot in pairs(list) do count = math.max(count, slot) end
    return count
end

-- Der Schlüsselbund wächst um eine Reihe, sobald alles belegt ist, und schrumpft, wenn die letzte Reihe leer ist.
local function keySlots(list)
    local used, count = 0, slotsFor(list, Config.KeySlots)
    for _ in pairs(list) do used = used + 1 end
    count = math.ceil(count / 10) * 10
    return used >= count and count + 10 or count
end

-- Tasche oder Gurt, deren Inhalt der Spieler am Boden oder im Lager sieht: die gewählte, sonst die erste.
function Inv.innerBag(session)
    local first, firstRank
    for slot, item in pairs(session and session.other and session.other.items or {}) do
        if item.items and not Inv.def(item.name).fixed then
            if item.id == session.inner then return item end
            local rank = slot + (Inv.def(item.name).equip == 'bag' and 0 or 100000) -- Taschen vor Gurten
            if not firstRank or rank < firstRank then first, firstRank = item, rank end
        end
    end
    return first
end

-- Fach eines Spielers. 'other' ist das, was neben dem eigenen Inventar offen ist, 'inner' der Inhalt einer Tasche darin.
function Inv.zone(root, name, session)
    local other = session and session.other
    if name == 'equip' then
        return { list = root.equip, accepts = ACCEPTS.equip(root), root = root }
    elseif name == 'pockets' then
        return { list = root.pockets, slots = slotsFor(root.pockets, Config.PocketSlots), accepts = ACCEPTS.pockets(root), root = root }
    elseif name == 'keys' then
        return { list = root.keys, slots = keySlots(root.keys), accepts = ACCEPTS.keys(), root = root }
    elseif name == 'bag' or name == 'belt' then
        local item = root.equip[name]
        if not item then return nil, 'no_' .. name end
        return { list = item.items, slots = slotsFor(item.items, Inv.def(item.name).slots), accepts = ACCEPTS[name](item), root = root }
    elseif name == 'inner' then
        local item = Inv.innerBag(session)
        if not item then return nil, 'not_found' end
        local kind = item.name == 'bucket' and 'bucket' or Inv.def(item.name).equip == 'belt' and 'belt' or 'bag'
        return { list = item.items, slots = slotsFor(item.items, Inv.def(item.name).slots), accepts = ACCEPTS[kind](item), root = other, bag = item }
    elseif name == 'bucket' then
        local item = Inv.bucket(root)
        if not item then return nil, 'not_found' end
        return { list = item.items, slots = slotsFor(item.items, Inv.def('bucket').slots), accepts = ACCEPTS.bucket(), root = root }
    elseif name == 'wallet' then
        local item = Inv.wallet(root)
        if not item then return nil, 'not_found' end
        return { list = item.items, slots = Inv.def('wallet').slots, accepts = ACCEPTS.wallet(), root = root }
    elseif name == 'other' then
        if not other then return nil, 'not_found' end
        return { list = other.items, slots = Inv.otherSlots(other), accepts = ACCEPTS.other(), root = other }
    end
    return nil, 'not_found'
end

local EQUIP_SLOTS = { hat = true, glasses = true, top = true, legs = true, shoes = true, vest = true, bag = true, belt = true }

function Inv.validSlot(zone, slot)
    if not zone.slots then return EQUIP_SLOTS[slot] == true end
    return math.type(slot) == 'integer' and slot >= 1 and slot <= zone.slots
end

local OWN_ZONES = { 'equip', 'wallet', 'keys', 'belt', 'pockets', 'bag', 'bucket' }

-- Ruft fn(item, fachname, platz, fach) für alles auf, was der Spieler bei sich hat. true beendet die Suche.
function Inv.each(root, fn)
    for _, name in ipairs(OWN_ZONES) do
        local zone = Inv.zone(root, name)
        if zone then
            for slot, item in pairs(zone.list) do if fn(item, name, slot, zone) then return end end
        end
    end
end

function Inv.findById(root, id)
    local found, zoneName, at
    Inv.each(root, function(item, name, slot)
        if item.id == id then found, zoneName, at = item, name, slot return true end
    end)
    return found, zoneName, at
end

function Inv.count(root, name)
    local total = 0
    Inv.each(root, function(item) if item.name == name then total = total + item.count end end)
    return total
end

-- Lager ------------------------------------------------------------------------

-- Anzahl je Item, auch in Taschen darin: { water = 3 }
function Inv.contents(list, result)
    result = result or {}
    for _, item in pairs(list) do
        result[item.name] = (result[item.name] or 0) + item.count
        if item.items then Inv.contents(item.items, result) end
    end
    return result
end

-- Meldet, was sich seit dem letzten Mal im Lager geändert hat. src: wer es war
function Inv.report(src, stash)
    local now, before, changes = Inv.contents(stash.items), stash.counted or {}, {}
    stash.counted = now
    for name, count in pairs(now) do if count ~= (before[name] or 0) then changes[name] = count - (before[name] or 0) end end
    for name, count in pairs(before) do if not now[name] then changes[name] = -count end end
    if next(changes) then TriggerEvent('rp_inventory:server:stashChanged', src, stash.key:sub(7), changes) end
end

-- Darf dieses Item aus dem offenen Lager heraus? Gesperrt wird mit deny bei OpenStash.
function Inv.locked(session, item)
    if not item or not session or not session.deny then return false end
    if session.deny[item.name] then return true end
    for _, inner in pairs(item.items or {}) do if Inv.locked(session, inner) then return true end end
    return false
end

-- Ändern ----------------------------------------------------------------------

-- Legt ein Item in ein Fach: erst auf passende Stapel, dann auf freie Plätze. Liefert, was übrig bleibt.
local function insertInto(zone, item)
    local limit = stackSize(item.name)
    for slot = 1, zone.slots do
        local there = zone.list[slot]
        if there and there.id ~= item.id and canStack(there, item) and there.count < limit then
            local moved = math.min(limit - there.count, item.count)
            there.count, item.count = there.count + moved, item.count - moved
            if item.count == 0 then return 0 end
        end
    end
    for slot = 1, zone.slots do
        if not zone.list[slot] then
            local fits, err = zone.accepts(item, slot)
            if not fits then return item.count, err end
            if item.count <= limit then
                zone.list[slot] = item
                return 0
            end
            zone.list[slot] = { id = newId(), name = item.name, count = limit, meta = Inv.clone(item.meta) }
            item.count = item.count - limit
        end
    end
    return item.count, 'no_space'
end

-- Reihenfolge, in der ein neues Item seinen Platz sucht
local function targets(item)
    local def = Inv.def(item.name)
    if def.size == 'hands' then return { 'pockets' } end
    if def.document then return { 'wallet', 'pockets', 'bag' } end
    if def.key then return { 'keys', 'pockets', 'bag' } end
    if def.belt then return { 'belt', 'bag', 'pockets' } end
    if def.bucket then return { 'bucket', 'bag', 'pockets' } end -- Hosentasche nur für den Hinweis "zu groß"
    if def.bagFirst then return { 'bag', 'pockets' } end
    return { 'pockets', 'bag' }
end

-- Gibt dem Spieler Items, alles oder nichts. items: Liste aus Items, die danach dem Inventar gehören.
-- keepOff: nichts davon gleich anziehen
function Inv.insert(root, items, keepOff)
    local copy = { equip = Inv.clone(root.equip), pockets = Inv.clone(root.pockets), keys = Inv.clone(root.keys), body = root.body }
    for _, original in ipairs(items) do
        local item, reason = Inv.clone(original), nil
        local def = Inv.def(item.name)
        if def.equip and not def.clothing and not keepOff and not copy.equip[def.equip] then
            copy.equip[def.equip] = item
        else
            local left = item.count
            for _, name in ipairs(targets(item)) do
                local zone = Inv.zone(copy, name)
                if zone then
                    local err
                    left, err = insertInto(zone, item)
                    -- "Zu groß für die Hosentasche" sagt mehr als "kein Platz", wenn eine Tasche fehlt.
                    if err and (not reason or name == 'bag') then reason = err end
                    if left == 0 then break end
                end
            end
            if left > 0 then return false, reason or 'no_space', item.name end
        end
    end
    if Inv.totalWeight(copy) > Config.MaxWeight and Inv.totalWeight(copy) > Inv.totalWeight(root) then
        return false, 'too_heavy'
    end
    root.equip, root.pockets, root.keys = copy.equip, copy.pockets, copy.keys
    return true
end

function Inv.make(name, count, meta)
    if stackSize(name) > 1 then return { Inv.newItem(name, count, meta) } end
    local list = {}
    for i = 1, count do list[i] = Inv.newItem(name, 1, meta) end
    return list
end

-- Entfernt Items nach Name, alles oder nichts. Zuerst aus kleinen Stapeln.
function Inv.remove(root, name, count)
    local stacks, total = {}, 0
    Inv.each(root, function(item, zoneName, slot, zone)
        if item.name == name and zoneName ~= 'equip' then
            stacks[#stacks + 1] = { item = item, list = zone.list, slot = slot }
            total = total + item.count
        end
    end)
    if total < count then return false, 'not_enough' end
    table.sort(stacks, function(a, b)
        if a.item.count ~= b.item.count then return a.item.count < b.item.count end
        return a.item.id < b.item.id
    end)
    for _, stack in ipairs(stacks) do
        local taken = math.min(stack.item.count, count)
        stack.item.count, count = stack.item.count - taken, count - taken
        if stack.item.count == 0 then stack.list[stack.slot] = nil end
        if count == 0 then break end
    end
    return true
end

-- Nimmt eine Menge von einem Platz weg und liefert sie als eigenes Item.
function Inv.take(zone, slot, count)
    local item = zone.list[slot]
    if count >= item.count then
        zone.list[slot] = nil
        return item
    end
    item.count = item.count - count
    return { id = newId(), name = item.name, count = count, meta = Inv.clone(item.meta) }
end

-- Legt ein Item in ein fremdes Lager oder auf den Boden. Liefert, was übrig bleibt.
function Inv.put(root, item)
    if root.maxWeight and Inv.listWeight(root.items) + Inv.weight(item) > root.maxWeight then return item.count, 'other_too_heavy' end
    local zone = Inv.zone({}, 'other', { other = root })
    if root.kind == 'drop' then -- am Boden ist immer Platz
        zone.slots = Inv.otherSlots(root) + math.ceil(item.count / stackSize(item.name))
    else
        -- Alles oder nichts, daher vorher an einer Kopie versuchen
        local trial = { list = Inv.clone(root.items), slots = zone.slots, accepts = zone.accepts }
        local left, err = insertInto(trial, Inv.clone(item))
        if left > 0 then return left, err end
    end
    return insertInto(zone, item)
end

local function tooHeavyFor(root, delta)
    local max = root.kind == 'player' and Config.MaxWeight or root.maxWeight
    if not max or delta <= 0 then return nil end
    local now = root.kind == 'player' and Inv.totalWeight(root) or Inv.listWeight(root.items)
    return now + delta > max and (root.kind == 'player' and 'too_heavy' or 'other_too_heavy') or nil
end

-- Packt so viel wie möglich von einem Fach ins andere. only: nur dieser Platz. Liefert, ob sich etwas bewegt hat
-- und warum etwas liegen blieb.
function Inv.transfer(from, to, only)
    local slots, moved, reason = {}, false, nil
    for slot in pairs(from.list) do if not only or slot == only then slots[#slots + 1] = slot end end
    table.sort(slots)
    for _, slot in ipairs(slots) do
        local item = from.list[slot]
        local err = from.root ~= to.root and tooHeavyFor(to.root, Inv.weight(item))
        if not err then
            local before, left = item.count, nil
            left, err = insertInto(to, item)
            if left == 0 then from.list[slot] = nil end
            moved = moved or left < before
        end
        reason = reason or err or nil
    end
    return moved, reason
end

-- Verschiebt zwischen zwei Plätzen: ablegen, stapeln oder tauschen.
function Inv.move(from, fromSlot, to, toSlot, count)
    local item, there = from.list[fromSlot], to.list[toSlot]
    if from.list == to.list and fromSlot == toSlot then return true end
    count = math.min(count or item.count, item.count)

    -- Wird die Tasche selbst bewegt, ist ihr Inhalt schon dabei.
    if item.items and item.items == to.list or there and there.items and there.items == from.list then return false, 'no_bag_in_bag' end

    local limit = stackSize(item.name)
    if there and canStack(item, there) then
        if there.count >= limit then return false, 'stack_full' end
        count = math.min(count, limit - there.count)
        there = nil
    elseif there and count < item.count then
        return false, 'slot_taken'
    end

    local fits, err = to.accepts(item, toSlot)
    if not fits then return false, err end
    if there then
        -- Beim Tauschen wandern beide gleichzeitig, also darf das andere Item hier noch nicht mitzählen.
        from.list[fromSlot] = nil
        fits, err = from.accepts(there, fromSlot)
        from.list[fromSlot] = item
        if not fits then return false, err end
    end

    if from.root ~= to.root then
        local moved = item.items and Inv.weight(item) or Inv.def(item.name).weight * count
        local back = there and Inv.weight(there) or 0
        err = tooHeavyFor(to.root, moved - back) or tooHeavyFor(from.root, back - moved)
        if err then return false, err end
    end

    local target = to.list[toSlot]
    if there then
        to.list[toSlot], from.list[fromSlot] = item, there
    elseif target then
        local taken = Inv.take(from, fromSlot, count)
        target.count = target.count + taken.count
    else
        to.list[toSlot] = Inv.take(from, fromSlot, count)
    end
    return true
end

-- Räumt Hosentaschen, Tasche, Gurt und Kübel auf: Stapel zusammenlegen, dann nach Art und Name ordnen.
function Inv.sort(root)
    for _, name in ipairs({ 'pockets', 'bag', 'belt', 'bucket' }) do
        local zone = Inv.zone(root, name)
        if zone then
            local items = {}
            for _, item in pairs(zone.list) do items[#items + 1] = item end
            local function rank(item)
                local def = Inv.def(item.name)
                if item.name == 'wallet' then return 0 end
                if def.weapon then return 1 end
                if def.personal then return 2 end
                if def.use then return 3 end
                return 4
            end
            table.sort(items, function(a, b)
                local ra, rb = rank(a), rank(b)
                if ra ~= rb then return ra < rb end
                if a.name ~= b.name then return Inv.def(a.name).label .. a.name < Inv.def(b.name).label .. b.name end
                if a.count ~= b.count then return a.count > b.count end
                return a.id < b.id
            end)
            for slot in pairs(zone.list) do zone.list[slot] = nil end
            for _, item in ipairs(items) do insertInto(zone, item) end
        end
    end
end

-- Nach einer Änderung -----------------------------------------------------------

local function pushItems(list)
    local result = {}
    for slot, item in pairs(list) do
        local filled
        if item.items then
            filled = 0
            for _ in pairs(item.items) do filled = filled + 1 end
        end
        result[#result + 1] = {
            slot = slot, id = item.id, name = item.name, count = item.count, meta = item.meta,
            weight = Inv.weight(item), filled = filled,
        }
    end
    return result
end

function Inv.view(src)
    local root, session = Inv.players[src], Inv.open[src]
    local function part(name)
        local zone = Inv.zone(root, name)
        return zone and { slots = zone.slots, items = pushItems(zone.list), name = root.equip[name] and root.equip[name].name } or nil
    end
    local quick = {}
    for slot, entry in pairs(root.quick) do quick[#quick + 1] = { slot = slot, id = entry.id, name = entry.name } end
    local other = session and session.other
    local wallet = part('wallet')
    local inner = Inv.zone(root, 'inner', session)
    if wallet then wallet.cash = Core.GetMoney(src, 'cash', true) or 0 end
    return {
        equip = pushItems(root.equip), pockets = part('pockets'), bag = part('bag'), belt = part('belt'), wallet = wallet, keys = part('keys'), bucket = part('bucket'),
        weight = Inv.totalWeight(root), quick = quick, hand = Weapons.inHand(src),
        inner = inner and { id = inner.bag.id, name = inner.bag.name, slots = inner.slots, items = pushItems(inner.list) } or nil,
        other = other and {
            kind = other.kind, label = other.label, slots = Inv.otherSlots(other), items = pushItems(other.items),
            weight = Inv.listWeight(other.items), maxWeight = other.maxWeight,
        } or nil,
    }
end

function Inv.push(src)
    if Inv.open[src] and Inv.players[src] then TriggerClientEvent('rp_inventory:client:update', src, Inv.view(src)) end
end

-- Nach jeder Änderung aufrufen: speichert, zeigt an und zieht Waffe, Kleidung und Taschen nach.
function Inv.changed(root)
    Storage.touch(root)
    if root.kind == 'player' then
        local src = root.src
        if Inv.players[src] ~= root then return end
        Weapons.check(root)
        Clothes.check(root)
        Inv.push(src)
        TriggerEvent('rp_inventory:server:changed', src)
        return
    end
    if root.kind == 'drop' then Drops.changed(root) end
    for src, session in pairs(Inv.open) do if session.other == root then Inv.push(src) end end
end

function Inv.notice(src, code, item, count)
    TriggerClientEvent('rp_inventory:client:notice', src, { code = code, item = item, count = count })
end
