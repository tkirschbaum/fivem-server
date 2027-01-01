-- Trucker: Fracht aussuchen, Auflieger abholen, ans Ziel bringen und an der Rampe abstellen.
-- Der Client meldet nur, was er tut. Ort, Strecke, Zeit, Tempo, Schäden und Lohn kommen vom Server.
--
-- shift.haul  = { id, offer, type, phase = 'pickup' | 'couple' | 'haul', seconds, from, to (Plätze), trailer, due, wear..., condition }
-- shift.board = { at, offers = { { id, type, good, from, to, road } } }      type: Eintrag aus SETTINGS.freights
local SETTINGS = Config.Jobs.truck
local TYPES = {}
for _, type_ in ipairs(SETTINGS.freights) do TYPES[type_.id] = type_ end

local nextId = 0
local taken = {} -- [Platz] = shift.id, damit zwei Fahrer nicht an dieselbe Rampe müssen

local function round(value) return math.floor(value + 0.5) end

-- Plätze -------------------------------------------------------------------------------------

local function spotKey(place, index) return place .. ' ' .. index end

local function reserve(shift, place)
    local free, spots = {}, Haulage.Places[place].spots
    for index in ipairs(spots) do
        local owner = taken[spotKey(place, index)]
        if not owner or owner == shift.id then free[#free + 1] = index end
    end
    local index = #free > 0 and free[math.random(#free)] or math.random(#spots)
    local key = spotKey(place, index)
    if not taken[key] then taken[key] = shift.id end
    local spot = spots[index]
    return { place = place, key = key, x = spot.x, y = spot.y, z = spot.z, h = spot.h }
end

-- Der Client hat geprüft, was im Weg steht. Hier zählt nur, dass sein Vorschlag wirklich an diesem Ort liegt.
local function nearSpot(spot, data)
    if type(data) ~= 'table' then return nil end
    local x, y, z, h = tonumber(data.x), tonumber(data.y), tonumber(data.z), tonumber(data.h)
    if not x or not y or not z or not h or h ~= h or math.abs(h) > 720 then return nil end
    if not (Shift.distance({ x = x, y = y, z = z }, spot, true) <= SETTINGS.placeShift and math.abs(z - spot.z) < 6) then return nil end
    return { x = x, y = y, z = z, h = h % 360 }
end

local function release(shift, spot)
    if spot and taken[spot.key] == shift.id then taken[spot.key] = nil end
end

-- An diesen Plätzen parkt das Spiel selbst gern Fahrzeuge. Leere Verkehrsfahrzeuge machen Platz, alles andere bleibt.
-- Auch vor dem Platz, dort muss die Zugmaschine rangieren.
local function clear(spot)
    local h = math.rad(spot.h)
    local front = { x = spot.x - math.sin(h) * 11, y = spot.y + math.cos(h) * 11, z = spot.z }
    for _, entity in ipairs(GetAllVehicles()) do
        if DoesEntityExist(entity) and GetEntityPopulationType(entity) ~= 7 and not Entity(entity).state.rpVehicle
            and (Shift.distance(GetEntityCoords(entity), spot, true) < 6.0 or Shift.distance(GetEntityCoords(entity), front, true) < 6.0) then
            local used = false
            for seat = -1, 2 do used = used or GetPedInVehicleSeat(entity, seat) ~= 0 end
            if not used then DeleteEntity(entity) end
        end
    end
end

-- Auflieger ------------------------------------------------------------------------------------

local function trailerOf(id)
    local vehicle = id and exports.rp_vehicles:GetVehicle(id)
    return vehicle and vehicle.entity and DoesEntityExist(vehicle.entity) and vehicle or nil
end

local function removeParked(shift)
    local parked = shift.parked
    if not parked then return end
    shift.parked = nil
    release(shift, parked.spot)
    exports.rp_vehicles:DeleteVehicle(parked.id)
end

-- Fracht ist zu Ende, egal wie. Der Auflieger verschwindet, außer er wurde gerade abgestellt (keep).
local function endHaul(shift, keep)
    local haul = shift.haul
    if not haul then return end
    shift.haul = nil
    release(shift, haul.from)
    if keep then
        shift.parked = { id = haul.trailer, at = GetGameTimer(), spot = haul.to }
    else
        release(shift, haul.to)
        if haul.trailer then exports.rp_vehicles:DeleteVehicle(haul.trailer) end
    end
end

local function lost(shift, text)
    endHaul(shift)
    Shift.tell(shift, text .. ' Für diese Fracht gibt es keinen Lohn.', true)
    Shift.sync(shift)
end

-- Frachtbörse -----------------------------------------------------------------------------------

local function approach(from, place) return Shift.distance(from, Haulage.Places[place].spots[1], true) * SETTINGS.detour end

local function secondsOf(offer, from) return (approach(from, offer.from) + offer.road) / SETTINGS.speed + SETTINGS.handling end

-- Eine Ware ohne from und to passt auf jede Strecke der Fracht, sonst nur auf die genannten Orte.
local function goodsFor(type_, from, to)
    local function allows(places, id)
        if not places then return true end
        for _, place in ipairs(places) do if place == id then return true end end
        return false
    end
    local list = {}
    for _, good in ipairs(type_.goods) do
        if type(good) == 'string' then list[#list + 1] = good
        elseif allows(good.from, from) and allows(good.to, to) then list[#list + 1] = good[1] end
    end
    return list
end

local function build(type_, at)
    local routes = {}
    for _, from in ipairs(type_.from) do
        for _, to in ipairs(type_.to) do
            local road, goods = from ~= to and Haulage.road(from, to), goodsFor(type_, from, to)
            if #goods > 0 and road and road >= SETTINGS.road[1] and road <= SETTINGS.road[2] then
                -- Abholorte in der Nähe kommen öfter, damit man selten leer über die ganze Karte fährt.
                routes[#routes + 1] = { from = from, to = to, road = road, goods = goods, key = approach(at, from) * (0.3 + math.random()) }
            end
        end
    end
    table.sort(routes, function(a, b) return a.key < b.key end)
    return routes
end

local function refresh(shift, grade, at)
    local offers, pools, seen = {}, {}, {}
    for _, type_ in ipairs(SETTINGS.freights) do
        if type_.rank <= grade then table.insert(pools, math.random(#pools + 1), { type = type_, routes = build(type_, at) }) end
    end
    local added = true
    while #offers < SETTINGS.offers and added do
        added = false
        for _, pool in ipairs(pools) do
            local route
            repeat route = table.remove(pool.routes, 1) until not route or not seen[route.to]
            if route and #offers < SETTINGS.offers then
                nextId, added = nextId + 1, true
                seen[route.to] = true
                offers[#offers + 1] = { id = nextId, type = pool.type.id, good = route.goods[math.random(#route.goods)], from = route.from, to = route.to, road = route.road }
            end
        end
    end
    shift.board = { at = GetGameTimer(), grade = grade, offers = offers }
end

local function position(shift)
    local coords = Shift.vehicleCoords(shift)
    return coords and { x = coords.x, y = coords.y, z = coords.z } or SETTINGS.depot.pos
end

local function supplies(type_, place)
    local target = Haulage.Places[place]
    if type_.supply == 'stations' then return target.stations or {}, 'stations' end
    local list = {}
    if type_.supply and GetResourceState('rp_shops') == 'started' then
        for _, shop in ipairs(exports.rp_shops:GetShops()) do
            for _, id in ipairs(target.shops or {}) do if shop.id == id and type_.supply[shop.type] then list[#list + 1] = id end end
        end
    end
    return list, 'shops'
end

local function offerView(shift, offer, grade, at)
    local type_ = TYPES[offer.type]
    local seconds = secondsOf(offer, at)
    return {
        id = offer.id, type = type_.label, good = offer.good, from = Haulage.Places[offer.from].label, to = Haulage.Places[offer.to].label,
        km = round(offer.road / 100) / 10, approach = round(approach(at, offer.from) / 100) / 10, minutes = math.max(1, round(seconds / 60)),
        pay = round(Config.Ranks[grade].wage * seconds / 3600 * type_.factor), bonus = round(SETTINGS.parkBonus * 100),
        fragile = type_.wear > 1, limit = type_.limit, heavy = type_.power ~= nil, express = type_.express ~= nil,
        late = type_.express and round((1 - SETTINGS.latePay) * 100) or nil, due = type_.express and math.max(1, round(offer.road / SETTINGS.speed * type_.express / 60 + 1)) or nil,
        supply = #supplies(type_, offer.to) > 0 and type_.supply and (type_.supply == 'stations' and 'stations' or 'shops') or nil,
    }
end

-- Zusatz fürs Schichtfenster
local function menu(shift, member)
    local grade = Jobs.gradeOf(member, 'truck')
    if shift.haul then return nil end
    local at = position(shift)
    if not shift.board or shift.board.grade ~= grade or GetGameTimer() - shift.board.at > SETTINGS.boardMinutes * 60000 then refresh(shift, grade, at) end
    local board = { offers = {}, locked = {} }
    for index, offer in ipairs(shift.board.offers) do board.offers[index] = offerView(shift, offer, grade, at) end
    table.sort(board.offers, function(a, b) return a.pay > b.pay end)
    for _, type_ in ipairs(SETTINGS.freights) do if type_.rank > grade then board.locked[#board.locked + 1] = { label = type_.label, rank = type_.rank } end end
    return { board = board }
end

-- Schicht -----------------------------------------------------------------------------------------

Shift.work.truck = {
    start = function() end,
    menu = menu,
    stop = function(shift)
        endHaul(shift)
        removeParked(shift)
    end,
    -- Rückweg zum Depot nach der letzten Lieferung
    closing = function(shift)
        local last = shift.lastDrop
        shift.lastDrop = nil
        if not last then return end
        for _, worker in pairs(shift.members) do
            Shift.creditWorker(shift, worker, Shift.distance(last, SETTINGS.depot.pos, true) * SETTINGS.detour / SETTINGS.speed, 1)
        end
    end,
    view = function(shift)
        local haul = shift.haul
        if not haul then return { phase = 'free' } end
        local type_ = haul.type
        local trailer = trailerOf(haul.trailer)
        return {
            phase = haul.phase, haul = haul.id, good = haul.offer.good, type = type_.label, from = Haulage.Places[haul.offer.from].label, to = Haulage.Places[haul.offer.to].label,
            target = haul.phase == 'haul' and haul.to or haul.from, trailer = trailer and NetworkGetNetworkIdFromEntity(trailer.entity) or nil,
            condition = round(haul.condition), limit = type_.limit, power = type_.power, left = haul.due and math.floor((haul.due - GetGameTimer()) / 1000) or nil,
            size = type_.size,
        }
    end,
}

local function current(member)
    local shift = Shift.of(member.id)
    if not shift or shift.job ~= 'truck' or shift.starting then return nil end
    return shift, shift.haul
end

local function driving(member)
    local shift, haul = current(member)
    if not shift then return nil, 'no_shift' end
    if not Shift.position(member.src) or not Shift.drives(shift, member.src) then return nil, 'not_driving' end
    return shift, haul
end

Work.on('truck:accept', function(member, id)
    local shift, haul = current(member)
    if not shift then return false, 'no_shift' end
    if haul then return false, 'has_freight' end
    if not Shift.entity(shift) then return false, 'vehicle_missing' end
    local offer
    for _, entry in ipairs(shift.board and shift.board.offers or {}) do if entry.id == id then offer = entry end end
    if not offer then return false, 'offer_gone' end
    local type_ = TYPES[offer.type]
    if type_.rank > Jobs.gradeOf(member, 'truck') then return false, 'rank_locked' end
    removeParked(shift)
    shift.board, shift.lastDrop = nil, nil
    shift.haul = {
        id = offer.id, offer = offer, type = type_, phase = 'pickup', condition = 100, jolts = 0, speeding = 0, seconds = secondsOf(offer, position(shift)),
        from = reserve(shift, offer.from), to = reserve(shift, offer.to),
    }
    Shift.sync(shift)
    return true
end)

Work.on('truck:drop', function(member)
    local shift, haul = current(member)
    if not haul then return false, 'no_freight' end
    if haul.spawning then return false, 'busy' end
    endHaul(shift)
    Shift.sync(shift)
    return true
end)

-- Die Zugmaschine ist fast am Abholort: Erst jetzt entsteht der Auflieger.
Work.on('truck:trailer', function(member, suggestions, checked)
    local shift, haul = driving(member)
    if not shift then return false, haul end
    if not haul or haul.phase ~= 'pickup' or haul.spawning then return false, 'busy' end
    if Shift.distance(Shift.vehicleCoords(shift), haul.from, true) > SETTINGS.spawnReach + 20 then return false, 'too_far' end
    haul.spawning = true
    clear(haul.from)
    local type_ = haul.type
    local function lifted(spot) return { x = spot.x, y = spot.y, z = spot.z + type_.lift, h = spot.h } end
    local spots, streets = {}, {}
    for index, data in ipairs(type(checked) == 'table' and checked or {}) do
        local spot = index <= 5 and nearSpot(haul.from, data)
        if spot then
            clear(spot)
            spots[#spots + 1] = lifted(spot)
        end
    end
    if #spots == 0 then spots[1] = lifted(haul.from) end
    for index, spot in ipairs(Haulage.Places[haul.offer.from].spots) do
        if not taken[spotKey(haul.offer.from, index)] then spots[#spots + 1] = lifted(spot) end
    end
    for index, spot in ipairs(type(suggestions) == 'table' and suggestions or {}) do
        if index > 10 then break end
        if type(spot) == 'table' and tonumber(spot.z) then streets[#streets + 1] = { x = spot.x, y = spot.y, z = tonumber(spot.z) + type_.lift, h = spot.h } end
    end
    local called, id, err = pcall(function()
        return exports.rp_vehicles:CreateServiceVehicle(type_.model, {
            owner = 'truck', label = 'Auflieger', plate = ('FRACHT%02d'):format(haul.id % 100), type = 'trailer', idleMinutes = Config.IdleMinutes, access = {},
        }, { pos = haul.from, spots = spots }, streets)
    end)
    haul.spawning = nil
    if not called then error(id, 0) end
    if not id then return false, err == 'blocked' and 'yard_blocked' or err end
    if shift.haul ~= haul or shift.ended then -- inzwischen abgebrochen
        exports.rp_vehicles:DeleteVehicle(id)
        return false, 'no_freight'
    end
    haul.trailer, haul.phase = id, 'couple'
    local trailer = trailerOf(id)
    if trailer then
        local at, old = trailer.position, haul.from
        haul.from = { place = old.place, key = old.key, x = at.x, y = at.y, z = at.z - type_.lift, h = at.h }
    end
    Shift.sync(shift)
    return true
end)

-- Man kommt nicht an den Auflieger heran: Er verschwindet und entsteht gleich an einem anderen Platz neu.
Work.on('truck:relocate', function(member)
    local shift, haul = current(member)
    if not haul then return false, 'no_freight' end
    if haul.phase ~= 'couple' or haul.spawning then return false, 'busy' end
    local now = GetGameTimer()
    if haul.movedAt and now - haul.movedAt < 5000 then return false, 'busy' end
    haul.movedAt = now
    exports.rp_vehicles:DeleteVehicle(haul.trailer)
    local key = haul.from.key
    local index = tonumber(key:match('%d+$'))
    local spot = Haulage.Places[haul.offer.from].spots[index]
    haul.trailer, haul.phase = nil, 'pickup'
    haul.from = { place = haul.offer.from, key = key, x = spot.x, y = spot.y, z = spot.z, h = spot.h }
    Shift.sync(shift)
    return true
end)

-- Kurz vor dem Ziel: Ist die Rampe auf der Karte verstellt, rückt sie ein Stück weiter oder dreht sich um. Nur einmal je Fracht.
Work.on('truck:target', function(member, data)
    local shift, haul = driving(member)
    if not shift then return false, haul end
    if not haul or haul.phase ~= 'haul' or haul.moved then return false, 'busy' end
    local spot = nearSpot(haul.to, data)
    if not spot then return false, 'invalid_data' end
    haul.moved = true
    haul.to.x, haul.to.y, haul.to.z, haul.to.h = spot.x, spot.y, spot.z, spot.h
    haul.near = nil
    Shift.sync(shift)
    return true
end)

local function body(vehicle) return vehicle and vehicle.condition and vehicle.condition.body or 1000 end

local function together(shift, trailer)
    local truck = Shift.vehicleCoords(shift)
    return truck ~= nil and trailer ~= nil and Shift.distance(truck, GetEntityCoords(trailer.entity)) <= SETTINGS.hookReach
end

Work.on('truck:coupled', function(member)
    local shift, haul = driving(member)
    if not shift then return false, haul end
    if not haul or haul.phase ~= 'couple' then return false, 'busy' end
    local trailer = trailerOf(haul.trailer)
    if not together(shift, trailer) then return false, 'not_coupled' end
    haul.phase = 'haul'
    haul.bodyStart = body(trailer) + body(exports.rp_vehicles:GetVehicle(shift.vehicle))
    if haul.type.express then haul.due = GetGameTimer() + round((haul.offer.road / SETTINGS.speed * haul.type.express + 60) * 1000) end
    release(shift, haul.from)
    Shift.sync(shift)
    return true
end)

-- Harte Stöße spürt nur der Client. Er kann die Ladung damit nur verschlechtern, Blechschäden liest der Server selbst.
RegisterNetEvent('rp_jobs:server:truckJolt', function(strength)
    local member = Jobs.of(source)
    if not member then return end
    local _, haul = current(member)
    strength = tonumber(strength)
    if not haul or haul.phase ~= 'haul' or not strength or strength ~= strength or strength <= 0 then return end
    local now = GetGameTimer()
    if haul.joltAt and now - haul.joltAt < 400 then return end
    haul.joltAt = now
    haul.jolts = haul.jolts + math.min(strength, 25) * haul.type.wear
end)

local function watch(shift)
    local haul, now = shift.haul, GetGameTimer()
    if shift.parked then
        local coords = Shift.vehicleCoords(shift)
        if not coords or now - shift.parked.at > 120000 or Shift.distance(coords, shift.parked.spot, true) > 60 then removeParked(shift) end
    end
    if not haul or haul.phase == 'pickup' then return end
    local trailer = trailerOf(haul.trailer)
    if not trailer then return end
    if (trailer.condition.engine or 1000) <= -3900 then return lost(shift, 'Der Auflieger ist zerstört.') end
    if haul.phase ~= 'haul' then return end
    local coords = GetEntityCoords(trailer.entity)
    local roll = GetEntityRotation(trailer.entity).y
    haul.tipped = math.abs(roll) > 70 and math.abs(roll) < 290 and (haul.tipped or 0) + 1 or 0
    if haul.tipped >= 3 then return lost(shift, 'Der Auflieger ist umgekippt und die Ladung verloren.') end
    if haul.type.limit and haul.lastCoords and now > haul.lastAt then
        local kmh = Shift.distance(coords, haul.lastCoords) / (now - haul.lastAt) * 3600
        if kmh > haul.type.limit * 1.1 and kmh < 400 then haul.speeding = haul.speeding + SETTINGS.speedWear end
    end
    haul.lastCoords, haul.lastAt = coords, now
    if not haul.near and Shift.distance(coords, haul.to, true) < SETTINGS.spawnReach then
        haul.near = true
        clear(haul.to)
    end
    local dents = math.max(0, haul.bodyStart - body(trailer) - body(exports.rp_vehicles:GetVehicle(shift.vehicle))) / 10 * haul.type.wear
    local before = round(haul.condition)
    haul.condition = math.max(0, 100 - math.max(dents, haul.jolts) - haul.speeding)
    if haul.condition <= SETTINGS.ruined then return lost(shift, 'Die Ladung ist hinüber.') end
    if round(haul.condition) ~= before then Shift.sync(shift) end
end

CreateThread(function()
    while true do
        Wait(2000)
        for _, shift in pairs(Shift.all) do
            if shift.job == 'truck' then
                local ok, err = pcall(watch, shift)
                if not ok then print('^1[rp_jobs] Trucker: ' .. tostring(err) .. '^7') end
            end
        end
    end
end)

-- Nach der Lieferung sind Läden oder Tankstellen dort eine Weile billiger. Ohne Trucker gelten einfach die normalen Preise.
local function supply(haul)
    local list, kind = supplies(haul.type, haul.offer.to)
    for _, id in ipairs(list) do
        if kind == 'stations' then exports.rp_vehicles:SetStationDiscount(id, SETTINGS.supply.percent, SETTINGS.supply.minutes)
        else exports.rp_shops:SetDiscount(id, SETTINGS.supply.percent, SETTINGS.supply.minutes) end
    end
    return #list > 0 and kind or nil
end

Work.on('truck:deliver', function(member)
    local shift, haul = driving(member)
    if not shift then return false, haul end
    if not haul or haul.phase ~= 'haul' then return false, 'no_freight' end
    local trailer = trailerOf(haul.trailer)
    if not together(shift, trailer) then return false, 'not_coupled' end
    if GetEntitySpeed(trailer.entity) > 1.0 then return false, 'still_moving' end
    watch(shift) -- letzte Schäden mitnehmen
    if shift.haul ~= haul then return false, 'no_freight' end
    local coords, park = GetEntityCoords(trailer.entity), SETTINGS.park
    local gap = Shift.distance(coords, haul.to, true)
    if gap > park.yard or math.abs(coords.z - haul.to.z) > 12 then return false, 'too_far' end
    local turned = math.abs((GetEntityHeading(trailer.entity) - haul.to.h + 180) % 360 - 180)
    local atRamp = gap <= park.reach and turned <= park.angle
    local late = haul.due ~= nil and GetGameTimer() > haul.due
    local share = (haul.condition >= SETTINGS.intact and 1 or haul.condition / 100) * (late and SETTINGS.latePay or 1) * (atRamp and 1 or 1 - SETTINGS.parkBonus)
    local amount = 0
    -- Die Arbeitszeit zählt voll für den Rang, nur der Lohn hängt von der Ladung ab.
    for _, worker in pairs(shift.members) do amount = Shift.creditWorker(shift, worker, haul.seconds, haul.type.factor * share) end
    local ok, supplied = pcall(supply, haul)
    if not ok then print('^1[rp_jobs] Belieferung: ' .. tostring(supplied) .. '^7') supplied = nil end
    shift.lastDrop = { x = haul.to.x, y = haul.to.y, z = haul.to.z }
    endHaul(shift, true)
    Shift.payout(shift)
    Shift.sync(shift)
    return true, { amount = amount, ramp = atRamp, condition = round(haul.condition), intact = haul.condition >= SETTINGS.intact, late = late, supplied = supplied }
end)

AddEventHandler('rp_vehicles:server:serviceLost', function(id)
    for _, shift in pairs(Shift.all) do
        if shift.parked and shift.parked.id == id then
            release(shift, shift.parked.spot)
            shift.parked = nil
        elseif shift.haul and shift.haul.trailer == id then
            shift.haul.trailer = nil
            return lost(shift, 'Der Auflieger ist weg.')
        end
    end
end)
