-- Labore: Tür, Raum unter der Karte, Handgriffe. Dazu die Händler.
Labs = { moving = false }
local current -- { id, kind, spots, slots, at } solange man drin ist
local peds = {}
local WORK = { dict = 'mini@repair', clip = 'fixing_a_ped' }

local function move(pos)
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    SetEntityCoords(ped, pos.x, pos.y, pos.z - 0.9, false, false, false, false)
    SetEntityHeading(ped, pos.h or 0.0)
    SetGameplayCamRelativeHeading(0.0)
    RequestCollisionAtCoord(pos.x, pos.y, pos.z)
    local limit = GetGameTimer() + 5000
    repeat Wait(100) until HasCollisionLoadedAroundEntity(ped) or GetGameTimer() > limit
    FreezeEntityPosition(ped, false)
end

local function through(action)
    while Labs.moving do Wait(50) end
    Labs.moving = true
    HideWindow()
    DoScreenFadeOut(300)
    Wait(350)
    local ok, err = pcall(action)
    Labs.moving = false
    DoScreenFadeIn(500)
    if not ok then print('^1[rp_gangs] ' .. tostring(err) .. '^7') end
end

-- Einrichtung je Art. Welche Teile es gibt, legt GTA fest.
local FIXED = {
    weed = { 'weed_upgrade_equip', 'weed_security_upgrade' }, -- nur Licht und Lüftung, der Boden bleibt frei
    meth = { 'meth_lab_upgrade', 'meth_lab_setup', 'meth_lab_security_high' },
    coke = { 'set_up', 'equipment_upgrade', 'coke_press_upgrade', 'production_upgrade', 'table_equipment_upgrade', 'security_high' },
    money = { 'counterfeit_security', 'money_cutter', 'counterfeit_setup', 'special_chairs', 'dryera_off', 'dryerb_off' },
    papers = { 'interior_upgrade', 'equipment_upgrade', 'security_high', 'set_up', 'clutter', 'chair01', 'chair02', 'chair03', 'chair04' },
}
-- Zu sehen, solange etwas läuft oder fertig ist
local ACTIVE = { meth = { 'meth_lab_production' }, coke = { 'coke_cut_04', 'coke_cut_05' }, money = { 'counterfeit_upgrade_equip' }, papers = { 'production' } }
local IDLE = { money = { 'counterfeit_upgrade_equip_no_prod' } }
-- Das blendet GTA von sich aus ein oder es passt nicht zu unserer Einrichtung: beim Betreten erst alles aus
local CLEAR = {
    weed = { 'weed_standard_equip', 'weed_low_security', 'weed_set_up', 'weed_drying', 'weed_chairs', 'weed_production' },
    meth = { 'meth_lab_basic', 'meth_lab_empty', 'meth_lab_production' },
    coke = { 'security_low', 'equipment_basic', 'production_basic', 'table_equipment', 'coke_press_basic', 'coke_cut_01', 'coke_cut_02', 'coke_cut_03', 'coke_cut_04', 'coke_cut_05' },
    money = { 'counterfeit_low_security', 'counterfeit_standard_equip', 'counterfeit_standard_equip_no_prod', 'counterfeit_upgrade_equip', 'counterfeit_upgrade_equip_no_prod' },
    papers = { 'interior_basic', 'equipment_basic', 'security_low', 'production' },
}
for bed = 1, 9 do
    local letter = string.char(96 + bed)
    for stage = 1, 3 do CLEAR.weed[#CLEAR.weed + 1] = ('weed_growth%s_stage%d'):format(letter, stage) end
    for _, name in ipairs({ 'weed_hose%s', 'light_growth%s_stage23_standard', 'light_growth%s_stage23_upgrade' }) do CLEAR.weed[#CLEAR.weed + 1] = name:format(letter) end
end
local shown = {}

local function wanted()
    local sets, kind, active = {}, current.kind, false
    for _, name in ipairs(FIXED[kind]) do sets[name] = true end
    for _, slot in ipairs(current.slots) do active = active or not slot.free end
    for _, name in ipairs((active and ACTIVE or IDLE)[kind] or {}) do sets[name] = true end
    return sets
end

-- Was im Weed-Labor sonst noch herumsteht, wird einzeln ausgeblendet. Selbst Aufgestelltes bleibt.
local KEEP = { 'cctv', 'clothstrip', 'table', 'bench', 'laptop', 'meatwash', 'light', 'lamp' }
local hidden, flats, solid = {}, {}, {}
local function sweep()
    if not current or current.kind ~= 'weed' then return end
    for _, object in ipairs(GetGamePool('CObject')) do
        if not hidden[object] and not NetworkGetEntityIsNetworked(object) and GetInteriorFromEntity(object) == current.interior and GetEntityPopulationType(object) ~= 7 then
            local name, keep = (GetEntityArchetypeName(object) or ''):lower(), false
            for _, part in ipairs(KEEP) do keep = keep or name:find(part, 1, true) ~= nil end
            if not keep then
                SetEntityVisible(object, false, false)
                SetEntityCollision(object, false, false)
                hidden[object] = true
            end
        end
    end
end

-- Die Planen am Boden sind feste Teile des Raums und nur von oben zu finden: den Boden abtasten und ausblenden,
-- was flach und kleiner als der Boden selbst ist.
local function floor()
    local here, center = current, Config.Kinds[current.kind].center
    for x = -24, 24, 2 do
        for y = -24, 24, 2 do
            local px, py = center.x + x, center.y + y
            local ray = StartExpensiveSynchronousShapeTestLosProbe(px, py, center.z + 1.5, px, py, center.z - 2.5, 17, PlayerPedId(), 7)
            local _, hit, at, _, material, entity = GetShapeTestResultIncludingMaterial(ray)
            if (hit == 1 or hit == true) and entity ~= 0 then
                -- Die Halle selbst hat kein abfragbares Modell, GTA wirft dann einen Fehler
                local ok, model = pcall(GetEntityModel, entity)
                if not ok or model == 0 then
                    local key = ('Material %s, Höhe %.1f'):format(material, at.z)
                    solid[key] = (solid[key] or 0) + 1
                elseif not flats[model] then
                    local low, high = GetModelDimensions(model)
                    local size = high - low
                    local flat = size.z < 0.8 and math.max(size.x, size.y) < 14.0 and math.max(size.x, size.y) > 1.0
                    flats[model] = { name = GetEntityArchetypeName(entity) or '?', size = size, hide = flat }
                    if flat then CreateModelHide(center.x, center.y, center.z, 45.0, model, true) end
                end
            end
        end
        Wait(0)
        if current ~= here then return end
    end
end

-- Zum Nachsehen für Admins: schreibt in die F8-Konsole, woraus der Raum besteht
RegisterCommand('laborteile', function()
    if not current then return end
    local count, lines = {}, {}
    for _, object in ipairs(GetGamePool('CObject')) do
        if GetInteriorFromEntity(object) == current.interior then
            local name = GetEntityArchetypeName(object) or '?'
            count[name] = (count[name] or 0) + 1
        end
    end
    for name, n in pairs(count) do lines[#lines + 1] = ('%dx %s'):format(n, name) end
    table.sort(lines)
    print('Teile: ' .. table.concat(lines, ', '))
    for _, flat in pairs(flats) do print(('Boden: %s, %.1f x %.1f x %.1f m%s'):format(flat.name, flat.size.x, flat.size.y, flat.size.z, flat.hide and ', ausgeblendet' or '')) end
    for name, n in pairs(solid) do print(('Halle: %dx %s'):format(n, name)) end
    for _, sets in ipairs({ FIXED[current.kind], CLEAR[current.kind] }) do
        for _, name in ipairs(sets) do if IsInteriorEntitySetActive(current.interior, name) then print('Gruppe an: ' .. name) end end
    end
    local free = 0
    for _, slot in ipairs(current.slots) do if slot.free then free = free + 1 end end
    print(('Freie Plätze: %d von %d'):format(free, #current.slots))
end, false)

local function dress()
    if not current or current.interior == 0 then return end
    local sets, changed = wanted(), false
    for name in pairs(shown) do if not sets[name] then DeactivateInteriorEntitySet(current.interior, name) changed = true end end
    for name in pairs(sets) do if not shown[name] then ActivateInteriorEntitySet(current.interior, name) changed = true end end
    shown = sets
    if changed then RefreshInterior(current.interior) end
end

local function leaveRoom()
    if current then for name in pairs(shown) do DeactivateInteriorEntitySet(current.interior, name) end end
    if current then
        local center = Config.Kinds[current.kind].center
        for model, flat in pairs(flats) do if flat.hide then RemoveModelHide(center.x, center.y, center.z, 45.0, model, false) end end
    end
    current, shown, hidden, flats, solid = nil, {}, {}, {}, {}
end

-- Der Server hat ihn schon in die Dimension gesetzt. Fehlt der Raum, geht es zurück.
local function arrive(data)
    local kind, ped = Config.Kinds[data.kind], PlayerPedId()
    local from, exit = GetEntityCoords(ped), data.spots.exit
    leaveRoom()
    if not IsIplActive(kind.ipl) then RequestIpl(kind.ipl) end
    local limit, interior = GetGameTimer() + 4000, 0
    repeat
        interior = GetInteriorAtCoords(kind.center.x, kind.center.y, kind.center.z)
        if interior == 0 then Wait(200) end
    until interior ~= 0 or GetGameTimer() > limit
    if interior ~= 0 then
        PinInteriorInMemory(interior)
        current = data
        current.interior, current.at = interior, GetGameTimer()
        for _, name in ipairs(CLEAR[data.kind]) do DeactivateInteriorEntitySet(interior, name) end
        dress()
        move(exit)
        Wait(700)
        sweep()
        if GetEntityCoords(PlayerPedId()).z > exit.z - 2.5 then
            if data.kind == 'weed' then CreateThread(floor) end
            return
        end
    end
    leaveRoom()
    move(Core.Await('rp_gangs:lab:leave') or { x = from.x, y = from.y, z = from.z })
    Notice('lab_missing')
end

function Labs.enter(id, code)
    local data, err = Core.Await('rp_gangs:lab:enter', id, code)
    if not data then return false, err end
    CreateThread(function() through(function() arrive(data) end) end)
    return true
end
function Labs.leave()
    through(function()
        local door, err = Core.Await('rp_gangs:lab:leave')
        if not door then return Notice(err) end
        leaveRoom()
        move(door)
    end)
end

RegisterNetEvent('rp_gangs:client:labMoved', function(data) through(function() arrive(data) end) end)
RegisterNetEvent('rp_gangs:client:labOut', function(door)
    through(function()
        leaveRoom()
        move(door)
    end)
end)
RegisterNetEvent('rp_gangs:client:labSlots', function(slots)
    if not current then return end
    current.slots, current.at = slots, GetGameTimer()
    dress()
end)
RegisterNetEvent('rp_gangs:client:labSpot', function(name, spot) if current then current.spots[name] = spot end end)

CreateThread(function()
    while true do
        Wait(5000)
        if current and not Labs.moving then
            local center = Config.Kinds[current.kind].center
            if #(GetEntityCoords(PlayerPedId()) - vector3(center.x, center.y, center.z)) > 90.0 then leaveRoom() else sweep() end
        end
    end
end)

-- Handgriff am Tisch, solange das Fenster mit den Treffern offen ist
function Labs.busy(on)
    local ped = PlayerPedId()
    if not on then return StopAnimTask(ped, WORK.dict, WORK.clip, 2.0) end
    RequestAnimDict(WORK.dict)
    local limit = GetGameTimer() + 2000
    while not HasAnimDictLoaded(WORK.dict) and GetGameTimer() < limit do Wait(0) end
    if HasAnimDictLoaded(WORK.dict) and IsOpen() then TaskPlayAnim(ped, WORK.dict, WORK.clip, 4.0, -4.0, -1, 49, 0.0, false, false, false) end
end

-- Fenster ----------------------------------------------------------------------------------------------

local function window(kind, name, a)
    local data, err = Core.Await('rp_gangs:' .. name, a)
    if data then Show(kind, data) else Notice(err) end
end

-- Alles, was gerade mit E geht. try(ort, markierung, text, aktion) kommt aus places.lua
function Labs.targets(try)
    if Labs.moving then return end
    if current then
        local kind, spots = Config.Kinds[current.kind], current.spots
        try(spots.exit, true, 'Ausgang', function() if current.id == 0 then Labs.leave() else window('labdoor', 'lab:door', current.id) end end)
        try(spots.start, true, kind.start, function() window('labwork', 'lab:work', 'start') end)
        try(spots.take, true, kind.take, function() window('labwork', 'lab:work', 'take') end)
        try(spots.stash, true, 'Laborlager', function()
            local ok, err = Core.Await('rp_gangs:lab:stash')
            if not ok then Notice(err) end
        end)
        return
    end
    -- Fremde müssen die Türen selbst finden.
    for _, lab in ipairs(State.labs or {}) do try(lab, lab.own, 'Labortür', function() window('labdoor', 'lab:door', lab.id) end) end
    for id, spot in pairs(State.traders or {}) do try(spot, false, Config.Traders[id].label, function() window('trade', 'trade', id) end) end
end
function Labs.inside() return current ~= nil end

-- Händler: Figuren nur, wenn man in der Nähe ist
local function remove(id)
    if peds[id] then DeleteEntity(peds[id].ped) peds[id] = nil end
end
function Labs.clear()
    for id in pairs(peds) do remove(id) end
    leaveRoom()
end
CreateThread(function()
    while true do
        Wait(1000)
        local at = GetEntityCoords(PlayerPedId())
        for id, trader in pairs(Config.Traders) do
            local spot = not current and IsPlaying() and State.traders and State.traders[id]
            local close = spot and #(at - vector3(spot.x, spot.y, spot.z)) < 60.0
            if peds[id] and (not close or peds[id].spot.x ~= spot.x or peds[id].spot.y ~= spot.y) then remove(id) end
            if close and not peds[id] then
                local model = joaat(trader.ped)
                RequestModel(model)
                local limit = GetGameTimer() + 3000
                while not HasModelLoaded(model) and GetGameTimer() < limit do Wait(50) end
                if HasModelLoaded(model) then
                    local ped = CreatePed(4, model, spot.x, spot.y, spot.z - 1.0, spot.h, false, false)
                    SetEntityAsMissionEntity(ped, true, true)
                    SetEntityInvincible(ped, true)
                    SetBlockingOfNonTemporaryEvents(ped, true)
                    SetPedCanRagdoll(ped, false)
                    FreezeEntityPosition(ped, true)
                    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_SMOKING', 0, true)
                    SetModelAsNoLongerNeeded(model)
                    peds[id] = { ped = ped, spot = spot }
                end
            end
        end
    end
end)
