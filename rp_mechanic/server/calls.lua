-- Nachrichten an die Werkstatt aus dem Handy
local calls, counter, KEEP = {}, 0, 6 -- neueste zuerst

local function view(call) return { id = call.id, text = call.text, x = call.coords.x, y = call.coords.y, z = call.coords.z, minutes = (GetGameTimer() - call.at) // 60000, takenBy = call.takenBy } end

AddEventHandler('rp_phone:server:serviceMessage', function(number, message)
    if number ~= Config.Service.number then return end
    local staff = Mechanics()
    if #staff == 0 then
        exports.rp_phone:SendServiceMessage(number, message.from, 'Gerade ist niemand im Dienst. In der Werkstatt am Flughafen kannst du dein Auto selbst reparieren und tunen.')
        return
    end
    -- Text und Standort kommen als zwei Nachrichten, das ist ein Auftrag.
    local call = calls[1]
    if not call or call.from ~= message.from or GetGameTimer() - call.at > 120000 then
        counter = counter + 1
        call = { id = counter, from = message.from, text = '', at = GetGameTimer() }
        table.insert(calls, 1, call)
        calls[KEEP + 1] = nil
    end
    if not message.isLocation and #call.text < 300 then call.text = (call.text .. ' ' .. tostring(message.text or '')):gsub('^%s+', '') end
    call.coords = { x = message.coords.x, y = message.coords.y, z = message.coords.z }
    for _, src in ipairs(staff) do TriggerClientEvent('rp_mechanic:client:call', src, view(call)) end
end)

Do.on('duty', 'calls', function()
    local list = {}
    for index, call in ipairs(calls) do list[index] = view(call) end
    return list
end)

Do.on('duty', 'calls:take', function(src, id)
    for _, call in ipairs(calls) do
        if call.id == id then
            if not call.takenBy then
                call.takenBy = Core.GetCharacter(src).name
                if GetResourceState('rp_phone') == 'started' then exports.rp_phone:SendServiceMessage(Config.Service.number, call.from, 'Ein Mechaniker ist unterwegs zu dir.') end
                for _, other in ipairs(Mechanics()) do if other ~= src then Notice(other, call.takenBy .. ' übernimmt den Auftrag.') end end
            end
            return view(call)
        end
    end
    return false, 'call_gone'
end)
