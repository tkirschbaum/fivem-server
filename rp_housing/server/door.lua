-- Was man an einer Tür sieht und tun kann
local function date(time) return os.date('%d.%m.%Y', time) end

local function lastEvent(home)
    local ok, row = DB.run('single', "SELECT kind, text, DATE_FORMAT(created_at, '%d.%m., %H:%i') AS day FROM housing_log WHERE tenure_id = ? AND kind IN ('break', 'search') AND created_at > NOW() - INTERVAL 7 DAY ORDER BY id DESC LIMIT 1", { home.tenure.id })
    return ok and row or nil
end

local function describe(src, id, home)
    local t, now = home.tenure, GetGameTimer()
    local size, role = home.size, Homes.role(home, id)
    local view = {
        place = home.place, number = home.number, label = home.label, kind = home.kind, price = home.price, garage = home.garage,
        size = size.label, stash = size.stash.maxWeight, safe = size.safe.maxWeight, outfits = size.outfits,
        free = not t and not home.pending, role = role, sealed = t and t.sealed or nil,
    }
    if not t then return view end
    view.enter = Inside.mayEnter(src, home) == true
    view.open = (home.open or 0) > now
    if not role then return view end
    view.key = Homes.hasKey(src, home)
    view.event = lastEvent(home)
    view.owner = t.name
    if role == 'member' then return view end
    view.members, view.alarm = {}, t.alarm
    for memberId, name in pairs(t.members) do view.members[#view.members + 1] = { id = memberId, name = name } end
    table.sort(view.members, function(a, b) return a.name < b.name end)
    view.alarmPrice = not t.alarm and home.kind == 'own' and home.price >= Config.Alarm.minPrice and Config.Alarm.price or nil
    view.payout = home.kind == 'own' and math.floor(home.price * Config.SellBack) or nil
    if t.kind == 'rent' then
        view.due, view.overdue = date(t.due), os.time() >= t.due
        view.last = date(t.due + Config.EvictDays * Homes.DAY)
    end
    return view
end

Do.read('any', 'door', function(src, id, doorId)
    local door = Homes.doors[doorId]
    if not door or Inside.people[src] or not Near(src, door.door) then return false, 'too_far' end
    local officer = Inside.officer(src)
    local view = {
        id = door.id, label = door.label, building = door.building, homes = {}, old = {}, picks = exports.rp_inventory:GetItemCount(src, Config.Break.item) or 0,
        police = officer and { search = officer.grade >= Config.Police.searchGrade, seal = officer.grade >= Config.Police.sealGrade } or nil,
        keyPrice = Config.KeyPrice, lockPrice = Config.LockPrice,
    }
    for _, home in ipairs(door.homes) do view.homes[#view.homes + 1] = describe(src, id, home) end
    for _, old in pairs(Homes.evicted) do
        if old.owner == id and Homes.list[old.place] and Homes.list[old.place].door == door then
            view.old[#view.old + 1] = { id = old.id, label = Homes.list[old.place].label, last = date(old.ended + Config.OldStuffDays * Homes.DAY) }
        end
    end
    return view
end)
