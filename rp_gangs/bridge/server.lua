GangBridge = {}

function GangBridge.callback(name, handler) Core.RegisterCallback('rp_gangs:' .. name, handler) end
function GangBridge.ready() return Core.IsReady() end
function GangBridge.character(src) return Core.GetCharacter(src) end
function GangBridge.player(src) return Core.GetPlayer(src) end
function GangBridge.activeSources() return Core.GetActiveSources() end
function GangBridge.sourceFor(characterId) return Core.GetSourceByCharacterId(characterId) end
function GangBridge.onSpawn(handler) AddEventHandler('rp_characters:server:spawned', handler) end
function GangBridge.onUnload(handler) AddEventHandler('rp_core:server:characterUnloaded', handler) end
function GangBridge.admin(src) return IsPlayerAceAllowed(src, GangRules.adminAce) end

function GangBridge.notice(src, message, isError)
    TriggerClientEvent('rp_inventory:client:notice', src, { text = message, error = isError == true })
end

function GangBridge.canAct(src)
    local ped = GetPlayerPed(src)
    return ped ~= 0 and GetEntityHealth(ped) > 0 and not exports.rp_inventory:IsRestrained(src)
end

function GangBridge.position(src)
    local ped = GetPlayerPed(src)
    if ped == 0 then return end
    return GetEntityCoords(ped)
end

function GangBridge.openStash(src, id, options) return exports.rp_inventory:OpenStash(src, id, options) end
function GangBridge.closeStash(src, prefix)
    local id = exports.rp_inventory:GetOpenStash(src)
    if type(id) == 'string' and id:sub(1, #prefix) == prefix then
        exports.rp_inventory:CloseInventory(src)
    end
end

function GangBridge.model(model)
    if not exports.rp_vehicles:IsReady() then return false end
    local catalog = exports.rp_vehicles:GetCatalog()
    return type(catalog) == 'table' and catalog[model] ~= nil
end
function GangBridge.vehicle(id) return exports.rp_vehicles:GetVehicle(id) end
function GangBridge.spawnVehicle(model, options, site)
    return exports.rp_vehicles:CreateServiceVehicle(model, options, site, {})
end
function GangBridge.setVehicleAccess(id, ids) return exports.rp_vehicles:SetServiceAccess(id, ids) end
function GangBridge.setVehicleFuel(id, fuel) return exports.rp_vehicles:SetFuel(id, fuel) end
function GangBridge.removeVehicle(id) return exports.rp_vehicles:DeleteVehicle(id) end
function GangBridge.onVehicleLost(handler) AddEventHandler('rp_vehicles:server:serviceLost', handler) end

GangBridge.db = {
    query = function(sql, values) return MySQL.query.await(sql, values) end,
    one = function(sql, values) return MySQL.single.await(sql, values) end,
    scalar = function(sql, values) return MySQL.scalar.await(sql, values) end,
    insert = function(sql, values) return MySQL.insert.await(sql, values) end,
    update = function(sql, values) return MySQL.update.await(sql, values) end,
    transaction = function(statements) return MySQL.transaction.await(statements) end,
    ready = function(handler) MySQL.ready(handler) end,
}
