GangBridge = {}

function GangBridge.request(name, ...) return Core.Await('rp_gangs:' .. name, ...) end
function GangBridge.notice(code)
    local en = GangSettings.locale == 'en'
    local message
    if code == 'no_character' then
        message = en and 'The gang tablet is unavailable for this character right now.' or 'Das Gang-Tablet ist für diesen Charakter gerade nicht verfügbar.'
    else
        message = en and 'The gang tablet could not be opened.' or 'Das Gang-Tablet konnte nicht geöffnet werden.'
    end
    TriggerEvent('rp_inventory:client:notice', { text = message, error = true })
end
function GangBridge.onUnload(handler)
    RegisterNetEvent('rp_core:client:characterUnloaded', handler)
end
