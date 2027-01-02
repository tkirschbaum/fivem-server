-- Die Kategorie "Job" der Mechaniker im Rad (rp_wheel)
local calls, askedAt, asking = nil, -5000, false

local function recentCalls()
    if not asking and GetGameTimer() - askedAt > 2000 then
        asking = true
        CreateThread(function()
            calls = Core.Await('rp_mechanic:calls') or calls
            asking, askedAt = false, GetGameTimer()
        end)
    end
    return calls
end

local function street(call)
    local name = GetStreetNameFromHashKey((GetStreetNameAtCoord(call.x + 0.0, call.y + 0.0, call.z + 0.0)))
    return name ~= '' and name or 'Los Santos'
end

local function entries(context)
    if not IsMechanic() then return false end
    if not OnDuty() then return false, 'Du bist nicht im Dienst' end
    local open, known = {}, recentCalls()
    for index, call in ipairs(known or {}) do
        open[index] = { id = 'call:' .. call.id, label = ('%s, %s%s'):format(street(call), call.minutes < 1 and 'gerade eben' or ('vor %d Min.'):format(call.minutes), call.takenBy and ' (übernommen)' or ''), icon = call.takenBy and 'check' or 'pin' }
    end
    return {
        { id = 'repair', label = 'Fahrzeug bearbeiten', icon = 'car', off = context.seated and 'Steig dafür aus' or not context.vehicle and 'Kein Fahrzeug in der Nähe' or nil },
        { id = 'calls', label = 'Aufträge', icon = 'phone', off = not known and 'Einen Moment …' or #open == 0 and 'Keine Aufträge' or nil, entries = open },
        { id = 'home', label = 'Weg zur Werkstatt', icon = 'pin' },
    }
end

local function choose(id, context)
    if id == 'repair' then
        if context.entity and DoesEntityExist(context.entity) then Workshop.open(context.entity) end
    elseif id == 'home' then
        SetNewWaypoint(Config.Blip.x, Config.Blip.y)
    else
        local call, err = Core.Await('rp_mechanic:calls:take', tonumber(id:match('^call:(%d+)$')))
        if not call then return Notice(err) end
        askedAt = -5000
        SetNewWaypoint(call.x + 0.0, call.y + 0.0)
        Notice('Der Ort ist auf deiner Karte markiert.', false)
    end
end

local function register() exports.rp_wheel:Register('mechanic', { label = 'Job', icon = 'badge', order = 40, entries = entries, select = choose }) end
AddEventHandler('rp_wheel:client:ready', register)
CreateThread(function()
    Wait(1000)
    if GetResourceState('rp_wheel') == 'started' then register() end
end)
