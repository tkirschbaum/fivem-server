-- Tankstellen. Verbraucht wird in vehicles.lua.
local filling = {}
local discounts = {} -- [Nummer der Tankstelle] = { percent, until_ }
local quotes = {}    -- [src] = { percent, at }: Der angezeigte Preis gilt, auch wenn der Rabatt beim Bezahlen gerade abläuft.

local function discountAt(coords)
    local best = 0
    for index, entry in pairs(discounts) do
        if GetGameTimer() >= entry.until_ then discounts[index] = nil
        elseif Vehicles.distance(coords, Config.Stations[index]) <= Config.StationReach then best = math.max(best, entry.percent) end
    end
    return best
end

local function atStation(coords)
    for _, station in ipairs(Config.Stations) do if Vehicles.distance(coords, station) <= Config.StationReach then return true end end
    return false
end

local function target(src, netId)
    local rec = Vehicles.fromNet(netId)
    if not rec or rec.busy then return nil, 'not_found' end
    local coords = GetEntityCoords(rec.entity)
    if not Vehicles.near(src, coords, 8.0) or not atStation(coords) then return nil, 'too_far' end
    if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return nil, 'leave_vehicle' end
    if Vehicles.driverOf(rec) then return nil, 'occupied' end
    return rec
end

local function missing(rec) return math.floor(Vehicles.def(rec).tank * (100 - rec.fuel) / 100 + 0.5) end

Core.RegisterCallback('rp_vehicles:pump', function(src, netId)
    local rec, err = target(src, netId)
    if not rec then return false, err end
    local def, liters = Vehicles.def(rec), missing(rec)
    if liters < 1 then return false, 'tank_full' end
    local percent = discountAt(GetEntityCoords(rec.entity))
    quotes[src] = { percent = percent, at = GetGameTimer() }
    return { label = def.label, plate = rec.plate, tank = def.tank, missing = liters, price = Config.FuelPrice, discount = percent }
end)

Core.RegisterCallback('rp_vehicles:fill', function(src, netId, liters, account)
    local rec, err = target(src, netId)
    if not rec then return false, err end
    liters = math.tointeger(tonumber(liters))
    if not liters or liters < 1 then return false, 'invalid_amount' end
    if filling[rec.id] then return false, 'busy' end
    liters = math.min(liters, missing(rec))
    if liters < 1 then return false, 'tank_full' end
    local quote = quotes[src]
    local percent = math.max(discountAt(GetEntityCoords(rec.entity)), quote and GetGameTimer() - quote.at < 300000 and quote.percent or 0)
    local cost = math.ceil(liters * Config.FuelPrice * (100 - percent) / 100)
    filling[rec.id] = true
    local called, ok, reason = pcall(Pay, src, account, cost, 'Tanken ' .. rec.plate, function()
        if rec.state ~= 'world' then return false, 'not_found' end
        Vehicles.setFuel(rec, liters >= missing(rec) and 100 or rec.fuel + liters / Vehicles.def(rec).tank * 100)
        Storage.touch(rec)
        return true
    end)
    filling[rec.id] = nil
    if not called then error(ok, 0) end
    return ok, reason
end)
AddEventHandler('playerDropped', function() quotes[source] = nil end)

-- Billiger tanken für eine Weile, z. B. nach einer Lieferung. index: Nummer aus Config.Stations. Endet beim Neustart.
exports('SetStationDiscount', function(index, percent, minutes)
    index, percent, minutes = math.tointeger(tonumber(index)), tonumber(percent), tonumber(minutes)
    if not index or not Config.Stations[index] then return false, 'not_found' end
    if not percent or percent < 0 or percent > 90 or not minutes or minutes <= 0 then return false, 'invalid' end
    discounts[index] = percent > 0 and { percent = percent, until_ = GetGameTimer() + minutes * 60000 } or nil
    return true
end)
