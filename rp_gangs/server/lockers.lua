-- Persönliche Spinde. Jeder kann fremde aufbrechen. Das steht in keinem Protokoll, der Besitzer sieht nur das kaputte Schloss.
local L = Config.Locker
local picking = {} -- [src] = { faction, owner, at }

local function spot(src, factionId)
    local faction = Factions.list[math.tointeger(tonumber(factionId))]
    if not faction or not Near(src, faction.places.lockers) then return nil, 'too_far' end
    return faction
end

local function byNumber(faction, number)
    for owner, locker in pairs(faction.lockers) do if locker.number == number then return locker, owner end end
end

local function open(src, faction, owner, locker)
    return exports.rp_inventory:OpenStash(src, ('fraktion:%d:spind:%d'):format(faction.id, owner),
        { label = 'Spind ' .. locker.number, slots = L.slots, maxWeight = L.maxWeight, coords = faction.places.lockers, reach = 3.5 })
end

Do.read('any', 'lockers', function(src, id, factionId)
    local faction, err = spot(src, factionId)
    if not faction then return false, err end
    local own, others = faction.lockers[id], {}
    for owner, locker in pairs(faction.lockers) do
        if owner ~= id then others[#others + 1] = { number = locker.number, broken = locker.broken } end
    end
    table.sort(others, function(a, b) return a.number < b.number end)
    return {
        faction = faction.id, others = others, repair = L.repair, picks = exports.rp_inventory:GetItemCount(src, L.item) or 0,
        own = own and { number = own.number, broken = own.broken } or faction.members[id] and { broken = false } or false,
    }
end)

-- number: fremder Spind, sonst der eigene
Do.change('any', 'locker:open', function(src, id, factionId, number)
    local faction, err = spot(src, factionId)
    if not faction then return false, err end
    if number then
        local locker, owner = byNumber(faction, number)
        if not locker or not locker.broken then return false, 'locked' end
        return open(src, faction, owner, locker)
    end
    local locker = faction.lockers[id]
    if not locker then
        if not faction.members[id] then return false, 'locked' end
        local highest = 0
        for _, other in pairs(faction.lockers) do highest = math.max(highest, other.number) end
        if not DB.run('query', 'INSERT INTO faction_lockers (faction_id, character_id, number) VALUES (?, ?, ?)', { faction.id, id, highest + 1 }) then return false, 'database_error' end
        locker = { number = highest + 1, broken = false }
        faction.lockers[id] = locker
    end
    return open(src, faction, id, locker)
end)

Do.change('any', 'locker:repair', function(src, id, factionId)
    local faction, err = spot(src, factionId)
    if not faction then return false, err end
    local locker = faction.lockers[id]
    if not locker or not locker.broken then return false, 'not_broken' end
    local paid, failed = Core.RemoveMoney(src, 'cash', L.repair, 'Neues Schloss für den Spind')
    if not paid then return false, failed end
    if not DB.run('update', 'UPDATE faction_lockers SET broken = 0 WHERE faction_id = ? AND character_id = ?', { faction.id, id }) then
        Core.AddMoneyTo(id, 'cash', L.repair, 'Rückgabe: Neues Schloss')
        return false, 'database_error'
    end
    locker.broken = false
    -- Wer gerade darin wühlt, muss aufhören.
    local stashId = ('fraktion:%d:spind:%d'):format(faction.id, id)
    for _, other in ipairs(Core.GetActiveSources()) do
        if other ~= src and exports.rp_inventory:GetOpenStash(other) == stashId then exports.rp_inventory:CloseInventory(other) end
    end
    return true
end)

Do.read('any', 'locker:pick', function(src, id, factionId, number)
    local faction, err = spot(src, factionId)
    if not faction then return false, err end
    local locker, owner = byNumber(faction, number)
    if not locker or owner == id then return false, 'invalid_data' end
    if locker.broken then return false, 'already_open' end
    if (exports.rp_inventory:GetItemCount(src, L.item) or 0) < 1 then return false, 'no_lockpick' end
    picking[src] = { faction = faction.id, owner = owner, at = GetGameTimer() }
    return { pins = L.pins, seconds = L.maxSeconds }
end)

-- Das Ergebnis meldet der Client. Der Server prüft Ort, Zeit und Werkzeug.
Do.change('any', 'locker:picked', function(src, id, success)
    local try = picking[src]
    picking[src] = nil
    if not try then return false, 'invalid_data' end
    local seconds = (GetGameTimer() - try.at) / 1000
    local faction, err = spot(src, try.faction)
    if not faction then return false, err end
    if (exports.rp_inventory:GetItemCount(src, L.item) or 0) < 1 then return false, 'no_lockpick' end
    if success ~= true or seconds < L.minSeconds or seconds > L.maxSeconds + 5 then
        if math.random() < L.breakChance and exports.rp_inventory:RemoveItem(src, L.item, 1) then return false, 'pick_broke' end
        return false, 'slipped'
    end
    local locker = faction.lockers[try.owner]
    if not DB.run('update', 'UPDATE faction_lockers SET broken = 1 WHERE faction_id = ? AND character_id = ?', { faction.id, try.owner }) then return false, 'database_error' end
    locker.broken = true
    return locker.number
end)

AddEventHandler('playerDropped', function() picking[source] = nil end)
