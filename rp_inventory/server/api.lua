-- Für andere Skripte, siehe README.md. Fehler kommen als false, 'fehlercode'.
local stashes = {} -- [key] = root

local function rootOf(src)
    local root = Inv.players[tonumber(src)]
    if not root then return nil, 'not_loaded' end
    return root
end

local function validCount(count)
    count = math.tointeger(tonumber(count or 1))
    return count and count >= 1 and count <= 1000000 and count or nil
end

local function check(src, name, count)
    local root, err = rootOf(src)
    if not root then return nil, err end
    if not Items[name] then return nil, 'unknown_item' end
    count = validCount(count)
    if not count or count > (Items[name].stack or 1) * 100 then return nil, 'invalid_count' end
    return root, count
end

exports('GetItemDef', function(name) return Items[name] or false end)

exports('GetItemCount', function(src, name)
    local root, err = rootOf(src)
    if not root then return false, err end
    return Inv.count(root, name)
end)

-- Liste aus { id, name, count, meta }, ohne name alles
exports('GetItems', function(src, name)
    local root, err = rootOf(src)
    if not root then return false, err end
    local result = {}
    Inv.each(root, function(item)
        if not name or item.name == name then
            result[#result + 1] = { id = item.id, name = item.name, count = item.count, meta = Inv.clone(item.meta) }
        end
    end)
    return result
end)

exports('CanCarry', function(src, name, count)
    local root, amount = check(src, name, count)
    if not root then return false, amount end
    return Inv.insert({ equip = root.equip, pockets = root.pockets, keys = root.keys, body = root.body }, Inv.make(name, amount))
end)

local function addItem(src, name, count, meta)
    local root, amount = check(src, name, count)
    if not root then return false, amount end
    if Items[name].clothing and not (type(meta) == 'table' and meta.body and meta.style) then return false, 'needs_meta' end
    local ok, err = Inv.insert(root, Inv.make(name, amount, meta))
    if not ok then return false, err end
    Inv.changed(root)
    Inv.notice(root.src, 'received', name, amount)
    return true
end
exports('AddItem', addItem)

-- Mehrere Items auf einmal: { { 'water', 2 }, { 'backpack', 1 }, { 'id_card', 1, meta } }
-- Taschen und Ausrüstung kommen zuerst dran, dann passt der Rest schon in den neuen Rucksack.
local function makeAll(src, list)
    local root, err = rootOf(src)
    if not root then return nil, err end
    if type(list) ~= 'table' or #list == 0 then return nil, 'invalid_count' end
    local first, rest = {}, {}
    for _, entry in ipairs(list) do
        local name, meta = entry[1], entry[3]
        local ok, amount = check(src, name, entry[2])
        if not ok then return nil, amount, name end
        if Items[name].fixed then return nil, 'fixed', name end
        if Items[name].clothing and not (type(meta) == 'table' and meta.body and meta.style) then return nil, 'needs_meta', name end
        local target = Items[name].equip and first or rest
        for _, item in ipairs(Inv.make(name, amount, meta)) do target[#target + 1] = item end
    end
    return root, table.move(rest, 1, #rest, #first + 1, first)
end

-- true oder false, code, name des Items, das nicht passt
exports('CanCarryItems', function(src, list)
    local root, items, name = makeAll(src, list)
    if not root then return false, items, name end
    return Inv.insert({ equip = root.equip, pockets = root.pockets, keys = root.keys, body = root.body }, items)
end)

-- Alles oder nichts, ohne Hinweis am Bildschirm. Liefert true und die neuen Items { name, count, meta }.
exports('AddItems', function(src, list)
    local root, items, name = makeAll(src, list)
    if not root then return false, items, name end
    local ok, err, which = Inv.insert(root, items)
    if not ok then return false, err, which end
    Inv.changed(root)
    local given = {}
    for i, item in ipairs(items) do given[i] = { name = item.name, count = item.count, meta = Inv.clone(item.meta) } end
    return true, given
end)

-- Nur für rp_core: loses Geld ins Portemonnaie holen. Andere Skripte nehmen Core.RemoveMoney.
exports('CollectCash', function(src, amount)
    local root, err = rootOf(src)
    if not root then return false, err end
    amount = math.tointeger(amount)
    if not amount or amount < 1 then return false, 'invalid_count' end
    return Cash.collect(root, amount)
end)

exports('RemoveItem', function(src, name, count)
    local root, amount = check(src, name, count)
    if not root then return false, amount end
    if Items[name].fixed then return false, 'fixed' end
    local ok, err = Inv.remove(root, name, amount)
    if not ok then return false, err end
    Inv.changed(root)
    Inv.notice(root.src, 'removed', name, amount)
    return true
end)

-- Mehrere auf einmal: { { 'coal', 12 }, { 'gold_ore', 1 } }, alles oder nichts, ohne Hinweis am Bildschirm
exports('RemoveItems', function(src, list)
    local root, err = rootOf(src)
    if not root then return false, err end
    if type(list) ~= 'table' or #list == 0 then return false, 'invalid_count' end
    local wanted = {}
    for _, entry in ipairs(list) do
        local name, count = entry[1], validCount(entry[2])
        if not Items[name] then return false, 'unknown_item', name end
        if not count then return false, 'invalid_count', name end
        if Items[name].fixed then return false, 'fixed', name end
        wanted[name] = (wanted[name] or 0) + count
    end
    for name, count in pairs(wanted) do
        local owned = 0
        Inv.each(root, function(item, zoneName) if item.name == name and zoneName ~= 'equip' then owned = owned + item.count end end)
        if owned < count then return false, 'not_enough', name end
    end
    for name, count in pairs(wanted) do Inv.remove(root, name, count) end
    Inv.changed(root)
    return true
end)

-- Ein bestimmtes Item, z. B. die Waffe mit dieser Seriennummer. count: nur so viele vom Stapel, sonst alles
exports('RemoveItemById', function(src, id, count)
    local root, err = rootOf(src)
    if not root then return false, err end
    local item, zoneName, slot = Inv.findById(root, id)
    if not item then return false, 'not_found' end
    if Inv.def(item.name).fixed then return false, 'fixed' end
    if count ~= nil then
        count = validCount(count)
        if not count then return false, 'invalid_count' end
        if count > item.count then return false, 'not_enough' end
    end
    Inv.take(Inv.zone(root, zoneName), slot, count or item.count)
    Inv.changed(root)
    return true
end)

exports('SetItemMeta', function(src, id, changes)
    local root, err = rootOf(src)
    if not root then return false, err end
    local item = Inv.findById(root, id)
    if not item or type(changes) ~= 'table' then return false, 'not_found' end
    for key, value in pairs(changes) do item.meta[key] = value end
    Inv.changed(root)
    return true
end)

-- Lädt ein Lager. Wartet beim ersten Mal auf die Datenbank.
local function loadStash(id)
    local key = 'stash:' .. id
    if not stashes[key] then
        local ok, data = Storage.load(key)
        if not ok then return nil end
        if not stashes[key] then
            local items = Storage.unpack(data and data.items)
            stashes[key] = { kind = 'stash', key = key, items = items, slots = 20, counted = Inv.contents(items) }
        end
    end
    return stashes[key]
end

-- Was in einem Lager liegt, auch in Taschen darin: { water = 3, cash = 500 }
exports('GetStashContents', function(id)
    if type(id) ~= 'string' or id == '' or #id > 70 then return false, 'invalid' end
    local stash = loadStash(id)
    if not stash then return false, 'database_error' end
    return Inv.contents(stash.items)
end)

-- Die einzelnen Items eines Lagers mit ihren Merkmalen, ohne den Inhalt von Taschen: { { id, name, label, count, meta } }
exports('GetStashItems', function(id)
    if type(id) ~= 'string' or id == '' or #id > 70 then return false, 'invalid' end
    local stash = loadStash(id)
    if not stash then return false, 'database_error' end
    local list = {}
    for _, item in pairs(stash.items) do list[#list + 1] = { id = item.id, name = item.name, label = Items[item.name].label, count = item.count, meta = Inv.clone(item.meta) } end
    return list
end)

-- Ändert Merkmale eines Items im Lager, wie SetItemMeta
exports('SetStashItemMeta', function(id, itemId, changes)
    if type(id) ~= 'string' or id == '' or #id > 70 or type(changes) ~= 'table' then return false, 'invalid' end
    local stash = loadStash(id)
    if not stash then return false, 'database_error' end
    for _, item in pairs(stash.items) do
        if item.id == itemId then
            for key, value in pairs(changes) do item.meta[key] = value end
            Inv.changed(stash)
            return true
        end
    end
    return false, 'not_found'
end)

-- Legt Items in ein Lager, auch wenn es niemand offen hat. Alles oder nichts. slots: Plätze, falls das Lager noch nie offen war
exports('AddToStash', function(id, name, count, slots)
    count = validCount(count)
    if type(id) ~= 'string' or id == '' or #id > 70 or not Items[name] or not count then return false, 'invalid' end
    local stash = loadStash(id)
    if not stash then return false, 'database_error' end
    stash.slots = math.max(stash.slots, math.tointeger(slots) or 0)
    local left, err = Inv.put(stash, Inv.newItem(name, count))
    if left > 0 then return false, err end
    Inv.changed(stash)
    Inv.report(0, stash)
    return true
end)

-- Öffnet ein Lager neben dem eigenen Inventar: Kofferraum, Schrank, Tresor.
-- options: label, slots, maxWeight (Gramm), coords und reach (Meter; ohne coords keine Entfernungsprüfung),
--          deny = { 'cash' }: diese Items darf dieser Spieler nur hineinlegen, nicht herausnehmen
-- Ob der Spieler das darf, prüft das aufrufende Skript.
exports('OpenStash', function(src, id, options)
    src = tonumber(src)
    local root, err = rootOf(src)
    if not root then return false, err end
    if type(id) ~= 'string' or id == '' or #id > 70 or type(options) ~= 'table' then return false, 'invalid' end
    local stash = loadStash(id)
    if not stash then return false, 'database_error' end
    if Inv.players[src] ~= root then return false, 'not_loaded' end
    local c = options.coords
    stash.label, stash.maxWeight, stash.reach = options.label or 'Lager', options.maxWeight, options.reach
    stash.coords = c and { x = c.x, y = c.y, z = c.z } or nil
    stash.slots = math.max(math.tointeger(options.slots) or 20, 1)
    for slot in pairs(stash.items) do stash.slots = math.max(stash.slots, slot) end -- verkleinertes Lager: nichts verstecken
    local deny
    for _, name in ipairs(options.deny or {}) do deny = deny or {} deny[name] = true end
    Inv.open[src] = { other = stash, deny = deny }
    TriggerClientEvent('rp_inventory:client:open', src)
    return true
end)

-- Welches Lager der Spieler gerade offen hat, sonst false
exports('GetOpenStash', function(src)
    local other = Inv.open[tonumber(src)] and Inv.open[tonumber(src)].other
    return other and other.kind == 'stash' and other.key:sub(7) or false
end)

-- Löscht ein Lager samt Inhalt, z. B. den Kofferraum eines gelöschten Fahrzeugs. Wartet auf die Datenbank.
exports('DeleteStash', function(id)
    local key = 'stash:' .. tostring(id)
    local stash = stashes[key]
    for src, session in pairs(Inv.open) do
        if stash and session.other == stash then
            Inv.open[src] = nil
            TriggerClientEvent('rp_inventory:client:close', src)
        end
    end
    stashes[key] = nil
    return Storage.delete(key)
end)

exports('CloseInventory', function(src)
    src = tonumber(src)
    Inv.open[src] = nil
    TriggerClientEvent('rp_inventory:client:close', src)
    return true
end)

-- Gefesselt: Inventar, Schnellzugriff und Handy gehen nicht, die Waffe ist weg. Endet beim Abmelden.
exports('SetRestrained', function(src, value)
    src = tonumber(src)
    if not Inv.players[src] then return false, 'not_loaded' end
    Inv.restrained[src] = value and true or nil
    if value then
        if Weapons.inHand(src) then Weapons.set(src, nil) end
        Use.forget(src)
        Inv.open[src] = nil
        TriggerClientEvent('rp_inventory:client:close', src)
    end
    return true
end)
exports('IsRestrained', function(src) return Inv.restrained[tonumber(src)] == true end)

-- Legt Items in die Welt. items: { { 'water', 2 }, { 'weapon_pistol', 1 } }
-- Ausweis, Führerschein oder Waffenschein allen direkt daneben zeigen
exports('ShowDocument', function(src, name) return Use.document(tonumber(src), name) end)

exports('CreateDrop', function(coords, items)
    local list = {}
    for _, entry in ipairs(items) do
        if not Items[entry[1]] or Items[entry[1]].fixed then return false, 'unknown_item' end
        for _, item in ipairs(Inv.make(entry[1], entry[2] or 1, entry[3])) do list[#list + 1] = item end
    end
    if #list == 0 then return false, 'invalid_count' end
    Drops.add({ x = coords.x, y = coords.y, z = coords.z }, list)
    return true
end)

-- Admin-Befehl: /item <SpielerID> <Name> [Anzahl]
local ERRORS = {
    not_loaded = 'Dieser Spieler hat gerade kein Inventar.', invalid_count = 'Diese Anzahl geht nicht.',
    no_space = 'Kein Platz mehr.', too_heavy = 'Zu schwer.', too_big_pockets = 'Dafür braucht der Spieler einen Rucksack oder eine Dufflebag.',
    too_long = 'Dafür braucht der Spieler eine Dufflebag.', no_bag_in_bag = 'Der Spieler trägt schon eine Tasche.',
    hands_full = 'Du trägst schon etwas in den Händen.', one_handgun = 'In die Hosentaschen passt nur eine Handfeuerwaffe.', needs_meta = 'Kleidung gibt es über /aussehen.',
}

local function findName(text)
    text = tostring(text or ''):lower()
    if Items[text] then return text end
    for name, def in pairs(Items) do if def.label:lower() == text or name == 'weapon_' .. text then return name end end
end

RegisterCommand('item', function(src, args)
    local function reply(text)
        if src == 0 then return print('[rp_inventory] ' .. text) end
        TriggerClientEvent('chat:addMessage', src, { args = { 'Inventar', text } })
    end
    local target, name = tonumber(args[1]), findName(args[2])
    if not target or not name then
        local names = {}
        for itemName, def in pairs(Items) do if not def.clothing and not def.fixed then names[#names + 1] = itemName end end
        table.sort(names)
        return reply('/item <SpielerID> <Name> [Anzahl]. Namen: ' .. table.concat(names, ', '))
    end
    local ok, err = addItem(target, name, args[3] or 1)
    reply(ok and ('%s gegeben.'):format(Items[name].label) or ERRORS[err] or ('Fehler: ' .. tostring(err)))
end, true)
