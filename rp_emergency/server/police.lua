-- Was Polizisten mit Personen und Fahrzeugen tun dürfen
Police = { cuffed = {}, escort = {} } -- cuffed[src] = true, escort[src] = Polizist

local function stopEscort(target)
    if not Police.escort[target] then return end
    Police.escort[target] = nil
    TriggerClientEvent('rp_emergency:client:escort', target, false)
end

function Police.release(target)
    stopEscort(target)
    if not Police.cuffed[target] then return end
    Police.cuffed[target] = nil
    exports.rp_inventory:SetRestrained(target, false)
    TriggerClientEvent('rp_emergency:client:cuffed', target, false)
end

function Police.forget(src)
    Police.cuffed[src], Police.escort[src] = nil, nil
    for target, officer in pairs(Police.escort) do if officer == src then stopEscort(target) end end
end

-- Die Person neben einem, für beide Berufe
Do.on('duty', 'person', function(src, _, job, target)
    local id, err = Person(src, target)
    if not id then return false, err end
    local _, ped = Position(id)
    local jail = Jail.of(id)
    return {
        id = id, cuffed = Police.cuffed[id] == true, escorted = Police.escort[id] == src, inVehicle = VehicleOf(id) ~= 0, down = IsDown(id),
        health = math.max(0, math.min(100, GetEntityHealth(ped) - 100)), jailed = jail and math.ceil(jail.seconds / 60) or nil,
        license = job.name == 'police' and exports.rp_jobs:HasRight(src, 'license') == true,
        atStation = job.name == 'police' and Near(src, Config.Departments.police.locker, Config.Jail.reach),
    }
end)

local function withPerson(name, cuffed, fn)
    Do.on('police', name, function(src, _, job, target, ...)
        local id, err = Person(src, target)
        if not id then return false, err end
        if cuffed and not Police.cuffed[id] then return false, 'not_cuffed' end
        return fn(src, id, job, ...)
    end)
end

withPerson('cuff', false, function(src, target)
    if Police.cuffed[target] then
        Police.release(target)
        return true
    end
    if exports.rp_inventory:GetItemCount(src, 'handcuffs') < 1 then return false, 'no_handcuffs' end
    if VehicleOf(target) ~= 0 or VehicleOf(src) ~= 0 then return false, 'in_vehicle' end
    if IsDown(target) then return false, 'person_down' end
    local ok, err = exports.rp_inventory:SetRestrained(target, true)
    if not ok then return false, err end
    Police.cuffed[target] = true
    TriggerClientEvent('rp_emergency:client:cuffed', target, true)
    Notice(target, 'Dir wurden Handschellen angelegt.')
    return true
end)

withPerson('escort', true, function(src, target)
    if Police.escort[target] then
        stopEscort(target)
        return true
    end
    if VehicleOf(target) ~= 0 or VehicleOf(src) ~= 0 then return false, 'in_vehicle' end
    if IsDown(target) then return false, 'person_down' end
    for _, officer in pairs(Police.escort) do if officer == src then return false, 'hands_busy' end end
    Police.escort[target] = src
    TriggerClientEvent('rp_emergency:client:escort', target, src)
    return true
end)

withPerson('seat', true, function(src, target, _, netId)
    if VehicleOf(target) ~= 0 then
        TriggerClientEvent('rp_emergency:client:seat', target, false)
        return true
    end
    netId = math.tointeger(tonumber(netId))
    local entity = netId and NetworkGetEntityFromNetworkId(netId) or 0
    if entity == 0 or not DoesEntityExist(entity) or not Near(src, GetEntityCoords(entity), 8.0) then return false, 'no_vehicle' end
    stopEscort(target)
    TriggerClientEvent('rp_emergency:client:seat', target, netId)
    return true
end)

-- Taschen selbst und angezogene Kleidung bleiben, ihr Inhalt ist trotzdem zu sehen.
local function visible(item)
    local def = exports.rp_inventory:GetItemDef(item.name)
    return def and not def.slots and not def.fixed and not def.clothing and def or nil
end

withPerson('search', true, function(src, target)
    local list = {}
    for _, item in ipairs(exports.rp_inventory:GetItems(target) or {}) do
        local def = visible(item)
        if def then list[#list + 1] = { id = item.id, name = item.name, label = def.label, count = item.count, serial = item.meta.serial, owner = item.meta.name } end
    end
    table.sort(list, function(a, b) if a.label ~= b.label then return a.label < b.label end return a.id < b.id end)
    Notice(target, 'Du wirst durchsucht.')
    return { items = list, cash = Core.GetMoney(target, 'cash', true) or 0 }
end)

withPerson('take', true, function(src, target, _, itemId)
    for _, item in ipairs(exports.rp_inventory:GetItems(target) or {}) do
        if item.id == itemId and visible(item) then
            local ok, err = exports.rp_inventory:AddItem(src, item.name, item.count, item.meta)
            if not ok then return false, err end
            exports.rp_inventory:RemoveItemById(target, itemId)
            Notice(target, ('Abgenommen: %s.'):format(visible(item).label), true)
            return true
        end
    end
    return false, 'item_gone'
end)

withPerson('identify', true, function(_, target) return Records.view(CharacterId(target)) end)

withPerson('license', false, function(src, target)
    if not exports.rp_jobs:HasRight(src, 'license') then return false, 'rank_locked' end
    if GetResourceState('rp_shops') ~= 'started' then return false, 'not_now' end
    if exports.rp_shops:HasWeaponLicense(target) then return false, 'has_license' end
    return exports.rp_shops:GiveWeaponLicense(target)
end)

-- Strafen ------------------------------------------------------------------------------------

local function reasonOf(text)
    text = tostring(text or ''):gsub('%c', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    return #text >= 3 and #text <= 75 and text or nil
end

withPerson('fine', false, function(src, target, _, data)
    data = type(data) == 'table' and data or {}
    local amount, reason = math.tointeger(tonumber(data.amount)), reasonOf(data.reason)
    if not amount or amount < 1 or amount > Config.MaxFine then return false, 'invalid_amount' end
    if not reason then return false, 'invalid_reason' end
    local characterId = CharacterId(target)
    local id = Records.add(characterId, CharacterId(src), 'fine', reason, amount)
    if not id then return false, 'database_error' end
    local paid = Records.collect({ id = id, character_id = characterId, reason = reason, amount = amount })
    Notice(target, (paid and 'Bußgeld bezahlt: %d $, %s.' or 'Bußgeld: %d $, %s. Dein Konto reicht nicht, es bleibt offen.'):format(amount, reason), true)
    return { paid = paid }
end)

withPerson('jail', true, function(src, target, _, data)
    data = type(data) == 'table' and data or {}
    local minutes, reason = math.tointeger(tonumber(data.minutes)), reasonOf(data.reason)
    if not minutes or minutes < 1 or minutes > Config.MaxJailMinutes then return false, 'invalid_minutes' end
    if not reason then return false, 'invalid_reason' end
    if not Near(src, Config.Departments.police.locker, Config.Jail.reach) then return false, 'not_at_station' end
    if IsDown(target) then return false, 'person_down' end
    if Jail.of(target) then return false, 'already_jailed' end
    local ok, err = Jail.start(target, minutes, reason)
    if not ok then return false, err end
    Records.add(CharacterId(target), CharacterId(src), 'jail', reason, minutes)
    Police.release(target)
    Notice(target, ('Du bist für %d Minuten in Haft: %s.'):format(minutes, reason), true)
    return true
end)

withPerson('free', false, function(_, target) return Jail.finish(target) end)

-- Fahrzeuge ------------------------------------------------------------------------------------

local function vehicleAt(src, netId)
    netId = math.tointeger(tonumber(netId))
    local entity = netId and NetworkGetEntityFromNetworkId(netId) or 0
    if entity == 0 or not DoesEntityExist(entity) or not Near(src, GetEntityCoords(entity), 8.0) then return nil, 'no_vehicle' end
    return entity, exports.rp_vehicles:GetVehicleByEntity(entity) or nil
end

local function occupied(entity)
    for seat = -1, 6 do
        local ped = GetPedInVehicleSeat(entity, seat)
        if ped and ped ~= 0 then return true end
    end
    return false
end

Do.on('police', 'vehicle:check', function(src, _, _, netId)
    local entity, vehicle = vehicleAt(src, netId)
    if not entity then return false, vehicle end
    if not vehicle then return { plate = GetVehicleNumberPlateText(entity) or '', unknown = true, fees = Config.ImpoundFees } end
    local owner
    if vehicle.service then
        owner = 'Dienst- oder Firmenfahrzeug'
    else
        local ok, name = DB.run('scalar', "SELECT CONCAT(firstname, ' ', lastname) AS name FROM characters WHERE id = ?", { vehicle.characterId })
        owner = ok and name or 'Unbekannt'
    end
    return { plate = vehicle.plate, label = vehicle.label, owner = owner, locked = vehicle.locked == true, service = vehicle.service ~= nil and vehicle.service ~= false, fees = Config.ImpoundFees }
end)

Do.on('police', 'vehicle:unlock', function(src, _, _, netId)
    local entity, vehicle = vehicleAt(src, netId)
    if not entity then return false, vehicle end
    if not vehicle then return false, 'not_registered' end
    return exports.rp_vehicles:SetLocked(vehicle.id, false)
end)

Do.on('police', 'vehicle:impound', function(src, _, _, netId, data)
    local entity, vehicle = vehicleAt(src, netId)
    if not entity then return false, vehicle end
    if occupied(entity) then return false, 'occupied' end
    if not vehicle then
        DeleteEntity(entity)
        return true
    end
    if vehicle.service then return false, 'is_service' end
    data = type(data) == 'table' and data or {}
    local fee
    for _, allowed in ipairs(Config.ImpoundFees) do if allowed == data.fee then fee = allowed end end
    if not fee then return false, 'invalid_amount' end
    return exports.rp_vehicles:Impound(vehicle.id, 'Von der Polizei beschlagnahmt', fee)
end)

-- Geht der letzte Polizist, bleibt niemand gefesselt zurück.
AddEventHandler('rp_jobs:server:dutyChanged', function(src, jobName, on)
    if jobName ~= 'police' or on then return end
    Police.forget(src)
    if #exports.rp_jobs:GetOnDuty('police') == 0 then
        local all = {}
        for target in pairs(Police.cuffed) do all[#all + 1] = target end
        for _, target in ipairs(all) do Police.release(target) end
    end
end)
AddEventHandler('rp_characters:server:respawned', function(src) Police.release(src) end)
exports('IsCuffed', function(src) return Police.cuffed[tonumber(src)] == true end)
exports('IsJailed', function(src) return Jail.of(tonumber(src)) ~= nil end)
