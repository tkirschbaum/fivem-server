local db, rules, security = GangDB, GangRules, GangSecurity
local statement = db.statement
GangGarage = { out = {} }

local function access(gangId)
    local ids = {}
    for _, row in ipairs(db.query([[
        SELECT m.character_id FROM gang_members m JOIN gang_gangs g ON g.id = m.gang_id
        LEFT JOIN gang_permissions p ON p.rank_id = m.rank_id AND p.permission = 'garage'
        WHERE m.gang_id = ? AND g.status = 'active' AND (m.character_id = g.leader_id OR p.permission IS NOT NULL)
    ]], { gangId })) do
        ids[#ids + 1] = row.character_id
    end
    return ids
end

function GangGarage.refresh(gangId)
    local ids
    for _, vehicle in pairs(GangGarage.out) do
        if vehicle.gangId == gangId then
            ids = ids or access(gangId)
            GangBridge.setVehicleAccess(vehicle.runtime, ids)
        end
    end
end

local function site(gangId)
    local hq = db.one('SELECT site, level FROM gang_headquarters WHERE gang_id = ?', { gangId })
    local config = hq and rules.headquarters[hq.site]
    return config and config.garage, hq and hq.level
end

function GangGarage.snapshot(gangId)
    local garage = site(gangId)
    local vehicles = db.query('SELECT id, model, purchased_at, fuel FROM gang_vehicles WHERE gang_id = ? ORDER BY id', { gangId })
    for _, vehicle in ipairs(vehicles) do vehicle.out = GangGarage.out[vehicle.id] ~= nil end
    return { garage = garage, vehicles = vehicles, catalog = rules.garage.models, level = rules.garage.level,
        history = db.query([[
            SELECT * FROM gang_activity_logs WHERE gang_id = ? AND action IN ('fleet_buy','fleet_out','fleet_in','fleet_lost')
            ORDER BY id DESC LIMIT 25
        ]], { gangId }) }
end

security.register('fleet_buy', 'garage', function(ctx, data)
    local key = security.text(data.model, 1, 32)
    local config = rules.garage.models[key]
    if not config or not GangBridge.model(key) then return false, 'not_found' end
    local gangId = ctx.member.gang_id
    local garage, hqLevel = site(gangId)
    if not garage then return false, 'not_found' end
    if GangProgress.level(ctx.member.xp) < rules.garage.level then return false, 'level' end
    if db.scalar('SELECT COUNT(*) FROM gang_vehicles WHERE gang_id = ?', { gangId }) >= garage.capacity + hqLevel - 1 then
        return false, 'limit'
    end
    if ctx.member.balance < config.price then return false, 'funds' end
    local changes = {
        statement('INSERT INTO gang_vehicles (gang_id, model, purchased_at) VALUES (?, ?, ?)', { gangId, key, os.time() }),
        db.log(gangId, ctx.char.id, 'fleet_buy', key),
    }
    GangEconomy.book(changes, gangId, ctx.char.id, -config.price, 'fleet_buy', key)
    return db.commit(changes)
end)

security.register('fleet_out', 'garage', function(ctx, data)
    local key = security.int(data.id, 1, 2147483647)
    if not key then return false, 'invalid' end
    local gangId = ctx.member.gang_id
    local garage = site(gangId)
    if not garage then return false, 'not_found' end
    if not security.near(ctx.src, garage.pos, garage.reach) then return false, 'distance' end
    local row = db.one('SELECT model, fuel FROM gang_vehicles WHERE gang_id = ? AND id = ?', { gangId, key })
    if not row or not rules.garage.models[row.model] or not GangBridge.model(row.model) then return false, 'not_found' end
    if GangGarage.out[key] then return false, 'already_pending' end
    if key > 999999 then return false, 'limit' end
    local ids = access(gangId)
    if not security.sameCharacter(ctx) or not security.near(ctx.src, garage.pos, garage.reach) then return false, 'distance' end
    local pos = garage.pos
    local id, err = GangBridge.spawnVehicle(row.model, {
        owner = 'rp_gangs:' .. gangId, label = rules.garage.models[row.model].label,
        plate = ('RG%06d'):format(key), access = ids, idleMinutes = rules.garage.idleMinutes,
    }, { pos = pos, spots = { { x = pos.x, y = pos.y, z = pos.z, h = pos.heading } } })
    if not id then return false, err end
    if not security.sameCharacter(ctx) or not security.near(ctx.src, garage.pos, garage.reach) then
        GangBridge.removeVehicle(id)
        return false, 'distance'
    end
    GangGarage.out[key] = { gangId = gangId, runtime = id }
    GangBridge.setVehicleFuel(id, tonumber(row.fuel) or 100)
    local ok, dbError = db.commit({ db.log(gangId, ctx.char.id, 'fleet_out', tostring(key)) })
    if not ok then
        GangBridge.removeVehicle(id)
        GangGarage.out[key] = nil
    end
    return ok, dbError
end)

security.register('fleet_in', 'garage', function(ctx, data)
    local key = security.int(data.id, 1, 2147483647)
    local record = key and GangGarage.out[key]
    local gangId = ctx.member.gang_id
    if not record or record.gangId ~= gangId then return false, 'not_found' end
    local garage = site(gangId)
    if not garage or not security.near(ctx.src, garage.pos, garage.reach) then return false, 'distance' end
    local vehicle = GangBridge.vehicle(record.runtime)
    if not vehicle or not vehicle.entity then return false, 'not_found' end
    local pos = GetEntityCoords(vehicle.entity)
    if (pos.x - garage.pos.x)^2 + (pos.y - garage.pos.y)^2 + (pos.z - garage.pos.z)^2 > garage.reach^2 then
        return false, 'distance'
    end
    for _, src in ipairs(GetPlayers()) do
        if GetVehiclePedIsIn(GetPlayerPed(tonumber(src)), false) == vehicle.entity then return false, 'vehicle_occupied' end
    end
    local removed, err = GangBridge.removeVehicle(record.runtime)
    if not removed then return false, err end
    GangGarage.out[key] = nil
    return db.commit({
        statement('UPDATE gang_vehicles SET fuel = ? WHERE gang_id = ? AND id = ?', { vehicle.fuel, gangId, key }),
        db.log(gangId, ctx.char.id, 'fleet_in', tostring(key)),
    })
end)

GangBridge.onVehicleLost(function(runtime, reason)
    for key, vehicle in pairs(GangGarage.out) do
        if vehicle.runtime == runtime then
            GangGarage.out[key] = nil
            if db.online then db.commit({ db.log(vehicle.gangId, 0, 'fleet_lost', tostring(key) .. '/' .. reason) }) end
            return
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == 'rp_vehicles' then GangGarage.out = {} end
end)
