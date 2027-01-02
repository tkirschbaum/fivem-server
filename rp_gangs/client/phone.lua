-- Die App "Crew" im Handy. Nur Mitglieder haben sie.
PhoneApp = {}
local registered = false

function PhoneApp.changed()
    if GetResourceState('rp_phone') ~= 'started' then registered = false return end
    local member = State.faction ~= nil
    if member == registered then return end
    registered = member
    if member then
        exports.rp_phone:RegisterApp({ id = 'crew', label = 'Crew', icon = 'shield', color = 'grey', url = 'https://cfx-nui-rp_gangs/web/phone.html' })
    else
        exports.rp_phone:RemoveApp('crew')
    end
end

local ALLOWED = { app = true, ['chat:send'] = true, ['chat:name'] = true }
RegisterNUICallback('phone', function(data, cb)
    local name = tostring(data.name)
    if not State.faction or not ALLOWED[name] then return cb({ ok = false, error = 'no_faction' }) end
    local result, err = Core.Await('rp_gangs:' .. name, data.a)
    local ok = result ~= false and result ~= nil
    cb({ ok = ok, data = result, error = not ok and (err or 'internal_error') or nil })
end)

RegisterNetEvent('rp_gangs:client:chat', function(message)
    if registered then exports.rp_phone:SendAppMessage('crew', 'chat', message) end
end)

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= 'rp_phone' then return end
    registered = false
    Wait(1000)
    PhoneApp.changed()
end)
