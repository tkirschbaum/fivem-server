-- Abgelegtes am Boden. Liegt nur im Arbeitsspeicher und verschwindet nach Config.DropMinutes.
Drops = {}
local list, counter = {}, 0 -- [id] = root
local REACH = 2.0

local function distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
Drops.distance = distance

-- Füße des Spielers. nil, wenn er gerade nicht in der Welt steht
-- bucket: die Welt, in der er steht. Wohnungen mit gleichem Innenraum liegen am selben Ort in verschiedenen Welten.
function Drops.position(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local c = GetEntityCoords(ped)
    return { x = c.x, y = c.y, z = c.z - 1.0, bucket = GetPlayerRoutingBucket(src) }
end

local function model(root)
    local only
    for _, item in pairs(root.items) do
        if only then return Config.DropModel end
        only = item
    end
    return only and (Inv.def(only.name).model or only.name == 'cash' and 'prop_cash_pile_01') or Config.DropModel
end

local function tell(root, event, data)
    for _, src in ipairs(GetPlayers()) do
        if GetPlayerRoutingBucket(src) == root.bucket then TriggerClientEvent(event, tonumber(src), data) end
    end
end

local function describe(root) return { id = root.id, coords = root.coords, model = root.model } end

function Drops.nearest(coords, reach)
    local best, bestDistance = nil, reach or REACH
    for _, root in pairs(list) do
        local d = distance(coords, root.coords)
        if root.bucket == (coords.bucket or 0) and d <= bestDistance then best, bestDistance = root, d end
    end
    return best
end

-- Legt Items ab, auf einen Haufen in Reichweite oder einen neuen.
function Drops.add(coords, items)
    local root = Drops.nearest(coords)
    if not root then
        counter = counter + 1
        root = { kind = 'drop', id = counter, coords = coords, bucket = coords.bucket or 0, items = {}, label = 'Am Boden' }
        list[counter] = root
        -- Wer hier gerade sein Inventar offen hat, sieht den neuen Haufen gleich.
        for src, session in pairs(Inv.open) do
            local position = not session.other and Drops.position(src)
            if position and position.bucket == root.bucket and distance(position, coords) <= REACH then session.other = root end
        end
    end
    root.expires = os.time() + Config.DropMinutes * 60
    for _, item in ipairs(items) do Inv.put(root, item) end
    Inv.changed(root)
    return root
end

function Drops.remove(root)
    list[root.id] = nil
    tell(root, 'rp_inventory:client:dropRemoved', root.id)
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
    tell(root, 'rp_inventory:client:drop', describe(root))
end

function Drops.sendAll(src, bucket)
    local all = {}
    bucket = bucket or GetPlayerRoutingBucket(src)
    for _, root in pairs(list) do if root.bucket == bucket then all[#all + 1] = describe(root) end end
    TriggerClientEvent('rp_inventory:client:drops', src, all)
end

-- Andere Welt, anderes am Boden
AddEventHandler('onPlayerBucketChange', function(player, bucket)
    local src = tonumber(player)
    if src and Inv.players[src] then Drops.sendAll(src, math.tointeger(tonumber(bucket))) end
end)

CreateThread(function()
    while true do
        Wait(30000)
        local now = os.time()
        for _, root in pairs(list) do if root.expires < now then Drops.remove(root) end end
    end
end)
