-- Was man mit Töpfen und Pflanzen tun kann. Ort, Zutaten und Zustand prüft immer der Server.
local function within(bucket, range) return bucket >= range[1] and bucket <= range[2] end
local function inv() return exports.rp_inventory end
local EMPTY = { planted = false, goal = 0, grown = 0, water = 0, dry = 0, lost = 0, idle = 0 }

local function number(value) return type(value) == 'number' and value == value and math.abs(value) < 20000 and value + 0.0 or nil end

Callback('place', function(src, characterId, x, y, z, heading)
    x, y, z, heading = number(x), number(y), number(z), number(heading)
    if not x or not y or not z or not heading then return false, 'invalid_data' end
    local at, bucket = Standing(src)
    local spot = { x = x, y = y, z = z }
    if not at or Distance(at, spot) > Config.PlaceReach + 1.0 then return false, 'too_far' end
    if bucket ~= 0 and not within(bucket, Config.Labs) and not within(bucket, Config.Homes) then return false, 'not_here' end
    if not Pots.free(bucket, spot) then return false, 'too_close' end
    local ok, err = inv():RemoveItem(src, 'plant_pot', 1)
    if not ok then return false, err == 'not_enough' and 'no_pot' or err end
    if not Pots.create(characterId, bucket, spot, heading) then
        inv():AddItem(src, 'plant_pot', 1)
        return false, 'database_error'
    end
    return true, inv():GetItemCount(src, 'plant_pot') or 0
end)

-- Die Kanne mit dem meisten Wasser
local function canOf(src)
    local best
    for _, item in ipairs(inv():GetItems(src, 'watering_can') or {}) do
        local water = item.meta and tonumber(item.meta.water) or 0
        if not best or water > best.water then best = { id = item.id, water = water } end
    end
    return best
end

local DO = {}

function DO.plant(src, pot, now)
    if now.state ~= 'empty' then return false, 'changed' end
    if (inv():GetItemCount(src, 'soil') or 0) < 1 then return false, 'no_soil' end
    if (inv():GetItemCount(src, 'weed_seed') or 0) < 1 then return false, 'no_seed' end
    local needs = { { 'soil', 1 }, { 'weed_seed', 1 } }
    local ok, err = inv():RemoveItems(src, needs)
    if not ok then return false, err end
    local minutes = within(pot.bucket, Config.Labs) and Config.Grow.lab or Config.Grow.normal
    if not Pots.save(pot, { planted = true, goal = minutes * 60, grown = 0, water = 0, dry = 0, lost = 0, idle = 0 }) then
        inv():AddItems(src, needs)
        return false, 'database_error'
    end
    return true
end

function DO.water(src, pot, now)
    if now.state ~= 'dry' and now.state ~= 'growing' then return false, 'changed' end
    if not Plant.thirsty(now) then return false, 'wet' end
    local can = canOf(src)
    if not can then return false, 'no_can' end
    if can.water < 1 then return false, 'can_empty' end
    local ok, err = inv():SetItemMeta(src, can.id, { water = can.water - 1 })
    if not ok then return false, err end
    now.water, now.dry = Plant.full(pot), 0
    if not Pots.save(pot, now) then
        inv():SetItemMeta(src, can.id, { water = can.water })
        return false, 'database_error'
    end
    return true, can.water - 1
end

function DO.harvest(src, pot, now)
    if now.state ~= 'ripe' then return false, 'changed' end
    local count = Plant.yield(now)
    local ok, err = inv():CanCarry(src, 'weed_bud', count)
    if not ok then return false, err end
    if not Pots.save(pot, EMPTY) then return false, 'database_error' end
    ok, err = inv():AddItem(src, 'weed_bud', count)
    if not ok then
        Pots.save(pot, now)
        return false, err
    end
    return true, count
end

-- Topf mitnehmen, nur leer
function DO.take(src, pot, now)
    if now.state ~= 'empty' then return false, 'changed' end
    local ok, err = inv():CanCarry(src, 'plant_pot', 1)
    if not ok then return false, err end
    if not Pots.remove(pot) then return false, 'database_error' end
    ok, err = inv():AddItem(src, 'plant_pot', 1)
    if not ok then
        Pots.create(nil, pot.bucket, pot, pot.h)
        return false, err
    end
    return true
end

-- Pflanze wegwerfen, der Topf bleibt
function DO.clear(_, pot, now)
    if now.state == 'empty' then return false, 'changed' end
    if not Pots.save(pot, EMPTY) then return false, 'database_error' end
    return true
end

-- Polizei: Topf samt Pflanze weg
function DO.seize(src, pot)
    if GetResourceState('rp_jobs') ~= 'started' or not exports.rp_jobs:IsOnDuty(src, Config.Police) then return false, 'no_right' end
    if not Pots.remove(pot) then return false, 'database_error' end
    return true
end

Callback('do', function(src, _, id, action)
    local pot, run = Pots.list[math.tointeger(tonumber(id))], type(action) == 'string' and DO[action]
    if not run then return false, 'invalid_data' end
    if not pot then return false, 'changed' end
    local at, bucket = Standing(src)
    if not at or bucket ~= pot.bucket or Distance(at, pot) > Config.Reach + 1.5 then return false, 'too_far' end
    if pot.busy then return false, 'busy' end
    pot.busy = true
    local result = table.pack(pcall(run, src, pot, Pots.now(pot)))
    pot.busy = nil
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end)

-- Kanne füllen: in Gebäuden am Hahn und draußen am Wasser voll, sonst aus einer Flasche.
-- Ob jemand im Wasser steht, weiß nur der Client. Es geht dabei um ein paar Flaschen Wasser.
Callback('fill', function(src, _, id, atWater)
    local at, bucket = Standing(src)
    if not at then return false, 'too_far' end
    local can
    for _, item in ipairs(inv():GetItems(src, 'watering_can') or {}) do if item.id == id then can = item end end
    if not can then return false, 'no_can' end
    local water = can.meta and tonumber(can.meta.water) or 0
    if water >= Config.Can.full then return false, 'can_full' end
    local bottle = bucket == 0 and atWater ~= true
    if bottle then
        local ok = inv():RemoveItem(src, 'water', 1)
        if not ok then return false, 'no_water' end
    end
    local level = bottle and math.min(Config.Can.full, water + Config.Can.bottle) or Config.Can.full
    local ok, err = inv():SetItemMeta(src, id, { water = level })
    if not ok then
        if bottle then inv():AddItem(src, 'water', 1) end
        return false, err
    end
    return true, level
end)

-- Ein Tütchen packen. Der Client fragt für jedes einzeln.
Callback('pack', function(src)
    if not Standing(src) then return false, 'too_far' end
    if (inv():GetItemCount(src, 'weed_bud') or 0) < Config.PerBag then return false, 'no_buds' end
    if (inv():GetItemCount(src, 'zip_bag') or 0) < 1 then return false, 'no_bags' end
    local needs = { { 'weed_bud', Config.PerBag }, { 'zip_bag', 1 } }
    local ok, err = inv():RemoveItems(src, needs)
    if not ok then return false, err end
    ok, err = inv():AddItem(src, 'weed_bag', 1)
    if not ok then
        inv():AddItems(src, needs)
        return false, err
    end
    return true, math.min((inv():GetItemCount(src, 'weed_bud') or 0) // Config.PerBag, inv():GetItemCount(src, 'zip_bag') or 0)
end)

-- Benutzen aus dem Inventar
local USES = { plant_pot = 'place', watering_can = 'fill', weed_bud = 'pack' }
AddEventHandler('rp_inventory:server:use', function(src, item)
    local use = USES[item.name]
    if use then TriggerClientEvent('rp_weed:client:use', src, use, item.id) end
end)
