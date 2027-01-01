-- Waffe in der Hand. Magazin und Munition zählt der Server.
Weapons = {}
local hand = {} -- [src] = Item-ID

function Weapons.inHand(src) return hand[src] end

function Weapons.set(src, item)
    hand[src] = item and item.id or nil
    local def = item and Inv.def(item.name)
    TriggerClientEvent('rp_inventory:client:hand', src, item and {
        id = item.id, weapon = def.weapon, ammo = item.meta.ammo, clip = def.clip,
    } or false)
end

function Weapons.toggle(root, item)
    if hand[root.src] == item.id then Weapons.set(root.src, nil) else Weapons.set(root.src, item) end
end

-- Liegt die Waffe nicht mehr im Inventar, ist sie auch nicht mehr in der Hand.
function Weapons.check(root)
    if hand[root.src] and not Inv.findById(root, hand[root.src]) then Weapons.set(root.src, nil) end
end

function Weapons.forget(src) hand[src] = nil end

local function current(src, id)
    local root = Inv.players[src]
    if not root or hand[src] ~= id then return end
    return root, (Inv.findById(root, id))
end

local function setLower(root, item, ammo)
    ammo = math.tointeger(tonumber(ammo))
    if not ammo or not item.meta.ammo or ammo < 0 or ammo >= item.meta.ammo then return end
    item.meta.ammo = ammo
    Storage.touch(root, true)
end

RegisterNetEvent('rp_inventory:server:ammo', function(id, ammo)
    local root, item = current(source, id)
    if item then setLower(root, item, ammo) end
end)

RegisterNetEvent('rp_inventory:server:reload', function(id, ammo)
    local src = source
    local root, item = current(src, id)
    if not item then return end
    setLower(root, item, ammo)
    local def = Inv.def(item.name)
    if not def.clip then return end
    local amount = math.min(def.clip - item.meta.ammo, Inv.count(root, def.ammo))
    if amount > 0 then
        Inv.remove(root, def.ammo, amount)
        item.meta.ammo = item.meta.ammo + amount
        Inv.changed(root)
    elseif item.meta.ammo == 0 then
        Inv.notice(src, 'no_ammo')
    end
    TriggerClientEvent('rp_inventory:client:reloaded', src, id, item.meta.ammo, amount > 0)
end)

RegisterNetEvent('rp_inventory:server:holster', function()
    if hand[source] then Weapons.set(source, nil) Inv.push(source) end
end)
