-- Panikknopf: Alle Kollegen sehen eine Weile, wo die Person gerade ist. Noch einmal drücken beendet es.
Panic = {}
local active = {} -- [src] = { name, until_ }

function Panic.isOn(src) return active[src] ~= nil end

local function listeners()
    local list = {}
    for job in pairs(Config.Departments) do for _, src in ipairs(exports.rp_jobs:GetOnDuty(job)) do list[#list + 1] = src end end
    return list
end
local function tell(data) for _, other in ipairs(listeners()) do TriggerClientEvent('rp_emergency:client:panic', other, data) end end

local function stop(src)
    if not active[src] then return end
    active[src] = nil
    tell({ id = src, off = true })
end

local function follow(src)
    while active[src] and GetGameTimer() < active[src].until_ do
        local coords = Core.GetPlace(src) or Position(src)
        if coords then
            active[src].coords = { x = coords.x, y = coords.y, z = coords.z }
            tell({ id = src, name = active[src].name, x = coords.x, y = coords.y, z = coords.z })
        end
        Wait(3000)
    end
    stop(src)
end

Do.on('duty', 'panic', function(src, _, job)
    if active[src] then
        stop(src)
        return { on = false }
    end
    local coords, character = Core.GetPlace(src) or Position(src), Core.GetCharacter(src)
    if not coords then return false, 'not_now' end
    active[src] = { name = character.name, until_ = GetGameTimer() + Config.PanicSeconds * 1000 }
    local function call() return { title = 'Panikknopf: ' .. character.name, text = 'Braucht sofort Hilfe!', coords = { x = coords.x, y = coords.y, z = coords.z } } end
    Calls.add('police', call())
    if job.name ~= 'police' then Calls.add(job.name, call()) end
    CreateThread(function() follow(src) end)
    return { on = true }
end)

AddEventHandler('playerDropped', function() stop(source) end)
AddEventHandler('rp_core:server:characterUnloaded', function(src) stop(src) end)
AddEventHandler('rp_jobs:server:dutyChanged', function(src, job, on)
    if not Config.Departments[job] or on then return end
    stop(src)
    for id in pairs(active) do TriggerClientEvent('rp_emergency:client:panic', src, { id = id, off = true }) end
end)
