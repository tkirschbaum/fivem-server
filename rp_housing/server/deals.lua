-- Mieten, kaufen, zurückgeben, verkaufen, Schlüssel, Mitbewohner. Bezahlt wird immer vom Konto.
--
-- Erst steht der Vertrag als 'pending' in der Datenbank, dann wird gebucht, dann gilt er. Bricht dazwischen etwas ab,
-- entscheidet Deals.settle anhand von money_log: gebucht heißt, er gilt.
Deals = {}
local offers = {} -- [src] = { kind = 'sale'/'member', place, tenure, from, price, ends }

local function buyTag(kind, id) return (kind == 'rent' and 'Wohnung #%d:' or 'Hauskauf #%d:'):format(id) end
local function sellTag(id) return ('Hausverkauf #%d:'):format(id) end
local function rentDue() return os.time() + Config.RentDays * Homes.DAY end

local function near(src, home) return home and Near(src, home.door.door) end
-- Der Besitzer steht an der Tür und es ist nicht versiegelt
local function owner(src, id, place)
    local home = Homes.list[place]
    if not near(src, home) then return nil, 'too_far' end
    if Homes.role(home, id) ~= 'owner' then return nil, 'not_owner' end
    if home.tenure.sealed then return nil, 'sealed' end
    if home.pending then return nil, 'busy' end -- ein Verkauf wird gerade geklärt
    return home
end

local function giveKey(src, home) return exports.rp_inventory:AddItem(src, 'home_key', 1, Homes.keyMeta(home)) end

-- Vertrag gilt ab jetzt
local function activate(home, row)
    local due = row.kind == 'rent' and rentDue() or 0
    local queries = { { query = "UPDATE housing_tenures SET status = 'active', due_at = ? WHERE id = ?", values = { due, row.id } } }
    if row.previous_id then queries[2] = { query = "UPDATE housing_tenures SET status = 'ended', ended_at = ? WHERE id = ?", values = { os.time(), row.previous_id } } end
    local ok, done = DB.run('transaction', queries)
    if not ok or done == false then return false end
    if home.tenure then Homes.clear(home) end
    row.due_at, home.pending = due, nil
    home.tenure = Homes.tenure(row)
    Homes.changed(home)
    return true
end

local function open(home, id, name, price, previous)
    local ok, tenureId = DB.run('insert', 'INSERT INTO housing_tenures (place, character_id, kind, price, alarm, previous_id) VALUES (?, ?, ?, ?, ?, ?)',
        { home.place, id, home.kind, price, previous and previous.alarm and 1 or 0, previous and previous.id or nil })
    tenureId = ok and math.tointeger(tonumber(tenureId))
    if not tenureId then return nil end
    return { id = tenureId, place = home.place, character_id = id, owner_name = name, kind = home.kind, price = price, lock_no = 1, due_at = 0, alarm = previous and previous.alarm and 1 or 0, robbed_at = 0, sealed = '', previous_id = previous and previous.id }
end
local function cancel(home, row)
    if DB.run('update', "UPDATE housing_tenures SET status = 'ended' WHERE id = ?", { row.id }) then home.pending = nil end
end

Do.change('any', 'take', function(src, id, place)
    local home = Homes.list[place]
    if not near(src, home) then return false, 'too_far' end
    if home.tenure or home.pending then return false, 'taken' end
    local free, full = Homes.limit(id, home.kind)
    if not free then return false, full end
    if not exports.rp_inventory:CanCarry(src, 'home_key', 1) then return false, 'no_space' end
    local _, name = CharacterId(src)
    home.pending = true
    local row = open(home, id, name, home.price)
    if not row then home.pending = nil return false, 'database_error' end
    local paid, err = Core.RemoveMoney(src, 'bank', home.price, buyTag(home.kind, row.id) .. ' ' .. home.label)
    if not paid then
        if err == 'database_error' then return false, 'payment_pending' end -- unklar, ob gebucht wurde
        cancel(home, row)
        return false, err
    end
    if not activate(home, row) then return false, 'payment_pending' end
    if CharacterId(src) == id then giveKey(src, home) end
    return true
end)

-- Rückgabe an den Staat. Häuser bringen einen Teil des Preises.
local function pay(row)
    local known, booked = Homes.booked(row.character_id, sellTag(row.id))
    if not known then return end
    if not booked and not Core.AddMoneyTo(row.character_id, 'bank', row.payout, sellTag(row.id) .. ' ' .. row.label) then return end
    DB.run('update', 'UPDATE housing_tenures SET paid = 1 WHERE id = ?', { row.id })
end
Do.change('any', 'end', function(src, id, place)
    local home, err = owner(src, id, place)
    if not home then return false, err end
    local empty, why = Homes.isEmpty(home.tenure.id)
    if not empty then return false, why end
    if Inside.others(home) then return false, 'not_alone' end -- sonst legt gerade jemand etwas hinein
    local t, payout = home.tenure, home.kind == 'own' and math.floor(home.price * Config.SellBack) or 0
    if not DB.run('update', "UPDATE housing_tenures SET status = 'ended', ended_at = ?, payout = ?, paid = ? WHERE id = ?", { os.time(), payout, payout > 0 and 0 or 1, t.id }) then return false, 'database_error' end
    Homes.clear(home)
    if payout > 0 then pay({ id = t.id, character_id = id, payout = payout, label = home.label }) end
    return true
end)

-- Nach einem Abbruch aufräumen. Frische Verträge erst nach 2 Minuten: Ihre Buchung kann noch unterwegs sein.
function Deals.settle(starting)
    local ok, rows = DB.run('query', "SELECT t.*, CONCAT(c.firstname, ' ', c.lastname) AS owner_name, t.created_at < NOW() - INTERVAL 2 MINUTE AS old FROM housing_tenures t JOIN characters c ON c.id = t.character_id WHERE t.status = 'pending' OR t.paid = 0")
    if not ok then return false end
    for _, row in ipairs(rows or {}) do
        local home = Homes.list[row.place]
        row.label = home and home.label or row.place
        if row.status ~= 'pending' then
            if not starting then pay(row) end
        elseif home then
            home.pending = true
            if not starting and tonumber(row.old) == 1 then
                local known, booked = Homes.booked(row.character_id, buyTag(row.kind, row.id))
                if known and not booked then cancel(home, row)
                elseif known and activate(home, row) then Homes.notifyCharacter(row.character_id, row.label, 'Der Vertrag gilt jetzt. Einen Schlüssel bekommst du an der Tür.') end
            end
        end
    end
    return true
end

-- Miete ------------------------------------------------------------------------------------------------

local function evict(home)
    local t = home.tenure
    if not DB.run('update', "UPDATE housing_tenures SET status = 'evicted', ended_at = ? WHERE id = ?", { os.time(), t.id }) then return false end
    Homes.clear(home, 'evicted')
    Homes.notifyCharacter(t.owner, t.kind == 'rent' and 'Wohnung gekündigt' or 'Haus geräumt', ('%s gehört dir nicht mehr. Deine Sachen kannst du dort noch %d Tage an der Tür abholen.'):format(home.label, Config.OldStuffDays))
    return true
end
Deals.evict = evict

-- Liefert true, wenn bezahlt ist.
local function rent(home)
    local t = home.tenure
    local tag = ('Miete #%d/%d:'):format(t.id, t.due)
    local known, booked = Homes.booked(t.owner, tag)
    if not known then return false, 'database_error' end
    if not booked then
        local paid, err = Core.RemoveMoneyFrom(t.owner, 'bank', home.price, tag .. ' ' .. home.label)
        if not paid then return false, err end
    end
    local due = t.due + Config.RentDays * Homes.DAY
    if not DB.run('update', 'UPDATE housing_tenures SET due_at = ? WHERE id = ?', { due, t.id }) then return false, 'database_error' end
    t.due = due
    return true
end

function Deals.rents()
    for _, home in ipairs(Homes.order) do
        local t = home.tenure
        if t and t.kind == 'rent' and os.time() >= t.due and os.time() >= (t.tryAt or 0) then
            local paid, err = rent(home)
            if paid then
                Homes.notifyCharacter(t.owner, 'Miete abgebucht', ('%s: %d $'):format(home.label, home.price))
            elseif err ~= 'database_error' then
                if os.time() >= t.due + Config.EvictDays * Homes.DAY then evict(home)
                else
                    if not t.tryAt then Homes.notifyCharacter(t.owner, 'Miete offen', ('Für %s war nicht genug auf deinem Konto. Ohne Zahlung bist du am %s draußen.'):format(home.label, os.date('%d.%m.', t.due + Config.EvictDays * Homes.DAY))) end
                    t.tryAt = os.time() + 3600
                end
            end
        end
    end
end

-- Selbst nachzahlen, im Handy oder an der Tür
Do.change('any', 'rent', function(_, id, place)
    local home = Homes.list[place]
    if not home or Homes.role(home, id) ~= 'owner' then return false, 'not_owner' end
    if home.tenure.kind ~= 'rent' or os.time() < home.tenure.due then return false, 'not_due' end
    return rent(home)
end)

-- Nach 30 Tagen sind alte Sachen weg. Gelöschte Charaktere verlieren alles.
function Deals.cleanup()
    for id, old in pairs(Homes.evicted) do
        if os.time() > old.ended + Config.OldStuffDays * Homes.DAY and DB.run('update', "UPDATE housing_tenures SET status = 'ended' WHERE id = ?", { id }) then
            Homes.evicted[id] = nil
            exports.rp_inventory:DeleteStash(Homes.stashId(id, false))
            exports.rp_inventory:DeleteStash(Homes.stashId(id, true))
        end
    end
    local ok, rows = DB.run('query', "SELECT t.id, t.place FROM housing_tenures t JOIN characters c ON c.id = t.character_id WHERE t.status = 'active' AND c.deleted_at IS NOT NULL")
    for _, row in ipairs(ok and rows or {}) do
        local home = Homes.list[row.place]
        if home and home.tenure and home.tenure.id == row.id and DB.run('update', "UPDATE housing_tenures SET status = 'ended', ended_at = ? WHERE id = ?", { os.time(), row.id }) then
            Homes.clear(home)
            exports.rp_inventory:DeleteStash(Homes.stashId(row.id, false))
            exports.rp_inventory:DeleteStash(Homes.stashId(row.id, true))
        end
    end
end

-- Schlüssel, Schloss, Alarmanlage ------------------------------------------------------------------------

-- Erst bezahlen, dann fn. Klappt fn nicht, kommt das Geld zurück.
local function paid(src, id, amount, reason, fn)
    local ok, err = Core.RemoveMoney(src, 'bank', amount, reason)
    if not ok then return false, err end
    ok, err = fn()
    if ok then return true end
    Core.AddMoneyTo(id, 'bank', amount, 'Rückgabe: ' .. reason)
    return false, err
end

Do.change('any', 'key', function(src, id, place)
    local home = Homes.list[place]
    if not near(src, home) then return false, 'too_far' end
    if not Homes.role(home, id) then return false, 'not_resident' end
    if home.tenure.sealed then return false, 'sealed' end
    if not exports.rp_inventory:CanCarry(src, 'home_key', 1) then return false, 'no_space' end
    return paid(src, id, Config.KeyPrice, 'Ersatzschlüssel: ' .. home.label, function() return giveKey(src, home) end)
end)

Do.change('any', 'lock', function(src, id, place)
    local home, err = owner(src, id, place)
    if not home then return false, err end
    if not exports.rp_inventory:CanCarry(src, 'home_key', 1) then return false, 'no_space' end
    return paid(src, id, Config.LockPrice, 'Neues Schloss: ' .. home.label, function()
        local t = home.tenure
        if not DB.run('update', 'UPDATE housing_tenures SET lock_no = ? WHERE id = ?', { t.lock + 1, t.id }) then return false, 'database_error' end
        t.lock, home.open = t.lock + 1, nil
        giveKey(src, home)
        return true
    end)
end)

Do.change('any', 'alarm', function(src, id, place)
    local home, err = owner(src, id, place)
    if not home then return false, err end
    if home.kind ~= 'own' or home.price < Config.Alarm.minPrice then return false, 'no_alarm_here' end
    if home.tenure.alarm then return false, 'has_alarm' end
    return paid(src, id, Config.Alarm.price, 'Alarmanlage: ' .. home.label, function()
        if not DB.run('update', 'UPDATE housing_tenures SET alarm = 1 WHERE id = ?', { home.tenure.id }) then return false, 'database_error' end
        home.tenure.alarm = true
        return true
    end)
end)

-- Angebote an die Person daneben: Haus verkaufen, Mitbewohner aufnehmen ----------------------------------------

local function nearest(src)
    local at, best, gap = Position(src), nil, 3.0
    for _, other in ipairs(Core.GetActiveSources()) do
        local there = other ~= src and GetPlayerRoutingBucket(other) == GetPlayerRoutingBucket(src) and Position(other)
        local distance = there and Distance(at, there)
        if distance and distance < gap and CanAct(other) then best, gap = other, distance end
    end
    return best
end

local function offer(src, id, home, entry)
    local target = nearest(src)
    if not target then return false, 'nobody_near' end
    if offers[target] and offers[target].ends > GetGameTimer() then return false, 'person_busy' end
    local targetId = CharacterId(target)
    if Homes.role(home, targetId) then return false, 'lives_here' end
    if entry.kind == 'sale' then
        local free = Homes.limit(targetId, home.kind)
        if not free then return false, 'person_has_houses' end
    end
    entry.place, entry.tenure, entry.from, entry.owner, entry.ends = home.place, home.tenure.id, src, id, GetGameTimer() + Config.OfferSeconds * 1000
    offers[target] = entry
    local _, name = CharacterId(src)
    TriggerClientEvent('rp_housing:client:offer', target, { kind = entry.kind, label = home.label, by = name, price = entry.price, seconds = Config.OfferSeconds, size = home.size.label })
    return true
end

Do.read('any', 'sell', function(src, id, place, price)
    local home, err = owner(src, id, place)
    if not home then return false, err end
    price = math.tointeger(tonumber(price))
    if home.kind ~= 'own' then return false, 'not_owner' end
    if not price or price < 1 or price > Config.MaxPrice then return false, 'bad_price' end
    local empty, why = Homes.isEmpty(home.tenure.id)
    if not empty then return false, why end
    return offer(src, id, home, { kind = 'sale', price = price })
end)

Do.read('any', 'member:add', function(src, id, place)
    local home, err = owner(src, id, place)
    if not home then return false, err end
    local count = 0
    for _ in pairs(home.tenure.members) do count = count + 1 end
    if count >= Config.MaxMembers then return false, 'members_full' end
    return offer(src, id, home, { kind = 'member' })
end)

local function buy(src, id, home, entry)
    local free, full = Homes.limit(id, home.kind)
    if not free then return false, full end
    if home.tenure.sealed then return false, 'sealed' end
    local empty = Homes.isEmpty(home.tenure.id)
    if not empty or Inside.others(home) then return false, 'offer_expired' end
    if not exports.rp_inventory:CanCarry(src, 'home_key', 1) then return false, 'no_space' end
    local _, name = CharacterId(src)
    local row = open(home, id, name, entry.price, home.tenure)
    if not row then return false, 'database_error' end
    local done, err = Core.TransferBetween(id, 'bank', entry.owner, 'bank', entry.price, buyTag('own', row.id) .. ' ' .. home.label, sellTag(row.id) .. ' ' .. home.label)
    if not done then
        if err == 'database_error' then home.pending = true return false, 'payment_pending' end
        cancel(home, row)
        return false, err
    end
    if not activate(home, row) then home.pending = true return false, 'payment_pending' end
    if CharacterId(src) == id then giveKey(src, home) end
    Homes.notifyCharacter(entry.owner, 'Haus verkauft', ('%s für %d $'):format(home.label, entry.price))
    return true
end

Do.change('any', 'answer', function(src, id, accept)
    local entry = offers[src]
    offers[src] = nil
    if not entry or entry.ends < GetGameTimer() then return false, 'offer_expired' end
    local home = Homes.list[entry.place]
    if not home.tenure or home.tenure.id ~= entry.tenure then return false, 'offer_expired' end
    if CharacterId(entry.from) ~= entry.owner then return false, 'offer_expired' end
    if accept ~= true then Notice(entry.from, 'Die Person hat abgelehnt.', true) return true end
    if not near(src, home) and not Near(src, home.door.door, 8.0) then return false, 'too_far' end
    if entry.kind == 'sale' then
        local ok, err = buy(src, id, home, entry)
        if not ok then Notice(entry.from, 'Der Verkauf hat nicht geklappt.', true) end
        return ok, err
    end
    if home.tenure.sealed then return false, 'sealed' end
    if Homes.role(home, id) then return false, 'lives_here' end
    if not DB.run('query', 'INSERT INTO housing_members (tenure_id, character_id) VALUES (?, ?)', { home.tenure.id, id }) then return false, 'database_error' end
    local _, name = CharacterId(src)
    home.tenure.members[id] = name
    Homes.changed(home)
    exports.rp_inventory:AddItem(src, 'home_key', 1, Homes.keyMeta(home))
    Notice(entry.from, name .. ' wohnt jetzt mit dir zusammen.')
    return true
end)

-- Der Besitzer wirft jemanden hinaus, oder ein Mitbewohner zieht selbst aus (ohne memberId).
Do.change('any', 'member:remove', function(src, id, place, memberId)
    local home = Homes.list[place]
    if not near(src, home) then return false, 'too_far' end
    local role = Homes.role(home, id)
    memberId = role == 'member' and id or math.tointeger(tonumber(memberId))
    if not role then return false, 'not_resident' end
    if not memberId or not home.tenure.members[memberId] then return false, 'member_gone' end
    if not DB.run('update', 'DELETE FROM housing_members WHERE tenure_id = ? AND character_id = ?', { home.tenure.id, memberId }) then return false, 'database_error' end
    home.tenure.members[memberId] = nil
    Homes.changed(home, memberId)
    if memberId ~= id then Homes.notifyCharacter(memberId, home.label, 'Du wohnst dort nicht mehr.') end
    return true
end)

AddEventHandler('rp_core:server:characterUnloaded', function(src) offers[src] = nil end)
