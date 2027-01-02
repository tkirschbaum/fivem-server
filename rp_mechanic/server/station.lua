-- Umkleide: Dienst und Firmenwagen
local REACH = 4.0
local vehicles = {} -- [charakterId] = id des Firmenwagens

Do.on('staff', 'locker', function(src)
    if not Near(src, Config.Locker, REACH) then return false, 'too_far' end
    local job, id = exports.rp_jobs:GetJob(src), vehicles[CharacterId(src)]
    return { duty = job.duty, grade = job.grade, gradeLabel = job.gradeLabel, wage = job.wage, vehicles = Config.Vehicles, hasVehicle = id ~= nil and exports.rp_vehicles:GetVehicle(id) ~= false }
end)

Do.on('staff', 'duty', function(src, on)
    if not Near(src, Config.Locker, REACH) then return false, 'too_far' end
    return exports.rp_jobs:SetDuty(src, on == true)
end)

local function crew()
    local list = {}
    for _, src in ipairs(Mechanics()) do list[#list + 1] = CharacterId(src) end
    return list
end

local function suggestions(list)
    local result = {}
    for _, spot in ipairs(type(list) == 'table' and list or {}) do
        local x, y, z, h = tonumber(spot.x), tonumber(spot.y), tonumber(spot.z), tonumber(spot.h)
        if x and y and z and h and #result < 10 then result[#result + 1] = { x = x + 0.0, y = y + 0.0, z = z + 0.0, h = h + 0.0 } end
    end
    return result
end

Do.on('duty', 'vehicle', function(src, model, spots)
    if not Near(src, Config.Locker, REACH) then return false, 'too_far' end
    local characterId, car = CharacterId(src), nil
    if vehicles[characterId] and exports.rp_vehicles:GetVehicle(vehicles[characterId]) then return false, 'has_vehicle' end
    for _, entry in ipairs(Config.Vehicles) do if entry.model == model then car = entry end end
    if not car then return false, 'invalid_data' end
    if exports.rp_jobs:GetJob(src).grade < car.rank then return false, 'rank_locked' end
    local id, err = exports.rp_vehicles:CreateServiceVehicle(car.model, {
        owner = Config.Job, label = car.label, plate = ('WERK %03d'):format(math.random(0, 999)), access = crew(), trunk = { slots = 20, weight = 200000 }, idleMinutes = Config.VehicleIdleMinutes,
    }, { pos = Config.Garage, spots = Config.Spots }, suggestions(spots))
    if not id then return false, err end
    vehicles[characterId] = id
    local vehicle = exports.rp_vehicles:GetVehicle(id)
    return { label = car.label, plate = vehicle and vehicle.plate or '', x = vehicle and vehicle.position.x or Config.Garage.x, y = vehicle and vehicle.position.y or Config.Garage.y }
end)

local function forget(id) for characterId, own in pairs(vehicles) do if own == id then vehicles[characterId] = nil end end end

Do.on('duty', 'vehicle:return', function(src)
    local entity = VehicleOf(src)
    local vehicle = entity ~= 0 and exports.rp_vehicles:GetVehicleByEntity(entity)
    if not vehicle or vehicle.service ~= Config.Job then return false, 'not_service' end
    if not Near(src, Config.Garage, Config.Garage.radius + 5.0) then return false, 'too_far' end
    local ok, err = exports.rp_vehicles:DeleteVehicle(vehicle.id)
    if not ok then return false, err end
    forget(vehicle.id)
    return true
end)
AddEventHandler('rp_vehicles:server:serviceLost', forget)

AddEventHandler('rp_jobs:server:dutyChanged', function(src, job, on)
    if job ~= Config.Job then return end
    local access = crew()
    for _, id in pairs(vehicles) do exports.rp_vehicles:SetServiceAccess(id, access) end
    if GetPlayerName(src) then Notice(src, on and 'Du bist im Dienst.' or 'Dein Dienst ist beendet.') end
end)
