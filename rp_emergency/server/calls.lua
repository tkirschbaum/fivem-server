-- Notrufe aus dem Handy, von Bewusstlosen und von anderen Skripten
Calls = {}
local KEEP, MERGE_SECONDS = 12, 120
local lists, counter = {}, 0 -- lists[beruf] = { neuester zuerst }

local function view(call)
    return { id = call.id, title = call.title, text = call.text, x = call.coords.x, y = call.coords.y, z = call.coords.z, minutes = (GetGameTimer() - call.at) // 60000, takenBy = call.takenBy }
end

-- Woran dieser Kollege gerade arbeitet: der letzte übernommene Einsatz der vergangenen halben Stunde
function Calls.of(job, characterId)
    for _, call in ipairs(lists[job] or {}) do
        if call.takenId == characterId and GetGameTimer() - call.takenAt < 30 * 60000 then return call.title end
    end
end

local function send(job, call)
    for _, src in ipairs(exports.rp_jobs:GetOnDuty(job)) do TriggerClientEvent('rp_emergency:client:call', src, view(call)) end
end

-- call = { title, text, coords, from = Handynummer oder nil }
function Calls.add(job, call)
    local list = lists[job] or {}
    lists[job] = list
    for _, old in ipairs(list) do
        -- Text und Standort kommen als zwei Nachrichten, das ist ein Einsatz.
        if call.from and old.from == call.from and GetGameTimer() - old.at < MERGE_SECONDS * 1000 then
            if call.text ~= '' then old.text = (old.text == '' and call.text or old.text .. ' ' .. call.text):sub(1, 400) end
            old.coords = call.coords
            send(job, old)
            return old.id
        end
    end
    counter = counter + 1
    call.id, call.at = counter, GetGameTimer()
    table.insert(list, 1, call)
    list[KEEP + 1] = nil
    send(job, call)
    return call.id
end

AddEventHandler('rp_phone:server:serviceMessage', function(number, message)
    for job, dept in pairs(Config.Departments) do
        if dept.service.number == number then
            if #exports.rp_jobs:GetOnDuty(job) == 0 then
                exports.rp_phone:SendServiceMessage(number, message.from, 'Im Moment ist leider niemand im Dienst.')
            end
            Calls.add(job, { title = 'Notruf von ' .. tostring(message.from), text = not message.isLocation and tostring(message.text or ''):sub(1, 300) or '', coords = message.coords, from = message.from })
        end
    end
end)

function Calls.list(job)
    local result = {}
    for index, call in ipairs(lists[job] or {}) do result[index] = view(call) end
    return result
end
Do.on('duty', 'calls', function(_, _, job) return Calls.list(job.name) end)

Do.on('duty', 'calls:take', function(src, dept, job, id)
    for _, call in ipairs(lists[job.name] or {}) do
        if call.id == id then
            if call.takenBy then return false, 'call_taken' end
            call.takenBy, call.takenId, call.takenAt = Core.GetCharacter(src).name, CharacterId(src), GetGameTimer()
            if call.from and GetResourceState('rp_phone') == 'started' then exports.rp_phone:SendServiceMessage(dept.service.number, call.from, dept.accepted) end
            for _, other in ipairs(exports.rp_jobs:GetOnDuty(job.name)) do if other ~= src then Notice(other, call.takenBy .. ' übernimmt: ' .. call.title .. '.') end end
            return true
        end
    end
    return false, 'call_gone'
end)

-- Für andere Skripte, z. B. Überfälle: AddCall('police', { title = 'Überfall', text = 'Laden in Sandy Shores', coords = vector3 })
exports('AddCall', function(job, call)
    if not Config.Departments[job] or type(call) ~= 'table' or type(call.title) ~= 'string' or not call.coords then return false, 'invalid_data' end
    return Calls.add(job, { title = call.title:sub(1, 60), text = tostring(call.text or ''):sub(1, 300), coords = { x = call.coords.x + 0.0, y = call.coords.y + 0.0, z = call.coords.z + 0.0 } })
end)
