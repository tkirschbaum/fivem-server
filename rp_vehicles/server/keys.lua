-- Schlüssel sind Items (keys). Es zählt nur, was der Spieler wirklich bei sich hat.
Keys = {}

function Keys.has(src, rec)
    if rec.service then return Service.allowed(rec, src) end
    for _, item in ipairs(exports.rp_inventory:GetItems(src, 'keys') or {}) do
        if tonumber(item.meta.vehicle) == rec.id and tonumber(item.meta.lock) == rec.lock then return true end
    end
    return false
end

function Keys.give(src, rec)
    if rec.service then return Service.allow(rec, src) end
    return exports.rp_inventory:AddItem(src, 'keys', 1, { vehicle = rec.id, lock = rec.lock, plate = rec.plate, model = Vehicles.def(rec).label })
end

-- Alte Schlüssel passen danach nicht mehr.
function Keys.changeLock(rec)
    rec.lock = rec.lock + 1
    Storage.touch(rec)
end

Core.RegisterCallback('rp_vehicles:lock', function(src, netId)
    local rec = Vehicles.fromNet(netId)
    if not rec or rec.busy or not Vehicles.near(src, GetEntityCoords(rec.entity), 12.0) then return false, 'not_found' end
    if not Keys.has(src, rec) then return false, 'no_key' end
    Vehicles.setLocked(rec, not rec.locked)
    TriggerClientEvent('rp_vehicles:client:blink', -1, netId, rec.locked)
    return true, rec.locked
end)

-- Der Fahrer will den Motor starten.
Core.RegisterCallback('rp_vehicles:drive', function(src, netId)
    local rec = Vehicles.fromNet(netId)
    if not rec then return false, 'not_found' end
    local deadline = GetGameTimer() + 2000 -- der Server sieht das Einsteigen etwas später
    while Vehicles.driverOf(rec) ~= src do
        if GetGameTimer() > deadline or not Vehicles.exists(rec) then return false, 'not_driver' end
        Wait(100)
    end
    if rec.busy then return false, 'busy' end
    if not Keys.has(src, rec) then return false, 'no_key' end
    Vehicles.setDriver(rec, src)
    return true
end)
