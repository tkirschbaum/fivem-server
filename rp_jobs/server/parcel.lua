-- Paketbote: Paket aus dem Transporter holen, zur Haustür bringen.
local SETTINGS = Config.Jobs.parcel
local ITEM = 'parcel'

-- Entfernt Pakete. keep(item): dieses behalten
local function removeParcels(src, keep)
    for _, item in ipairs(exports.rp_inventory:GetItems(src, ITEM) or {}) do
        if not keep or not keep(item) then exports.rp_inventory:RemoveItemById(src, item.id) end
    end
end

Shift.work.parcel = {
    start = function(shift) Shift.startTour(shift, Places.Doors) end,
    stop = function(shift) for _, worker in pairs(shift.members) do removeParcels(worker.member.src) end end,
    skipped = function(shift) for _, worker in pairs(shift.members) do removeParcels(worker.member.src) end end,
    left = function(_, member) if GetPlayerName(member.src) then removeParcels(member.src) end end,
    view = function(shift)
        local tour = shift.tour
        return { phase = tour.phase, index = tour.index, total = #tour.stops, target = Shift.stop(shift) or SETTINGS.depot.pos }
    end,
}

local function current(member)
    local shift = Shift.of(member.id)
    if not shift or shift.job ~= 'parcel' then return nil end
    return shift, Shift.stop(shift)
end

Work.on('parcel:take', function(member)
    local shift, stop = current(member)
    if not stop then return false, 'no_stop' end
    local coords, vehicle = Shift.onFoot(member.src), Shift.vehicleCoords(shift)
    if not coords or not vehicle or Shift.distance(coords, vehicle) > 8.0 then return false, 'too_far' end
    if Shift.distance(vehicle, stop, true) > 150 then return false, 'vehicle_far' end
    local tour, index = shift.tour, shift.tour.index
    -- Ein altes Paket zählt nicht mehr. Für jede Adresse gibt es immer nur eines.
    for _, worker in pairs(shift.members) do removeParcels(worker.member.src) end
    if exports.rp_inventory:GetItemCount(member.src, ITEM) > 0 then return false, 'hands_full' end
    local ok, err = exports.rp_inventory:AddItem(member.src, ITEM, 1, { tour = tour.id, stop = index })
    if not ok then return false, err end
    Shift.helped(shift, member)
    return true
end)

Work.on('parcel:deliver', function(member)
    local shift, stop = current(member)
    if not stop then return false, 'no_stop' end
    local coords = Shift.onFoot(member.src)
    if not coords or Shift.distance(coords, stop, true) > 4.0 or math.abs(coords.z - stop.z) > 4.0 then return false, 'too_far' end
    local tour = shift.tour
    for _, item in ipairs(exports.rp_inventory:GetItems(member.src, ITEM) or {}) do
        if item.meta.tour == tour.id and item.meta.stop == tour.index then
            if not exports.rp_inventory:RemoveItemById(member.src, item.id) then return false, 'no_parcel' end
            Shift.helped(shift, member)
            Shift.nextStop(shift, SETTINGS.handling, 1)
            Shift.sync(shift)
            return true
        end
    end
    return false, 'no_parcel'
end)

-- Wer ein Paket hat, trägt es sichtbar. Auch, wenn er es irgendwo aufgehoben hat.
local carrying = {}
local function check(src)
    local has = (exports.rp_inventory:GetItemCount(src, ITEM) or 0) > 0
    if carrying[src] == has or not has and not carrying[src] then return end
    carrying[src] = has
    TriggerClientEvent('rp_jobs:client:carry', src, has and 'parcel' or false)
end
AddEventHandler('rp_inventory:server:changed', check)
AddEventHandler('playerDropped', function() carrying[source] = nil end)
AddEventHandler('rp_core:server:characterUnloaded', function(src) carrying[src] = nil end)

-- Reste einer alten Tour, z. B. nach einem Absturz
AddEventHandler('rp_inventory:server:loaded', function(src)
    local member = Jobs.of(src)
    local shift = member and Shift.of(member.id)
    if not shift then removeParcels(src) end
    check(src)
end)
