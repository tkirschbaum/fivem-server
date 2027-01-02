-- Items benutzen
Use = {}
local running = {} -- [src] = { id, name, token, endsAt }
local token = 0

local function playersNear(src, reach)
    local result, position = {}, Drops.position(src)
    if not position then return result end
    for other in pairs(Inv.players) do
        local there = other ~= src and GetPlayerRoutingBucket(other) == GetPlayerRoutingBucket(src) and Drops.position(other)
        if there and Drops.distance(position, there) <= reach then result[#result + 1] = other end
    end
    return result
end

local function show(src, item)
    local data = { title = Inv.def(item.name).label, name = item.meta.name, birthdate = item.meta.birthdate, gender = item.meta.gender, number = item.meta.number }
    TriggerClientEvent('rp_inventory:client:document', src, data)
    for _, other in ipairs(playersNear(src, 3.0)) do TriggerClientEvent('rp_inventory:client:document', other, data) end
    return true, 'close'
end

local function wear(root, item, zoneName, slot)
    local def, equip = Inv.def(item.name), Inv.zone(root, 'equip')
    if zoneName ~= 'equip' then
        local ok, err = Inv.move(Inv.zone(root, zoneName), slot, equip, def.equip)
        if not ok then return false, err end
    else
        -- Ausziehen: in die Tasche. Taschen selbst lassen sich nur ablegen.
        if def.slots then return false, 'take_off_drop' end
        root.equip[slot] = nil
        local ok, err = Inv.insert(root, { item }, true)
        if not ok then
            root.equip[slot] = item
            return false, err == 'too_big_pockets' and 'no_bag' or err
        end
    end
    Inv.changed(root)
    return true
end

-- Dokument zeigen, ohne das Inventar zu öffnen: das erste dieser Art, das der Spieler bei sich hat
function Use.document(src, name)
    local root, def = Inv.players[src], Items[name]
    if not root then return false, 'not_loaded' end
    if not def or not def.document or not def.use or def.use.external then return false, 'not_usable' end
    if Inv.restrained[src] then return false, 'restrained' end
    if GetEntityHealth(GetPlayerPed(src)) <= 0 then return false, 'dead' end
    local found
    Inv.each(root, function(item) if item.name == name and not found then found = item end end)
    if not found then return false, 'item_gone' end
    show(src, found)
    return true
end

function Use.start(root, item, zoneName, slot)
    local src, def = root.src, Inv.def(item.name)
    if running[src] and GetGameTimer() < running[src].endsAt + 5000 then return false, 'busy' end
    if def.weapon then
        Weapons.toggle(root, item)
        Inv.push(src)
        return true, 'close'
    end
    if def.equip then return wear(root, item, zoneName, slot) end
    if def.document and def.use and not def.use.external then return show(src, item) end
    if item.name == 'cash' then return Cash.deposit(root, zoneName, slot) end
    local use = def.use
    if not use then return false, 'not_usable' end
    if use.external then
        TriggerEvent('rp_inventory:server:use', src, { id = item.id, name = item.name, meta = Inv.clone(item.meta) })
        return true, 'close'
    end
    if use.needs and Inv.count(root, use.needs) == 0 then return false, 'needs_' .. use.needs end
    if use.heal and GetEntityHealth(GetPlayerPed(src)) >= 200 then return false, 'healthy' end

    if Weapons.inHand(src) then Weapons.set(src, nil) end
    token = token + 1
    running[src] = { id = item.id, name = item.name, token = token, endsAt = GetGameTimer() + use.time }
    TriggerClientEvent('rp_inventory:client:use', src, item.name, token)
    return true, 'close'
end

local function finish(src, root, job)
    local item, zoneName, slot = Inv.findById(root, job.id)
    if not item or item.name ~= job.name then return end
    local use = Inv.def(item.name).use
    if use.uses then
        item.meta.left = (item.meta.left or use.uses) - 1
        if item.meta.left <= 0 then Inv.zone(root, zoneName).list[slot] = nil end
    else
        Inv.take(Inv.zone(root, zoneName), slot, 1)
    end
    if use.hunger then Needs.add(src, 'hunger', use.hunger) end
    if use.thirst then Needs.add(src, 'thirst', use.thirst) end
    if use.heal then TriggerClientEvent('rp_inventory:client:heal', src, use.heal) end
    Inv.changed(root)
    TriggerEvent('rp_inventory:server:used', src, job.name)
end

RegisterNetEvent('rp_inventory:server:useDone', function(id, completed)
    local src = source
    local job, root = running[src], Inv.players[src]
    if not job or job.token ~= id then return end
    running[src] = nil
    -- Etwas Spielraum, weil die Uhren von Client und Server nicht gleich laufen
    if completed and root and GetGameTimer() >= job.endsAt - 500 and GetEntityHealth(GetPlayerPed(src)) > 0 then finish(src, root, job) end
end)

function Use.forget(src) running[src] = nil end
