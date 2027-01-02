Messages = {}
local int = DB.int
local lastSent = {}

-- Entfernt Steuerzeichen und Ränder. Liefert nil, wenn nichts oder zu viel übrig bleibt.
function Messages.clean(text, limit)
    if type(text) ~= 'string' or #text > limit * 4 or not utf8.len(text) then return nil end
    text = text:gsub('\r', ''):gsub('[%z\1-\9\11-\31\127]', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    local length = utf8.len(text)
    return length > 0 and length <= limit and text or nil
end

local function public(row)
    return {
        id = int(row.id), from = int(row.sender), to = int(row.receiver), text = row.text,
        x = row.x and tonumber(row.x) ~= 0 and tonumber(row.x) or nil, y = row.x and tonumber(row.x) ~= 0 and tonumber(row.y) or nil, read = int(row.is_read) == 1, time = int(row.time),
    }
end

local COLUMNS = 'm.id, m.sender, m.receiver, m.text, m.x, m.y, m.is_read, UNIX_TIMESTAMP(m.created_at) AS time'

-- x = 0 heißt: kein Standort. Neueste Unterhaltung zuerst: { partner, unread, last }
function Messages.threads(number)
    local ok, rows = DB.query(([[SELECT %s, t.partner, t.unread FROM (
            SELECT partner, MAX(id) AS last, CAST(SUM(unread) AS UNSIGNED) AS unread FROM (
                SELECT receiver AS partner, id, 0 AS unread FROM phone_messages WHERE sender = ? AND sender_deleted = 0
                UNION ALL
                SELECT sender, id, is_read = 0 FROM phone_messages WHERE receiver = ? AND receiver_deleted = 0
            ) own GROUP BY partner
        ) t JOIN phone_messages m ON m.id = t.last ORDER BY m.id DESC LIMIT ?]]):format(COLUMNS), { number, number, Config.HistoryCount })
    if not ok then return false, 'database_error' end
    local result = {}
    for i, row in ipairs(rows) do result[i] = { partner = int(row.partner), unread = int(row.unread), last = public(row) } end
    return result
end

local function save(sender, receiver, text, coords)
    local ok, id = DB.insert('INSERT INTO phone_messages (sender, receiver, text, x, y) VALUES (?, ?, ?, ?, ?)',
        { sender, receiver, text, coords and coords.x or 0, coords and coords.y or 0 })
    id = ok and int(id)
    if not id then return false, 'database_error' end
    return { id = id, from = sender, to = receiver, text = text, x = coords and coords.x, y = coords and coords.y, read = false, time = os.time() }
end

-- Zeigt die Nachricht an, wenn gerade jemand das Handy dabeihat
local function deliver(message)
    local src = Phones.holders[message.to]
    local phone = src and Phones.get(message.to)
    if not phone then return end
    local readable = Sessions.canRead(src, phone)
    TriggerClientEvent('rp_phone:client:message', src, {
        phone = message.to, settings = phone.settings, readable = readable,
        message = readable and message or nil, name = readable and Contacts.nameFor(message.to, message.from) or nil,
    })
end

-- Von einem Dienst an eine Nummer, für andere Skripte
function Messages.fromService(service, number, text)
    text = Messages.clean(text, Config.MessageLength)
    if not text then return false, 'invalid_text' end
    local phone, err = Phones.get(number)
    if not phone then return false, err end
    local message, reason = save(service, phone.number, text)
    if not message then return false, reason end
    deliver(message)
    return true
end

Sessions.on('send', 'unlocked', function(src, data, phone)
    local to = int(data.to)
    if not to then return false, 'number_unknown' end
    if to == phone.number then return false, 'own_number' end
    local now = GetGameTimer()
    if lastSent[src] and now - lastSent[src] < Config.MessageGap then return false, 'too_fast' end
    lastSent[src] = now

    local coords, text
    if data.location then
        local position = Core.GetPlace(src) or GetEntityCoords(GetPlayerPed(src))
        coords, text = { x = position.x, y = position.y }, 'Standort'
    else
        text = Messages.clean(data.text, Config.MessageLength)
        if not text then return false, 'invalid_text' end
    end

    local service = Services.list[to]
    if service then
        if not service.messages then return false, 'no_messages' end
    else
        local target, err = Phones.get(to)
        if not target then return false, err end
    end
    local message, err = save(phone.number, to, text, coords)
    if not message then return false, err end
    if service then
        local position = Core.GetPlace(src) or GetEntityCoords(GetPlayerPed(src))
        TriggerEvent('rp_phone:server:serviceMessage', to, {
            src = src, from = phone.number, text = text, isLocation = coords ~= nil, coords = { x = position.x, y = position.y, z = position.z },
        })
    else
        deliver(message)
    end
    return message
end)

-- Der Absender sieht danach "gelesen", wenn er die Unterhaltung gerade offen hat.
local function markRead(phone, partner)
    local ok, changed = DB.update('UPDATE phone_messages SET is_read = 1 WHERE receiver = ? AND sender = ? AND is_read = 0', { phone.number, partner })
    local holder = ok and int(changed) ~= 0 and Phones.holders[partner]
    if holder then TriggerClientEvent('rp_phone:client:read', holder, { phone = partner, partner = phone.number }) end
    return ok
end

Sessions.on('thread', 'unlocked', function(_, data, phone)
    local partner = int(data.partner)
    if not partner then return false, 'number_unknown' end
    local ok, rows = DB.query(([[SELECT %s FROM phone_messages m
        WHERE (m.sender = ? AND m.receiver = ? AND m.sender_deleted = 0) OR (m.receiver = ? AND m.sender = ? AND m.receiver_deleted = 0)
        ORDER BY m.id DESC LIMIT ?]]):format(COLUMNS), { phone.number, partner, phone.number, partner, Config.ThreadCount })
    if not ok then return false, 'database_error' end
    local result = {}
    for i, row in ipairs(rows) do result[#rows - i + 1] = public(row) end
    markRead(phone, partner)
    return result
end)

Sessions.on('read', 'unlocked', function(_, data, phone)
    local partner = int(data.partner)
    if not partner or not markRead(phone, partner) then return false, 'database_error' end
    return true
end)

Sessions.on('deleteThread', 'unlocked', function(_, data, phone)
    local partner, number = int(data.partner), phone.number
    if not partner then return false, 'number_unknown' end
    local ok = DB.update('UPDATE phone_messages SET sender_deleted = 1 WHERE sender = ? AND receiver = ?', { number, partner })
        and DB.update('UPDATE phone_messages SET receiver_deleted = 1, is_read = 1 WHERE receiver = ? AND sender = ?', { number, partner })
    if not ok then return false, 'database_error' end
    DB.update('DELETE FROM phone_messages WHERE sender_deleted = 1 AND receiver_deleted = 1 AND ((sender = ? AND receiver = ?) OR (sender = ? AND receiver = ?))',
        { number, partner, partner, number })
    return true
end)

-- Kontakte --------------------------------------------------------------------------

Contacts = {}

function Contacts.list(number)
    local ok, rows = DB.query('SELECT id, name, number, favorite FROM phone_contacts WHERE phone = ? ORDER BY name', { number })
    if not ok then return false, 'database_error' end
    for _, row in ipairs(rows) do row.id, row.number, row.favorite = int(row.id), int(row.number), int(row.favorite) == 1 end
    return rows
end

-- Name, den dieses Handy für eine Nummer anzeigt, sonst nil
function Contacts.nameFor(phone, number)
    if not number then return nil end
    if Services.list[number] then return Services.list[number].label end
    local ok, name = DB.scalar('SELECT name FROM phone_contacts WHERE phone = ? AND number = ?', { phone, number })
    return ok and name or nil
end

Sessions.on('saveContact', 'unlocked', function(_, data, phone)
    local name, number, id = Messages.clean(data.name, 30), int(data.number), int(data.id)
    if not name then return false, 'invalid_name' end
    name = name:gsub('\n', ' ')
    if not number or number < 1 or number > 999999 then return false, 'invalid_number' end
    if number == phone.number then return false, 'own_number' end
    local ok, other = DB.scalar('SELECT id FROM phone_contacts WHERE phone = ? AND number = ?', { phone.number, number })
    if not ok then return false, 'database_error' end
    if other and int(other) ~= id then return false, 'contact_exists' end
    if id then
        ok = DB.update('UPDATE phone_contacts SET name = ?, number = ? WHERE id = ? AND phone = ?', { name, number, id, phone.number })
    else
        local counted, count = DB.scalar('SELECT COUNT(*) AS n FROM phone_contacts WHERE phone = ?', { phone.number })
        if not counted then return false, 'database_error' end
        if int(count) >= Config.MaxContacts then return false, 'too_many_contacts' end
        ok = DB.insert('INSERT INTO phone_contacts (phone, name, number) VALUES (?, ?, ?)', { phone.number, name, number })
    end
    if not ok then return false, 'database_error' end
    return Contacts.list(phone.number)
end)

Sessions.on('deleteContact', 'unlocked', function(_, data, phone)
    if not DB.update('DELETE FROM phone_contacts WHERE id = ? AND phone = ?', { int(data.id) or 0, phone.number }) then return false, 'database_error' end
    return Contacts.list(phone.number)
end)

Sessions.on('favorite', 'unlocked', function(_, data, phone)
    if type(data.favorite) ~= 'boolean' then return false, 'invalid_data' end
    if not DB.update('UPDATE phone_contacts SET favorite = ? WHERE id = ? AND phone = ?', { data.favorite and 1 or 0, int(data.id) or 0, phone.number }) then return false, 'database_error' end
    return Contacts.list(phone.number)
end)

-- Schickt die eigene Nummer an alle Handys in der Nähe. Gespeichert wird sie erst, wenn der andere das will.
local lastShared = {}
Sessions.on('share', 'unlocked', function(src, data, phone)
    local name = Messages.clean(data.name, 30)
    if not name then return false, 'invalid_name' end
    name = name:gsub('\n', ' ')
    local now = GetGameTimer()
    if lastShared[src] and now - lastShared[src] < 3000 then return false, 'too_fast' end
    lastShared[src] = now
    local coords, bucket, count = GetEntityCoords(GetPlayerPed(src)), GetPlayerRoutingBucket(src), 0
    for _, other in ipairs(Core.GetActiveSources()) do
        local ped = other ~= src and GetPlayerRoutingBucket(other) == bucket and GetPlayerPed(other)
        if ped and ped ~= 0 and #(GetEntityCoords(ped) - coords) <= Config.ShareDistance then
            local number = Phones.ofPlayer(other)
            local target = number and Phones.get(number)
            if target and Sessions.canRead(other, target) then
                count = count + 1
                TriggerClientEvent('rp_phone:client:shared', other, { phone = number, settings = target.settings, number = phone.number, name = name })
            end
        end
    end
    if count == 0 then return false, 'nobody_near' end
    return { count = count }
end)

AddEventHandler('playerDropped', function() lastSent[source], lastShared[source] = nil, nil end)
