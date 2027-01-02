-- Kokain und Meth: Schritte mit Minispielen, Gestelle, Kochen und Dämpfe.
-- Der Client meldet nur, wie gut das Spiel lief. Zutaten, Ort, Zeit und Ergebnis prüft alles der Server.
Drugs = {}
local K, F = Config.Cook, Config.Fumes
local tasks = {} -- [src] = { step, lab, at, count, quality } laufendes Minispiel
local cooks = {} -- [gebietsId] = laufender Topf, je Labor einer
local function inv() return exports.rp_inventory end
local function have(src, name) return inv():GetItemCount(src, name) or 0 end
local function label(name) return inv():GetItemDef(name).label end

-- Ware mit Güte ---------------------------------------------------------------------------------------

-- { [güte] = anzahl }, 0 ohne Angabe
function Drugs.grades(src, name)
    local list = {}
    for _, item in ipairs(inv():GetItems(src, name) or {}) do
        local quality = item.meta.quality or 0
        list[quality] = (list[quality] or 0) + item.count
    end
    return list
end
function Drugs.takeGraded(src, name, quality, count)
    local left, list = count, {}
    for _, item in ipairs(inv():GetItems(src, name) or {}) do
        if left > 0 and (item.meta.quality or 0) == quality then
            local part = math.min(left, item.count)
            list[#list + 1], left = { item.id, part }, left - part
        end
    end
    if left > 0 then return false, 'not_enough' end
    for _, entry in ipairs(list) do if not inv():RemoveItemById(src, entry[1], entry[2]) then return false, 'not_enough' end end
    return true
end
function Drugs.gradeLabel(quality) return Config.Quality[quality] and Config.Quality[quality].label end
local function best(grades)
    local top
    for quality in pairs(grades) do if not top or quality > top then top = quality end end
    return top
end
local function most(grades)
    local top
    for quality, count in pairs(grades) do if not top or count > grades[top] or count == grades[top] and quality > top then top = quality end end
    return top
end
local function metaOf(quality) return quality > 0 and { quality = quality } or nil end

-- Arbeitsplätze -----------------------------------------------------------------------------------------

local function station(src, where)
    local lab, kind = Labs.working(src, where)
    if not lab then return nil, kind end
    if not kind.rack then return nil, 'invalid_data' end
    return lab, kind
end
local function freeSlot(lab)
    for slot = 1, Config.Kinds[lab.kind].rack.slots do if not lab.batches[slot] then return slot end end
end

Do.read('any', 'drug:work', function(src, id, where)
    if where ~= 'start' and where ~= 'take' and where ~= 'rack' then return false, 'invalid_data' end
    local lab, kind = station(src, where)
    if not lab then return false, kind end
    local own, steps = Labs.owns(lab, id), {}
    for _, name in ipairs(Config.StepOrder) do
        local step = Config.Steps[name]
        if step.lab == lab.kind and step.at == where then
            local needs = {}
            for _, need in ipairs(step.needs) do needs[#needs + 1] = { label = label(need[1]), need = need[2], have = have(src, need[1]) } end
            for _, tool in ipairs(step.tools or {}) do needs[#needs + 1] = { label = label(tool), need = 1, have = have(src, tool), tool = true } end
            steps[#steps + 1] = { id = name, title = step.title, button = step.button, info = step.info, needs = needs, closed = step.own and not own, maskless = step.mask and have(src, F.item) < 1, taken = name == 'cook' and cooks[lab.area] ~= nil }
        end
    end
    local rack = where == 'rack' and { gives = label(kind.rack.item), minutes = kind.rack.minutes, slots = Labs.slots(lab) } or nil
    return { where = where, title = rack and kind.rack.label or kind[where], name = Config.LabLabel[lab.kind], steps = steps, rack = rack }
end)

local function missing(src, step)
    for _, need in ipairs(step.needs) do if have(src, need[1]) < need[2] then return 'missing_items' end end
    for _, tool in ipairs(step.tools or {}) do if have(src, tool) < 1 then return 'missing_tool' end end
end

local function check(src, id, name)
    local step = type(name) == 'string' and Config.Steps[name]
    if not step then return nil, 'invalid_data' end
    local lab, err = station(src, step.at)
    if not lab then return nil, err end
    if lab.kind ~= step.lab then return nil, 'invalid_data' end
    if Labs.list[lab.area] ~= lab then return nil, 'lab_empty' end -- Admin sieht sich nur um
    if step.own and not Labs.owns(lab, id) then return nil, 'not_yours' end
    if (name == 'spread' or name == 'cook') and not freeSlot(lab) then return nil, 'rack_full' end
    if name == 'cook' and cooks[lab.area] then return nil, 'stove_taken' end
    err = missing(src, step)
    if err then return nil, err end
    return lab, step
end

-- Vor dem Minispiel. Liefert, was rp_minigames spielen soll.
Do.change('any', 'drug:begin', function(src, id, name)
    local lab, step = check(src, id, name)
    if not lab then return false, step end
    tasks[src] = nil
    if name == 'cook' then
        local ok, err = Drugs.cook(src, id, lab, step)
        if not ok then return false, err end
        return { title = step.title, steps = step.games }
    end
    local task = { step = name, lab = lab, at = GetGameTimer(), count = 1 }
    if name == 'weigh' then
        local grades = Drugs.grades(src, 'meth_crystal')
        task.quality = most(grades)
        task.count = math.min(step.most, grades[task.quality], have(src, 'zip_bag'))
    end
    tasks[src] = task
    local games = {}
    for index, game in ipairs(step.games) do games[index] = { game = game.game, text = game.text, count = name == 'weigh' and task.count or nil } end
    return { title = step.title, steps = games }
end)

-- needs nehmen, gives geben, alles oder nichts
local function swap(src, needs, gives)
    local ok, err = inv():RemoveItems(src, needs)
    if not ok then return false, err end
    ok, err = inv():AddItems(src, gives)
    if ok then return true end
    inv():AddItems(src, needs)
    return false, err
end

local FINISH = {}
function FINISH.stir(src, _, step)
    local ok, err = swap(src, step.needs, step.gives)
    if not ok then return false, err end
    return ('%dx %s angerührt.'):format(step.gives[1][2], label(step.gives[1][1]))
end
function FINISH.press(src, _, step)
    local ok, err = swap(src, step.needs, step.gives)
    if not ok then return false, err end
    return 'Ein Block Koks, fertig verpackt.'
end
function FINISH.spread(src, task, step)
    local ok, err = inv():RemoveItems(src, step.needs)
    if not ok then return false, err end
    local rack = Config.Kinds.coke.rack
    if not Labs.addBatch(task.lab, freeSlot(task.lab), os.time() + rack.minutes * 60, 1, 2) then
        inv():AddItems(src, step.needs)
        return false, 'database_error'
    end
    return ('Das Blech liegt im Gestell. In %d Minuten ist es trocken.'):format(rack.minutes)
end
function FINISH.crush(src, _, step, result)
    local hits = math.tointeger(tonumber(result.count)) or 0
    if hits < 0 or hits > step.hits then return false, 'invalid_data' end
    local quality = best(Drugs.grades(src, 'meth_tray'))
    local ok, err = Drugs.takeGraded(src, 'meth_tray', quality, 1)
    if not ok then return false, err end
    local amount = math.floor(step.amount * (0.5 + 0.5 * hits / step.hits) + 0.5)
    ok, err = inv():AddItems(src, { { 'meth_crystal', amount, metaOf(quality) }, { 'drying_tray', 1 } })
    if not ok then
        inv():AddItems(src, { { 'meth_tray', 1, metaOf(quality) } })
        return false, err
    end
    return ('%d Portionen Kristalle. Das Blech ist wieder frei.'):format(amount)
end
function FINISH.weigh(src, task, step, result, seconds)
    local count = math.tointeger(tonumber(result.count)) or 0
    if count < 1 or count > task.count or seconds < count * step.seconds then return false, 'invalid_data' end
    local ok, err = inv():RemoveItems(src, { { 'zip_bag', count } })
    if not ok then return false, err end
    ok, err = Drugs.takeGraded(src, 'meth_crystal', task.quality, count)
    if not ok then
        inv():AddItems(src, { { 'zip_bag', count } })
        return false, err
    end
    ok, err = inv():AddItems(src, { { 'meth_bag', count, metaOf(task.quality) } })
    if not ok then
        inv():AddItems(src, { { 'zip_bag', count }, { 'meth_crystal', count, metaOf(task.quality) } })
        return false, err
    end
    return count == 1 and 'Ein Tütchen abgepackt.' or ('%d Tütchen abgepackt.'):format(count)
end

-- result: { ok, count } aus rp_minigames. Liefert den Text für den Spieler.
Do.change('any', 'drug:done', function(src, id, result)
    local task = tasks[src]
    tasks[src] = nil
    if not task or type(result) ~= 'table' then return false, 'invalid_data' end
    local lab, step = check(src, id, task.step)
    if not lab then return false, step end
    local seconds = (GetGameTimer() - task.at) / 1000
    if lab ~= task.lab or seconds > Config.StepMax then return false, 'invalid_data' end
    if result.ok ~= true then
        if step.lost then inv():RemoveItems(src, step.lost) end
        return false, step.lost and 'step_failed' or 'step_again'
    end
    if seconds < step.seconds then return false, 'invalid_data' end
    return FINISH[task.step](src, task, step, result, seconds)
end)

-- Aus dem Gestell nehmen darf jeder, der drin ist.
Do.change('any', 'drug:take', function(src, _, slot)
    local lab, kind = station(src, 'rack')
    if not lab then return false, kind end
    slot = math.tointeger(tonumber(slot))
    local batch = slot and lab.batches[slot]
    if not batch then return false, 'slot_empty' end
    if os.time() < batch.ready then return false, 'not_ready' end
    local rack = kind.rack
    local gives = { { rack.item, batch.amount, rack.item == 'meth_tray' and metaOf(batch.quality) or nil } }
    if rack.back then gives[2] = { rack.back, batch.amount } end
    local ok, err = inv():CanCarryItems(src, gives)
    if not ok then return false, err end
    if not DB.run('update', 'DELETE FROM faction_batches WHERE id = ?', { batch.id }) then return false, 'database_error' end
    lab.batches[slot] = nil
    ok, err = inv():AddItems(src, gives)
    if not ok then
        Labs.addBatch(lab, slot, batch.ready, batch.amount, batch.quality)
        return false, err
    end
    Labs.refresh(lab)
    return rack.item == 'meth_tray' and ('Eine Platte, Güte: %s.'):format(Drugs.gradeLabel(batch.quality) or 'gut') or 'Trockenes Pulver vom Blech gekratzt.'
end)

-- Kochen --------------------------------------------------------------------------------------------------

local function clamp(value, low, high) return math.max(low, math.min(high, value)) end
function Drugs.newPot()
    return { temp = 0.1, level = 0, time = 0, good = 0, scored = 0, cost = 0, hot = 0, center = K.phases[1].at, nextValve = K.valve.first, phase = 'Aufheizen' }
end
function Drugs.quality(pot) return clamp((pot.scored < 1 and 1 or pot.good / pot.scored) - pot.cost, 0, 1) end

-- Ein kleines Stück Zeit. Liefert 'boom' oder 'done', wenn es vorbei ist.
function Drugs.step(pot, dt)
    pot.time = pot.time + dt
    pot.temp = pot.temp + (0.1 + pot.level * 0.105 - pot.temp) * (1 - math.exp(-K.speed * dt))
    local phase = K.phases[#K.phases]
    for index = #K.phases, 1, -1 do if pot.time <= K.phases[index].upto * K.seconds then phase = K.phases[index] end end
    pot.phase = pot.time < K.warm and 'Aufheizen' or phase.label
    local want = phase.at + math.sin(pot.time * 0.16) * K.drift
    pot.center = pot.center + (want - pot.center) * (1 - math.exp(-0.25 * dt))
    if pot.time >= K.warm then
        local off = math.abs(pot.temp - pot.center) - K.width / 2
        pot.scored = pot.scored + dt
        pot.good = pot.good + (off <= 0 and dt or off <= K.near and dt / 2 or 0)
    end
    if pot.valve then
        pot.valve = pot.valve - dt
        if pot.valve <= 0 then pot.valve, pot.cost, pot.temp = nil, pot.cost + K.valve.cost, pot.temp + K.valve.push end
    elseif pot.time >= pot.nextValve and pot.time < K.seconds - K.valve.seconds then
        pot.valve, pot.nextValve = K.valve.seconds, pot.time + math.random(K.valve.min, K.valve.max)
    end
    pot.hot = pot.temp > K.danger and pot.hot + dt or 0
    if pot.hot >= K.hot then return 'boom' end
    return pot.time >= K.seconds and 'done' or nil
end

local function view(pot)
    return { temp = clamp(pot.temp, 0, 1), from = pot.center - K.width / 2, to = pot.center + K.width / 2, danger = K.danger, left = math.max(0, K.seconds - pot.time), total = K.seconds, quality = Drugs.quality(pot), valve = pot.valve or 0, phase = pot.phase }
end

local function breathe(lab)
    for src, entry in pairs(Labs.inside) do if entry.lab == lab then TriggerClientEvent('rp_gangs:client:fumes', src, have(src, F.item) > 0) end end
end

-- Liefert true, sonst false und den Fehler. Läuft in Do.change.
function Drugs.cook(src, id, lab, step)
    local ok, err = inv():RemoveItems(src, step.needs)
    if not ok then return false, err end
    cooks[lab.area] = { src = src, id = id, lab = lab, needs = step.needs, pot = Drugs.newPot(), last = GetGameTimer() + 1000, air = 0 } -- eine Sekunde, bis das Fenster steht
    return true
end

local function stop(cook, text, isError)
    if cooks[cook.lab.area] == cook then cooks[cook.lab.area] = nil end
    if not GetPlayerName(cook.src) then return end
    TriggerClientEvent('rp_gangs:client:cookEnd', cook.src)
    if text then Notice(cook.src, text, isError) end
end
local function giveBack(cook)
    stop(cook)
    inv():AddItems(cook.src, cook.needs)
end

local function boom(cook)
    local src, place = cook.src, Labs.spot(cook.lab.kind, 'start')
    for other, entry in pairs(Labs.inside) do if entry.lab == cook.lab then TriggerClientEvent('rp_gangs:client:labBoom', other, place, other == src) end end
    if GetResourceState('rp_injuries') == 'started' then exports.rp_injuries:AddInjury(src, 'burn', math.random() < 0.5 and 'arm_r' or 'torso') end
    stop(cook, 'Der Topf ist explodiert. Alles verloren.', true)
end

local function finish(cook)
    local lab, result = cook.lab, Drugs.quality(cook.pot)
    cook.over = true
    if result < K.ruined then return stop(cook, 'Das ist nur noch brauner Schlamm. Der Ansatz ist verloren.', true) end
    local quality, rack, slot = result >= K.pure and 3 or result >= K.good and 2 or 1, Config.Kinds.meth.rack, freeSlot(lab)
    if Labs.list[lab.area] ~= lab or not slot or not Labs.addBatch(lab, slot, os.time() + rack.minutes * 60, 1, quality) then return giveBack(cook) end
    stop(cook, ('Fertig, Güte: %s. Die Platte kühlt jetzt %d Minuten im Gestell aus.'):format(Drugs.gradeLabel(quality), rack.minutes))
end

-- Steht der Koch noch am Topf?
local function attending(cook)
    local entry, at, ped = Labs.inside[cook.src], Position(cook.src)
    if not entry or entry.lab ~= cook.lab or not at or GetEntityHealth(ped) <= 0 or CharacterId(cook.src) ~= cook.id then return false end
    return Labs.near(cook.src, Labs.spot(cook.lab.kind, 'start'), cook.lab.area, K.reach) and not inv():IsRestrained(cook.src)
end

function Drugs.tick()
    local now = GetGameTimer()
    local list = {}
    for _, cook in pairs(cooks) do list[#list + 1] = cook end -- beim Warten kann ein neuer Topf dazukommen
    for _, cook in ipairs(list) do
        if not attending(cook) then
            stop(cook, 'Du hast den Topf allein gelassen. Der Ansatz ist verloren.', true)
        elseif now > cook.last then
            local dt, over = (now - cook.last) / 1000, nil
            cook.last = now
            while dt > 0 and not over do
                over = Drugs.step(cook.pot, math.min(0.1, dt))
                dt = dt - 0.1
            end
            if now >= cook.air then cook.air = now + F.every * 1000 breathe(cook.lab) end
            if over == 'boom' then boom(cook)
            elseif over then Do.alone(finish, cook)
            else TriggerClientEvent('rp_gangs:client:cook', cook.src, view(cook.pot)) end
        end
    end
end
CreateThread(function()
    while true do
        Wait(next(cooks) and 400 or 1000)
        Drugs.tick()
    end
end)

-- Flamme, Ventil oder Abbrechen
RegisterNetEvent('rp_gangs:server:cook', function(data)
    local src = source
    if type(data) ~= 'table' then return end
    for _, cook in pairs(cooks) do
        if cook.src == src and not cook.over then
            local pot, level = cook.pot, math.tointeger(tonumber(data.level))
            if data.stop == true then
                if pot.time < K.refund then return giveBack(cook) end
                return stop(cook, 'Abgebrochen. Der Ansatz ist verloren.', true)
            end
            if level and level >= 0 and level <= 10 then pot.level = level end
            if data.valve == true and pot.valve then pot.valve = nil end
        end
    end
end)

AddEventHandler('playerDropped', function() tasks[source] = nil end)
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, cook in pairs(cooks) do if GetPlayerName(cook.src) then giveBack(cook) end end
end)
