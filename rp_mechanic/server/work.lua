-- Aufträge an einem Fahrzeug: öffnen, Angebot, bezahlen, einbauen.
-- Die Vorschau am Auto macht nur der Client. Bis zum Bezahlen ändert sich am gespeicherten Fahrzeug nichts,
-- und jedes Ende ohne Bezahlung stellt den gespeicherten Stand am Auto wieder her.
--
-- sessions[fahrzeug] = { src, vehicle = id, role = 'mechanic' | 'self', roadside, repairOnly, offer, state = 'open' | 'working' }
local sessions = {}

local function sessionOf(src)
    for _, s in pairs(sessions) do if s.src == src then return s end end
end

local function stop(s)
    if sessions[s.vehicle] ~= s then return end
    sessions[s.vehicle] = nil
    if s.offer then TriggerClientEvent('rp_mechanic:client:offer', s.offer.src, false) end
    exports.rp_vehicles:SetProperties(s.vehicle, {})
end

local function othersInside(entity, src)
    for _, other in ipairs(Core.GetActiveSources()) do if other ~= src and VehicleOf(other) == entity then return true end end
    return false
end

local function inBay(coords)
    for _, bay in ipairs(Config.Bays) do if Distance(coords, bay) <= Config.BayReach then return true end end
    return false
end

-- Ein Firmenwagen der Werkstatt in der Nähe bringt Werkzeug mit.
local function toolsNear(src, except)
    local own = Position(src)
    for _, entity in ipairs(GetAllVehicles()) do
        if entity ~= except and Distance(GetEntityCoords(entity), own) <= Config.RoadsideReach then
            local vehicle = exports.rp_vehicles:GetVehicleByEntity(entity)
            if vehicle and vehicle.service == Config.Job then return true end
        end
    end
    return false
end

-- Prüft Person und Fahrzeug. Liefert vehicle, { role, roadside, repairOnly }.
local function inspect(src, id)
    local vehicle = exports.rp_vehicles:GetVehicle(id)
    if not vehicle or not vehicle.entity then return nil, 'not_found' end
    local coords = GetEntityCoords(vehicle.entity)
    if not Near(src, coords, Config.VehicleReach) then return nil, 'too_far' end
    if othersInside(vehicle.entity, src) then return nil, 'occupied' end
    local about = { role = OnDuty(src) and 'mechanic' or 'self', repairOnly = vehicle.service ~= nil }
    if about.role == 'self' then
        if #Mechanics() > 0 then return nil, 'mechanic_on_duty' end
        if not exports.rp_vehicles:HasKey(id, src) then return nil, 'not_yours' end
    end
    if not inBay(coords) then
        if about.role == 'self' then return nil, 'no_bay' end
        if not toolsNear(src, vehicle.entity) then return nil, 'no_tools' end
        about.roadside, about.repairOnly = true, true
    end
    return vehicle, about
end

local function customers(src)
    local list = {}
    local own = Position(src)
    for _, other in ipairs(Core.GetActiveSources()) do
        local character = other ~= src and Core.GetCharacter(other)
        if character and GetPlayerRoutingBucket(other) == 0 and Near(other, own, Config.CustomerReach) then list[#list + 1] = { id = other, name = character.name } end
    end
    return list
end

Do.on('any', 'open', function(src, netId)
    if sessionOf(src) then return false, 'busy' end
    netId = math.tointeger(tonumber(netId))
    local entity = netId and netId > 0 and NetworkGetEntityFromNetworkId(netId) or 0
    local found = entity ~= 0 and exports.rp_vehicles:GetVehicleByEntity(entity)
    if not found then return false, 'not_owned' end
    if sessions[found.id] then return false, 'in_use' end
    local vehicle, about = inspect(src, found.id)
    if not vehicle then return false, about end
    sessions[vehicle.id] = { src = src, vehicle = vehicle.id, role = about.role, roadside = about.roadside, repairOnly = about.repairOnly, state = 'open', entity = vehicle.entity, at = GetEntityCoords(vehicle.entity) }
    return {
        role = about.role, roadside = about.roadside == true, repairOnly = about.repairOnly, label = vehicle.label, plate = vehicle.plate, class = vehicle.class,
        props = vehicle.props, condition = vehicle.condition, customers = about.role == 'mechanic' and customers(src) or nil,
    }
end)

Do.on('any', 'customers', function(src)
    local s = sessionOf(src)
    return s and s.role == 'mechanic' and customers(src) or false, 'no_session'
end)

RegisterNetEvent('rp_mechanic:server:close', function()
    local s = sessionOf(source)
    if s and s.state == 'open' then stop(s) end
end)

-- Rechnet mit dem gespeicherten Fahrzeug nach. expected ist der Preis, den der Client gezeigt hat.
local function quote(s, changes, expected)
    local vehicle, about = inspect(s.src, s.vehicle)
    if not vehicle then return nil, about end
    if about.role ~= s.role or about.roadside ~= s.roadside then return nil, 'not_now' end
    if s.repairOnly then changes = { repair = type(changes) == 'table' and changes.repair } end
    local result, err = Tuning.quote(vehicle, changes, s.roadside)
    if not result then return nil, err end
    if #result.lines == 0 then return nil, 'nothing_to_do' end
    if result.total ~= expected then return nil, 'price_changed' end
    result.label, result.plate = vehicle.label, vehicle.plate
    return result
end

local function canPay(src, account, total)
    if account ~= 'cash' and account ~= 'bank' then return false, 'invalid_account' end
    if total > 0 and (Core.GetMoney(src, account) or 0) < total then return false, 'insufficient_funds' end
    return true
end

local function share(s, job, payerId)
    local characterId = CharacterId(s.src)
    if s.role ~= 'mechanic' or not characterId or characterId == payerId then return end
    local reason = ('Auftrag %s'):format(job.plate)
    local company, commission = math.floor(job.total * Config.CompanyShare), math.floor(job.total * Config.Commission)
    if company > 0 then
        local ok, err = exports.rp_jobs:AddFunds(Config.Job, company, reason, payerId)
        if not ok then print(('^1[rp_mechanic] %s: %d $ fehlen in der Kasse (%s)^7'):format(reason, company, tostring(err))) end
    end
    if commission > 0 then Core.AddMoneyTo(characterId, 'bank', commission, 'Provision: ' .. reason) end
end

-- Arbeitet, kassiert am Ende und baut dann ein. Geht etwas schief, ist nichts bezahlt.
local function work(s, job, payer, account)
    s.state, s.offer = 'working', nil
    local seconds = math.min(Config.WorkSeconds.most, Config.WorkSeconds.base + Config.WorkSeconds.each * #job.lines)
    TriggerClientEvent('rp_mechanic:client:work', s.src, seconds * 1000)
    if payer ~= s.src then Notice(payer, ('Dein Auftrag läuft. Bezahlt wird, wenn alles fertig ist: %d $.'):format(job.total)) end
    local payerId, workerId = CharacterId(payer), CharacterId(s.src)

    local function fail(text)
        stop(s)
        TriggerClientEvent('rp_mechanic:client:done', s.src)
        for _, src in ipairs(payer ~= s.src and { s.src, payer } or { payer }) do if GetPlayerName(src) then Notice(src, text, true) end end
    end
    local function broken()
        if sessions[s.vehicle] ~= s then return true end
        if CharacterId(s.src) ~= workerId or CharacterId(payer) ~= payerId or not CanAct(s.src) then return true end
        return not DoesEntityExist(s.entity) or Distance(GetEntityCoords(s.entity), s.at) > 5.0 or not Near(s.src, s.at, Config.VehicleReach + 3.0)
    end

    CreateThread(function()
        local ok, err = pcall(function()
            for _ = 1, seconds do
                Wait(1000)
                if broken() then return fail('Der Auftrag wurde abgebrochen. Es ist nichts bezahlt.') end
            end
            if job.total > 0 then
                local paid, why = Core.RemoveMoney(payer, account, job.total, ('Werkstatt: %s'):format(job.plate))
                if not paid then return fail(why == 'insufficient_funds' and 'Das Geld reicht nicht mehr. Es wurde nichts eingebaut.' or 'Die Bezahlung hat nicht geklappt. Es wurde nichts eingebaut.') end
            end
            -- Das Abbuchen wartet auf die Datenbank, das Fahrzeug kann inzwischen weg sein.
            local done = sessions[s.vehicle] == s and exports.rp_vehicles:SetProperties(s.vehicle, job.props)
            if not done then
                if job.total > 0 then Core.AddMoneyTo(payerId, account, job.total, ('Rückgabe: Werkstatt %s'):format(job.plate)) end
                return fail('Das Fahrzeug ist nicht mehr da. Das Geld ist zurück.')
            end
            if job.repair then exports.rp_vehicles:Repair(s.vehicle) end
            sessions[s.vehicle] = nil
            TriggerClientEvent('rp_mechanic:client:done', s.src)
            Notice(s.src, 'Alles erledigt.')
            if payer ~= s.src and GetPlayerName(payer) then Notice(payer, ('%s ist fertig. Bezahlt: %d $.'):format(job.label, job.total)) end
            share(s, job, payerId)
        end)
        if not ok then
            print('^1[rp_mechanic] ' .. tostring(err) .. '^7')
            fail('Da ist etwas schiefgegangen. Sieh nach, ob alles eingebaut ist.')
        end
    end)
end

-- Selbst bezahlen: ohne Mechaniker im Dienst jeder, sonst der Mechaniker am eigenen Auto
Do.on('any', 'pay', function(src, changes, expected, account)
    local s = sessionOf(src)
    if not s or s.state ~= 'open' then return false, 'no_session' end
    if s.offer then return false, 'offer_open' end
    local job, err = quote(s, changes, expected)
    if not job then return false, err end
    local ok, why = canPay(src, account, job.total)
    if not ok then return false, why end
    work(s, job, src, account)
    return true
end)

-- Angebot an einen Kunden -------------------------------------------------------------------------

local function decline(s, reason)
    s.offer = nil
    TriggerClientEvent('rp_mechanic:client:declined', s.src, reason)
end

Do.on('duty', 'offer', function(src, changes, expected, customer)
    local s = sessionOf(src)
    if not s or s.state ~= 'open' then return false, 'no_session' end
    if s.offer then return false, 'offer_open' end
    customer = math.tointeger(tonumber(customer))
    if not customer or customer == src or not CanAct(customer) or not Near(customer, s.at, Config.CustomerReach) then return false, 'customer_gone' end
    for _, other in pairs(sessions) do if other.offer and other.offer.src == customer then return false, 'customer_busy' end end
    local job, err = quote(s, changes, expected)
    if not job then return false, err end
    local offer = { src = customer, job = job }
    s.offer = offer
    TriggerClientEvent('rp_mechanic:client:offer', customer, { from = Core.GetCharacter(src).name, label = job.label, plate = job.plate, lines = job.lines, total = job.total })
    SetTimeout(Config.OfferSeconds * 1000, function()
        if s.offer ~= offer then return end
        TriggerClientEvent('rp_mechanic:client:offer', customer, false)
        decline(s, 'offer_expired')
    end)
    return true
end)

Do.on('duty', 'withdraw', function(src)
    local s = sessionOf(src)
    if s and s.offer then
        TriggerClientEvent('rp_mechanic:client:offer', s.offer.src, false)
        s.offer = nil
    end
    return true
end)

local function offerTo(src)
    for _, s in pairs(sessions) do if s.offer and s.offer.src == src then return s, s.offer end end
end

RegisterNetEvent('rp_mechanic:server:decline', function(busy)
    local s = offerTo(source)
    if s then decline(s, busy == true and 'customer_busy' or 'offer_declined') end
end)

Do.on('any', 'accept', function(src, account)
    local s, offer = offerTo(src)
    if not s then return false, 'offer_expired' end
    if not Near(src, s.at, Config.CustomerReach) then return false, 'too_far' end
    local vehicle, why = inspect(s.src, s.vehicle)
    if not vehicle or not CanAct(s.src) then
        decline(s, why)
        return false, 'offer_expired'
    end
    local ok, err = canPay(src, account, offer.job.total)
    if not ok then return false, err end
    work(s, offer.job, src, account)
    return true
end)

-- Aufräumen ------------------------------------------------------------------------------------------

local function leave(src)
    local s = sessionOf(src)
    if s then stop(s) end
    local open = offerTo(src)
    if open then decline(open, 'customer_gone') end
end
AddEventHandler('playerDropped', function() leave(source) end)
AddEventHandler('rp_core:server:characterUnloaded', leave)
AddEventHandler('rp_jobs:server:dutyChanged', function(src, job, on)
    if job ~= Config.Job or on then return end
    local s = sessionOf(src)
    if s and s.role == 'mechanic' and s.state == 'open' then
        stop(s)
        TriggerClientEvent('rp_mechanic:client:done', src)
    end
end)
AddEventHandler('rp_vehicles:server:deleted', function(id) sessions[id] = nil end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, s in pairs(sessions) do pcall(stop, s) end
end)
