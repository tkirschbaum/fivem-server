-- Alle Töpfe und wer welche davon sieht
Pots = { list = {} } -- [id] = { id, bucket, x, y, z, h, planted, goal, grown, water, dry, lost, idle, at }
local cells = {}     -- ['bucket:x:y'] = { [id] = pot }
local views = {}     -- [src] = { bucket, x, y }

local function cellOf(at) return math.floor(at.x / Config.Cell), math.floor(at.y / Config.Cell) end
local function key(bucket, x, y) return ('%d:%d:%d'):format(bucket, x, y) end

local function add(pot)
    local name = key(pot.bucket, cellOf(pot))
    Pots.list[pot.id] = pot
    cells[name] = cells[name] or {}
    cells[name][pot.id] = pot
end

function Pots.now(pot) return Plant.look(pot, math.max(0, os.time() - pot.at)) end

-- Was der Client braucht. Er rechnet ab jetzt selbst weiter.
local function public(pot)
    local now = Pots.now(pot)
    return { id = pot.id, x = pot.x, y = pot.y, z = pot.z, h = pot.h, planted = now.planted, goal = now.goal, grown = now.grown, water = now.water, dry = now.dry, lost = now.lost, idle = now.idle }
end

local function tell(pot, event, data)
    local x, y = cellOf(pot)
    for src, view in pairs(views) do
        if view.bucket == pot.bucket and math.abs(view.x - x) <= 1 and math.abs(view.y - y) <= 1 then TriggerClientEvent(event, src, data) end
    end
end

function Pots.load()
    local ok, rows = DB.run('query', 'SELECT id, bucket, x, y, z, h, planted, goal, grown, water, dry, lost, idle, checked_at FROM weed_pots')
    if not ok then return false end
    for _, row in ipairs(rows) do
        row.planted, row.at, row.checked_at = row.planted == 1 or row.planted == true, row.checked_at, nil
        add(row)
    end
    return true
end

function Pots.free(bucket, at)
    local x, y = cellOf(at)
    for dx = -1, 1 do
        for dy = -1, 1 do
            for _, pot in pairs(cells[key(bucket, x + dx, y + dy)] or {}) do if Distance(pot, at) < Config.Spacing then return false end end
        end
    end
    return true
end

function Pots.create(characterId, bucket, at, heading)
    local now = os.time()
    local ok, id = DB.run('insert', 'INSERT INTO weed_pots (character_id, bucket, x, y, z, h, checked_at) VALUES (?, ?, ?, ?, ?, ?, ?)', { characterId, bucket, at.x, at.y, at.z, heading, now })
    if not ok then return false end
    local pot = { id = id, bucket = bucket, x = at.x, y = at.y, z = at.z, h = heading, planted = false, goal = 0, grown = 0, water = 0, dry = 0, lost = 0, idle = 0, at = now }
    add(pot)
    tell(pot, 'rp_weed:client:pot', public(pot))
    return pot
end

-- Neue Werte für einen Topf. Gilt erst, wenn es gespeichert ist.
function Pots.save(pot, values)
    local at = os.time()
    if not DB.run('update', 'UPDATE weed_pots SET planted = ?, goal = ?, grown = ?, water = ?, dry = ?, lost = ?, idle = ?, checked_at = ? WHERE id = ?',
        { values.planted and 1 or 0, values.goal, values.grown, values.water, values.dry, values.lost, values.idle, at, pot.id }) then return false end
    for _, name in ipairs({ 'planted', 'goal', 'grown', 'water', 'dry', 'lost', 'idle' }) do pot[name] = values[name] end
    pot.at = at
    tell(pot, 'rp_weed:client:pot', public(pot))
    return true
end

function Pots.remove(pot)
    if not DB.run('update', 'DELETE FROM weed_pots WHERE id = ?', { pot.id }) then return false end
    Pots.list[pot.id] = nil
    local name = key(pot.bucket, cellOf(pot))
    if cells[name] then
        cells[name][pot.id] = nil
        if not next(cells[name]) then cells[name] = nil end
    end
    tell(pot, 'rp_weed:client:gone', pot.id)
    return true
end

-- Jede Sekunde: Wer in ein neues Feld kommt, bekommt die Töpfe dort und ringsum.
local function watch()
    for _, player in ipairs(GetPlayers()) do
        local src = tonumber(player)
        local ped = Core.GetCharacter(src) and GetPlayerPed(src)
        if ped and ped ~= 0 then
            local bucket, x, y = GetPlayerRoutingBucket(src), cellOf(GetEntityCoords(ped))
            local view = views[src]
            if not view or view.bucket ~= bucket or view.x ~= x or view.y ~= y then
                views[src] = { bucket = bucket, x = x, y = y }
                local list = {}
                for dx = -1, 1 do
                    for dy = -1, 1 do
                        for _, pot in pairs(cells[key(bucket, x + dx, y + dy)] or {}) do list[#list + 1] = public(pot) end
                    end
                end
                if #list > 0 or view and view.some then TriggerClientEvent('rp_weed:client:view', src, list, bucket) end
                views[src].some = #list > 0
            end
        else
            views[src] = nil
        end
    end
end

-- Draußen räumt die Zeit auf, damit vergessene Töpfe nicht ewig stehen.
local function tidy()
    local old = {}
    for _, pot in pairs(Pots.list) do if pot.bucket == 0 and not pot.busy and Pots.now(pot).gone then old[#old + 1] = pot end end
    for _, pot in ipairs(old) do
        pot.busy = true
        Pots.remove(pot)
        pot.busy = nil
    end
end

CreateThread(function()
    while not (DB.start() and Pots.load()) do Wait(5000) end
    DB.ready = true
    local count = 0
    while true do
        watch()
        if count % 600 == 0 then tidy() end
        count = count + 1
        Wait(1000)
    end
end)

AddEventHandler('playerDropped', function() views[source] = nil end)
-- Der Client meldet sich nach einem Neustart des Skripts oder dem Laden des Charakters.
RegisterNetEvent('rp_weed:server:hello', function()
    local src = source
    views[src] = { bucket = -1, x = 0, y = 0, some = true }
    if GetResourceState('rp_jobs') == 'started' then TriggerClientEvent('rp_weed:client:police', src, exports.rp_jobs:IsOnDuty(src, Config.Police)) end
end)

-- Ein Labor wurde abgerissen: Die Töpfe darin sind mit weg.
AddEventHandler('rp_gangs:server:labRemoved', function(bucket)
    CreateThread(function()
        local inside = {}
        for _, pot in pairs(Pots.list) do if pot.bucket == bucket then inside[#inside + 1] = pot end end
        for _, pot in ipairs(inside) do Pots.remove(pot) end
    end)
end)

-- Wie es in einer Dimension steht, für das Kontrollzentrum der Fraktionen
exports('CountPlants', function(bucket)
    local count = { pots = 0, growing = 0, thirsty = 0, ripe = 0, dead = 0 }
    for _, pot in pairs(Pots.list) do
        if pot.bucket == bucket then
            local now = Pots.now(pot)
            count.pots = count.pots + 1
            if now.state == 'ripe' or now.state == 'dead' then count[now.state] = count[now.state] + 1
            elseif now.state ~= 'empty' then
                count.growing = count.growing + 1
                if Plant.thirsty(now) then count.thirsty = count.thirsty + 1 end
            end
        end
    end
    return count
end)
