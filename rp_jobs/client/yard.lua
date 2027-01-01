-- Findet Platz für einen Auflieger. Was auf der Karte im Weg steht, weiß nur der Client, der Server prüft danach die Entfernung.
-- Ein Platz taugt, wenn der Auflieger und davor die Zugmaschine ungefähr gerade und ohne Hindernis stehen können.
local BLOCKS = 1 + 16     -- Gebäude und Gelände, Gegenstände. Geparkte Verkehrsfahrzeuge räumt der Server weg
local VEHICLES = 2
local RADIUS = 1.1        -- der Auflieger wird mit zwei dicken Strahlen abgetastet
local HEIGHT = 2.0        -- Mitte der Strahlen über dem Boden

-- { nach vorn, nach rechts, Drehung }: erst der Platz selbst, dann leicht vorgezogen, umgedreht, daneben, quer
local TRIES = {}
for _, turn in ipairs { 0, 180 } do for _, ahead in ipairs { 0.0, 1.5, 3.0, 5.0 } do TRIES[#TRIES + 1] = { ahead, 0.0, turn } end end
for _, side in ipairs { 4.0, -4.0, 8.0, -8.0, 12.0, -12.0 } do
    for _, turn in ipairs { 0, 180 } do for _, ahead in ipairs { 0.0, 5.0 } do TRIES[#TRIES + 1] = { ahead, side, turn } end end
end
for _, turn in ipairs { 90, 270, 45, 225, 135, 315 } do
    for _, ahead in ipairs { 0.0, 6.0, 12.0 } do TRIES[#TRIES + 1] = { ahead, 0.0, turn } end
end

local function groundAt(x, y, z)
    for _, above in ipairs { 2.5, 5.5 } do
        local found, height = GetGroundZFor_3dCoord(x, y, z + above, false)
        if (found == true or found == 1) and math.abs(height - z) < 5.5 then return height end
    end
    return nil
end

-- Beide Richtungen, weil ein Strahl, der in einem Hindernis beginnt, es übersehen kann
local function clearPaths(paths, flags)
    local handles = {}
    for _, path in ipairs(paths) do
        local a, b = path[1], path[2]
        handles[#handles + 1] = StartShapeTestCapsule(a.x, a.y, a.z, b.x, b.y, b.z, RADIUS, flags, 0, 7)
        handles[#handles + 1] = StartShapeTestCapsule(b.x, b.y, b.z, a.x, a.y, a.z, RADIUS, flags, 0, 7)
    end
    local free, pending, deadline = true, true, GetGameTimer() + 1000
    while pending and GetGameTimer() < deadline do
        pending = false
        for index, handle in pairs(handles) do
            local status, hit = GetShapeTestResult(handle)
            if status == 1 then pending = true
            else
                handles[index] = nil
                if status ~= 2 or hit == true or hit == 1 then free = false end
            end
        end
        if pending then Wait(0) end
    end
    return free and not pending
end

local function suits(spot, size, room, flags)
    local h = math.rad(spot.h)
    local fx, fy = -math.sin(h), math.cos(h)
    local tail, nose = -size[2] / 2, size[2] / 2
    -- Hinten darf er fast anstehen, schließlich ist das die Rampe.
    local marks, last = { tail + RADIUS + 0.2, 0.0, nose, nose + room }, nil
    local points = {}
    for index, along in ipairs(marks) do
        local x, y = spot.x + fx * along, spot.y + fy * along
        local z = groundAt(x, y, last and last.z or spot.z)
        if not z or last and math.abs(z - last.z) > 0.3 + 0.12 * (along - last.along) then return nil end
        last = { x = x, y = y, z = z, along = along }
        points[index] = last
    end
    local aside, paths = math.max(0.2, size[1] / 2 - RADIUS + 0.2), {}
    for _, side in ipairs { -aside, aside } do
        local dx, dy = fy * side, -fx * side
        for index = 1, 3 do
            local a, b = points[index], points[index + 1]
            paths[#paths + 1] = { { x = a.x + dx, y = a.y + dy, z = a.z + HEIGHT }, { x = b.x + dx, y = b.y + dy, z = b.z + HEIGHT } }
        end
    end
    if not clearPaths(paths, flags) then return nil end
    return points[2].z
end

Yard = {}

-- Ist die Gegend schon so weit geladen, dass sich etwas prüfen lässt?
function Yard.loaded(spot) return groundAt(spot.x, spot.y, spot.z) ~= nil end

-- Bis zu count brauchbare Plätze, die besten zuerst. skip: Plätze, die schon versucht wurden, dann zählen auch Fahrzeuge als Hindernis.
-- Wartet, also nur in einem Thread.
function Yard.find(spot, size, count, skip)
    local list, known = {}, {}
    for index, old in ipairs(skip or {}) do known[index] = old end
    local flags = #known > 0 and BLOCKS + VEHICLES or BLOCKS
    for _, room in ipairs { 14.0, 10.0 } do -- so viel Platz bleibt vorn für die Zugmaschine
        for _, try in ipairs(TRIES) do
            local heading = (spot.h + try[3]) % 360.0
            local h = math.rad(heading)
            local place = { x = spot.x - math.sin(h) * try[1] + math.cos(h) * try[2], y = spot.y + math.cos(h) * try[1] + math.sin(h) * try[2], z = spot.z, h = heading }
            local seen = false
            for _, old in ipairs(known) do
                seen = seen or math.abs(old.x - place.x) < 2.5 and math.abs(old.y - place.y) < 2.5 and math.abs((old.h - heading + 180.0) % 360.0 - 180.0) < 20.0
            end
            local ground = not seen and suits(place, size, room, flags)
            if ground then
                place.z = ground + 0.3
                list[#list + 1], known[#known + 1] = place, place
                if #list >= count then return list end
            end
        end
        if #list > 0 then return list end
    end
    return list
end
