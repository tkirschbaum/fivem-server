-- Anfragen aus dem Menü. Vom Client kommen nur Modell, Farbe und Konto, Preise nie.
local busy = {}
local colours = {}
for _, colour in ipairs(Config.Colours) do colours[colour.id] = true end

local function distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

function Near(src, spot, reach, anyWorld)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetEntityHealth(ped) <= 0 then return false end
    if not anyWorld and GetPlayerRoutingBucket(src) ~= 0 then return false end
    return distance(GetEntityCoords(ped), spot) <= reach
end

local function callback(name, fn)
    Core.RegisterCallback('rp_dealer:' .. name, function(src, ...)
        if not Orders.ready then return false, 'not_ready' end
        if busy[src] or TestDrive.active(src) then return false, 'busy' end
        local character = Core.GetCharacter(src)
        if not character then return false, 'no_character' end
        if not Near(src, Config.Desk, 6.0) then return false, 'too_far' end
        if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return false, 'leave_vehicle' end
        busy[src] = true
        local result = table.pack(pcall(fn, src, character, ...))
        busy[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end
AddEventHandler('playerDropped', function() busy[source] = nil end)

-- Preis und Eintrag aus rp_vehicles, nur wenn das Modell hier verkauft wird
local function offer(model)
    if type(model) ~= 'string' or not Prices[model] then return nil end
    local entry = exports.rp_vehicles:GetCatalog()[model]
    return entry and Prices[model], entry
end

local function occupied(entity)
    for _, src in ipairs(Core.GetActiveSources()) do
        local ped = GetPlayerPed(src)
        if ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) == entity then return true end
    end
    return false
end

local function sellPrice(vehicle)
    local price = Prices[vehicle.model]
    if not price then return nil end
    local health = math.max(0, math.min(1000, vehicle.condition.engine, vehicle.condition.body)) / 1000
    return math.max(1, math.floor(price * Config.SellShare * (Config.SellWorst + (1 - Config.SellWorst) * health)))
end

-- Verkaufen kann der Besitzer, was beim Autohaus steht und leer ist.
local function sellable(vehicle, character)
    if not vehicle or vehicle.characterId ~= character.id then return false, 'not_owner' end
    if vehicle.state ~= 'world' or not vehicle.entity or not DoesEntityExist(vehicle.entity)
        or distance(GetEntityCoords(vehicle.entity), Config.Desk) > Config.SellReach then return false, 'not_here' end
    if occupied(vehicle.entity) then return false, 'occupied' end
    if not sellPrice(vehicle) then return false, 'not_sold_here' end
    return true
end

callback('open', function(_, character)
    local list, own = {}, {}
    for model, entry in pairs(exports.rp_vehicles:GetCatalog()) do
        if Prices[model] then
            list[#list + 1] = { model = model, label = entry.label, class = entry.class, price = Prices[model], tank = entry.tank, trunk = entry.trunk and entry.trunk.slots or 0 }
        end
    end
    for _, vehicle in ipairs(exports.rp_vehicles:GetVehicles(character.id)) do
        if sellable(vehicle, character) then
            own[#own + 1] = {
                id = vehicle.id, model = vehicle.model, label = vehicle.label, class = vehicle.class, plate = vehicle.plate, price = sellPrice(vehicle), new = Prices[vehicle.model],
                engine = math.floor(math.max(0, vehicle.condition.engine) / 10 + 0.5), body = math.floor(math.max(0, vehicle.condition.body) / 10 + 0.5), colour = vehicle.props.color1,
            }
        end
    end
    return { models = list, own = own }
end)

callback('buy', function(src, character, model, colour, account, suggestions)
    local price, entry = offer(model)
    colour = math.tointeger(tonumber(colour))
    if not price then return false, 'not_sold_here' end
    if not colours[colour] then return false, 'invalid' end
    if account ~= 'cash' and account ~= 'bank' then return false, 'invalid_account' end

    local id, err = Orders.buy(src, character.id, model, entry.label, price, account, { color1 = colour, color2 = colour, pearl = colour })
    if not id then return false, err end
    -- Ab hier gehört das Auto dem Spieler. Ist draußen kein Platz, bleibt es in der Garage.
    local position = exports.rp_vehicles:Release(id, { pos = Config.Desk, spots = Config.Delivery }, suggestions)
    return { position = position or nil, key = exports.rp_vehicles:HasKey(id, src) == true }
end)

callback('sell', function(src, character, id, expected)
    local vehicle = exports.rp_vehicles:GetVehicle(id)
    local ok, err = sellable(vehicle, character)
    if not ok then return false, err end
    local price = sellPrice(vehicle)
    if price ~= expected then return false, 'price_changed' end -- nie für weniger, als im Menü stand
    local sold, reason = Orders.sell(src, character.id, vehicle, price, function() return sellable(exports.rp_vehicles:GetVehicle(id), character) end)
    if sold or reason == 'payment_pending' then
        for _, item in ipairs(exports.rp_inventory:GetItems(src, 'keys') or {}) do
            if tonumber(item.meta.vehicle) == vehicle.id then exports.rp_inventory:RemoveItemById(src, item.id) end
        end
    end
    return sold, reason
end)

callback('test', function(src, _, model, colour)
    local price, entry = offer(model)
    colour = math.tointeger(tonumber(colour))
    if not price then return false, 'not_sold_here' end
    if not colours[colour] then return false, 'invalid' end
    return TestDrive.start(src, model, entry.type, colour)
end)
