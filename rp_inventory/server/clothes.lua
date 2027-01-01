-- Kleidung als Items. Was im Inventar angezogen ist, gilt; rp_appearance zeigt es an und speichert
-- es im Aussehen, damit die Figur auch in der Charakterauswahl so aussieht.
Clothes = {}

local PARTS = { 'hat', 'glasses', 'top', 'legs', 'shoes' }

-- Nummern für "nichts an"
local BARE = {
    male = { top = 15, undershirt = 15, arms = 15, legs = 61, shoes = 34 },
    female = { top = 15, undershirt = 34, arms = 15, legs = 14, shoes = 35 },
}
-- Was andere sehen: Dufflebag (Komponente 5) und Schutzweste (Komponente 9). Der Rucksack ist ein Objekt, siehe client/world.lua
local DUFFLEBAG = { style = 45, texture = 0 }
local VEST = { male = { style = 11, texture = 1 }, female = { style = 13, texture = 1 } }
local NOTHING = { style = 0, texture = 0 }

local function available() return GetResourceState('rp_appearance') == 'started' end

local function same(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then return a == b end
    for key, value in pairs(a) do if not same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end

local function pick(entry) return { style = entry.style, texture = entry.texture } end

-- Merkmale des Items, das dieses Teil im Aussehen beschreibt. nil = nichts an
local function metaFrom(look, part)
    local entry = look.clothes[part]
    if entry.style < 0 or entry.style == BARE[look.body][part] then return nil end
    local meta = { body = look.body, style = entry.style, texture = entry.texture }
    if part == 'top' then
        meta.arms, meta.undershirt = pick(look.clothes.arms), pick(look.clothes.undershirt)
    end
    return meta
end

-- Kleidung im Aussehen, wie sie das Inventar vorgibt
local function derive(root, look)
    local bare, clothes = BARE[look.body], Inv.clone(look.clothes)
    for _, part in ipairs(PARTS) do
        local item = root.equip[part]
        clothes[part] = item and pick(item.meta) or { style = bare[part] or -1, texture = 0 }
    end
    local top = root.equip.top
    clothes.arms = top and pick(top.meta.arms) or { style = bare.arms, texture = 0 }
    clothes.undershirt = top and pick(top.meta.undershirt) or { style = bare.undershirt, texture = 0 }
    clothes.bag = root.equip.bag and root.equip.bag.name == 'dufflebag' and DUFFLEBAG or NOTHING
    clothes.vest = root.equip.vest and VEST[look.body] or NOTHING
    return clothes
end

-- Überträgt den Stand ins Aussehen. Läuft je Spieler nur einmal gleichzeitig.
local function sync(root)
    if root.syncing then root.syncAgain = true return end
    root.syncing = true
    CreateThread(function()
        local ok, err = pcall(function()
            repeat
                root.syncAgain = false
                if Inv.players[root.src] ~= root or not available() then return end
                local look = exports.rp_appearance:GetAppearance(root.src)
                if look and Inv.players[root.src] == root then
                    local clothes = derive(root, look)
                    if not same(clothes, look.clothes) then
                        look.clothes = clothes
                        exports.rp_appearance:SetAppearance(root.src, look, { 'clothes' })
                    end
                end
            until not root.syncAgain
        end)
        root.syncing = false
        if not ok then print('^1[rp_inventory] Kleidung: ' .. tostring(err) .. '^7') end
    end)
end

local function worn(root)
    local ids = {}
    for _, part in ipairs({ 'hat', 'glasses', 'top', 'legs', 'shoes', 'vest', 'bag' }) do
        ids[#ids + 1] = root.equip[part] and root.equip[part].id or '-'
    end
    return table.concat(ids, ' ')
end

-- Nach jeder Änderung am Inventar: nur etwas tun, wenn sich das Angezogene geändert hat
function Clothes.check(root)
    local now = worn(root)
    if now ~= root.worn then
        root.worn = now
        if root.clothed then sync(root) end
    end
    local backpack = root.equip.bag ~= nil and root.equip.bag.name == 'backpack'
    if backpack ~= root.backpack then
        root.backpack = backpack
        Player(root.src).state:set('rpBackpack', backpack, true)
    end
    local vest = root.equip.vest
    if (vest and vest.id) ~= root.vestId then
        root.vestId = vest and vest.id
        TriggerClientEvent('rp_inventory:client:armour', root.src, root.vestId, vest and vest.meta.armour or 0)
    end
end

-- Neues Aussehen aus dem Editor: die Kleidung im Inventar passend ersetzen
local function adopt(root, look)
    root.body = look.body
    for _, part in ipairs(PARTS) do
        local meta, item = metaFrom(look, part), root.equip[part]
        if not meta then
            root.equip[part] = nil
        elseif not item or not same(item.meta, meta) then
            root.equip[part] = Inv.newItem(part, 1, meta)
        end
    end
    root.clothed = true
end

-- Gekaufte Kleidung anziehen, die alten Teile kommen in die Tasche. Ändert nur copy.
local function swap(root, look)
    local copy, old = { equip = Inv.clone(root.equip), pockets = Inv.clone(root.pockets), keys = Inv.clone(root.keys), body = root.body }, {}
    for _, part in ipairs(PARTS) do
        local meta, item = metaFrom(look, part), copy.equip[part]
        if meta and item and item.meta.style == meta.style and item.meta.texture == meta.texture and item.meta.body == meta.body then
            item.meta = meta -- höchstens ein anderes Unterhemd, es bleibt dasselbe Oberteil
        elseif meta or item then
            old[#old + 1] = item
            copy.equip[part] = meta and Inv.newItem(part, 1, meta) or nil
        end
    end
    if #old > 0 then
        local ok, err, name = Inv.insert(copy, old, true)
        if not ok then return nil, err, name end
    end
    return copy
end

local function buyer(src)
    local root = Inv.players[tonumber(src)]
    if not root or not root.clothed or not available() then return nil, 'not_loaded' end
    return root
end

-- true, wenn die alte Kleidung in die Tasche passt, sonst false, code, name
exports('CanChangeClothes', function(src, look)
    local root, err = buyer(src)
    if not root then return false, err end
    local copy, why, name = swap(root, look)
    if not copy then return false, why, name end
    return true
end)

-- Zieht die Kleidung aus look an und speichert sie. Alles oder nichts, wartet auf die Datenbank.
exports('ChangeClothes', function(src, look)
    local root, err = buyer(src)
    if not root then return false, err end
    while root.syncing do Wait(0) end
    if Inv.players[root.src] ~= root then return false, 'not_loaded' end
    root.syncing = true -- adopt() und sync() warten so lange
    local result = table.pack(pcall(function()
        local before = exports.rp_appearance:GetAppearance(root.src)
        if not before then return false, 'database_error' end
        local ok, why = exports.rp_appearance:SetAppearance(root.src, look, { 'clothes' })
        if not ok then return false, why end
        local copy, code, name
        if Inv.players[root.src] == root then copy, code, name = swap(root, look) else code = 'not_loaded' end
        if not copy then
            if Inv.players[root.src] == root then exports.rp_appearance:SetAppearance(root.src, before, { 'clothes' }) end
            return false, code, name
        end
        root.equip, root.pockets, root.keys = copy.equip, copy.pockets, copy.keys
        Inv.changed(root)
        return true
    end))
    root.syncing = false
    if root.syncAgain then sync(root) end
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end)

-- Beim Laden, vor allem anderen. Beim ersten Mal wird aus der Kleidung ein Satz Items.
function Clothes.load(root)
    if not available() then return end
    local look = exports.rp_appearance:GetAppearance(root.src)
    if not look then return end
    if root.clothed then root.body = look.body else adopt(root, look) end
end

AddEventHandler('rp_appearance:server:saved', function(src, characterId, look)
    local root = Inv.players[src]
    if not root or root.syncing or root.characterId ~= characterId then return end
    adopt(root, look)
    Inv.changed(root)
end)

-- Die Weste meldet Treffer. Sie kann nur schlechter werden.
RegisterNetEvent('rp_inventory:server:armour', function(id, value)
    local root = Inv.players[source]
    local vest = root and root.equip.vest
    value = tonumber(value)
    if not vest or vest.id ~= id or not value or value ~= value then return end
    value = math.floor(math.max(0, value))
    if value >= vest.meta.armour then return end
    vest.meta.armour = value
    Storage.touch(root, true)
end)
