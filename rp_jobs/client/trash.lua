-- Müllabfuhr
local work
local bins = {} -- Tonnen in der Nähe, in denen noch etwas ist

local MODELS = {}
for _, name in ipairs {
    'prop_dumpster_01a', 'prop_dumpster_02a', 'prop_dumpster_02b', 'prop_dumpster_3a', 'prop_dumpster_4a', 'prop_dumpster_4b', 'prop_snow_dumpster_01',
    'prop_bin_01a', 'prop_bin_02a', 'prop_bin_03a', 'prop_bin_04a', 'prop_bin_05a', 'prop_bin_06a', 'prop_bin_07a', 'prop_bin_07b', 'prop_bin_07c', 'prop_bin_07d',
    'prop_bin_08a', 'prop_bin_08open', 'prop_bin_09a', 'prop_bin_10a', 'prop_bin_10b', 'prop_bin_11a', 'prop_bin_11b', 'prop_bin_12a', 'prop_bin_13a', 'prop_bin_14a', 'prop_bin_14b',
    'prop_rub_binbag_01', 'prop_rub_binbag_01b', 'prop_rub_binbag_03', 'prop_rub_binbag_03b', 'prop_rub_binbag_04', 'prop_rub_binbag_05', 'prop_rub_binbag_06', 'prop_rub_binbag_08',
    'prop_ld_rub_binbag_01', 'prop_ld_binbag_01', 'prop_cs_bin_01', 'prop_cs_bin_02', 'prop_cs_bin_03', 'zprop_bin_01a_old', 'prop_recyclebin_01a', 'prop_recyclebin_02a', 'prop_recyclebin_03_a',
} do MODELS[joaat(name)] = true end

local function isEmpty(pos)
    for _, used in ipairs(work.used or {}) do
        if used.count >= work.perBin and #(pos.xy - vector3(used.x, used.y, used.z).xy) < 1.5 then return true end
    end
    return false
end

local function scan()
    local own, center, list = GetEntityCoords(PlayerPedId()), vector3(work.target.x, work.target.y, work.target.z), {}
    if #(own - center) > work.radius + 60.0 then return list end
    local anyNear = false
    for _, object in ipairs(GetGamePool('CObject')) do
        if MODELS[GetEntityModel(object)] and not IsEntityAttached(object) then
            local pos = GetEntityCoords(object)
            if #(pos.xy - center.xy) < work.radius - 2.0 then
                anyNear = anyNear or #(pos.xy - center.xy) < 12.0
                if not isEmpty(pos) then list[#list + 1] = pos end
            end
        end
    end
    -- An diesem Punkt steht laut Karte ein Container. Findet das Spiel ihn nicht, geht es trotzdem weiter.
    if not anyNear and not isEmpty(center) then list[#list + 1] = center end
    table.sort(list, function(a, b) return #(own - a) < #(own - b) end)
    return list
end

CreateThread(function()
    while true do
        Wait(1000)
        bins = work and work.phase == 'stops' and Work.isPlaying() and scan() or {}
    end
end)

local function grab(pos)
    TaskTurnPedToFaceCoord(PlayerPedId(), pos.x, pos.y, pos.z, 600)
    Work.play('anim@heists@ornate_bank@grab_cash', 'grab', 900, 16)
    Wait(900)
    local ok, err = Core.Await('rp_jobs:trash:grab', pos.x, pos.y, pos.z)
    if not ok then return Notice(err) end
    bins = scan()
end

local function dump()
    local truck = Work.vehicle()
    Work.play('anim@heists@narcotics@trash', 'throw_b', 1200, 16)
    Wait(700)
    local ok, err = Core.Await('rp_jobs:trash:dump')
    if not ok then return Notice(err) end
    if truck ~= 0 then PlaySoundFromEntity(-1, 'BIN_BAG_THROW', truck, 'dlc_heists_garbage_collection_sounds', false, 0) end
end

Activity.trash = {
    changed = function(shift, before)
        local old = before and before.work
        work = shift.work
        Work.carry(work.carrying and 'bag' or false)
        if not old or old.index ~= work.index or old.phase ~= work.phase then
            bins = {}
            Work.route(work.target, work.phase == 'return' and 'Depot' or 'Müll abholen')
        end
    end,
    stop = function()
        work, bins = nil, {}
        Work.clearRoute()
        Work.carry(false)
    end,
    panel = function(shift)
        local data = shift.work
        if data.phase == 'return' then return { task = 'Zurück zum Depot', detail = 'Alle Straßen sind sauber. Dort bekommst du deinen Lohn.', step = data.total, total = data.total } end
        return { task = Panel.street(data.target), detail = ('%d von %d Säcken im Müllwagen'):format(data.done, data.need), step = data.index - 1, total = data.total }
    end,
    context = function(_, own, vehicle)
        if vehicle ~= 0 or not work or work.phase ~= 'stops' then return end
        if work.carrying then
            local truck = Work.vehicle()
            if truck ~= 0 and #(own.xy - Work.rear(truck).xy) < 2.2 then return { text = 'Sack einwerfen', run = dump } end
            return
        end
        if bins[1] and #(own.xy - bins[1].xy) < 2.2 and math.abs(own.z - bins[1].z) < 2.5 then
            local pos = bins[1]
            return { text = 'Sack herausnehmen', run = function() grab(pos) end }
        end
    end,
    draw = function()
        if not work or work.phase ~= 'stops' or IsPedInAnyVehicle(PlayerPedId(), false) then return false end
        if work.carrying then
            local truck = Work.vehicle()
            if truck ~= 0 then Work.arrow(Work.rear(truck)) end
            return truck ~= 0
        end
        for index = 1, math.min(5, #bins) do Work.arrow(bins[index]) end
        return #bins > 0
    end,
}
