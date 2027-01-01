-- Abgelegtes am Boden. Liegt nur im Arbeitsspeicher und verschwindet nach Config.DropMinutes.
Drops = {}
local list, counter = {}, 0 -- [id] = root
local REACH = 2.0

local function distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
Drops.distance = distance

-- Füße des Spielers. nil, wenn er gerade nicht in der Welt steht
function Drops.position(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local c = GetEntityCoords(ped)
    return { x = c.x, y = c.y, z = c.z - 1.0 }
end

local function model(root)
    local only
    for _, item in pairs(root.items) do
        if only then return Config.DropModel end
        only = item
    end
    return only and (Inv.def(only.name).model or only.name == 'cash' and 'prop_cash_pile_01') or Config.DropModel
end

local function describe(root) return { id = root.id, coords = root.coords, model = root.model } end

function Drops.nearest(coords, reach)
    local best, bestDistance = nil, reach or REACH
    for _, root in pairs(list) do
        local d = distance(coords, root.coords)
        if d <= bestDistance then best, bestDistance = root, d end
    end
    return best
end

-- Legt Items ab, auf einen Haufen in Reichweite oder einen neuen.
function Drops.add(coords, items)
    local root = Drops.nearest(coords)
    if not root then
        counter = counter + 1
        root = { kind = 'drop', id = counter, coords = coords, items = {}, label = 'Am Boden' }
        list[counter] = root
        -- Wer hier gerade sein Inventar offen hat, sieht den neuen Haufen gleich.
        for src, session in pairs(Inv.open) do
            local position = not session.other and Drops.position(src)
            if position and distance(position, coords) <= REACH then session.other = root end
        end
    end
    root.expires = os.time() + Config.DropMinutes * 60
    for _, item in ipairs(items) do Inv.put(root, item) end
    Inv.changed(root)
    return root
end

function Drops.remove(root)
    list[root.id] = nil
    TriggerClientEvent('rp_inventory:client:dropRemoved', -1, root.id)
    for src, session in pairs(Inv.open) do
        if session.other == root then
            session.other = nil
            Inv.push(src)
        end
    end
end

function Drops.changed(root)
    if not list[root.id] then return end
    if next(root.items) == nil then return Drops.remove(root) end
    root.expires = os.time() + Config.DropMinutes * 60 -- solange jemand umpackt, verschwindet nichts
    local now = model(root)
    if now == root.model then return end
    root.model = now
    TriggerClientEvent('rp_inventory:client:drop', -1, describe(root))
end

function Drops.sendAll(src)
    local all = {}
    for _, root in pairs(list) do all[#all + 1] = describe(root) end
    TriggerClientEvent('rp_inventory:client:drops', src, all)
end

CreateThread(function()
    while true do
        Wait(30000)
        local now = os.time()
        for _, root in pairs(list) do if root.expires < now then Drops.remove(root) end end
    end
end)
