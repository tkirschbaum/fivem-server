-- Für andere Skripte, siehe README.md. Fehler kommen als false, 'fehlercode'.
local function find(id) return Vehicles.ready and Vehicles.all[math.tointeger(tonumber(id)) or 0] or nil end

local function public(rec)
    local def = Vehicles.def(rec)
    return {
        id = rec.id, characterId = rec.owner, model = rec.model, label = def.label, class = def.class, plate = rec.plate, state = rec.state,
        locked = rec.locked, fuel = rec.fuel, service = rec.service and rec.service.owner or nil, position = Vehicles.clone(rec.position), condition = Vehicles.clone(rec.condition), props = Vehicles.clone(rec.props),
        entity = Vehicles.exists(rec) and rec.entity or nil,
    }
end

local function each(name, fn)
    exports(name, function(id, ...)
        local rec = find(id)
        if not rec then return false, 'not_found' end
        return fn(rec, ...)
    end)
end

local LETTERS = 'ABCDEFGHJKLMNPRSTUVWXYZ'
local function randomPlate()
    local function letter() local i = math.random(#LETTERS) return LETTERS:sub(i, i) end
    return ('%02d%s%s%s%03d'):format(math.random(10, 99), letter(), letter(), letter(), math.random(0, 999))
end

local COLOURS = { 0, 1, 4, 5, 27, 34, 49, 64, 70, 88, 99, 111 }

-- Neues Fahrzeug in der Garage, mit Schlüssel, falls der Besitzer da ist. Liefert die ID.
local function create(characterId, model, options)
    characterId, options = math.tointeger(tonumber(characterId)), options or {}
    if not Vehicles.ready then return false, 'not_ready' end
    if not characterId then return false, 'invalid' end
    if not Catalog[model] then return false, 'unknown_model' end
    local plate = options.plate and tostring(options.plate):upper()
    if plate and (#plate > 8 or not plate:match('^[A-Z0-9 ]+$')) then return false, 'invalid_plate' end
    local colour = COLOURS[math.random(#COLOURS)]
    local rec = {
        owner = characterId, model = model, lock = 1, state = 'garage', condition = Vehicles.newCondition(), fuel = 100, idle = 0, locked = false,
        props = type(options.props) == 'table' and Vehicles.clone(options.props) or { color1 = colour, color2 = colour },
    }
    for _ = 1, 10 do
        rec.plate = plate or randomPlate()
        local ok, result = Storage.insert(characterId, model, rec.plate, rec)
        local id = ok and math.tointeger(tonumber(result))
        if id then
            rec.id = id
            Vehicles.all[id] = rec
            local src = Core.GetSourceByCharacterId(characterId)
            if src and not options.noKey then Keys.give(src, rec) end
            TriggerEvent('rp_vehicles:server:created', id, characterId)
            return id
        end
        if not tostring(result):lower():find('duplicate') then
            print('^1[rp_vehicles] Fahrzeug nicht angelegt: ' .. tostring(result) .. '^7')
            return false, 'database_error'
        end
        if plate then return false, 'plate_taken' end
    end
    return false, 'database_error'
end

local function remove(rec)
    if rec.service then return Service.remove(rec) end
    if rec.busy then return false, 'busy' end
    rec.busy = true
    local ok = Storage.delete(rec.id)
    rec.busy = nil
    if not ok then return false, 'database_error' end
    rec.deleted = true
    Vehicles.despawn(rec)
    Vehicles.all[rec.id] = nil
    Storage.forget(rec)
    exports.rp_inventory:DeleteStash(Trunk.id(rec))
    TriggerEvent('rp_vehicles:server:deleted', rec.id)
    return true
end

exports('IsReady', function() return Vehicles.ready end)
exports('GetCatalog', function() return Catalog end)
exports('CreateVehicle', create)

exports('GetVehicles', function(characterId)
    local list = {}
    for _, rec in pairs(Vehicles.all) do if rec.owner == tonumber(characterId) then list[#list + 1] = public(rec) end end
    return list
end)
exports('GetVehicleByPlate', function(plate)
    for _, rec in pairs(Vehicles.all) do if rec.plate == plate then return public(rec) end end
    return false, 'not_found'
end)
-- Für die Polizei: zugelassene Fahrzeuge nach Kennzeichen oder Modell, neueste zuerst. Ohne Text die letzten.
exports('FindVehicles', function(text, limit)
    text = tostring(text or ''):upper():gsub('%s', '')
    local ids, list = {}, {}
    for id, rec in pairs(Vehicles.all) do
        if not rec.service and (rec.plate:gsub('%s', ''):find(text, 1, true) or Vehicles.def(rec).label:upper():gsub('%s', ''):find(text, 1, true)) then ids[#ids + 1] = id end
    end
    table.sort(ids, function(a, b) return a > b end)
    for index = 1, math.min(#ids, math.tointeger(limit) or 30) do list[index] = public(Vehicles.all[ids[index]]) end
    return list
end)
exports('GetVehicleByEntity', function(entity)
    local rec = Vehicles.byEntity[entity]
    if not rec then return false, 'not_found' end
    return public(rec)
end)

each('GetVehicle', public)
each('HasKey', function(rec, src) return Keys.has(src, rec) end)
each('GiveKey', function(rec, src) return Keys.give(src, rec) end)
each('ChangeLock', function(rec) Keys.changeLock(rec) return true end)
each('SetLocked', function(rec, locked) Vehicles.setLocked(rec, locked) return true end)
each('SetFuel', function(rec, value)
    value = tonumber(value)
    if not value or value ~= value then return false, 'invalid' end
    Vehicles.setFuel(rec, value)
    Storage.touch(rec)
    return true
end)
each('Repair', function(rec) Vehicles.repair(rec) return true end)
each('SetProperties', function(rec, props)
    if type(props) ~= 'table' then return false, 'invalid' end
    for key, value in pairs(props) do rec.props[key] = value end
    Vehicles.setup(rec)
    Storage.touch(rec)
    return true
end)
each('Impound', function(rec, reason, fee)
    if rec.busy or rec.spawning then return false, 'busy' end
    if rec.state == 'impound' then return false, 'already_impounded' end
    fee = math.tointeger(tonumber(fee or Config.ImpoundFee))
    if not fee or fee < 0 then return false, 'invalid' end
    Vehicles.impound(rec, type(reason) == 'string' and reason:sub(1, 60) or 'parked', fee)
    return true
end)
-- Neuer Besitzer. Das Schloss wird getauscht, neue Schlüssel gibt GiveKey.
each('Transfer', function(rec, characterId)
    characterId = math.tointeger(tonumber(characterId))
    if not characterId or rec.service then return false, 'invalid' end
    if rec.busy then return false, 'busy' end
    rec.busy = true
    local ok, found = Storage.db('scalar', 'SELECT id FROM characters WHERE id = ? AND deleted_at IS NULL', { characterId })
    rec.busy = nil
    if not ok then return false, 'database_error' end
    if not found then return false, 'character_not_found' end
    rec.owner = characterId
    Keys.changeLock(rec)
    return true
end)
each('DeleteVehicle', remove)

-- Admin-Befehle --------------------------------------------------------------------

local function command(name, fn)
    RegisterCommand(name, function(src, args)
        fn(args, function(text)
            if src == 0 then return print('[rp_vehicles] ' .. text) end
            TriggerClientEvent('chat:addMessage', src, { args = { 'Fahrzeuge', text } })
        end)
    end, true)
end

command('auto', function(args, reply)
    local target, model = tonumber(args[1]), tostring(args[2] or ''):lower()
    if not target or not Catalog[model] then
        local names = {}
        for name in pairs(Catalog) do names[#names + 1] = name end
        table.sort(names)
        return reply('/auto <SpielerID> <Modell>. Modelle: ' .. table.concat(names, ', '))
    end
    local character = Core.GetCharacter(target)
    if not character then return reply('Dieser Spieler hat gerade keinen Charakter geladen.') end
    local id, err = create(character.id, model)
    if not id then return reply('Fehler: ' .. tostring(err)) end
    local rec = Vehicles.all[id]
    reply(('%s mit Kennzeichen %s steht für %s in der Garage.%s'):format(Catalog[model].label, rec.plate, character.name,
        Keys.has(target, rec) and '' or ' Für den Schlüssel war kein Platz, in der Garage gibt es Ersatz.'))
end)

command('autoweg', function(args, reply)
    local plate = table.concat(args, ' '):upper()
    for _, rec in pairs(Vehicles.all) do
        if rec.plate == plate then
            local ok, err = remove(rec)
            return reply(ok and (plate .. ' gelöscht.') or ('Fehler: ' .. err))
        end
    end
    reply('/autoweg <Kennzeichen>. Dieses Kennzeichen gibt es nicht.')
end)
