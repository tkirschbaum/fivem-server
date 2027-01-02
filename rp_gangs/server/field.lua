-- Kokafeld: Die Sträucher wachsen für alle gemeinsam nach. Nach einem Neustart sind alle voll.
local C = Config.Field
local bare = {}  -- [strauch] = Zeitpunkt, ab dem er wieder Blätter hat
local tasks = {} -- [src] = { bush, at }

local function near(src, bush)
    local at, ped = Position(src)
    if not at or GetPlayerRoutingBucket(src) ~= 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return false end
    local x, y = C.spot(bush) -- die Höhe kennt nur der Client
    return math.sqrt((at.x - x) ^ 2 + (at.y - y) ^ 2) <= C.reach and math.abs(at.z - C.z) < 30.0
end
local function full(bush) return not bare[bush] or os.time() >= bare[bush] end

Do.read('any', 'field', function()
    local list, now = {}, os.time()
    for bush, ready in pairs(bare) do if ready > now then list[#list + 1] = { bush, ready - now } else bare[bush] = nil end end
    return list
end)

Do.read('any', 'field:begin', function(src, _, bush)
    bush = math.tointeger(tonumber(bush))
    if not bush or bush < 1 or bush > C.count then return false, 'invalid_data' end
    if not near(src, bush) then return false, 'too_far' end
    if not full(bush) then return false, 'bush_bare' end
    for other, task in pairs(tasks) do
        if other ~= src and task.bush == bush and GetGameTimer() - task.at < C.hold * 1000 then return false, 'bush_taken' end
    end
    local ok, err = exports.rp_inventory:CanCarry(src, C.item, C.leaves)
    if not ok then return false, err end
    tasks[src] = { bush = bush, at = GetGameTimer() }
    return C.leaves
end)

-- count: heil gepflückte Blätter
Do.read('any', 'field:done', function(src, _, count)
    local task = tasks[src]
    tasks[src] = nil
    count = math.tointeger(tonumber(count))
    if not task or not count or count < 0 or count > C.leaves then return false, 'invalid_data' end
    local seconds = (GetGameTimer() - task.at) / 1000
    if seconds < C.seconds or seconds > C.hold then return false, 'invalid_data' end
    if not near(src, task.bush) then return false, 'too_far' end
    if not full(task.bush) then return false, 'bush_bare' end
    if count > 0 then
        local ok, err = exports.rp_inventory:AddItem(src, C.item, count)
        if not ok then return false, err end
    end
    bare[task.bush] = os.time() + C.regrow * 60
    TriggerClientEvent('rp_gangs:client:field', -1, task.bush, C.regrow * 60)
    return count
end)

AddEventHandler('playerDropped', function() tasks[source] = nil end)
