-- Alle eigenen Fahrzeuge. Jedes gibt es genau einmal: Der Eintrag hier entscheidet, wo es ist,
-- und nur Vehicles.spawn stellt es in die Welt. Der Client liefert nie Besitz, Ort oder Zustand.
--
-- rec = { id, owner, model, plate, lock, state, props, condition, fuel, position, idle, fee, reason, locked,
--         entity, ready, driver, busy, service }          service: Dienstfahrzeug, siehe service.lua
-- state: 'garage' | 'world' (steht irgendwo) | 'impound' (Abschlepphof)
Vehicles = { all = {}, byEntity = {}, ready = false }

local TICK = 5 -- Sekunden
local NEW = { engine = 1000, body = 1000, tank = 1000, dirt = 0, tyres = {}, doors = {}, windows = {} }

local function distance(a, b, flat)
    local dx, dy, dz = a.x - b.x, a.y - b.y, flat and 0 or a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
Vehicles.distance = distance

local function round(value, digits)
    local factor = 10 ^ (digits or 0)
    return math.floor(value * factor + 0.5) / factor
end

function Vehicles.clone(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for key, inner in pairs(value) do result[key] = Vehicles.clone(inner) end
    return result
end

function Vehicles.newCondition() return Vehicles.clone(NEW) end

function Vehicles.def(rec) return rec.service and rec.service.def or Catalog[rec.model] or { model = rec.model, label = rec.model, type = 'automobile', class = 'Fahrzeug', tank = 60 } end

local function exists(rec) return rec.entity ~= nil and DoesEntityExist(rec.entity) end
Vehicles.exists = exists

-- Fahrzeug zur Netz-ID vom Client
function Vehicles.fromNet(netId)
    netId = math.tointeger(tonumber(netId))
    if not netId or netId <= 0 then return nil end
    local entity = NetworkGetEntityFromNetworkId(netId)
    return entity and entity ~= 0 and Vehicles.byEntity[entity] or nil
end

-- Lebt, spielt in der normalen Welt und steht nah genug
function Vehicles.near(src, coords, reach)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetPlayerRoutingBucket(src) ~= 0 or GetEntityHealth(ped) <= 0 then return false end
    return distance(GetEntityCoords(ped), coords) <= reach
end

function Vehicles.driverOf(rec)
    if not exists(rec) then return nil end
    local ped = GetPedInVehicleSeat(rec.entity, -1)
    if not ped or ped == 0 then return nil end
    for _, src in ipairs(Core.GetActiveSources()) do if GetPlayerPed(src) == ped then return src end end
end

local function occupants()
    local result = {}
    for _, src in ipairs(Core.GetActiveSources()) do
        local ped = GetPlayerPed(src)
        local vehicle = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
        local rec = vehicle ~= 0 and Vehicles.byEntity[vehicle]
        if rec then
            result[rec] = result[rec] or { list = {} }
            table.insert(result[rec].list, src)
            if GetPedInVehicleSeat(vehicle, -1) == ped then result[rec].driver = src end
        end
    end
    return result
end
function Vehicles.occupants(rec) return occupants()[rec] end

-- Fahrzeugzustand -----------------------------------------------------------------

local function setState(rec, key, value)
    if exists(rec) then Entity(rec.entity).state:set(key, value, true) end
end

-- Der Client, dem das Fahrzeug gerade gehört, trägt Farbe, Schäden und Kennzeichen ein.
function Vehicles.setup(rec)
    rec.token = (rec.token or 0) + 1
    rec.ready = nil
    setState(rec, 'rpSetup', { token = rec.token, plate = rec.plate, props = rec.props, condition = rec.condition })
end

function Vehicles.setFuel(rec, value)
    rec.fuel = math.max(0, math.min(100, value))
    setState(rec, 'fuel', round(rec.fuel, 1))
end

function Vehicles.setLocked(rec, locked)
    rec.locked = locked == true
    setState(rec, 'rpLocked', rec.locked)
    Storage.touch(rec)
end

function Vehicles.setDriver(rec, src)
    if rec.driver == src then return end
    rec.driver = src
    setState(rec, 'rpDriver', src or false)
end

local function merge(list, more, highest)
    local seen = {}
    for _, value in ipairs(list) do seen[value] = true end
    local added = false
    for _, value in ipairs(type(more) == 'table' and more or {}) do
        value = math.tointeger(tonumber(value))
        if value and value >= 0 and value <= highest and not seen[value] then
            seen[value], added = true, true
            list[#list + 1] = value
        end
    end
    return added
end

-- Türen, Scheiben und Reifen kennt der Client besser. Es kann nur mehr kaputtgehen, nie heilen.
function Vehicles.addDamage(rec, damage)
    local c = rec.condition
    local a = merge(c.tyres, damage.tyres, 47)
    local b = merge(c.doors, damage.doors, 6)
    local d = merge(c.windows, damage.windows, 7)
    if a or b or d then Storage.touch(rec, true) end
end

-- Liest Schäden vom Server aus. Repariert wird nur über Vehicles.repair.
local function readCondition(rec)
    if not rec.ready or GetGameTimer() < rec.ready then return end
    local entity, c = rec.entity, rec.condition
    local engine, body, tank = GetVehicleEngineHealth(entity), GetVehicleBodyHealth(entity), GetVehiclePetrolTankHealth(entity)
    if engine == 0 and body == 0 and tank == 0 then return end -- noch keine Daten
    local before = c.engine + c.body + c.tank
    c.engine = math.min(c.engine, round(engine))
    c.body = math.min(c.body, round(body))
    c.tank = math.min(c.tank, round(tank))
    c.dirt = round(GetVehicleDirtLevel(entity) or c.dirt, 1)
    if c.engine + c.body + c.tank ~= before then Storage.touch(rec, true) end
end

function Vehicles.repair(rec)
    rec.condition = Vehicles.newCondition()
    rec.wreckedFor = nil
    Vehicles.setup(rec)
    Storage.touch(rec)
end

-- Damit niemand auf einem unfahrbaren Auto sitzen bleibt. Der Rest ist Sache der Werkstatt.
function Vehicles.makeDrivable(rec, minimum)
    local c = rec.condition
    c.engine, c.body, c.tank = math.max(c.engine, minimum), math.max(c.body, minimum), math.max(c.tank, 700)
    c.tyres = {}
end

-- Welt ----------------------------------------------------------------------------

function Vehicles.spawn(rec, position)
    if rec.entity or rec.spawning or rec.deleted then return false, 'already_out' end
    rec.spawning = true
    local def = Vehicles.def(rec)
    local entity = CreateVehicleServerSetter(joaat(rec.model), def.type, position.x + 0.0, position.y + 0.0, position.z + 0.0, (position.h or 0) + 0.0)
    local deadline = GetGameTimer() + 3000
    while entity and entity ~= 0 and not DoesEntityExist(entity) and GetGameTimer() < deadline do Wait(0) end
    rec.spawning = nil
    if not entity or entity == 0 or not DoesEntityExist(entity) then return false, 'spawn_failed' end
    SetEntityOrphanMode(entity, 2) -- bleibt stehen, auch wenn niemand in der Nähe ist
    rec.entity, rec.driver, rec.wreckedFor = entity, nil, nil
    rec.position = { x = round(position.x, 2), y = round(position.y, 2), z = round(position.z, 2), h = round(position.h or 0, 1) }
    Vehicles.byEntity[entity] = rec
    local state = Entity(entity).state
    state:set('rpVehicle', { id = rec.id, plate = rec.plate, label = def.label, trunk = def.trunk ~= nil, service = rec.service ~= nil, trailer = def.type == 'trailer' }, true)
    state:set('rpLocked', rec.locked == true, true)
    state:set('rpDriver', false, true)
    state:set('fuel', round(rec.fuel, 1), true)
    Vehicles.setup(rec)
    return true
end

function Vehicles.despawn(rec)
    local entity = rec.entity
    if not entity then return end
    if Trunk then Trunk.close(rec) end
    rec.entity, rec.ready, rec.driver = nil, nil, nil
    Vehicles.byEntity[entity] = nil
    if DoesEntityExist(entity) then DeleteEntity(entity) end
end

local function changeState(rec, state)
    rec.state, rec.idle = state, 0
    Storage.touch(rec)
    TriggerEvent('rp_vehicles:server:stateChanged', rec.id, state)
end

-- Stellt ein Fahrzeug aus Garage oder Abschlepphof in die Welt.
function Vehicles.release(rec, position)
    local ok, err = Vehicles.spawn(rec, position)
    if not ok then return false, err end
    rec.locked, rec.fee, rec.reason = false, nil, nil
    changeState(rec, 'world')
    return true
end

function Vehicles.store(rec)
    if exists(rec) then readCondition(rec) end
    Vehicles.despawn(rec)
    rec.locked, rec.fee, rec.reason = false, nil, nil
    changeState(rec, 'garage')
end

function Vehicles.impound(rec, reason, fee)
    if rec.service then return Service.lost(rec, reason) end
    if exists(rec) then readCondition(rec) end
    Vehicles.despawn(rec)
    rec.locked, rec.reason, rec.fee = false, reason, fee or (reason == 'wreck' and Config.WreckFee or Config.ImpoundFee)
    changeState(rec, 'impound')
    local src = Core.GetSourceByCharacterId(rec.owner)
    if src and reason ~= 'called' then
        TriggerClientEvent('rp_inventory:client:notice', src, { text = ('%s (%s) steht jetzt auf dem Abschlepphof.'):format(Vehicles.def(rec).label, rec.plate) })
    end
end

-- Regelmäßig: Position, Tank, Schäden und Standzeit ------------------------------------

local function useFuel(rec, meters)
    local used = meters / (Config.RangeKm * 1000) * 100 + TICK / (Config.IdleHours * 3600) * 100
    Vehicles.setFuel(rec, rec.fuel - used)
end

-- Fahrzeug verschwunden oder durch den Boden gefallen: an der letzten Stelle neu hinstellen
local function restore(rec)
    Vehicles.despawn(rec)
    rec.restored = (rec.restored or 0) + 1
    if rec.restored > 3 then
        rec.restored = nil
        return Vehicles.impound(rec, 'lost')
    end
    Vehicles.spawn(rec, rec.position)
end

local function check(rec, inside)
    if not Vehicles.ready or rec.state ~= 'world' or rec.spawning or rec.busy then return end
    if not exists(rec) then return restore(rec) end

    readCondition(rec)
    if rec.condition.engine <= -3900 then
        rec.wreckedFor = (rec.wreckedFor or 0) + TICK
        if rec.wreckedFor >= Config.WreckMinutes * 60 then return Vehicles.impound(rec, 'wreck') end
    end

    local now, old = GetEntityCoords(rec.entity), rec.position
    local moved = distance(now, old)
    if inside then
        rec.idle, rec.restored = 0, nil
        if inside.driver and inside.driver == rec.driver then
            useFuel(rec, math.min(moved, TICK * 120))
            Storage.touch(rec, true)
        end
    else
        if old.z - now.z > 10 and distance(now, old, true) < 5 then return restore(rec) end
        -- In einem Auflieger sitzt nie jemand. Solange er gezogen wird, ist er nicht abgestellt.
        if Vehicles.def(rec).type == 'trailer' and moved > 5 then rec.idle, rec.restored = 0, nil end
        rec.idle = rec.idle + TICK / 60
        if rec.idle >= (rec.service and rec.service.idleMinutes or Config.TowAfterMinutes) then return Vehicles.impound(rec, 'parked') end
        if math.floor(rec.idle / 5) ~= math.floor((rec.idle - TICK / 60) / 5) then Storage.touch(rec, true) end
    end
    if not inside or inside.driver ~= rec.driver then Vehicles.setDriver(rec, nil) end
    if moved > 0.2 then
        rec.position = { x = round(now.x, 2), y = round(now.y, 2), z = round(now.z, 2), h = round(GetEntityHeading(rec.entity), 1) }
        Storage.touch(rec, true)
    end
end

-- Überbleibsel eines abgestürzten Skripts und alles, was sich fälschlich als eigenes Fahrzeug ausgibt
local function removeStrays()
    for _, entity in ipairs(GetAllVehicles()) do
        if not Vehicles.byEntity[entity] and DoesEntityExist(entity) and Entity(entity).state.rpVehicle then
            local expected = false
            for _, rec in pairs(Vehicles.all) do expected = expected or rec.spawning end
            if not expected then DeleteEntity(entity) end
        end
    end
end

local function number(value, default) return tonumber(value) or default end

local function build(row)
    local decoded, data = pcall(json.decode, row.data)
    if not decoded or type(data) ~= 'table' then
        print(('^1[rp_vehicles] Fahrzeug %s ist beschädigt und wird übersprungen.^7'):format(row.id))
        return nil
    end
    local condition = Vehicles.newCondition()
    for key, value in pairs(type(data.condition) == 'table' and data.condition or {}) do condition[key] = value end
    return {
        id = row.id, owner = row.character_id, model = row.model, plate = row.plate, lock = row.lock_version, state = row.state,
        props = data.props or {}, condition = condition, fuel = number(data.fuel, 100), position = data.position, idle = number(data.idle, 0),
        fee = data.fee, reason = data.reason, locked = data.locked == true,
    }
end
Vehicles.build = build

CreateThread(function()
    local rows = Storage.start()
    removeStrays()
    local count, outside = 0, 0
    for _, row in ipairs(rows) do
        local rec = build(row)
        if rec then
            count = count + 1
            Vehicles.all[rec.id] = rec
            if rec.state == 'world' then
                if rec.position then
                    outside = outside + 1
                    Vehicles.spawn(rec, rec.position) -- klappt es nicht, versucht check() es wieder
                else
                    rec.state, rec.fee = 'impound', Config.ImpoundFee
                    Storage.touch(rec)
                end
            end
        end
    end
    Vehicles.ready = true
    Storage.loop()
    print(('^5[rp_vehicles]^7 ^2Bereit.^7 %d Fahrzeuge, davon %d draußen.'):format(count, outside))

    local round_ = 0
    while true do
        Wait(TICK * 1000)
        local inside = occupants()
        local list = {}
        for _, rec in pairs(Vehicles.all) do list[#list + 1] = rec end -- beim Abschleppen ändert sich nichts an der Liste, beim Kauf schon
        for _, rec in ipairs(list) do
            local ok, err = pcall(check, rec, inside[rec])
            if not ok then print(('^1[rp_vehicles] Fahrzeug %d: %s^7'):format(rec.id, tostring(err))) end
        end
        round_ = round_ + 1
        if round_ % 12 == 0 then removeStrays() end
    end
end)

-- Vom Client, dem das Fahrzeug gerade gehört
RegisterNetEvent('rp_vehicles:server:applied', function(netId, token)
    local src, rec = source, Vehicles.fromNet(netId)
    if not rec or rec.token ~= token or rec.ready or NetworkGetEntityOwner(rec.entity) ~= src then return end
    rec.ready = GetGameTimer() + 3000 -- bis dahin sind die Werte sicher beim Server
    setState(rec, 'rpSetup', false)
end)

RegisterNetEvent('rp_vehicles:server:damage', function(netId, damage)
    local src, rec = source, Vehicles.fromNet(netId)
    if not rec or not rec.ready or type(damage) ~= 'table' or NetworkGetEntityOwner(rec.entity) ~= src then return end
    Vehicles.addDamage(rec, damage)
end)

local function shutdown()
    for _, rec in pairs(Vehicles.all) do if exists(rec) then pcall(readCondition, rec) end end
    Storage.flushNow()
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    shutdown()
    Vehicles.ready = false
    for entity in pairs(Vehicles.byEntity) do if DoesEntityExist(entity) then DeleteEntity(entity) end end
end)
AddEventHandler('txAdmin:events:serverShuttingDown', shutdown)
