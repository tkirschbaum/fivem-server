-- App "Zuhause" im Handy
Do.read('any', 'app', function(src, id)
    if not exports.rp_phone:GetNumber(src) then return false, 'no_phone' end
    local own, free = {}, {}
    for _, home in ipairs(Homes.order) do
        local role, t = Homes.role(home, id), home.tenure
        if role then
            own[#own + 1] = {
                place = home.place, label = home.label, kind = home.kind, role = role, alarm = t.alarm, sealed = t.sealed ~= nil, price = home.price, x = home.door.door.x, y = home.door.door.y,
                due = t.kind == 'rent' and os.date('%d.%m.%Y', t.due) or nil, overdue = t.kind == 'rent' and os.time() >= t.due,
            }
        end
    end
    for _, door in pairs(Homes.doors) do
        local count, home = 0, door.homes[1]
        for _, entry in ipairs(door.homes) do if not entry.tenure and not entry.pending then count = count + 1 end end
        if count > 0 or door.building then
            free[#free + 1] = { id = door.id, label = door.label, kind = home.kind, price = home.price, size = home.size.label, garage = home.garage, count = count, units = #door.homes, x = door.door.x, y = door.door.y }
        end
    end
    table.sort(free, function(a, b) if a.price ~= b.price then return a.price < b.price end return a.id < b.id end)
    return { own = own, free = free }
end)
