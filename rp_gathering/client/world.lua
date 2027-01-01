-- Felsen und Händler. Beides sieht jeder Spieler für sich, denn ein abgebauter Fels fehlt nur dem, der ihn abgebaut hat.
World = {}
local SHOW, HIDE = 70.0, 90.0
local rocks = {} -- { place, index, pos, object, readyAt }
local peds = {}  -- [id des Händlers]
local chosen = {} -- [id des Ortes] = Modelle in passender Größe
local markers = {}

for _, place in ipairs(Config.Places) do
    AddBlip(place.center, place.blip, place.label)
    for index, point in ipairs(place.points) do
        rocks[#rocks + 1] = { place = place, index = index, pos = vector3(point.x, point.y, point.z), readyAt = 0 }
    end
end
for _, buyer in ipairs(Config.Buyers) do AddBlip(buyer, buyer.blip, buyer.label) end

-- Nimmt aus der Liste die vier Modelle, die der gewünschten Größe am nächsten kommen.
local function modelsFor(place)
    if chosen[place.id] then return chosen[place.id] end
    local list = {}
    for _, name in ipairs(place.models) do
        local model = joaat(name)
        if IsModelInCdimage(model) and Load(RequestModel, HasModelLoaded, model) then
            local low, high = GetModelDimensions(model)
            local width, height = math.max(high.x - low.x, high.y - low.y), high.z - low.z
            list[#list + 1] = { model = model, off = math.abs(width - place.size.width) + math.abs(height - place.size.height) }
            SetModelAsNoLongerNeeded(model)
        end
    end
    table.sort(list, function(a, b) return a.off < b.off end)
    for i = 5, #list do list[i] = nil end
    chosen[place.id] = list
    return list
end

local function spawnRock(rock, distance)
    local models = modelsFor(rock.place)
    if #models == 0 then return end
    local model = models[(rock.index - 1) % #models + 1].model
    if not Load(RequestModel, HasModelLoaded, model) then return end
    local point = rock.place.points[rock.index]
    local found, ground = GetGroundZFor_3dCoord(point.x, point.y, point.z + 1.5, false)
    if not found and distance > 30.0 then return end -- der Boden ist noch nicht geladen, gleich noch einmal
    local z = found and math.abs(ground - point.z + 1.0) < 3.0 and ground or point.z - 1.0
    rock.object = CreateObjectNoOffset(model, point.x, point.y, z, false, false, false)
    SetEntityHeading(rock.object, rock.index * 77.0 % 360.0)
    PlaceObjectOnGroundProperly(rock.object)
    FreezeEntityPosition(rock.object, true)
    SetModelAsNoLongerNeeded(model)
    rock.pos = GetEntityCoords(rock.object)
end

local function removeRock(rock)
    if rock.object and DoesEntityExist(rock.object) then DeleteEntity(rock.object) end
    rock.object = nil
end

-- Abgebaut: weg, bis der Server ihn wieder freigibt
function World.rest(placeId, index, time)
    for _, rock in ipairs(rocks) do
        if rock.place.id == placeId and rock.index == index then
            rock.readyAt = GetGameTimer() + time
            removeRock(rock)
        end
    end
end

-- Stand vom Server holen, zum Beispiel nach dem Wechsel des Charakters
function World.sync()
    CreateThread(function()
        local list = Core.Await('rp_gathering:resting')
        if type(list) ~= 'table' then return end
        for _, rock in ipairs(rocks) do rock.readyAt = 0 end
        for _, entry in ipairs(list) do World.rest(entry.place, entry.index, entry.rest) end
    end)
end

local function spawnPed(buyer)
    local model = joaat(buyer.ped)
    if not Load(RequestModel, HasModelLoaded, model) then return end
    local ped = CreatePed(4, model, buyer.x, buyer.y, buyer.z - 1.0, buyer.h, false, false)
    SetEntityAsMissionEntity(ped, true, true)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
    SetModelAsNoLongerNeeded(model)
    peds[buyer.id] = ped
end

CreateThread(function()
    while true do
        Wait(500)
        local own, now = GetEntityCoords(PlayerPedId()), GetGameTimer()
        markers = {}
        for _, rock in ipairs(rocks) do
            local distance = #(own - rock.pos)
            if distance > HIDE or not State.playing then
                removeRock(rock)
            elseif distance < SHOW and distance > 2.0 and not rock.object and now >= rock.readyAt then -- nie in den Spieler hinein
                spawnRock(rock, distance)
            end
            if rock.object and distance < 35.0 and distance > Config.Reach then markers[#markers + 1] = rock.pos end
        end
        for _, buyer in ipairs(Config.Buyers) do
            local distance = #(own - vector3(buyer.x, buyer.y, buyer.z))
            local ped = peds[buyer.id]
            if distance < 60.0 and not (ped and DoesEntityExist(ped)) then
                spawnPed(buyer)
            elseif distance > 80.0 and ped then
                if DoesEntityExist(ped) then DeleteEntity(ped) end
                peds[buyer.id] = nil
            end
        end
    end
end)

-- Pfeil über den Felsen, damit man sie von denen der Karte unterscheidet
CreateThread(function()
    while true do
        if #markers > 0 and not State.open then
            for _, pos in ipairs(markers) do
                DrawMarker(2, pos.x, pos.y, pos.z + 2.3, 0.0, 0.0, 0.0, 0.0, 180.0, 0.0, 0.3, 0.3, 0.3, 90, 146, 245, 200, true, false, 2, true, nil, nil, false)
            end
            Wait(0)
        else
            Wait(300)
        end
    end
end)

Contexts[#Contexts + 1] = function(own)
    local best
    for _, rock in ipairs(rocks) do
        local distance = rock.object and #(own.xy - rock.pos.xy)
        if distance and distance <= Config.Reach and math.abs(own.z - rock.pos.z) < 3.0 and (not best or distance < best.distance) then
            best = { text = Config.Work[rock.place.work].text, distance = distance, run = function() Work.start(rock) end }
        end
    end
    return best
end

Contexts[#Contexts + 1] = function(own)
    for _, buyer in ipairs(Config.Buyers) do
        local distance = #(own - vector3(buyer.x, buyer.y, buyer.z))
        if distance <= Config.Reach then return { text = buyer.label, distance = distance, run = function() Sale.open(buyer) end } end
    end
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, rock in ipairs(rocks) do removeRock(rock) end
    for _, ped in pairs(peds) do DeleteEntity(ped) end
end)
