-- Gemeinsames: Prüfungen und Anfragen
function Notice(src, text, isError) TriggerClientEvent('rp_inventory:client:notice', src, { text = text, error = isError == true }) end

function Position(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped), ped
end
function Distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
function VehicleOf(src)
    local _, ped = Position(src)
    return ped and GetVehiclePedIsIn(ped, false) or 0
end
function CharacterId(src)
    local character = Core.GetCharacter(src)
    return character and character.id or nil
end

-- Lebt, ist frei und in der normalen Welt
function CanAct(src)
    local coords, ped = Position(src)
    if not coords or not Core.GetCharacter(src) or GetEntityHealth(ped) <= 0 or GetPlayerRoutingBucket(src) ~= 0 then return false end
    if exports.rp_inventory:IsRestrained(src) then return false end
    return GetResourceState('rp_emergency') ~= 'started' or exports.rp_emergency:IsJailed(src) ~= true
end
function Near(src, place, reach)
    local coords = Position(src)
    return coords ~= nil and Distance(coords, place) <= reach
end

function Mechanics() return exports.rp_jobs:GetOnDuty(Config.Job) or {} end
function OnDuty(src) return exports.rp_jobs:IsOnDuty(src, Config.Job) == true end

-- Anfragen vom Client. Je Spieler läuft immer nur eine. level: 'any', 'staff' Mitarbeiter, 'duty' Mitarbeiter im Dienst
Do = {}
local working = {}
function Do.on(level, name, fn)
    Core.RegisterCallback('rp_mechanic:' .. name, function(src, ...)
        if working[src] then return false, 'busy' end
        if not CanAct(src) then return false, 'not_now' end
        if level ~= 'any' then
            local job = exports.rp_jobs:GetJob(src)
            if not job or job.name ~= Config.Job then return false, 'no_mechanic' end
            if level == 'duty' and not job.duty then return false, 'off_duty' end
        end
        working[src] = true
        local result = table.pack(pcall(fn, src, ...))
        working[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end
AddEventHandler('playerDropped', function() working[source] = nil end)

local function register()
    local ok, err = exports.rp_jobs:RegisterJob(Config.Job, {
        label = 'Mechaniker', kind = 'hired', account = true, salary = true, service = Config.Service, office = Config.Office, grades = Config.Grades,
    })
    if not ok then print('^1[rp_mechanic] Beruf nicht angemeldet: ' .. tostring(err) .. '^7') end
end
register()
AddEventHandler('onResourceStart', function(resource) if resource == 'rp_jobs' then register() end end)

-- Die Clients zeigen damit den passenden Hinweis. Entschieden wird beim Öffnen.
CreateThread(function()
    while true do
        if GetResourceState('rp_jobs') == 'started' then
            local count = #Mechanics()
            if GlobalState.rpMechanics ~= count then GlobalState.rpMechanics = count end
        end
        Wait(3000)
    end
end)
