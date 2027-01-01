-- Taxi: Fahrgäste (NPCs), Rufe über das Handy und Taxameter für Fahrten mit Spielern.
--
-- shift.ride  = { kind = 'npc' | 'call', phase = 'pickup' | 'drive', from, to, start, call }
-- shift.meter = { passenger = src, amount, meters, last }
local SETTINGS = Config.Jobs.taxi
local calls, nextCall = {}, 0 -- [id] = { id, number, src, coords, text, at }
local bills = {}              -- [src des Fahrgasts] = { driver, amount, at, id }

local function number(value) return value and tonumber(value) or nil end

Shift.work.taxi = {
    start = function() end,
    stop = function(shift)
        if shift.meter then
            TriggerClientEvent('rp_jobs:client:meter', shift.meter.passenger, false)
            shift.meter = nil
        end
        if shift.ride and shift.ride.call then exports.rp_phone:SendServiceMessage(SETTINGS.service.number, shift.ride.call.number, 'Deine Fahrt wurde leider abgesagt. Schreib uns einfach noch einmal.') end
        shift.ride = nil
    end,
    view = function(shift)
        local ride = shift.ride
        return {
            phase = ride and ride.phase or 'free', kind = ride and ride.kind or nil, ride = ride and ride.id or nil,
            target = ride and (ride.phase == 'pickup' and ride.from or ride.to) or nil, meter = shift.meter ~= nil,
        }
    end,
}

local function current(member)
    local shift = Shift.of(member.id)
    return shift and shift.job == 'taxi' and shift or nil
end

local function driving(member)
    local shift = current(member)
    if not shift then return nil, 'no_shift' end
    if not Shift.position(member.src) or not Shift.drives(shift, member.src) then return nil, 'not_driver' end
    return shift
end

local rideId = 0
local function setRide(shift, ride)
    rideId = rideId + 1
    ride.id, ride.start = rideId, GetGameTimer()
    shift.ride = ride
    Shift.sync(shift)
end

-- Fahrgäste ------------------------------------------------------------------------------------

local function choose(from, range, except)
    local fitting, best, gap = {}, nil, nil
    for _, place in ipairs(Places.Rides) do
        local away = Shift.distance(place, from, true)
        if place ~= except and away >= range[1] then
            if away <= range[2] then fitting[#fitting + 1] = place end
            if not gap or away < gap then best, gap = place, away end
        end
    end
    return #fitting > 0 and fitting[math.random(#fitting)] or best -- weit draußen der nächste
end

Work.on('taxi:next', function(member)
    local shift, err = driving(member)
    if not shift then return false, err end
    if shift.ride or shift.meter then return false, 'busy' end
    local at = Shift.vehicleCoords(shift)
    local from = choose(at, SETTINGS.pickup)
    setRide(shift, { kind = 'npc', phase = 'pickup', from = from, to = choose(from, SETTINGS.ride, from), origin = { x = at.x, y = at.y, z = at.z } })
    return true
end)

local function health(shift)
    local entity = Shift.entity(shift)
    return entity and GetVehicleBodyHealth(entity) or 0
end

Work.on('taxi:pickup', function(member)
    local shift, err = driving(member)
    if not shift then return false, err end
    local ride = shift.ride
    if not ride or ride.kind ~= 'npc' or ride.phase ~= 'pickup' then return false, 'no_ride' end
    if Shift.distance(Shift.vehicleCoords(shift), ride.from, true) > SETTINGS.reach + 15 then return false, 'too_far' end
    ride.phase, ride.driveStart, ride.health = 'drive', GetGameTimer(), health(shift)
    Shift.sync(shift)
    return true
end)

Work.on('taxi:dropoff', function(member)
    local shift, err = driving(member)
    if not shift then return false, err end
    local ride = shift.ride
    if not ride or ride.kind ~= 'npc' or ride.phase ~= 'drive' then return false, 'no_ride' end
    if Shift.distance(Shift.vehicleCoords(shift), ride.to, true) > SETTINGS.reach + 15 then return false, 'too_far' end
    local approach, drive = Shift.driveSeconds('taxi', ride.origin, ride.from), Shift.driveSeconds('taxi', ride.from, ride.to)
    local took, damaged = (GetGameTimer() - ride.driveStart) / 1000, ride.health - health(shift)
    shift.ride = nil
    local worker = shift.members[member.id]
    local fare = Shift.creditWorker(shift, worker, approach + drive + SETTINGS.handling, SETTINGS.wageShare)
    -- Trinkgeld: voll bei zügiger Fahrt ohne Kratzer
    local quality = 1.0
    if took > drive * 1.5 then quality = quality - 0.5 end
    quality = math.max(0, quality - math.max(0, damaged) / 100)
    local tip = math.floor(fare * (SETTINGS.tip[1] + (SETTINGS.tip[2] - SETTINGS.tip[1]) * quality) + 0.5)
    if fare <= 0 or damaged > 150 then tip = 0 end
    Shift.payout(shift)
    if tip > 0 then Core.AddMoney(member.src, 'cash', tip, 'Trinkgeld Taxi') end
    worker.earned = worker.earned + tip
    Shift.sync(shift)
    return true, { fare = fare, tip = tip }
end)

-- Fahrt absagen, vom Fahrer
Work.on('taxi:cancel', function(member)
    local shift = current(member)
    if not shift or not shift.ride then return false, 'no_ride' end
    if shift.ride.call then exports.rp_phone:SendServiceMessage(SETTINGS.service.number, shift.ride.call.number, 'Dein Fahrer musste absagen. Schreib uns einfach noch einmal.') end
    shift.ride = nil
    Shift.sync(shift)
    return true
end)

-- Rufe über das Handy ----------------------------------------------------------------------------

local function offer(call)
    local count = 0
    for _, src in ipairs(Jobs.onDuty('taxi')) do
        if src ~= call.src then
            count = count + 1
            TriggerClientEvent('rp_jobs:client:taxiCall', src, { id = call.id, coords = call.coords, text = call.text, minutes = SETTINGS.callMinutes })
        end
    end
    return count
end

AddEventHandler('rp_phone:server:serviceMessage', function(service, message)
    if service ~= SETTINGS.service.number or type(message.coords) ~= 'table' and type(message.coords) ~= 'vector3' then return end
    local function reply(text) exports.rp_phone:SendServiceMessage(service, message.from, text) end
    for _, shift in pairs(Shift.all) do
        if shift.ride and shift.ride.call and shift.ride.call.number == message.from then return end -- Fahrer ist schon unterwegs
    end
    local known
    for _, call in pairs(calls) do if call.number == message.from then known = call end end
    if known then
        known.text = message.isLocation and known.text or tostring(message.text or ''):sub(1, 120)
        known.coords = { x = message.coords.x, y = message.coords.y, z = message.coords.z }
        return offer(known)
    end
    nextCall = nextCall + 1
    local call = {
        id = nextCall, number = message.from, src = message.src, at = GetGameTimer(), text = message.isLocation and '' or tostring(message.text or ''):sub(1, 120),
        coords = { x = message.coords.x, y = message.coords.y, z = message.coords.z },
    }
    if offer(call) == 0 then return reply('Gerade ist leider kein Taxi im Dienst. Versuch es später noch einmal.') end
    calls[call.id] = call
    reply('Danke! Wir haben deinen Standort und suchen ein Taxi für dich.')
end)

Work.on('taxi:accept', function(member, id)
    local shift, err = driving(member)
    if not shift then return false, err end
    local call = calls[number(id) or 0]
    if not call then return false, 'call_gone' end
    if shift.meter or shift.ride and (shift.ride.kind == 'call' or shift.ride.phase == 'drive') then return false, 'busy' end
    calls[call.id] = nil
    for _, src in ipairs(Jobs.onDuty('taxi')) do TriggerClientEvent('rp_jobs:client:taxiCallGone', src, call.id) end
    setRide(shift, { kind = 'call', phase = 'pickup', from = call.coords, call = call })
    exports.rp_phone:SendServiceMessage(SETTINGS.service.number, call.number, ('%s ist mit dem Taxi %s zu dir unterwegs.'):format(shift.members[member.id].name, shift.plate))
    return true
end)

CreateThread(function()
    while true do
        Wait(10000)
        for id, call in pairs(calls) do
            if GetGameTimer() - call.at > SETTINGS.callMinutes * 60000 then
                calls[id] = nil
                exports.rp_phone:SendServiceMessage(SETTINGS.service.number, call.number, 'Leider hat gerade kein Fahrer Zeit. Versuch es gleich noch einmal.')
            end
        end
        for src, bill in pairs(bills) do if GetGameTimer() - bill.at > 120000 then bills[src] = nil end end
    end
end)

-- Taxameter ------------------------------------------------------------------------------------------

local function passengerOf(shift, driver)
    local entity = Shift.entity(shift)
    if not entity then return nil end
    for _, src in ipairs(Core.GetActiveSources()) do
        local ped = GetPlayerPed(src)
        if src ~= driver and ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) == entity then return src end
    end
end

local function fare(meter) return math.floor(SETTINGS.meter.base + meter.meters / 1000 * SETTINGS.meter.perKm + 0.5) end

local function showMeter(shift, member)
    local data = { amount = fare(shift.meter), km = math.floor(shift.meter.meters / 100) / 10 }
    TriggerClientEvent('rp_jobs:client:meter', member.src, data)
    TriggerClientEvent('rp_jobs:client:meter', shift.meter.passenger, data)
end

local function stopMeter(shift, member)
    local meter = shift.meter
    if not meter then return end
    shift.meter = nil
    TriggerClientEvent('rp_jobs:client:meter', member.src, false)
    TriggerClientEvent('rp_jobs:client:meter', meter.passenger, false)
    local amount = fare(meter)
    bills[meter.passenger] = { driver = member.src, driverId = member.id, amount = amount, at = GetGameTimer() }
    TriggerClientEvent('rp_jobs:client:bill', meter.passenger, { amount = amount, km = math.floor(meter.meters / 100) / 10, driver = shift.members[member.id].name })
    Shift.sync(shift)
end

Work.on('taxi:meter', function(member)
    local shift, err = driving(member)
    if not shift then return false, err end
    if shift.meter then
        stopMeter(shift, member)
        return true, 'stopped'
    end
    if shift.ride and shift.ride.kind == 'npc' then return false, 'busy' end
    local passenger = passengerOf(shift, member.src)
    if not passenger then return false, 'no_passenger' end
    if bills[passenger] then return false, 'open_bill' end
    local at = Shift.vehicleCoords(shift)
    shift.ride = nil
    shift.meter = { passenger = passenger, meters = 0, last = { x = at.x, y = at.y, z = at.z } }
    showMeter(shift, member)
    Shift.sync(shift)
    return true, 'started'
end)

CreateThread(function()
    while true do
        Wait(2000)
        for _, shift in pairs(Shift.all) do
            local meter = shift.meter
            if meter then
                local member = Jobs.members[shift.leader]
                local at, ped = Shift.vehicleCoords(shift), GetPlayerPed(meter.passenger)
                if not member or not at then
                    shift.meter = nil
                elseif not GetPlayerName(meter.passenger) then
                    shift.meter = nil
                    TriggerClientEvent('rp_jobs:client:meter', member.src, false)
                    Shift.sync(shift)
                else
                    meter.meters = meter.meters + math.min(Shift.distance(at, meter.last, true), 160) -- höchstens 80 m/s
                    meter.last = { x = at.x, y = at.y, z = at.z }
                    if not ped or ped == 0 or GetVehiclePedIsIn(ped, false) ~= Shift.entity(shift) then stopMeter(shift, member) else showMeter(shift, member) end
                end
            end
        end
    end
end)

-- Der Fahrgast bezahlt oder lehnt ab (account = false).
Core.RegisterCallback('rp_jobs:pay', function(src, account)
    local bill = bills[src]
    if not bill then return false, 'no_bill' end
    if bill.busy then return false, 'busy' end
    if not account then
        bills[src] = nil
        Jobs.notice(bill.driver, 'Der Fahrgast hat nicht bezahlt.', true)
        return true
    end
    if account ~= 'cash' and account ~= 'bank' then return false, 'invalid_account' end
    local character = Core.GetCharacter(src)
    if not character then return false, 'no_character' end
    bill.busy = true
    local ok, err = Core.TransferBetween(character.id, account, bill.driverId, account, bill.amount, 'Taxifahrt', 'Taxifahrt: Fahrpreis')
    bill.busy = nil
    if not ok then return false, err end
    bills[src] = nil
    local driver = Jobs.members[bill.driverId]
    if driver then Jobs.notice(driver.src, ('Dein Fahrgast hat %d $ bezahlt.'):format(bill.amount)) end
    return true
end)
AddEventHandler('playerDropped', function() bills[source] = nil end)
