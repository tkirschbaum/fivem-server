-- Schicht mit Arbeitsfahrzeug: Kaution, Gruppe, Lohn. Was zu tun ist, steht in parcel.lua, trash.lua, taxi.lua und truck.lua.
--
-- shift  = { id, job, leader, members = { [charakterId] = worker }, vehicle, plate, open, tour, ride, carry = { [charakterId] = ... } }
-- worker = { member, name, earned, last }   last: letzter Halt, bei dem jemand mitgeholfen hat
-- tour   = { id, stops = { { x, y, z, ... } }, index, phase = 'stops' | 'return', from }
Shift = { all = {}, work = {} } -- work: [beruf] = { start(shift), view(shift), stop(shift), menu(shift, member)?, closing(shift)? }

local byCharacter, nextId = {}, 0

function Shift.of(characterId) return byCharacter[characterId] end

local function distance(a, b, flat)
    local dz = flat and 0 or a.z - b.z
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + dz ^ 2)
end
Shift.distance = distance

-- Lebt und spielt in der normalen Welt. Liefert die Position.
function Shift.position(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetEntityHealth(ped) <= 0 or GetPlayerRoutingBucket(src) ~= 0 then return nil end
    return GetEntityCoords(ped), ped
end

function Shift.onFoot(src)
    local coords, ped = Shift.position(src)
    if not coords or GetVehiclePedIsIn(ped, false) ~= 0 then return nil end
    return coords
end

function Shift.entity(shift)
    local vehicle = shift.vehicle and exports.rp_vehicles:GetVehicle(shift.vehicle)
    return vehicle and vehicle.entity or nil
end

function Shift.vehicleCoords(shift)
    local entity = Shift.entity(shift)
    return entity and GetEntityCoords(entity) or nil
end

function Shift.count(shift)
    local count = 0
    for _ in pairs(shift.members) do count = count + 1 end
    return count
end

-- Sitzt src am Steuer des Arbeitsfahrzeugs?
function Shift.drives(shift, src)
    local entity, ped = Shift.entity(shift), GetPlayerPed(src)
    return entity ~= nil and ped ~= nil and ped ~= 0 and GetPedInVehicleSeat(entity, -1) == ped
end

-- Anzeige --------------------------------------------------------------------------------

local function names(shift)
    local list = {}
    for id, worker in pairs(shift.members) do list[#list + 1] = { id = id, name = worker.name, leader = id == shift.leader } end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

function Shift.view(shift, worker)
    local entity = Shift.entity(shift)
    return {
        id = shift.id, job = shift.job, leader = worker.member.id == shift.leader, open = shift.open, members = names(shift), earned = worker.earned,
        plate = shift.plate, netId = entity and NetworkGetNetworkIdFromEntity(entity) or false, work = Shift.work[shift.job].view(shift, worker),
    }
end

function Shift.sync(shift)
    for _, worker in pairs(shift.members) do TriggerClientEvent('rp_jobs:client:shift', worker.member.src, Shift.view(shift, worker)) end
end

function Shift.tell(shift, text, isError)
    for _, worker in pairs(shift.members) do Jobs.notice(worker.member.src, text, isError) end
end

-- Bezahlt wird nie mehr Zeit, als mit etwas Vorsprung wirklich vergangen ist. Das Guthaben wächst mit der Uhr
-- und gilt über Schichten und Abmelden hinweg, sonst ließe es sich durch Neuanfangen auffüllen.
local pace = {} -- [charakterId] = { left, at }
local function allowance(id)
    local now, entry = GetGameTimer(), pace[id]
    if not entry then
        entry = { left = Config.PaceBuffer, at = now }
        pace[id] = entry
    end
    entry.left = math.min(Config.PaceMax, entry.left + (now - entry.at) / 1000 * Config.MaxPace)
    entry.at = now
    return entry
end

-- Beginn und Ende ---------------------------------------------------------------------------

local function updateAccess(shift)
    local list = {}
    for id in pairs(shift.members) do list[#list + 1] = id end
    if shift.vehicle then exports.rp_vehicles:SetServiceAccess(shift.vehicle, list) end
end

local function addWorker(shift, member)
    local character = Core.GetCharacter(member.src)
    shift.members[member.id] = {
        member = member, name = character and character.name or 'Kollege', earned = 0, last = shift.tour and shift.tour.index or 1,
    }
    byCharacter[member.id] = shift
    allowance(member.id) -- ab jetzt läuft die Uhr
    Jobs.setDuty(member, true)
end

function Shift.atDepot(job, coords, reach)
    return coords ~= nil and distance(coords, Config.Jobs[job].depot.pos) <= (reach or 6.0)
end

function Shift.begin(member, account, suggestions)
    local job = member.job
    local settings = Config.Jobs[job]
    if not settings or not Shift.work[job] then return false, 'no_job' end
    if byCharacter[member.id] then return false, 'on_shift' end
    if not Shift.atDepot(job, Shift.onFoot(member.src)) then return false, 'too_far' end
    -- Mehrere Fahrzeuge zur Wahl: Der Client schickt { account, vehicle }
    local vehicleDef = settings.vehicle
    if settings.vehicles then
        local wanted = type(account) == 'table' and account.vehicle
        if type(account) == 'table' then account = account.account end
        for index, entry in ipairs(settings.vehicles) do if entry.model == wanted or not wanted and index == 1 then vehicleDef = entry end end
        if not vehicleDef then return false, 'invalid_data' end
        if vehicleDef.rank > Jobs.gradeOf(member, job) then return false, 'rank_locked' end
    end
    nextId = nextId + 1
    local shift = { id = nextId, job = job, leader = member.id, members = {}, open = false, carry = {}, starting = true, plate = ('%s %02d'):format(settings.plate, nextId % 100) }
    byCharacter[member.id] = shift
    local function cancel(code)
        byCharacter[member.id] = nil
        return false, code
    end
    local ok, err = Pay.takeDeposit(member.src, member.id, account)
    if not ok then return cancel(err) end
    local vehicle
    vehicle, err = exports.rp_vehicles:CreateServiceVehicle(vehicleDef.model, {
        owner = job, label = vehicleDef.label, tank = vehicleDef.tank, plate = shift.plate, access = { member.id }, idleMinutes = Config.IdleMinutes,
    }, settings.depot, suggestions)
    if not vehicle or Jobs.members[member.id] ~= member or member.job ~= job then
        if vehicle then exports.rp_vehicles:DeleteVehicle(vehicle) end
        byCharacter[member.id] = nil
        Pay.returnDeposit(member.id)
        return false, err or 'left'
    end
    shift.vehicle, shift.depositor, shift.starting = vehicle, member.id, nil
    Shift.all[shift.id] = shift
    addWorker(shift, member)
    Shift.work[job].start(shift)
    Shift.sync(shift)
    return true
end

local function payAll(shift, characterId)
    local label = Config.Jobs[shift.job].label
    CreateThread(function()
        local amount = Pay.wages(characterId, 'Lohn: ' .. label)
        local member = Jobs.members[characterId]
        if amount > 0 and member then Jobs.notice(member.src, ('%d $ Lohn sind auf deinem Konto.'):format(amount)) end
    end)
end

function Shift.payout(shift)
    for id in pairs(shift.members) do payAll(shift, id) end
end

local function dropWorker(shift, id)
    local worker = shift.members[id]
    shift.members[id], shift.carry[id], byCharacter[id] = nil, nil, nil
    TriggerClientEvent('rp_jobs:client:shift', worker.member.src, false)
    if Jobs.members[id] == worker.member then Jobs.setDuty(worker.member, false) end
    payAll(shift, id)
end

-- refund: Kaution zurück. Der Lohn für erledigte Arbeit kommt immer.
function Shift.finish(shift, refund)
    if shift.ended then return end
    shift.ended = true
    Shift.all[shift.id] = nil
    Shift.work[shift.job].stop(shift)
    for _, worker in ipairs(names(shift)) do dropWorker(shift, worker.id) end
    if shift.vehicle then exports.rp_vehicles:DeleteVehicle(shift.vehicle) end
    shift.vehicle = nil
    local depositor = shift.depositor
    if depositor then
        CreateThread(function() if refund then Pay.returnDeposit(depositor) else Pay.loseDeposit(depositor) end end)
    end
end

-- Kündigung, Verbindung weg oder Gruppe verlassen. Die Kollegen arbeiten weiter.
function Shift.leave(member, reason)
    local shift = byCharacter[member.id]
    if not shift or shift.starting then return end
    if Shift.count(shift) <= 1 then return Shift.finish(shift, true) end
    dropWorker(shift, member.id)
    if shift.leader == member.id then shift.leader = names(shift)[1].id end
    if shift.depositor == member.id then
        shift.depositor = nil
        CreateThread(function() Pay.returnDeposit(member.id) end)
    end
    updateAccess(shift)
    if Shift.work[shift.job].left then Shift.work[shift.job].left(shift, member) end
    Shift.sync(shift)
end

function Shift.join(member, id)
    local shift = Shift.all[math.tointeger(tonumber(id)) or 0]
    if byCharacter[member.id] then return false, 'on_shift' end
    if not shift or not shift.open or shift.job ~= member.job then return false, 'group_gone' end
    if not Shift.atDepot(shift.job, Shift.onFoot(member.src)) then return false, 'too_far' end
    if Shift.count(shift) >= Config.MaxGroup then return false, 'group_full' end
    Shift.tell(shift, ('%s arbeitet jetzt mit.'):format((Core.GetCharacter(member.src) or { name = 'Jemand' }).name))
    addWorker(shift, member)
    updateAccess(shift)
    Shift.sync(shift)
    return true
end

-- Lohn für einen Halt --------------------------------------------------------------------------

function Shift.driveSeconds(job, from, to) return distance(from, to, true) * Config.Detour / Config.Jobs[job].speed end

local function creditWorker(shift, worker, seconds, factor)
    local entry = allowance(worker.member.id)
    seconds = math.max(0, math.min(seconds, entry.left))
    entry.left = entry.left - seconds
    local amount = Pay.credit(worker.member, shift.job, seconds, factor)
    worker.earned = worker.earned + amount
    return amount
end
Shift.creditWorker = creditWorker

-- drive, handling: Sekunden, die eine Person allein bräuchte. at: Ort des Halts
function Shift.credit(shift, at, drive, handling)
    local present, index = {}, shift.tour and shift.tour.index or 1
    for _, worker in pairs(shift.members) do
        local coords = Shift.position(worker.member.src)
        if coords and distance(coords, at, true) <= Config.GroupReach and index - worker.last <= Config.GroupIdleStops then present[#present + 1] = worker end
    end
    local count = math.max(1, #present)
    local speedup = Config.Jobs[shift.job].speedup or { 1 }
    local seconds = drive + handling / (speedup[count] or speedup[#speedup])
    for _, worker in ipairs(present) do creditWorker(shift, worker, seconds, Config.GroupBonus[count] or 1) end
end

function Shift.helped(shift, member)
    local worker = shift.members[member.id]
    if worker and shift.tour then worker.last = shift.tour.index end
end

-- Touren mit mehreren Halten (Paketbote und Müllabfuhr) -------------------------------------------

-- Wählt Halte in derselben Gegend und legt sie in eine sinnvolle Reihenfolge, beginnend beim Depot.
function Shift.route(job, places)
    local settings = Config.Jobs[job]
    local anchor = places[math.random(#places)]
    local near = {}
    for _, place in ipairs(places) do near[#near + 1] = place end
    table.sort(near, function(a, b) return distance(a, anchor, true) < distance(b, anchor, true) end)
    local picked = {}
    local pool = math.min(settings.pool, #near)
    for _ = 1, math.min(settings.stops, pool) do
        picked[#picked + 1] = table.remove(near, math.random(pool))
        pool = pool - 1
    end
    local route, from = {}, settings.depot.pos
    while #picked > 0 do
        local best = 1
        for index, place in ipairs(picked) do if distance(place, from, true) < distance(picked[best], from, true) then best = index end end
        from = table.remove(picked, best)
        route[#route + 1] = { x = from.x, y = from.y, z = from.z }
    end
    return route
end

function Shift.startTour(shift, places)
    shift.tourId = (shift.tourId or 0) + 1
    shift.tour = {
        id = ('%d-%d-%d'):format(os.time(), shift.id, shift.tourId), stops = Shift.route(shift.job, places), index = 1, phase = 'stops', from = Config.Jobs[shift.job].depot.pos,
    }
    for _, worker in pairs(shift.members) do worker.last = 1 end
end

function Shift.stop(shift)
    local tour = shift.tour
    return tour and tour.phase == 'stops' and tour.stops[tour.index] or nil
end

-- Weiter zum nächsten Halt oder zurück zum Depot. share: bezahlter Anteil, 0 beim Überspringen
function Shift.nextStop(shift, handling, share)
    local tour, stop = shift.tour, Shift.stop(shift)
    if share > 0 then Shift.credit(shift, stop, Shift.driveSeconds(shift.job, tour.from, stop), handling) end
    if share > 0 then tour.from, tour.worked = stop, true end
    shift.carry = {}
    if tour.index < #tour.stops then tour.index = tour.index + 1 else tour.phase = 'return' end
end

-- Am Depot nach dem letzten Halt: Rückweg gutschreiben, auszahlen, neue Tour
function Shift.nextTour(shift, member)
    local tour = shift.tour
    if not tour or tour.phase ~= 'return' then return false, 'not_done' end
    local depot, vehicle = Config.Jobs[shift.job].depot.pos, Shift.vehicleCoords(shift)
    if not vehicle or distance(vehicle, depot) > 60 then return false, 'vehicle_missing' end
    if not Shift.atDepot(shift.job, Shift.position(member.src), 60) then return false, 'too_far' end
    if tour.worked then Shift.credit(shift, depot, Shift.driveSeconds(shift.job, tour.from, depot), 0) end
    Shift.payout(shift)
    Shift.work[shift.job].stop(shift)
    Shift.work[shift.job].start(shift)
    Shift.sync(shift)
    return true
end

-- Schicht am Depot beenden. abort: irgendwo abbrechen, dann ist die Kaution weg
function Shift.close(shift, member, abort)
    if shift.leader ~= member.id then return false, 'not_leader' end
    if abort then
        Shift.finish(shift, false)
        return true
    end
    local depot, vehicle = Config.Jobs[shift.job].depot.pos, Shift.vehicleCoords(shift)
    if not vehicle or distance(vehicle, depot) > 60 then return false, 'vehicle_missing' end
    if not Shift.atDepot(shift.job, Shift.position(member.src), 60) then return false, 'too_far' end
    if shift.tour and shift.tour.phase == 'return' and shift.tour.worked then
        Shift.credit(shift, depot, Shift.driveSeconds(shift.job, shift.tour.from, depot), 0)
    end
    if Shift.work[shift.job].closing then Shift.work[shift.job].closing(shift) end
    Shift.finish(shift, true)
    return true
end

-- Wer fährt, hilft mit. Es zählt nur, wenn sich das Fahrzeug wirklich bewegt.
CreateThread(function()
    while true do
        Wait(3000)
        for _, shift in pairs(Shift.all) do
            local coords = Shift.vehicleCoords(shift)
            if coords then
                if shift.lastCoords and distance(coords, shift.lastCoords, true) > 5 then
                    for _, worker in pairs(shift.members) do if Shift.drives(shift, worker.member.src) then Shift.helped(shift, worker.member) end end
                end
                shift.lastCoords = coords
            end
        end
    end
end)

AddEventHandler('rp_vehicles:server:serviceLost', function(id, reason)
    for _, shift in pairs(Shift.all) do
        if shift.vehicle == id then
            shift.vehicle = nil
            Shift.tell(shift, reason == 'wreck' and 'Dein Arbeitsfahrzeug ist zerstört. Die Schicht ist vorbei und die Kaution ist weg.'
                or 'Dein Arbeitsfahrzeug wurde abgeholt. Die Schicht ist vorbei und die Kaution ist weg.', true)
            return Shift.finish(shift, false)
        end
    end
end)
