-- Anrufe. Der Server führt Buch, der Ton läuft über rp_voice.
-- call = { id, caller = { src, number }, callee = Nummer, hidden, ringing = { [src] = Nummer }, other = { src, number }, startedAt, voice }
Calls = {}
local int = DB.int
local calls, callOf, lastId = {}, {}, 0

local function send(src, data) TriggerClientEvent('rp_phone:client:call', src, data) end

local function log(call)
    local answered = call.startedAt ~= nil
    DB.insert('INSERT INTO phone_calls (caller, callee, hidden, answered, seconds) VALUES (?, ?, ?, ?, ?)',
        { call.caller.number, call.callee, call.hidden and 1 or 0, answered and 1 or 0, answered and os.time() - call.startedAt or 0 })
end

-- reason: ended, no_answer, declined, unreachable
local function finish(call, reason)
    if calls[call.id] ~= call then return end
    calls[call.id] = nil
    local everyone = { [call.caller.src] = true }
    if call.other then everyone[call.other.src] = true end
    for src in pairs(call.ringing) do everyone[src] = true end
    for src in pairs(everyone) do
        if callOf[src] == call.id then callOf[src] = nil end
        send(src, { id = call.id, state = 'ended', reason = reason, missed = call.ringing[src] ~= nil })
    end
    if call.voice then exports.rp_voice:EndCall(call.voice) end
    CreateThread(function() log(call) end)
end

local function firstPhone(src) return (next(Phones.held[src] or {})) end

function Calls.dial(src, phone, to)
    if callOf[src] then return false, 'in_call' end
    if not to then return false, 'number_unknown' end
    if to == phone.number then return false, 'own_number' end

    local targets, service = {}, Services.list[to]
    if service then
        if not service.calls then return false, 'no_calls' end
        for _, agent in ipairs(service.agents) do
            local number = agent ~= src and GetPlayerName(agent) and firstPhone(agent)
            if number and not callOf[agent] then targets[agent] = number end
        end
        if not next(targets) then return false, 'nobody_there' end
    else
        local target, err = Phones.get(to)
        if not target then return false, err end
        if callOf[src] then return false, 'in_call' end
        local holder = Phones.holders[to]
        if not holder or holder == src or callOf[holder] then
            CreateThread(function() log({ caller = { number = phone.number }, callee = to, hidden = phone.settings.hideNumber }) end)
            return false, holder and 'line_busy' or 'unreachable'
        end
        targets[holder] = to
    end

    lastId = lastId + 1
    local call = { id = lastId, caller = { src = src, number = phone.number }, callee = to, hidden = phone.settings.hideNumber, ringing = targets }
    calls[call.id], callOf[src] = call, call.id
    for target in pairs(targets) do callOf[target] = call.id end
    for target, number in pairs(targets) do
        CreateThread(function()
            local own = Phones.get(number)
            local readable = own and Sessions.canRead(target, own)
            -- Bei Diensten steht dabei, wen der Anrufer wollte. Notrufe zeigen immer die Nummer.
            local shown = (service or not call.hidden) and phone.number or nil
            local name = shown and readable and Contacts.nameFor(number, shown) or nil
            if calls[call.id] ~= call or not call.ringing[target] then return end
            send(target, { id = call.id, state = 'incoming', number = shown, name = name, service = service and service.label or nil, settings = own and own.settings or nil })
        end)
    end
    SetTimeout(Config.RingSeconds * 1000, function()
        if calls[call.id] == call and not call.startedAt then finish(call, 'no_answer') end
    end)
    return { id = call.id, state = 'outgoing', number = to }
end

function Calls.accept(src, id)
    local call = calls[id]
    if not call or not call.ringing[src] then return false, 'call_over' end
    call.other = { src = src, number = call.ringing[src] }
    call.ringing[src] = nil
    call.startedAt = os.time()
    for other in pairs(call.ringing) do -- Kollegen beim selben Dienst
        callOf[other] = nil
        send(other, { id = id, state = 'ended', reason = 'taken' })
    end
    call.ringing = {}
    call.voice = exports.rp_voice:StartCall({ call.caller.src, src })
    send(call.caller.src, { id = id, state = 'active' })
    send(src, { id = id, state = 'active' })
    return true
end

function Calls.leave(src, reason)
    local call = calls[callOf[src]]
    if not call then return false, 'call_over' end
    if call.ringing[src] then
        call.ringing[src], callOf[src] = nil, nil
        send(src, { id = call.id, state = 'ended', reason = 'declined' })
        if not next(call.ringing) then finish(call, reason or 'declined') end
        return true
    end
    finish(call, 'ended')
    return true
end

-- Handy weggegeben, gesperrt oder gelöscht
function Calls.lost(src, number)
    local call = calls[callOf[src]]
    if not call then return end
    local used = call.ringing[src] or call.caller.src == src and call.caller.number or call.other and call.other.src == src and call.other.number
    if used == number then Calls.leave(src, 'unreachable') end
end

function Calls.history(number)
    local ok, rows = DB.query([[SELECT id, caller, callee, hidden, answered, seconds, UNIX_TIMESTAMP(created_at) AS time FROM phone_calls
        WHERE (caller = ? AND caller_deleted = 0) OR (callee = ? AND callee_deleted = 0) ORDER BY id DESC LIMIT ?]], { number, number, Config.HistoryCount })
    if not ok then return false, 'database_error' end
    local result = {}
    for i, row in ipairs(rows) do
        local outgoing = int(row.caller) == number
        local hidden = not outgoing and int(row.hidden) == 1
        result[i] = {
            id = int(row.id), outgoing = outgoing, number = outgoing and int(row.callee) or not hidden and int(row.caller) or nil,
            answered = int(row.answered) == 1, seconds = int(row.seconds), time = int(row.time),
        }
    end
    return result
end

Sessions.on('dial', 'unlocked', function(src, data, phone) return Calls.dial(src, phone, int(data.number)) end)
Sessions.on('accept', 'none', function(src, data) return Calls.accept(src, int(data.id)) end)
Sessions.on('hangup', 'none', function(src) return Calls.leave(src) end)
Sessions.on('calls', 'unlocked', function(_, _, phone) return Calls.history(phone.number) end)

Sessions.on('seenCalls', 'unlocked', function(_, data, phone)
    local id = int(data.id)
    if not id or id <= phone.seenCall then return true end
    -- Nie weiter als bis zum neuesten eigenen Anruf, sonst blieben künftige verpasste unsichtbar.
    local ok, newest = DB.scalar('SELECT MAX(id) AS id FROM phone_calls WHERE callee = ?', { phone.number })
    if not ok then return false, 'database_error' end
    id = math.min(id, int(newest) or 0)
    if not DB.update('UPDATE phones SET seen_call = ? WHERE number = ?', { id, phone.number }) then return false, 'database_error' end
    phone.seenCall = id
    return true
end)

Sessions.on('clearCalls', 'unlocked', function(_, _, phone)
    local ok = DB.update('UPDATE phone_calls SET caller_deleted = 1 WHERE caller = ?', { phone.number })
        and DB.update('UPDATE phone_calls SET callee_deleted = 1 WHERE callee = ?', { phone.number })
    if not ok then return false, 'database_error' end
    return true
end)
