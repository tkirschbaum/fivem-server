-- Müllabfuhr: Säcke aus den Tonnen am Halt holen und in den Müllwagen werfen.
-- Welche Tonnen es gibt, weiß nur der Client. Der Server prüft Ort, Abstand, Menge und Zeit.
local SETTINGS = Config.Jobs.trash

Shift.work.trash = {
    start = function(shift) Shift.startTour(shift, Places.Bins) end,
    stop = function() end,
    view = function(shift, worker)
        local tour, stop = shift.tour, Shift.stop(shift)
        return {
            phase = tour.phase, index = tour.index, total = #tour.stops, target = stop or SETTINGS.depot.pos, radius = stop and SETTINGS.radius or nil,
            done = stop and (stop.done or 0) or nil, need = stop and SETTINGS.bags or nil, used = stop and stop.bins or nil, perBin = SETTINGS.perBin,
            carrying = shift.carry[worker.member.id] ~= nil,
        }
    end,
}

local function current(member)
    local shift = Shift.of(member.id)
    if not shift or shift.job ~= 'trash' then return nil end
    return shift, Shift.stop(shift)
end

local function carried(shift)
    local count = 0
    for _ in pairs(shift.carry) do count = count + 1 end
    return count
end

Work.on('trash:grab', function(member, x, y, z)
    local shift, stop = current(member)
    if not stop then return false, 'no_stop' end
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if not x or not y or not z or x ~= x or y ~= y or z ~= z then return false, 'invalid_data' end
    local bin, coords = { x = x, y = y, z = z }, Shift.onFoot(member.src)
    if not coords or Shift.distance(coords, bin) > 4.0 or Shift.distance(bin, stop, true) > SETTINGS.radius then return false, 'too_far' end
    if shift.carry[member.id] then return false, 'hands_full' end
    if (stop.done or 0) + carried(shift) >= SETTINGS.bags then return false, 'enough_bags' end
    stop.bins = stop.bins or {}
    local entry
    for _, other in ipairs(stop.bins) do if Shift.distance(other, bin, true) < 1.5 then entry = other break end end
    if entry and entry.count >= SETTINGS.perBin then return false, 'bin_empty' end
    if not entry then
        entry = { x = x, y = y, z = z, count = 0 }
        stop.bins[#stop.bins + 1] = entry
    end
    entry.count = entry.count + 1
    shift.carry[member.id] = GetGameTimer()
    Shift.sync(shift)
    return true
end)

Work.on('trash:dump', function(member)
    local shift, stop = current(member)
    if not stop then return false, 'no_stop' end
    local since = shift.carry[member.id]
    if not since then return false, 'no_bag' end
    local coords, truck = Shift.onFoot(member.src), Shift.vehicleCoords(shift)
    if not coords or not truck or Shift.distance(coords, truck) > 9.0 then return false, 'too_far' end
    if Shift.distance(truck, stop, true) > SETTINGS.radius + 40 then return false, 'vehicle_far' end
    if GetGameTimer() - since < 1000 then return false, 'busy' end
    shift.carry[member.id] = nil
    stop.done = (stop.done or 0) + 1
    Shift.helped(shift, member)
    if stop.done >= SETTINGS.bags then Shift.nextStop(shift, SETTINGS.handling * SETTINGS.bags, 1) end
    Shift.sync(shift)
    return true
end)

-- Halt vorzeitig verlassen, z. B. weil Tonnen fehlen: Bezahlt werden die Säcke, die schon im Wagen sind.
function Shift.skip(shift, member)
    if shift.leader ~= member.id then return false, 'not_leader' end
    local stop = Shift.stop(shift)
    if not stop then return false, 'no_stop' end
    local done = shift.job == 'trash' and stop.done or 0
    Shift.nextStop(shift, SETTINGS.handling * done, done / SETTINGS.bags)
    if Shift.work[shift.job].skipped then Shift.work[shift.job].skipped(shift) end
    Shift.sync(shift)
    return true
end
