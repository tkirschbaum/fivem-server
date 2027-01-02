-- Trucker: Auflieger finden, ankuppeln, fahren und mit Einparkhilfe an die Rampe stellen
local SETTINGS = Config.Jobs.truck
local PARK = SETTINGS.park
local work
local hooked = false   -- der eigene Auflieger hängt an der Zugmaschine
local state            -- Lage in der Rampe: { x, y, turn, gap, ok }
local corners          -- Umriss der Rampe auf dem Boden
local quiet            -- Bereich, in dem das Spiel gerade keine Fahrzeuge parkt
local dueAt, joltFrom = nil, 0
local tried = { haul = nil }  -- Plätze, an denen der Auflieger dieser Fracht schon stand
local checkedFor            -- Fracht, deren Ziel schon geprüft ist

local function flat(a, b) return #(vector3(a.x, a.y, 0.0) - vector3(b.x, b.y, 0.0)) end

local function trailer()
    local id = work and work.trailer
    if not id or not NetworkDoesNetworkIdExist(id) then return 0 end
    local entity = NetworkGetEntityFromNetworkId(id)
    return DoesEntityExist(entity) and entity or 0
end

local function drives(truck) return truck ~= 0 and GetPedInVehicleSeat(truck, -1) == PlayerPedId() end

local function isHooked(truck, mine)
    if truck == 0 or mine == 0 then return false end
    local found, attached = GetVehicleTrailerVehicle(truck)
    return (found == true or found == 1) and attached == mine
end

-- Kuppeln: Das Spiel rastet nur ein, wenn beide Teile fast genau treffen, auf unebenem Boden klappt das oft nicht.
-- Steht der Auflieger zu tief, kommt der Rahmen gar nicht darunter. Deshalb hilft das Skript nach, sobald die Zugmaschine gerade davor steht.
local AUTO, MANUAL = 1.3, 5.0 -- Meter zwischen Sattelplatte und Zapfen: von selbst, mit Taste

local function jointOf(vehicle, names, fallback)
    for _, name in ipairs(names) do
        local bone = GetEntityBoneIndexByName(vehicle, name)
        if bone and bone ~= -1 then return GetWorldPositionOfEntityBone(vehicle, bone) end
    end
    return GetOffsetFromEntityInWorldCoords(vehicle, 0.0, fallback, 0.0)
end

-- Abstand in Metern, wenn beide ungefähr in einer Linie stehen, sonst nil
local function jointGap(truck, mine)
    if truck == 0 or mine == 0 or Entity(mine).state.rpSetup then return nil end
    if math.abs((GetEntityHeading(truck) - GetEntityHeading(mine) + 180.0) % 360.0 - 180.0) > 50.0 then return nil end
    local low = GetModelDimensions(GetEntityModel(truck))
    local _, high = GetModelDimensions(GetEntityModel(mine))
    local a = jointOf(truck, { 'attach_female', 'attach_male' }, low.y + 1.8)
    local b = jointOf(mine, { 'attach_male', 'attach_female' }, high.y - 1.2)
    return math.abs(a.z - b.z) < 2.0 and flat(a, b) or nil
end

local function attach(truck, mine)
    if not NetworkHasControlOfEntity(mine) then return NetworkRequestControlOfEntity(mine) end
    AttachVehicleToTrailer(truck, mine, 10.0)
end

local function couple()
    local truck, mine = Work.vehicle(), trailer()
    local deadline = GetGameTimer() + 2000
    while GetGameTimer() < deadline and DoesEntityExist(truck) and DoesEntityExist(mine) do
        if isHooked(truck, mine) then return end
        attach(truck, mine)
        Wait(100)
    end
    Notice('Das hat nicht geklappt. Fahr ein Stück vor und setz noch einmal gerade zurück.')
end

-- Rampe -----------------------------------------------------------------------------------------

-- Lage des Aufliegers aus Sicht der Rampe: x nach rechts, y nach vorn, turn Grad
local function measure(mine)
    local spot, at = work.target, GetEntityCoords(mine)
    local h, dx, dy = math.rad(spot.h), at.x - spot.x, at.y - spot.y
    local turn = (GetEntityHeading(mine) - spot.h + 180.0) % 360.0 - 180.0
    local gap = math.sqrt(dx * dx + dy * dy)
    return { x = dx * math.cos(h) + dy * math.sin(h), y = -dx * math.sin(h) + dy * math.cos(h), turn = turn, gap = gap, ok = gap <= PARK.reach and math.abs(turn) <= PARK.angle }
end

local function ground(x, y, z)
    for _, above in ipairs { 2.0, 6.0 } do -- höher erst, wenn der Boden über dem Platz liegt
        local found, height = GetGroundZFor_3dCoord(x, y, z + above, false)
        if (found == true or found == 1) and math.abs(height - z) < 6.0 then return height, true end
    end
    return z - 0.3, false
end

local function outline()
    local spot, size = work.target, work.size
    local h, sure = math.rad(spot.h), true
    local function point(x, y)
        local px, py = spot.x + x * math.cos(h) - y * math.sin(h), spot.y + x * math.sin(h) + y * math.cos(h)
        local z, known = ground(px, py, spot.z)
        sure = sure and known
        return vector3(px, py, z + 0.06)
    end
    local w, l = size[1] / 2 + 0.3, size[2] / 2 + 0.3
    local marks = { point(-w, -l), point(w, -l), point(w, l), point(-w, l), tip = point(0.0, l - 0.6), left = point(-w * 0.6, l - 2.4), right = point(w * 0.6, l - 2.4) }
    marks.sure = sure
    return marks
end

local function triangle(a, b, c, r, g, bl, alpha) -- von beiden Seiten sichtbar
    DrawPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, r, g, bl, alpha)
    DrawPoly(c.x, c.y, c.z, b.x, b.y, b.z, a.x, a.y, a.z, r, g, bl, alpha)
end

local function setQuiet(target)
    if quiet then SetAllVehicleGeneratorsActiveInArea(quiet.x - 9.0, quiet.y - 9.0, quiet.z - 5.0, quiet.x + 9.0, quiet.y + 9.0, quiet.z + 5.0, true, true) end
    quiet = target
    if quiet then SetAllVehicleGeneratorsActiveInArea(quiet.x - 9.0, quiet.y - 9.0, quiet.z - 5.0, quiet.x + 9.0, quiet.y + 9.0, quiet.z + 5.0, false, false) end
end

-- Freie Stellen auf der Straße, falls der Hof voll ist
local function streets(target)
    local list = {}
    for index = 1, 10 do
        local found, coords, heading = GetNthClosestVehicleNodeWithHeading(target.x, target.y, target.z, index, 1, 3.0, 0)
        if found then list[#list + 1] = { x = coords.x, y = coords.y, z = coords.z, h = heading } end
    end
    return list
end

-- Der Auflieger entsteht dort, wo wirklich Platz zum Ankuppeln ist.
local function askTrailer()
    local id, target = work.haul, work.target
    if tried.haul ~= id then tried = { haul = id } end
    local places = Yard.find(target, work.size, 3, tried)
    if not work or work.haul ~= id or work.phase ~= 'pickup' then return false, 'busy' end
    return Core.Await('rp_jobs:truck:trailer', streets(target), places)
end

-- Steht am Ziel etwas im Weg, rückt der Platz ein Stück.
local function checkTarget()
    local id, target = work.haul, work.target
    checkedFor = id
    local place = Yard.find(target, work.size, 1)[1]
    if not place or not work or work.haul ~= id or work.phase ~= 'haul' then return end
    if flat(place, target) > 0.5 or math.abs((place.h - target.h + 180.0) % 360.0 - 180.0) > 1.0 then Core.Await('rp_jobs:truck:target', place) end
end

-- Hohe Lichtsäule über dem Platz, damit man ihn schon von Weitem sieht
local function beacon()
    local spot = work.target
    local away = #(GetEntityCoords(PlayerPedId()) - vector3(spot.x, spot.y, spot.z))
    if away > 350.0 or away < 12.0 then return false end
    DrawMarker(1, spot.x, spot.y, spot.z - 8.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2.5, 2.5, 60.0, 90, 146, 245, 110, false, false, 2, false, nil, nil, false)
    return true
end

local function showGuide(data) SendNUIMessage({ action = 'guide', data = data or false }) end

-- Ablauf ---------------------------------------------------------------------------------------------

CreateThread(function()
    local retryAt, guide = 0, false
    while true do
        Wait(200)
        local truck = work and work.phase ~= 'free' and Work.isPlaying() and Work.vehicle() or 0
        local mine = truck ~= 0 and trailer() or 0
        local nowHooked = isHooked(truck, mine)
        if nowHooked ~= hooked then
            hooked, joltFrom = nowHooked, GetGameTimer() + 2000
            Panel.update()
        end
        state = nil
        if truck ~= 0 then
            if work.phase == 'couple' and not hooked and drives(truck) and GetEntitySpeed(truck) < 3.0 then
                local gap = jointGap(truck, mine)
                if gap and gap <= AUTO then attach(truck, mine) end
            end
            local away = flat(GetEntityCoords(truck), work.target)
            if away < 350.0 and not quiet then setQuiet(work.target) end
            if drives(truck) and GetGameTimer() >= retryAt then
                local name
                -- Fehlt das Gelände noch, wartet es bis kurz vor dem Platz.
                local ready = away < SETTINGS.placeReach and (away < 25.0 or Yard.loaded(work.target))
                if work.phase == 'pickup' and ready then name = 'truck:trailer'
                elseif work.phase == 'couple' and hooked then name = 'truck:coupled'
                elseif work.phase == 'haul' and ready and checkedFor ~= work.haul then CreateThread(checkTarget) end
                if name then
                    retryAt = GetGameTimer() + 8000
                    CreateThread(function()
                        local ok, err
                        if name == 'truck:trailer' then ok, err = askTrailer() else ok, err = Core.Await('rp_jobs:' .. name) end
                        if ok then
                            retryAt = 0
                            if name == 'truck:coupled' then
                                SetTrailerLegsRaised(mine)
                                PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                            end
                        elseif err == 'busy' then retryAt = GetGameTimer() + 1000
                        else Notice(err) end
                    end)
                end
            end
            if work and work.phase == 'haul' and mine ~= 0 and flat(GetEntityCoords(mine), work.target) < 45.0 then
                if not corners or not corners.sure then corners = outline() end -- der Boden lädt manchmal nach
                state = measure(mine)
            end
        end
        local near = state ~= nil and state.gap < 25.0 and hooked and drives(truck) and not IsNuiFocused()
        if near then showGuide({ x = state.x, y = state.y, turn = state.turn, ok = state.ok, width = work.size[1], length = work.size[2] })
        elseif guide then showGuide(false) end
        guide = near
    end
end)

-- Stöße: plötzliche Änderung der Geschwindigkeit, viel stärker als jede Bremsung
CreateThread(function()
    local last, at
    while true do
        if work and work.phase == 'haul' and hooked and GetGameTimer() > joltFrom then
            local mine = trailer()
            local velocity, now = mine ~= 0 and GetEntityVelocity(mine) or nil, GetGameTimer()
            if velocity and last and NetworkHasControlOfEntity(mine) then
                local change, limit = #(velocity - last), 2.5 + 15.0 * math.max(0.0, (now - at) / 1000 - 0.1)
                if change > limit then TriggerServerEvent('rp_jobs:server:truckJolt', (change - limit) * 2.5) end
            end
            last, at = velocity, now
            Wait(100)
        else
            last = nil
            Wait(500)
        end
    end
end)

-- Kraft der Zugmaschine: jede zieht stärker als im Spiel üblich, schwere Fracht nimmt etwas davon weg. Gilt je Bild, es bleibt nichts zurück.
local pulls = {}
for _, entry in ipairs(SETTINGS.vehicles) do pulls[joaat(entry.model)] = entry.pull end

CreateThread(function()
    while true do
        local truck = work and Work.vehicle() or 0
        if truck ~= 0 and drives(truck) then
            local pull = pulls[GetEntityModel(truck)] or 1.0
            SetVehicleCheatPowerIncrease(truck, hooked and pull * (work.power or 1.0) or 1.0 + (pull - 1.0) / 2)
            Wait(0)
        else
            Wait(500)
        end
    end
end)

CreateThread(function() -- Uhr und Tempo in der Anzeige
    while true do
        Wait(1000)
        if work and (dueAt or work.limit) and work.phase == 'haul' then Panel.update() end
    end
end)

local function deliver()
    local truck = Work.vehicle()
    local ok, result = Core.Await('rp_jobs:truck:deliver')
    if not ok then return Notice(result) end
    DetachVehicleFromTrailer(truck)
    PlaySoundFrontend(-1, 'Mission_Pass_Notify', 'DLC_HEISTS_GENERAL_FRONTEND_SOUNDS', true)
    local text = { ('Fracht abgeliefert: %d $ Lohn.'):format(result.amount) }
    if result.ramp then text[#text + 1] = 'Sauber an der Rampe abgestellt.' end
    if not result.intact then text[#text + 1] = ('Ladung nur zu %d %% in Ordnung.'):format(result.condition) end
    if result.late then text[#text + 1] = 'Leider zu spät.' end
    if result.supplied == 'shops' then text[#text + 1] = ('Die belieferten Läden sind jetzt %d Minuten lang günstiger.'):format(SETTINGS.supply.minutes) end
    if result.supplied == 'stations' then text[#text + 1] = ('An den belieferten Tankstellen tankt man jetzt %d Minuten lang günstiger.'):format(SETTINGS.supply.minutes) end
    Notice(table.concat(text, ' '), false)
end

local function clock(seconds)
    if seconds < 0 then return 'Zu spät' end
    return ('%d:%02d'):format(seconds // 60, seconds % 60)
end

local LABELS = { pickup = 'Auflieger abholen', couple = 'Auflieger', haul = 'Ziel' }

Activity.truck = {
    changed = function(shift, before)
        local old = before and before.work
        work = shift.work
        dueAt = work.left and GetGameTimer() + work.left * 1000 or nil
        if work.phase == 'couple' and tried.haul == work.haul and (not old or old.phase ~= 'couple') then tried[#tried + 1] = work.target end
        if not old or old.phase ~= work.phase or old.haul ~= work.haul or work.target and (old.target.x ~= work.target.x or old.target.y ~= work.target.y or old.target.h ~= work.target.h) then
            corners, state = nil, nil
            setQuiet(nil)
            Work.route(work.target, LABELS[work.phase])
        end
    end,
    stop = function()
        work, hooked, state, corners, dueAt = nil, false, nil, nil, nil
        setQuiet(nil)
        showGuide(false)
        Work.clearRoute()
    end,
    panel = function(shift)
        local data = shift.work
        if data.phase == 'free' then return { task = 'Keine Fracht', detail = 'Halte an und such dir in der Frachtbörse die nächste aus.' } end
        if data.phase == 'pickup' then return { task = data.from, detail = ('Hol dort den Auflieger ab: %s.'):format(data.good) } end
        if data.phase == 'couple' then return { task = 'Auflieger ankuppeln', detail = 'Setz gerade zurück, bis er einrastet. Hakt es, halt dicht davor an und drück E. Kommst du nicht heran, lass ihn über das Rad umsetzen.' } end
        local stats = { { label = 'Ladung', value = ('%d %%'):format(data.condition), bad = data.condition < SETTINGS.intact } }
        if dueAt then
            local left = (dueAt - GetGameTimer()) // 1000
            stats[#stats + 1] = { label = 'Zeit', value = clock(left), bad = left < 30 }
        end
        if data.limit then
            local truck = Work.vehicle()
            stats[#stats + 1] = { label = 'Höchstens', value = ('%d km/h'):format(data.limit), bad = truck ~= 0 and GetEntitySpeed(truck) * 3.6 > data.limit * 1.05 }
        end
        return { task = data.to, detail = hooked and ('Liefere die Fracht ab: %s.'):format(data.good) or 'Der Auflieger hängt nicht dran. Setz zurück und kupple ihn mit E wieder an.', stats = stats }
    end,
    context = function(_, _, vehicle)
        if not work or not Work.isOwn(vehicle) or not drives(vehicle) or GetEntitySpeed(vehicle) > 1.0 then return end
        if work.phase == 'free' then return { text = 'Frachtbörse', drive = true, run = function() OpenShift() end } end
        if work.phase ~= 'pickup' and not hooked then
            local gap = jointGap(vehicle, trailer())
            if gap and gap <= MANUAL then return { text = 'Auflieger ankuppeln', drive = true, run = couple } end
        end
        if work.phase == 'haul' and hooked and state and state.gap <= PARK.yard then
            return { text = state.ok and 'Auflieger an der Rampe abstellen' or 'Auf dem Hof abstellen, ohne Rampenbonus', drive = true, run = deliver }
        end
    end,
    draw = function()
        if not work or work.phase == 'free' then return false end
        if work.phase == 'pickup' then return beacon() end
        if work.phase == 'haul' and hooked then
            local seen = beacon()
            if not state or not corners then return seen end
            local r, g, b = 90, 146, 245
            if state.ok then r, g, b = 74, 190, 110 end
            triangle(corners[1], corners[2], corners[3], r, g, b, 60)
            triangle(corners[1], corners[3], corners[4], r, g, b, 60)
            triangle(corners.left, corners.right, corners.tip, r, g, b, 170)
            for index = 1, 4 do
                local from, to = corners[index], corners[index % 4 + 1]
                DrawLine(from.x, from.y, from.z, to.x, to.y, to.z, r, g, b, 255)
            end
            return true
        end
        local mine = trailer()
        if mine == 0 or #(GetEntityCoords(PlayerPedId()) - GetEntityCoords(mine)) > 120.0 then return false end
        local _, high = GetModelDimensions(GetEntityModel(mine))
        Work.arrow(GetOffsetFromEntityInWorldCoords(mine, 0.0, high.y - 1.0, high.z - 1.0)) -- über der Kupplung
        return true
    end,
}
