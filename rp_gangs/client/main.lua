local opened = false
local opening = false
local epoch = 0

local function close()
    if not opened then return end
    opened = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

RegisterCommand(GangSettings.command, function()
    if opened then close() return end
    if opening then return end
    opening = true
    local ticket = epoch
    local ok, result = GangBridge.request('request', 'read', { page = 'overview' })
    opening = false
    if ticket ~= epoch then return end
    if not ok then
        GangBridge.notice(result)
        return
    end
    opened = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = { locale = GangSettings.locale, payload = result } })
end, false)

RegisterKeyMapping(GangSettings.command, 'Gang-Tablet', 'keyboard', GangSettings.key)

RegisterNUICallback('request', function(data, cb)
    if not opened or type(data) ~= 'table' or type(data.action) ~= 'string' then
        cb({ ok = false, error = 'forbidden' })
        return
    end
    local isStash = data.action == 'stash'
    if isStash then SetNuiFocus(false, false) end
    local ok, result = GangBridge.request('request', data.action, data.payload or {})
    if isStash then
        if ok then
            opened = false
            SendNUIMessage({ action = 'close' })
        elseif opened then
            SetNuiFocus(true, true)
        end
    end
    cb({ ok = ok == true, data = ok and result or nil, error = not ok and result or nil })
end)

RegisterNUICallback('close', function(_, cb)
    close()
    cb({ ok = true })
end)

GangBridge.onUnload(function()
    epoch = epoch + 1
    close()
end)
AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then close() end
end)
