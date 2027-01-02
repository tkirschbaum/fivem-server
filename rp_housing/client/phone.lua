-- Die App "Zuhause" im Handy
PhoneApp = {}
local registered = false

function PhoneApp.changed()
    if GetResourceState('rp_phone') ~= 'started' then registered = false return end
    if IsPlaying() == registered then return end
    registered = IsPlaying()
    if registered then
        exports.rp_phone:RegisterApp({ id = 'home', label = 'Zuhause', icon = 'key', color = 'green', url = 'https://cfx-nui-rp_housing/web/phone.html' })
    else
        exports.rp_phone:RemoveApp('home')
    end
end

local ALLOWED = { app = true, rent = true }
RegisterNUICallback('phone', function(data, cb)
    local name = tostring(data.name)
    if name == 'camera' then
        cb({ ok = true })
        return Camera.show(data.a)
    end
    if not registered or not ALLOWED[name] then return cb({ ok = false, error = 'invalid_data' }) end
    local result, err = Core.Await('rp_housing:' .. name, data.a)
    local ok = result ~= false and result ~= nil
    cb({ ok = ok, data = result, error = not ok and (err or 'internal_error') or nil })
end)
RegisterNUICallback('route', function(data, cb)
    cb({ ok = true })
    if tonumber(data.x) and tonumber(data.y) then
        SetNewWaypoint(data.x + 0.0, data.y + 0.0)
        Notice('Der Ort ist auf deiner Karte markiert.', false)
    end
end)

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= 'rp_phone' then return end
    registered = false
    Wait(1000)
    PhoneApp.changed()
end)
