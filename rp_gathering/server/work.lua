-- Abbauen
local places = {}
for _, place in ipairs(Config.Places) do places[place.id] = place end

local sessions = {} -- [src] = { characterId, place, index, hits, startedAt, least, most }
local resting = {}  -- [charakterId] = { ['ort:nummer'] = Zeitpunkt, ab dem der Felsen wieder da ist }

-- Spielfeld in rem um die Bildschirmmitte, siehe web/app.js
local FIELD_X, FIELD_Y, RADIUS = 15.0, 9.0, 2.6

local function keyOf(place, index) return place.id .. ':' .. index end

local function restOf(characterId, key)
    local at = resting[characterId] and resting[characterId][key]
    return at and math.max(0, at - GetGameTimer()) or 0
end

local function missing(src, place)
    for _, need in ipairs(place.needs) do
        if (exports.rp_inventory:GetItemCount(src, need.name) or 0) < 1 then return need.text end
    end
end

-- Punkte, die nicht zu dicht aufeinander folgen
local function makeHits(work)
    local hits, last = {}, { x = 0.0, y = 0.0 }
    for i = 1, work.hits do
        local x, y
        for _ = 1, 20 do
            x, y = (math.random() * 2 - 1) * FIELD_X, (math.random() * 2 - 1) * FIELD_Y
            if math.sqrt((x - last.x) ^ 2 + (y - last.y) ^ 2) >= 6.0 then break end
        end
        last = { x = x, y = y }
        hits[i] = { x = x, y = y, time = math.random(work.ring[1], work.ring[2]) }
    end
    return hits
end

-- Welche Felsen sind für diesen Charakter gerade weg? { { place, index, rest (ms) }, ... }
Core.RegisterCallback('rp_gathering:resting', function(src)
    local character = Core.GetCharacter(src)
    local list = {}
    if not character then return list end
    for _, place in ipairs(Config.Places) do
        for index in ipairs(place.points) do
            local rest = restOf(character.id, keyOf(place, index))
            if rest > 0 then list[#list + 1] = { place = place.id, index = index, rest = rest } end
        end
    end
    return list
end)

Callback('start', function(src, character, placeId, index)
    local place = places[placeId]
    local point = place and math.type(index) == 'integer' and place.points[index]
    if not point or not IsNear(src, point) then return false, 'too_far' end
    if restOf(character.id, keyOf(place, index)) > 0 then return false, 'resting' end
    local text = missing(src, place)
    if text then return false, 'missing', text end

    local work = Config.Work[place.work]
    for _, entry in ipairs(Config.Loot[place.loot]) do
        local fits, why = exports.rp_inventory:CanCarry(src, entry.name, work.finds[1][2])
        if not fits then return false, why == 'too_heavy' and 'too_heavy' or 'full' end
    end

    local hits, least = makeHits(work), 0
    for i, hit in ipairs(hits) do least = least + hit.time + (i < #hits and work.good + work.pause or 0) end
    sessions[src] = {
        characterId = character.id, place = place, index = index, hits = hits, startedAt = GetGameTimer(),
        least = least - work.good - 100, most = least + 20000,
    }
    return { hits = hits, radius = RADIUS, good = work.good, perfect = work.perfect, pause = work.pause }
end)

RegisterNetEvent('rp_gathering:server:cancel', function() sessions[source] = nil end)
AddEventHandler('playerDropped', function() sessions[source] = nil end)
AddEventHandler('rp_core:server:characterUnloaded', function(src) sessions[src] = nil end)

local function finite(value) return type(value) == 'number' and value == value and math.abs(value) < 1e6 end

-- clicks[i] = { x, y, t } oder false, t = Millisekunden seit der Punkt erschien. Liefert den Anteil von 0 bis 1.
local function judge(work, hits, clicks)
    local points = 0
    for i, hit in ipairs(hits) do
        local click = clicks[i]
        if type(click) == 'table' and finite(click.x) and finite(click.y) and finite(click.t)
            and math.sqrt((click.x - hit.x) ^ 2 + (click.y - hit.y) ^ 2) <= RADIUS + 0.1 then
            local off = math.abs(click.t - hit.time)
            points = points + (off <= work.perfect and 2 or off <= work.good and 1 or 0)
        end
    end
    return points / (2 * #hits)
end

local function draw(loot)
    local total = 0
    for _, entry in ipairs(loot) do total = total + entry.chance end
    local value = math.random() * total
    for _, entry in ipairs(loot) do
        value = value - entry.chance
        if value < 0 then return entry.name end
    end
    return loot[1].name
end

Callback('finish', function(src, character, clicks)
    local session = sessions[src]
    sessions[src] = nil
    if not session or session.characterId ~= character.id or type(clicks) ~= 'table' then return false, 'cancelled' end
    local place, took = session.place, GetGameTimer() - session.startedAt
    if took < session.least or took > session.most then return false, 'cancelled' end
    if not IsNear(src, place.points[session.index]) then return false, 'too_far' end
    local text = missing(src, place)
    if text then return false, 'missing', text end

    local now, mine = GetGameTimer(), resting[character.id] or {}
    for key, at in pairs(mine) do if at <= now then mine[key] = nil end end
    mine[keyOf(place, session.index)] = now + place.rest * 60000
    resting[character.id] = mine

    local work = Config.Work[place.work]
    local share, count = judge(work, session.hits, clicks), 0
    for _, step in ipairs(work.finds) do
        if share >= step[1] then count = step[2] break end
    end
    local found = {}
    for _ = 1, count do
        local name = draw(Config.Loot[place.loot])
        found[name] = (found[name] or 0) + 1
    end
    for name, amount in pairs(found) do Give(src, name, amount) end
    TriggerEvent('rp_gathering:server:found', src, place.id, found)
    return { count = count, flawless = share >= 1, rest = place.rest * 60000 }
end)
