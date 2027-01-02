-- Einbruch, Alarmanlage mit Kamera, Durchsuchung und Versiegeln durch die Polizei
local B, P = Config.Break, Config.Police
local picking = {} -- [src] = { place, tenure, at }

local function atDoor(src, place)
    local home = Homes.list[place]
    if not home or Inside.people[src] or not Near(src, home.door.door) then return nil, 'too_far' end
    if not home.tenure then return nil, 'not_taken' end
    return home
end

local function breakable(src, id, place)
    local home, err = atDoor(src, place)
    if not home then return nil, err end
    if Homes.role(home, id) then return nil, 'own_home' end
    if home.tenure.sealed then return nil, 'sealed' end
    if (home.open or 0) > GetGameTimer() then return nil, 'already_open' end
    if os.time() < home.tenure.robbed + B.protectHours * 3600 then return nil, 'protected' end
    if (exports.rp_inventory:GetItemCount(src, B.item) or 0) < 1 then return nil, 'no_lockpick' end
    return home
end

Do.read('any', 'pick', function(src, id, place)
    local home, err = breakable(src, id, place)
    if not home then return false, err end
    picking[src] = { place = place, tenure = home.tenure.id, at = GetGameTimer() }
    return { pins = B.pins, seconds = B.maxSeconds }
end)

-- Das Ergebnis meldet der Client. Der Server prüft Ort, Zeit und Werkzeug.
Do.change('any', 'picked', function(src, id, success)
    local try = picking[src]
    picking[src] = nil
    if not try then return false, 'invalid_data' end
    local seconds = (GetGameTimer() - try.at) / 1000
    local home, err = breakable(src, id, try.place)
    if not home then return false, err end
    if home.tenure.id ~= try.tenure then return false, 'invalid_data' end
    if success ~= true or seconds < B.minSeconds or seconds > B.maxSeconds + 5 then
        if math.random() < B.breakChance and exports.rp_inventory:RemoveItem(src, B.item, 1) then return false, 'pick_broke' end
        return false, 'slipped'
    end
    local t = home.tenure
    if not DB.run('update', 'UPDATE housing_tenures SET robbed_at = ? WHERE id = ?', { os.time(), t.id }) then return false, 'database_error' end
    t.robbed, home.open = os.time(), GetGameTimer() + B.openMinutes * 60000
    Homes.log(home, 'break', src, '', t.alarm)
    -- Nur mit Alarmanlage erfährt es jemand.
    if t.alarm then
        exports.rp_emergency:AddCall(P.job, { title = 'Einbruchalarm', text = home.label, coords = home.door.door })
        for _, other in ipairs(Homes.residents(home)) do Homes.notify(other, 'Einbruchalarm', home.label) end
    end
    return true
end)

-- Kamera: das Bild macht der Client. Wer drinnen ist, kommt dafür kurz in die Außenwelt, sonst wäre die Straße leer.
Do.read('any', 'camera', function(src, id, place)
    local home = Homes.list[place]
    if not home or not Homes.role(home, id) then return false, 'not_resident' end
    if not home.tenure.alarm then return false, 'no_alarm' end
    local entry = Inside.people[src]
    if entry then
        if not entry.home or Inside.others(entry.home, src) and (entry.home.open or 0) > GetGameTimer() then return false, 'not_now' end
        entry.away = GetGameTimer() + (Config.Alarm.cameraSeconds + 5) * 1000
        SetPlayerRoutingBucket(src, 0)
    end
    return { pos = home.door.door, label = home.label, seconds = Config.Alarm.cameraSeconds }
end)
RegisterNetEvent('rp_housing:server:cameraEnd', function()
    local src = source
    local entry = Inside.people[src]
    if not entry or not entry.away then return end
    entry.away = nil
    SetPlayerRoutingBucket(src, entry.bucket)
end)

-- Polizei ------------------------------------------------------------------------------------------------

Do.change('any', 'search', function(src, _, place, reason)
    local home, err = atDoor(src, place)
    if not home then return false, err end
    if not Inside.officer(src, P.searchGrade) then return false, 'no_right' end
    reason = CleanText(reason, 5, 200)
    if not reason then return false, 'reason' end
    if not Homes.log(home, 'search', src, reason) then return false, 'database_error' end
    home.search = GetGameTimer() + P.openMinutes * 60000
    for _, other in ipairs(Homes.residents(home)) do Homes.notify(other, 'Durchsuchung', ('Die Polizei durchsucht %s. Grund: %s'):format(home.label, reason)) end
    return true
end)

Do.change('any', 'seal', function(src, _, place, reason)
    local home, err = atDoor(src, place)
    if not home then return false, err end
    if not Inside.officer(src, P.sealGrade) then return false, 'no_right' end
    if home.tenure.sealed then return false, 'sealed' end
    reason = CleanText(reason, 5, 200)
    if not reason then return false, 'reason' end
    if not DB.run('update', 'UPDATE housing_tenures SET sealed = ? WHERE id = ?', { reason, home.tenure.id }) then return false, 'database_error' end
    home.tenure.sealed = reason
    Homes.log(home, 'seal', src, reason)
    Inside.clear(home)
    Homes.changed(home)
    for _, other in ipairs(Homes.residents(home)) do Homes.notify(other, 'Versiegelt', ('Die Polizei hat %s versiegelt. Grund: %s'):format(home.label, reason)) end
    return true
end)

Do.change('any', 'unseal', function(src, _, place)
    local home, err = atDoor(src, place)
    if not home then return false, err end
    if not Inside.officer(src, P.sealGrade) then return false, 'no_right' end
    if not home.tenure.sealed then return false, 'not_sealed' end
    if not DB.run('update', "UPDATE housing_tenures SET sealed = '' WHERE id = ?", { home.tenure.id }) then return false, 'database_error' end
    home.tenure.sealed = nil
    Homes.log(home, 'unseal', src)
    Homes.changed(home)
    for _, other in ipairs(Homes.residents(home)) do Homes.notify(other, 'Freigegeben', home.label) end
    return true
end)

AddEventHandler('playerDropped', function() picking[source] = nil end)

-- Für den Polizeicomputer: bewohnte Wohnungen und Häuser nach Adresse oder Bewohner. Einbrüche stehen nur mit Alarmanlage dabei.
exports('FindHomes', function(text)
    if not DB.ready then return {} end
    text = tostring(text or ''):lower()
    local list, byTenure, marks, ids = {}, {}, {}, {}
    for _, home in ipairs(Homes.order) do
        local t = home.tenure
        if t and #list < 40 then
            local names = {}
            for _, name in pairs(t.members) do names[#names + 1] = name end
            if (home.label .. ' ' .. t.name .. ' ' .. table.concat(names, ' ')):lower():find(text, 1, true) then
                local entry = { place = home.place, label = home.label, rent = t.kind == 'rent', owner = t.name, characterId = t.owner, members = names, alarm = t.alarm, sealed = t.sealed or false, events = {}, x = home.door.door.x, y = home.door.door.y }
                list[#list + 1], byTenure[t.id], ids[#ids + 1], marks[#marks + 1] = entry, entry, t.id, '?'
            end
        end
    end
    if #ids == 0 then return list end
    local ok, rows = DB.run('query', ("SELECT tenure_id, kind, name, text, DATE_FORMAT(created_at, '%%d.%%m.%%Y, %%H:%%i') AS day FROM housing_log WHERE tenure_id IN (%s) AND (kind <> 'break' OR alarm = 1) ORDER BY id DESC LIMIT 200"):format(table.concat(marks, ',')), ids)
    for _, row in ipairs(ok and rows or {}) do
        local events = byTenure[row.tenure_id].events
        if #events < 10 then events[#events + 1] = { kind = row.kind, name = row.kind ~= 'break' and row.name or nil, text = row.text, day = row.day } end
    end
    return list
end)
