-- Garagen und Abschlepphof
local busy = {}

-- Immer nur eine Anfrage je Spieler. Wer dasselbe Fahrzeug zweimal holen will, scheitert an rec.busy.
local function callback(name, fn)
    Core.RegisterCallback('rp_vehicles:' .. name, function(src, ...)
        if not Vehicles.ready then return false, 'not_ready' end
        if busy[src] then return false, 'busy' end
        local character = Core.GetCharacter(src)
        if not character then return false, 'no_character' end
        busy[src] = true
        local result = table.pack(pcall(fn, src, character, ...))
        busy[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end
AddEventHandler('playerDropped', function() busy[source] = nil end)

-- place: Nummer der Garage oder 'impound'
local function placeOf(value)
    if value == 'impound' then return Config.Impound end
    return Config.Garages[math.tointeger(tonumber(value)) or 0]
end

local function owned(character, id)
    local rec = Vehicles.all[math.tointeger(tonumber(id)) or 0]
    return rec and rec.owner == character.id and rec or nil
end

-- Bezahlen, danach fn. Klappt fn nicht, gibt es das Geld zurück.
function Pay(src, account, amount, reason, fn)
    if account ~= 'cash' and account ~= 'bank' then return false, 'invalid_account' end
    if amount > 0 then
        local ok, err = Core.RemoveMoney(src, account, amount, reason)
        if not ok then return false, err end
    end
    local called, ok, err = pcall(fn)
    if called and ok then return true end
    if amount > 0 then Core.AddMoney(src, account, amount, 'Erstattung: ' .. reason) end
    if not called then error(ok, 0) end
    return false, err
end

local function percent(value) return math.max(0, math.min(100, math.floor(value / 10 + 0.5))) end

local function view(src, rec)
    local def = Vehicles.def(rec)
    local position = rec.state == 'world' and rec.position or nil
    return {
        id = rec.id, label = def.label, class = def.class, plate = rec.plate, state = rec.state, reason = rec.reason,
        fuel = math.floor(rec.fuel + 0.5), engine = percent(rec.condition.engine), body = percent(rec.condition.body),
        trunk = def.trunk and def.trunk.slots or nil, position = position and { x = position.x, y = position.y } or nil,
        fee = rec.state == 'impound' and rec.fee or Config.ImpoundFee, hasKey = Keys.has(src, rec),
        wait = rec.state == 'world' and math.max(0, math.ceil(Config.CallTowAfterMinutes - rec.idle)) or nil,
    }
end

callback('garage', function(src, character, place)
    local spot = placeOf(place)
    if not spot or not Vehicles.near(src, spot.pos, 8.0) then return false, 'too_far' end
    local list = {}
    for _, rec in pairs(Vehicles.all) do if rec.owner == character.id then list[#list + 1] = view(src, rec) end end
    table.sort(list, function(a, b)
        if a.label ~= b.label then return a.label < b.label end
        return a.plate < b.plate
    end)
    return { label = spot.label, impound = place == 'impound', vehicles = list, prices = { key = Config.SpareKeyPrice, lock = Config.NewLockPrice } }
end)

-- Freier Platz: zuerst die festen, sonst ein Vorschlag vom Client auf der Straße daneben
function Vehicles.freeSpot(spot, suggestions)
    local taken = {}
    for _, entity in ipairs(GetAllVehicles()) do if DoesEntityExist(entity) then taken[#taken + 1] = GetEntityCoords(entity) end end
    local function free(position)
        for _, coords in ipairs(taken) do if Vehicles.distance(coords, position) < 3.0 then return false end end
        return true
    end
    for _, position in ipairs(spot.spots) do if free(position) then return position end end
    for index = 1, 10 do
        local s = type(suggestions) == 'table' and suggestions[index]
        if type(s) == 'table' then
            local position = { x = tonumber(s.x), y = tonumber(s.y), z = tonumber(s.z), h = tonumber(s.h) }
            if position.x and position.y and position.z and position.h and position.h == position.h
                and Vehicles.distance(position, spot.pos) <= 80 and math.abs(position.z - spot.pos.z) < 12 and free(position) then
                return position
            end
        end
    end
end

-- Für andere Skripte: aus der Garage auf einen freien Platz stellen. spot = { pos, spots }
exports('Release', function(id, spot, suggestions)
    local rec = Vehicles.ready and Vehicles.all[math.tointeger(tonumber(id)) or 0]
    if not rec then return false, 'not_found' end
    if rec.busy or rec.spawning then return false, 'busy' end
    if rec.state ~= 'garage' then return false, 'not_here' end
    local position = Vehicles.freeSpot(spot, suggestions)
    if not position then return false, 'blocked' end
    rec.busy = true
    local called, ok, err = pcall(Vehicles.release, rec, position)
    rec.busy = nil
    if not called then error(ok, 0) end
    if not ok then return false, err end
    return position
end)

-- Nur wenn niemand darin sitzt und es lange genug steht. Sonst wäre das eine kostenlose Fernbedienung.
local function towable(rec)
    if Vehicles.occupants(rec) then return false, 'occupied' end
    if rec.idle < Config.CallTowAfterMinutes then return false, 'too_early' end
    return true
end

callback('take', function(src, character, place, id, account, suggestions)
    local spot, rec = placeOf(place), owned(character, id)
    if not spot or not Vehicles.near(src, spot.pos, 10.0) then return false, 'too_far' end
    if not rec then return false, 'not_owner' end
    if rec.busy or rec.spawning then return false, 'busy' end

    local impound = place == 'impound'
    if impound then
        if rec.state == 'garage' then return false, 'in_garage' end
        if rec.state == 'world' then
            local ok, err = towable(rec)
            if not ok then return false, err end
        end
    elseif rec.state ~= 'garage' then
        return false, 'not_here'
    end
    local position = Vehicles.freeSpot(spot, suggestions)
    if not position then return false, 'blocked' end

    rec.busy = true
    local called, ok, err = pcall(function()
        if not impound then
            Vehicles.makeDrivable(rec, 300)
            return Vehicles.release(rec, position)
        end
        local fee = rec.state == 'impound' and rec.fee or Config.ImpoundFee
        return Pay(src, account, fee, 'Abschlepphof ' .. rec.plate, function()
            if rec.state == 'world' then
                -- Während der Buchung kann jemand eingestiegen sein.
                if Vehicles.occupants(rec) then return false, 'occupied' end
                Vehicles.impound(rec, 'called', fee)
            end
            Vehicles.makeDrivable(rec, 500)
            rec.fuel = math.max(rec.fuel, 15)
            local released, reason = Vehicles.release(rec, position)
            -- Bezahlt ist bezahlt: Scheitert das Hinstellen, gibt es das Geld zurück und das Fahrzeug bleibt hier.
            return released, reason
        end)
    end)
    rec.busy = nil
    if not called then error(ok, 0) end
    return ok, err
end)

-- Einparken: Der Besitzer sitzt am Steuer.
callback('store', function(src, character, place)
    local spot = place ~= 'impound' and placeOf(place)
    local ped = GetPlayerPed(src)
    local vehicle = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
    if not spot or vehicle == 0 then return false, 'too_far' end
    local rec = Vehicles.byEntity[vehicle]
    if not rec or rec.owner ~= character.id then return false, rec and 'not_owner' or 'not_owned' end
    if Vehicles.driverOf(rec) ~= src then return false, 'not_driver' end
    if not Vehicles.near(src, spot.pos, 35.0) then return false, 'too_far' end
    if rec.busy then return false, 'busy' end

    rec.busy = true
    local called, err = pcall(function()
        for _, other in ipairs((Vehicles.occupants(rec) or { list = {} }).list) do TriggerClientEvent('rp_vehicles:client:leave', other) end
        local deadline = GetGameTimer() + 4000
        while Vehicles.occupants(rec) and GetGameTimer() < deadline do Wait(200) end
        Wait(500)
        if rec.state == 'world' then Vehicles.store(rec) end
    end)
    rec.busy = nil
    if not called then error(err, 0) end
    return rec.state == 'garage', 'busy'
end)

-- Ersatzschlüssel oder neues Schloss
callback('key', function(src, character, place, id, account, newLock)
    local spot, rec = placeOf(place), owned(character, id)
    if not spot or not Vehicles.near(src, spot.pos, 10.0) then return false, 'too_far' end
    if not rec then return false, 'not_owner' end
    if not exports.rp_inventory:CanCarry(src, 'keys', 1) then return false, 'no_space' end
    local price = newLock and Config.NewLockPrice or Config.SpareKeyPrice
    return Pay(src, account, price, (newLock and 'Neues Schloss ' or 'Ersatzschlüssel ') .. rec.plate, function()
        if newLock then rec.lock = rec.lock + 1 end
        local ok, err = Keys.give(src, rec)
        if not ok and newLock then rec.lock = rec.lock - 1 end
        if ok then Storage.touch(rec) end
        return ok, err
    end)
end)
