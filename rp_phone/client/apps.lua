-- Apps aus anderen Skripten. Sie laufen als eigene Seite im Handy, siehe README.md
Apps = { list = {} }

function Apps.publish() SendNUIMessage({ action = 'apps', data = Apps.list }) end

local function remove(id)
    for i, app in ipairs(Apps.list) do if app.id == id then table.remove(Apps.list, i) return true end end
    return false
end

exports('RegisterApp', function(app)
    if type(app) ~= 'table' or type(app.id) ~= 'string' or type(app.label) ~= 'string' or type(app.url) ~= 'string' then return false, 'invalid_data' end
    remove(app.id)
    Apps.list[#Apps.list + 1] = {
        id = app.id, label = app.label, url = app.url, icon = app.icon, color = app.color, resource = GetInvokingResource(),
    }
    Apps.publish()
    return true
end)
exports('RemoveApp', function(id)
    local removed = remove(id)
    Apps.publish()
    return removed
end)
-- Kommt in der App an wie SendNUIMessage. Nur wenn sie gerade offen ist.
exports('SendAppMessage', function(id, action, data) SendNUIMessage({ action = 'appMessage', data = { id = id, action = action, data = data } }) end)

AddEventHandler('onClientResourceStop', function(resource)
    for i = #Apps.list, 1, -1 do if Apps.list[i].resource == resource then table.remove(Apps.list, i) end end
    Apps.publish()
end)
