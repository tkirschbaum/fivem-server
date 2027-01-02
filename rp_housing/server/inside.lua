-- Wer gerade wo drinnen ist. Jede Wohnung hat ihre eigene Dimension, dort sieht man nur, wer auch drin ist.
Inside = { people = {} } -- [src] = { home oder nil (Besichtigung), label, room, bucket, door, at, ends }
local people = Inside.people
local guests = {} -- [src] = { place, ends } hereingelassen
local rings = {}  -- [src] = { place, ends, last }

local function now() return GetGameTimer() end

local function put(src, entry)
    SetPlayerRoutingBucket(src, entry.bucket)
    Core.SetPlace(src, { x = entry.door.x, y = entry.door.y, z = entry.door.z, heading = entry.door.h })
    people[src] = { home = entry.home, label = entry.label, room = entry.room, bucket = entry.bucket, door = entry.door, at = now(), ends = entry.ends }
    return { room = entry.room, label = entry.label, place = entry.home and entry.home.place, visit = entry.home == nil }
end

-- Nur der Zustand, ohne ihn zu bewegen
function Inside.forget(src)
    local entry = people[src]
    if not entry then return end
    people[src] = nil
    if not GetPlayerName(src) then return end
    Core.SetPlace(src)
    local bucket = GetPlayerRoutingBucket(src)
    if bucket == entry.bucket or entry.away then SetPlayerRoutingBucket(src, 0) end -- sonst hat ihn schon ein anderes Skript versetzt
end

-- Wen jemand abführt, der geht mit durch die Tür.
local function escorted(src)
    local target = GetResourceState('rp_emergency') == 'started' and exports.rp_emergency:GetEscorted(src)
    return target and GetPlayerName(target) and target or nil
end

function Inside.out(src)
    local entry = people[src]
    if not entry then return end
    Inside.forget(src)
    TriggerClientEvent('rp_housing:client:out', src, entry.door)
end
function Inside.clear(home)
    for src, entry in pairs(people) do
        if entry.home == home then
            exports.rp_inventory:CloseInventory(src)
            Inside.out(src)
        end
    end
end
function Inside.others(home, src)
    for other, entry in pairs(people) do if other ~= src and entry.home == home then return true end end
    return false
end

local function onDuty(src, job)
    local own = exports.rp_jobs:GetJob(src)
    return own and own.name == job and own.duty == true and own or nil
end
function Inside.officer(src, grade)
    local own = onDuty(src, Config.Police.job)
    return own and own.grade >= (grade or 1) and own or nil
end
local function patientInside(home)
    for src, entry in pairs(people) do
        local _, ped = Position(src)
        if entry.home == home and ped and GetEntityHealth(ped) <= 0 then return true end
    end
    return false
end

function Inside.mayEnter(src, home)
    if not home.tenure then return false, 'not_taken' end
    if (home.tenure.sealed or (home.search or 0) > now()) and Inside.officer(src) then return true end
    if onDuty(src, Config.Medic) and patientInside(home) then return true end
    if home.tenure.sealed then return false, 'sealed' end
    if (home.open or 0) > now() or Homes.hasKey(src, home) then return true end
    local guest = guests[src]
    if guest and guest.place == home.place and guest.ends > now() then return true end
    return false, 'locked'
end

local function outside(src, home)
    return home and not people[src] and Near(src, home.door.door) and GetVehiclePedIsIn(GetPlayerPed(src), false) == 0
end

Do.read('any', 'enter', function(src, _, place)
    local home = Homes.list[place]
    if not outside(src, home) then return false, 'too_far' end
    local ok, err = Inside.mayEnter(src, home)
    if not ok then return false, err end
    guests[src] = nil
    local entry = { home = home, label = home.label, room = home.room, bucket = home.bucket, door = home.door.door }
    local target = escorted(src)
    if target and not people[target] then TriggerClientEvent('rp_housing:client:moved', target, put(target, entry)) end
    return put(src, entry)
end)

Do.read('any', 'visit', function(src, _, place)
    local home = Homes.list[place]
    if not outside(src, home) then return false, 'too_far' end
    if home.tenure or home.pending then return false, 'taken' end
    return put(src, { label = home.label, room = home.room, bucket = Config.VisitBucket + src % 2000, door = home.door.door, ends = now() + Config.VisitMinutes * 60000 })
end)

-- Ohne Bewohner ansehen, für die Verwaltung ohne Zeitgrenze
function Inside.visit(src, room, door)
    return put(src, { label = Config.Interiors[room].label, room = room, bucket = Config.VisitBucket + src % 2000, door = door })
end

Do.read('any', 'leave', function(src)
    local entry = people[src]
    if not entry then return false, 'not_inside' end
    -- Gleich nach dem Betreten immer: Dann hat der Innenraum nicht geladen.
    if now() - entry.at > 15000 and not Near(src, Config.Interiors[entry.room].exit, 4.0, entry.bucket) then return false, 'too_far' end
    local target = escorted(src)
    if target and people[target] and people[target].bucket == entry.bucket then Inside.out(target) end
    Inside.forget(src)
    return entry.door
end)

-- Klingel ----------------------------------------------------------------------------------------------

Do.read('any', 'bell', function(src, _, place, text)
    local home = Homes.list[place]
    if not outside(src, home) then return false, 'too_far' end
    if not home.tenure or home.tenure.sealed then return false, 'not_taken' end
    if rings[src] and now() - rings[src].last < 8000 then return false, 'busy' end
    text = text ~= nil and text ~= '' and CleanText(text, 1, 60) or nil
    rings[src] = { place = place, ends = now() + Config.BellSeconds * 1000, last = now() }
    for other, entry in pairs(people) do
        if entry.home == home then TriggerClientEvent('rp_housing:client:bell', other, { from = src, text = text, seconds = Config.BellSeconds }) end
    end
    return true
end)

Do.read('any', 'bell:open', function(src, _, from)
    from = math.tointeger(tonumber(from))
    local entry, ring = people[src], from and rings[from]
    if not entry or not entry.home or not ring or ring.place ~= entry.home.place or ring.ends < now() then return false, 'bell_gone' end
    ring.ends = 0
    if not GetPlayerName(from) then return false, 'bell_gone' end
    guests[from] = { place = ring.place, ends = now() + 30000 }
    TriggerClientEvent('rp_housing:client:welcome', from, ring.place)
    return true
end)

-- Aufpassen --------------------------------------------------------------------------------------------

function Inside.check()
    for src, entry in pairs(people) do
        local at = Position(src)
        local bucket = at and GetPlayerRoutingBucket(src)
        if not at then people[src] = nil
        elseif entry.away then
            if now() > entry.away then SetPlayerRoutingBucket(src, entry.bucket) entry.away = nil end
        elseif bucket ~= entry.bucket then Inside.forget(src)
        elseif entry.ends and now() > entry.ends then Inside.out(src)
        -- Weit weg vom Innenraum: gefallen oder von einem anderen Skript versetzt, zum Beispiel ins Gefängnis
        elseif now() - entry.at > 15000 and Distance(at, Config.Interiors[entry.room].exit) > 60 then Inside.forget(src) end
    end
end
CreateThread(function()
    while true do
        Wait(2000)
        Inside.check()
    end
end)

-- Im Krankenhaus aufgewacht. Kurz warten, damit Verlorenes noch in der Wohnung liegen bleibt.
AddEventHandler('rp_characters:server:respawned', function(src)
    if not people[src] then return end
    Wait(200)
    Inside.forget(src)
end)
AddEventHandler('rp_core:server:characterUnloaded', function(src)
    Inside.forget(src)
    guests[src], rings[src] = nil, nil
end)
AddEventHandler('playerDropped', function() people[source], guests[source], rings[source] = nil, nil, nil end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src, entry in pairs(people) do
        Inside.forget(src)
        local _, ped = Position(src)
        if ped then SetEntityCoords(ped, entry.door.x, entry.door.y, entry.door.z - 1.0, false, false, false, false) end
    end
end)

-- Für andere Skripte: in welcher Wohnung jemand gerade ist, sonst false
exports('GetHome', function(src)
    local entry, id = people[tonumber(src)], CharacterId(tonumber(src))
    if not entry or not entry.home then return false end
    return { place = entry.home.place, label = entry.home.label, role = id and Homes.role(entry.home, id) or false }
end)
