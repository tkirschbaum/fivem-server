-- Umkleide, Waffenkammer, Dienstwagen, Asservatenkammer
Station = {}
local LOCKER_REACH = 4.0
local vehicles = {} -- [charakterId] = id des Dienstwagens
local issued = {}   -- [charakterId .. item] = Zeitpunkt

-- place: 'locker', 'armory' oder 'desk'. Ohne eigenen Ort gehört alles zum Spind.
local function at(src, dept, place)
    if VehicleOf(src) ~= 0 then return false end
    local outside = dept.room and dept.room.outside[place]
    return Near(src, dept[place] or dept.locker, LOCKER_REACH) or outside ~= nil and Near(src, outside, LOCKER_REACH)
end

Station.at = at

local function held(src, entry)
    local items = exports.rp_inventory:GetItems(src, entry.item) or {}
    local count = 0
    for _, item in ipairs(items) do if not entry.loan or item.meta.issue then count = count + item.count end end
    return count
end

Do.on('staff', 'locker', function(src, dept, job, place)
    if place ~= 'armory' and place ~= 'desk' then place = 'locker' end
    if not at(src, dept, place) then return false, 'too_far' end
    local equipment, cars = {}, {}
    for index, entry in ipairs(dept.equipment) do
        local def = exports.rp_inventory:GetItemDef(entry.item)
        equipment[index] = { item = entry.item, label = def and def.label or entry.item, count = entry.count, rank = entry.rank or 1, loan = entry.loan == true, full = held(src, entry) >= entry.count }
    end
    for index, car in ipairs(dept.vehicles) do cars[index] = { model = car.model, label = car.label, rank = car.rank } end
    return {
        job = job.name, label = dept.label, place = dept[place] and dept.armory and place or nil, armoryLabel = dept.armoryLabel, grade = job.grade, gradeLabel = job.gradeLabel, wage = job.wage, duty = job.duty,
        equipment = equipment, vehicles = cars, store = dept.store and dept.store.label or nil, hasVehicle = vehicles[CharacterId(src)] ~= nil,
    }
end)

Do.on('staff', 'duty', function(src, dept, _, on)
    if not at(src, dept, 'locker') then return false, 'too_far' end
    return exports.rp_jobs:SetDuty(src, on == true)
end)

Do.on('duty', 'equip', function(src, dept, job, name)
    if not at(src, dept, 'armory') then return false, 'too_far' end
    local entry
    for _, candidate in ipairs(dept.equipment) do if candidate.item == name then entry = candidate end end
    if not entry then return false, 'invalid_data' end
    if job.grade < (entry.rank or 1) then return false, 'rank_locked' end
    local missing = entry.count - held(src, entry)
    if missing <= 0 then return false, 'have_enough' end
    local key, now = CharacterId(src) .. name, GetGameTimer()
    if issued[key] and now - issued[key] < Config.RestockMinutes * 60000 then return false, 'restock' end
    local ok, err = exports.rp_inventory:AddItem(src, name, missing, entry.loan and { issue = job.name } or nil)
    if not ok then return false, err end
    issued[key] = now
    return true
end)

Do.on('duty', 'store', function(src, dept, job)
    if not dept.store then return false, 'invalid_data' end
    if not at(src, dept, 'armory') then return false, 'too_far' end
    return exports.rp_inventory:OpenStash(src, 'dienst:' .. job.name, { label = dept.store.label, slots = dept.store.slots, maxWeight = dept.store.maxWeight, coords = dept.armory or dept.locker, reach = LOCKER_REACH })
end)

-- Geliehenes geht zurück. Waffen in der Hand legt rp_inventory dabei selbst weg.
function Station.collect(src)
    for _, item in ipairs(exports.rp_inventory:GetItems(src) or {}) do
        if item.meta.issue then exports.rp_inventory:RemoveItemById(src, item.id) end
    end
end

-- Dienstwagen ------------------------------------------------------------------------------

local function crew(jobName)
    local list = {}
    for _, src in ipairs(exports.rp_jobs:GetOnDuty(jobName)) do list[#list + 1] = CharacterId(src) end
    return list
end

local function shareKeys(jobName)
    local access = crew(jobName)
    for _, id in pairs(vehicles) do
        local vehicle = exports.rp_vehicles:GetVehicle(id)
        if vehicle and vehicle.service == jobName then exports.rp_vehicles:SetServiceAccess(id, access) end
    end
end

local function suggestions(list)
    local result = {}
    for _, spot in ipairs(type(list) == 'table' and list or {}) do
        local x, y, z, h = tonumber(spot.x), tonumber(spot.y), tonumber(spot.z), tonumber(spot.h)
        if x and y and z and h and #result < 10 then result[#result + 1] = { x = x + 0.0, y = y + 0.0, z = z + 0.0, h = h + 0.0 } end
    end
    return result
end

Do.on('duty', 'vehicle', function(src, dept, job, model, spots)
    if not at(src, dept, 'desk') then return false, 'too_far' end
    local characterId, car = CharacterId(src), nil
    if vehicles[characterId] then
        if exports.rp_vehicles:GetVehicle(vehicles[characterId]) then return false, 'has_vehicle' end
        vehicles[characterId] = nil
    end
    for _, candidate in ipairs(dept.vehicles) do if candidate.model == model then car = candidate end end
    if not car then return false, 'invalid_data' end
    if job.grade < car.rank then return false, 'rank_locked' end
    local id, err = exports.rp_vehicles:CreateServiceVehicle(car.model, {
        owner = job.name, label = car.label, plate = ('%s %03d'):format(dept.plate, math.random(0, 999)), access = crew(job.name),
        type = car.type, trunk = { slots = 20, weight = 200000 }, idleMinutes = Config.VehicleIdleMinutes,
    }, { pos = dept.garage, spots = dept.spots }, suggestions(spots))
    if not id then return false, err end
    vehicles[characterId] = id
    shareKeys(job.name)
    local vehicle = exports.rp_vehicles:GetVehicle(id)
    return { label = car.label, plate = vehicle and vehicle.plate or '', x = vehicle and vehicle.position and vehicle.position.x or dept.garage.x, y = vehicle and vehicle.position and vehicle.position.y or dept.garage.y }
end)

Do.on('duty', 'vehicle:return', function(src, dept, job)
    local entity = VehicleOf(src)
    local vehicle = entity ~= 0 and exports.rp_vehicles:GetVehicleByEntity(entity)
    if not vehicle or vehicle.service ~= job.name then return false, 'not_service' end
    if not Near(src, dept.garage, dept.garage.radius + 5.0) then return false, 'too_far' end
    local ok, err = exports.rp_vehicles:DeleteVehicle(vehicle.id)
    if not ok then return false, err end
    for characterId, id in pairs(vehicles) do if id == vehicle.id then vehicles[characterId] = nil end end
    return true
end)

AddEventHandler('rp_vehicles:server:serviceLost', function(lost)
    for characterId, id in pairs(vehicles) do if id == lost then vehicles[characterId] = nil end end
end)

AddEventHandler('rp_jobs:server:dutyChanged', function(src, jobName, on)
    if not Config.Departments[jobName] then return end
    if not on then Station.collect(src) end
    shareKeys(jobName)
    if GetPlayerName(src) then Notice(src, on and 'Du bist im Dienst.' or 'Dein Dienst ist beendet.') end
end)

-- Wer ohne Dienstende ging, hat Geliehenes noch dabei.
AddEventHandler('rp_inventory:server:loaded', function(src)
    local job = exports.rp_jobs:GetJob(src)
    if not job or not job.duty then Station.collect(src) end
end)
