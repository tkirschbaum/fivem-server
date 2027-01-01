-- Dienstfahrzeuge: gehören einer Firma statt einem Charakter und stehen nicht in der Datenbank.
-- Sie nutzen Tank, Schloss und Schäden wie alle anderen, verschwinden aber mit ihrem Skript oder beim Neustart.
-- rec.service = { owner, resource, def, access = { [charakterId] = true }, idleMinutes }
Service = {}

-- Negative Nummern, damit sie nie mit der Tabelle vehicles zusammenfallen. Die Uhrzeit hält sie auch nach einem Neustart eindeutig.
local nextId = -os.time()

local function characterOf(src)
    local character = Core.GetCharacter(src)
    return character and character.id
end

function Service.allowed(rec, src)
    local id = characterOf(src)
    return id ~= nil and rec.service.access[id] == true
end

function Service.allow(rec, src)
    local id = characterOf(src)
    if not id then return false, 'character_not_found' end
    rec.service.access[id] = true
    return true
end

function Service.remove(rec)
    rec.deleted = true
    Vehicles.despawn(rec)
    Vehicles.all[rec.id] = nil
    if rec.service.def.trunk then exports.rp_inventory:DeleteStash(Trunk.id(rec)) end
    return true
end

-- Zerstört, verschwunden oder zu lange herrenlos
function Service.lost(rec, reason)
    Service.remove(rec)
    TriggerEvent('rp_vehicles:server:serviceLost', rec.id, reason, rec.service.owner)
end

local function accessList(characterIds)
    local access = {}
    for _, id in ipairs(type(characterIds) == 'table' and characterIds or {}) do access[tonumber(id) or 0] = true end
    return access
end

-- Stellt ein Dienstfahrzeug auf einen freien Platz. Wartet, bis es da ist. Liefert die ID.
exports('CreateServiceVehicle', function(model, options, spot, suggestions)
    if not Vehicles.ready then return false, 'not_ready' end
    if type(model) ~= 'string' or type(options) ~= 'table' or type(options.owner) ~= 'string' or type(spot) ~= 'table' then return false, 'invalid' end
    local plate = tostring(options.plate or ''):upper()
    if #plate < 1 or #plate > 8 or not plate:match('^[A-Z0-9 ]+$') then return false, 'invalid_plate' end
    local position = Vehicles.freeSpot(spot, suggestions)
    if not position then return false, 'blocked' end
    local base = Catalog[model] or {}
    nextId = nextId - 1
    local rec = {
        id = nextId, model = model, plate = plate, lock = 1, state = 'world', props = type(options.props) == 'table' and options.props or {},
        condition = Vehicles.newCondition(), fuel = 100, idle = 0, locked = false, position = position,
        service = {
            owner = options.owner, resource = GetInvokingResource(), access = accessList(options.access), idleMinutes = tonumber(options.idleMinutes),
            def = {
                model = model, label = options.label or base.label or model, class = 'Dienstfahrzeug', type = options.type or base.type or 'automobile',
                tank = tonumber(options.tank) or base.tank or 80, trunk = options.trunk,
            },
        },
    }
    rec.busy = true -- check() lässt es bis dahin in Ruhe
    Vehicles.all[rec.id] = rec
    local called, ok, err = pcall(Vehicles.spawn, rec, position)
    rec.busy = nil
    if called and ok then return rec.id end
    Service.remove(rec)
    if not called then error(ok, 0) end
    return false, err
end)

-- Wer darf aufschließen und fahren? Ersetzt die bisherige Liste.
exports('SetServiceAccess', function(id, characterIds)
    local rec = Vehicles.all[math.tointeger(tonumber(id)) or 0]
    if not rec or not rec.service then return false, 'not_found' end
    rec.service.access = accessList(characterIds)
    if rec.driver and not Service.allowed(rec, rec.driver) then Vehicles.setDriver(rec, nil) end
    return true
end)

AddEventHandler('onResourceStop', function(resource)
    local gone = {}
    for _, rec in pairs(Vehicles.all) do if rec.service and rec.service.resource == resource then gone[#gone + 1] = rec end end
    if resource == GetCurrentResourceName() then return end -- dann räumt vehicles.lua alles weg
    for _, rec in ipairs(gone) do Service.remove(rec) end
end)
