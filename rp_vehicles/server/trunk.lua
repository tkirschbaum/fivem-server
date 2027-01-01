-- Kofferraum: ein Lager in rp_inventory. Offen nur, solange das Fahrzeug steht und aufgeschlossen ist.
Trunk = {}
local viewers = {} -- [src] = { rec, coords }

local function stashId(rec) return 'kofferraum:' .. rec.id end

local function sync(rec)
    local open = false
    for _, view in pairs(viewers) do open = open or view.rec == rec end
    if Vehicles.exists(rec) then Entity(rec.entity).state:set('rpTrunk', open, true) end
end

local function stop(src, shut)
    local view = viewers[src]
    if not view then return end
    viewers[src] = nil
    if shut and exports.rp_inventory:GetOpenStash(src) == stashId(view.rec) then exports.rp_inventory:CloseInventory(src) end
    sync(view.rec)
end

function Trunk.close(rec)
    for src, view in pairs(viewers) do if view.rec == rec then stop(src, true) end end
end

function Trunk.id(rec) return stashId(rec) end

Core.RegisterCallback('rp_vehicles:trunk', function(src, netId)
    local rec = Vehicles.fromNet(netId)
    if not rec or rec.busy then return false, 'not_found' end
    local def, coords = Vehicles.def(rec), GetEntityCoords(rec.entity)
    if not def.trunk then return false, 'no_trunk' end
    if not Vehicles.near(src, coords, 6.0) or GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return false, 'too_far' end
    if rec.locked then return false, 'locked' end
    local ok, err = exports.rp_inventory:OpenStash(src, stashId(rec), {
        label = 'Kofferraum ' .. rec.plate, slots = def.trunk.slots, maxWeight = def.trunk.weight, coords = GetEntityCoords(GetPlayerPed(src)), reach = 2.5,
    })
    if not ok then return false, err end
    -- OpenStash wartet auf die Datenbank. In der Zeit kann das Fahrzeug weg oder zu sein.
    if not Vehicles.exists(rec) or rec.locked or rec.busy then
        exports.rp_inventory:CloseInventory(src)
        return false, 'not_found'
    end
    viewers[src] = { rec = rec, coords = coords }
    sync(rec)
    return true
end)

CreateThread(function()
    while true do
        Wait(500)
        for src, view in pairs(viewers) do
            local rec = view.rec
            if not GetPlayerName(src) or exports.rp_inventory:GetOpenStash(src) ~= stashId(rec) then
                stop(src)
            elseif rec.locked or not Vehicles.exists(rec) or Vehicles.distance(GetEntityCoords(rec.entity), view.coords) > 1.0 then
                stop(src, true)
            end
        end
    end
end)
