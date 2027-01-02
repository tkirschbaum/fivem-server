-- Die Töpfe in der Nähe: anzeigen, wachsen lassen, den vor einem finden
Pots = {}
local pots = {}     -- [id] = { ..., since = GetGameTimer() }
local objects = {}  -- [id] = { object, model }
local bucketNow
local near          -- der Topf vor dem Spieler
local models = {}   -- Namen, die es im Spiel gibt

local function first(names)
    for _, name in ipairs(names) do if IsModelInCdimage(joaat(name)) then return joaat(name) end end
end
local function modelOf(now)
    if not models.ready then
        models.empty, models.stages = first(Config.Models.empty), {}
        for _, name in ipairs(Config.Models.stages) do if IsModelInCdimage(joaat(name)) then models.stages[#models.stages + 1] = joaat(name) end end
        models.ready = true
    end
    local count = #models.stages
    if now.state == 'empty' or count == 0 then return models.empty end
    if now.grown >= now.goal then return models.stages[count] end
    return models.stages[math.max(1, math.min(count, 1 + math.floor((count - 1) * now.grown / now.goal)))]
end

local function look(pot) return Plant.look(pot, (GetGameTimer() - pot.since) // 1000) end
local function pos(pot) return vector3(pot.x, pot.y, pot.z) end

local function drop(id)
    if objects[id] and DoesEntityExist(objects[id].object) then DeleteEntity(objects[id].object) end
    objects[id] = nil
end

-- Wie weit die sichtbare Unterseite unter dem Nullpunkt liegt. Die Maße der großen Pflanzen reichen weit unter
-- ihren Topf, damit allein würden sie schweben. Deshalb einmal je Modell von unten gegen das Objekt tasten.
local bottoms = {}
local function bottom(model, object, low)
    if bottoms[model] then return bottoms[model] end
    local at, found = GetEntityCoords(object), nil
    for _ = 1, 10 do
        Wait(0)
        if not DoesEntityExist(object) then return low end
        local ray = StartExpensiveSynchronousShapeTestLosProbe(at.x, at.y, at.z + low - 1.0, at.x, at.y, at.z + 8.0, 16, 0, 7)
        local _, hit, point, _, entity = GetShapeTestResult(ray)
        if (hit == 1 or hit == true) and entity == object then found = point.z - at.z break end
    end
    if found and math.abs(found - low) < 0.3 then found = low end -- passt schon
    bottoms[model] = found or (low < -1.5 and 0.0 or low)
    if bottoms[model] ~= low then print(('Pflanzenmodell %s: Maß %.2f, ertastet %s, benutzt %.2f'):format(model, low, found and ('%.2f'):format(found) or 'nichts', bottoms[model])) end
    return bottoms[model]
end

-- Stellt ein Modell mit der Unterseite auf z, egal wo es seinen Nullpunkt hat.
function Pots.object(model, x, y, z, heading)
    if not model or not Load(RequestModel, HasModelLoaded, model) then return nil end
    local low = GetModelDimensions(model).z
    local object = CreateObjectNoOffset(model, x, y, z - (bottoms[model] or low), false, false, false)
    SetEntityAsMissionEntity(object, true, true)
    SetEntityHeading(object, heading + 0.0)
    FreezeEntityPosition(object, true)
    SetModelAsNoLongerNeeded(model)
    if model ~= models.empty and not bottoms[model] then SetEntityCoordsNoOffset(object, x, y, z - bottom(model, object, low), false, false, false) end
    return object
end
function Pots.emptyModel() modelOf({ state = 'empty' }) return models.empty end

local function show(pot)
    local model, shown = modelOf(look(pot)), objects[pot.id]
    if shown and shown.model == model and DoesEntityExist(shown.object) then return end
    local object = Pots.object(model, pot.x, pot.y, pot.z, pot.h)
    drop(pot.id)
    if not object then return end
    if pots[pot.id] == pot then objects[pot.id] = { object = object, model = model } else DeleteEntity(object) end -- inzwischen weg
end

function Pots.clear()
    for id in pairs(objects) do drop(id) end
    pots, near = {}, nil
end

local function take(pot)
    pot.since = GetGameTimer()
    pots[pot.id] = pot
end
RegisterNetEvent('rp_weed:client:view', function(list, bucket)
    if bucket ~= bucketNow then Pots.clear() end
    bucketNow = bucket
    local keep = {}
    for _, pot in ipairs(list) do keep[pot.id] = true take(pot) end
    for id in pairs(pots) do if not keep[id] then pots[id] = nil drop(id) end end
end)
RegisterNetEvent('rp_weed:client:pot', function(pot)
    take(pot)
    if objects[pot.id] then show(pot) end
end)
RegisterNetEvent('rp_weed:client:gone', function(id)
    pots[id] = nil
    drop(id)
    if near and near.id == id then near = nil end
end)

CreateThread(function()
    while true do
        Wait(1000)
        if next(pots) then
            local at, list = GetEntityCoords(PlayerPedId()), {}
            for _, pot in pairs(pots) do list[#list + 1] = { pot = pot, distance = #(at - pos(pot)) } end
            table.sort(list, function(a, b) return a.distance < b.distance end)
            for index, entry in ipairs(list) do
                if index > Config.MaxObjects or entry.distance > 70.0 then drop(entry.pot.id)
                elseif pots[entry.pot.id] == entry.pot then show(entry.pot) end
            end
        end
    end
end)

local function minutes(seconds)
    local value = math.max(1, math.ceil(seconds / 60))
    return value < 90 and ('%d min'):format(value) or ('%d Std.'):format(math.floor(value / 60 + 0.5))
end

-- Was mit dem Topf gerade naheliegt: Aktion, Text, Zustand
local function offer(now)
    if now.state == 'empty' then return 'plant', 'Einpflanzen', 'Leerer Topf' end
    if now.state == 'ripe' then return 'harvest', 'Ernten', 'Reif' end
    if now.state == 'dead' then return 'clear', 'Wegwerfen', 'Vertrocknet' end
    local status = now.state == 'dry' and 'Braucht Wasser' or ('Reif in %s'):format(minutes(now.goal - now.grown))
    if Plant.thirsty(now) then return 'water', 'Gießen', status end
    return nil, nil, status
end

local DONE = {
    harvest = function(count) return count == 0 and 'Alle Blüten zerdrückt, davon ist nichts zu retten.' or count == 1 and 'Eine Blüte geerntet.' or ('%d Blüten geerntet.'):format(count) end,
    water = function(left) return left <= 3 and ('Die Gießkanne reicht noch für %d.'):format(left) or nil end,
    seize = function() return 'Beschlagnahmt.' end,
}
-- Titel und Schritte der Minispiele. info kommt vom Server: buds, big
local GAMES = {
    plant = function() return 'Hanf einpflanzen', { { game = 'soil_cut', text = 'Erdsack aufschneiden' }, { game = 'soil_fill', text = 'Erde einfüllen' }, { game = 'seedling', text = 'Setzling einsetzen' } } end,
    water = function(info) return 'Hanf gießen', { { game = 'water', big = info.big } } end,
    harvest = function(info) return 'Hanf ernten', { { game = 'harvest', count = info.buds } } end,
}
function Pots.run(action)
    local pot = near
    if not pot or State.mode then return end
    State.mode = 'work'
    local ok, result, game
    if GAMES[action] then
        ok, result = Core.Await('rp_weed:begin', pot.id, action)
        if ok then
            game = Play(GAMES[action](result))
            -- Abgebrochen kostet nur bei der Ernte etwas
            if not game and action ~= 'harvest' then State.mode = nil return end
            ok, result = Core.Await('rp_weed:do', pot.id, action, { ok = game and game.ok or false, count = game and game.count or 0 })
        end
    else
        ok, result = Core.Await('rp_weed:do', pot.id, action)
    end
    if ok then
        local text = DONE[action] and DONE[action](result)
        if text then Notice(text) end
        if State.mode and not game then Work(Config.WorkSeconds) end
    else
        NoticeCode(result)
    end
    if State.mode == 'work' then State.mode = nil end
end
function Pots.act()
    local action = near and offer(look(near))
    if action then Pots.run(action) end
end
-- Für das Rad: Zustand des Topfs vor einem oder nil
function Pots.near() return near and look(near) or nil end

CreateThread(function()
    while true do
        Wait(next(pots) and 200 or 500)
        local found, best
        if not State.mode and IsAble() and next(pots) then
            local at = GetEntityCoords(PlayerPedId())
            for _, pot in pairs(pots) do
                local distance = #(at - vector3(0.0, 0.0, 0.9) - pos(pot))
                if distance <= Config.Reach and (not best or distance < best) then found, best = pot, distance end
            end
        end
        near = found or State.mode == 'work' and near or nil
        if not State.mode then
            if found then
                local _, text, status = offer(look(found))
                Hint({ key = text and KeyName('pflanze', 'E'), text = text, status = status })
            else
                Hint(nil)
            end
        elseif State.mode == 'work' then Hint(nil) end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    Pots.clear()
    Place.stop()
end)
