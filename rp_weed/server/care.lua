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
local function has(src, name) return (inv():GetItemCount(src, name) or 0) > 0 end

-- Was vor dem Minispiel da sein muss. Danach prüft DO alles noch einmal.
local CHECK = {
    plant = function(src, _, now)
        if now.state ~= 'empty' then return 'changed' end
        return not has(src, 'scissors') and 'no_scissors' or not has(src, 'soil') and 'no_soil' or not has(src, 'weed_seed') and 'no_seed' or nil
    end,
    water = function(src, _, now)
        if now.state ~= 'dry' and now.state ~= 'growing' then return 'changed' end
        if not Plant.thirsty(now) then return 'wet' end
        local can = canOf(src)
        return not can and 'no_can' or can.water < 1 and 'can_empty' or nil
    end,
    harvest = function(src, _, now) return now.state ~= 'ripe' and 'changed' or not has(src, 'scissors') and 'no_scissors' or nil end,
}

function DO.plant(src, pot, _, game)
    if not game.ok then -- die Erde liegt daneben, der Samen bleibt
        if not inv():RemoveItem(src, 'soil', 1) then return false, 'no_soil' end
        return false, 'soil_lost'
    end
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

function DO.water(src, pot, now, game)
    local can = canOf(src)
    local ok, err = inv():SetItemMeta(src, can.id, { water = can.water - 1 })
    if not ok then return false, err end
    if not game.ok then return false, 'water_lost' end
    now.water, now.dry = Plant.full(pot), 0
    if not Pots.save(pot, now) then
        inv():SetItemMeta(src, can.id, { water = can.water })
        return false, 'database_error'
    end
    return true, can.water - 1
end

-- Jede verpatzte Blüte fehlt. Wer abbricht, verliert auch eine, sonst könnte man es beliebig oft versuchen.
function DO.harvest(src, pot, now, game)
    local count = math.min(Plant.yield(now), game.count)
    if not game.ok then
        now.lost = now.lost + Config.LossHours * 3600
        Pots.save(pot, now)
        return false, 'bud_lost'
    end
    if count < 1 then
        if not Pots.save(pot, EMPTY) then return false, 'database_error' end
        return true, 0
    end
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

local function reach(src, id)
    local pot, at, bucket = Pots.list[math.tointeger(tonumber(id))], Standing(src)
    if not pot then return nil, 'changed' end
    if not at or bucket ~= pot.bucket or Distance(at, pot) > Config.Reach + 1.5 then return nil, 'too_far' end
    if pot.busy then return nil, 'busy' end
    return pot
end

-- Vor dem Minispiel: Geht das überhaupt? Liefert, was das Spiel wissen muss.
Callback('begin', function(src, _, id, action)
    local check = type(action) == 'string' and CHECK[action]
    if not check then return false, 'invalid_data' end
    local pot, err = reach(src, id)
    if not pot then return false, err end
    local now = Pots.now(pot)
    err = check(src, pot, now)
    if err then return false, err end
    Tasks[src] = { action = action, pot = pot, at = GetGameTimer() }
    return true, { buds = Plant.yield(now), big = now.grown > now.goal * 0.4 }
end, true)

-- result: { ok, count } aus dem Minispiel, bei Handgriffen ohne Spiel leer
Callback('do', function(src, _, id, action, result)
    local run = type(action) == 'string' and DO[action]
    if not run then return false, 'invalid_data' end
    local game
    if CHECK[action] then
        local task = Tasks[src]
        Tasks[src] = nil
        game = { ok = type(result) == 'table' and result.ok == true, count = type(result) == 'table' and math.tointeger(tonumber(result.count)) or 0 }
        if not task or task.action ~= action or task.pot ~= Pots.list[math.tointeger(tonumber(id))] then return false, 'changed' end
        local seconds = (GetGameTimer() - task.at) / 1000
        if seconds > Config.Game.max or game.ok and seconds < Config.Game[action] then return false, 'invalid_data' end
    end
    local pot, err = reach(src, id)
    if not pot then return false, err end
    if game then
        err = CHECK[action](src, pot, Pots.now(pot))
        if err then return false, err end
    end
    pot.busy = true
    local result = table.pack(pcall(run, src, pot, Pots.now(pot), game))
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

-- Tütchen packen: erst fragen, wie viele gehen, nach dem Minispiel melden, wie viele fertig sind.
local function packable(src) return math.min((inv():GetItemCount(src, 'weed_bud') or 0) // Config.PerBag, inv():GetItemCount(src, 'zip_bag') or 0, Config.PackMax) end
Callback('pack', function(src)
    if not Standing(src) then return false, 'too_far' end
    if (inv():GetItemCount(src, 'weed_bud') or 0) < Config.PerBag then return false, 'no_buds' end
    if not has(src, 'zip_bag') then return false, 'no_bags' end
    Tasks[src] = { action = 'pack', at = GetGameTimer(), max = packable(src) }
    return true, Tasks[src].max
end, true)
Callback('packed', function(src, _, count)
    local task = Tasks[src]
    Tasks[src] = nil
    count = math.tointeger(tonumber(count))
    if not task or task.action ~= 'pack' or not count or count < 1 or count > task.max then return false, 'invalid_data' end
    if (GetGameTimer() - task.at) / 1000 < count * Config.Game.bag then return false, 'invalid_data' end
    if not Standing(src) then return false, 'too_far' end
    count = math.min(count, packable(src))
    if count < 1 then return false, 'no_buds' end
    local needs = { { 'weed_bud', count * Config.PerBag }, { 'zip_bag', count } }
    local ok, err = inv():RemoveItems(src, needs)
    if not ok then return false, err end
    ok, err = inv():AddItem(src, 'weed_bag', count)
    if not ok then
        inv():AddItems(src, needs)
        return false, err
    end
    return true, count
end)

-- Benutzen aus dem Inventar
local USES = { plant_pot = 'place', watering_can = 'fill', weed_bud = 'pack' }
AddEventHandler('rp_inventory:server:use', function(src, item)
    local use = USES[item.name]
    if use then TriggerClientEvent('rp_weed:client:use', src, use, item.id) end
end)
