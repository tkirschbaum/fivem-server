-- Untersuchen und behandeln. Erst die Bewegung, dann prüft der Server alles noch einmal und verbraucht das Material.
local busy = {}

local function alive(src)
    local ped = GetPlayerPed(src)
    return ped and ped ~= 0 and GetEntityHealth(ped) > 0
end
local function near(src, target)
    if src == target then return true end
    local a, b = GetPlayerPed(src), GetPlayerPed(target)
    if not a or not b or a == 0 or b == 0 or GetPlayerRoutingBucket(src) ~= GetPlayerRoutingBucket(target) then return false end
    return #(GetEntityCoords(a) - GetEntityCoords(b)) <= Config.Reach + 0.5
end
local function isMedic(src)
    local job = exports.rp_jobs:GetJob(src)
    return job and job.name == 'medic' and job.duty == true or false
end
local function mayAct(src) return Core.GetCharacter(src) and alive(src) and not exports.rp_inventory:IsRestrained(src) end

Core.RegisterCallback('rp_injuries:examine', function(src, target)
    target = math.tointeger(tonumber(target)) or src
    if not Core.GetCharacter(src) then return false, 'not_loaded' end
    if target ~= src and not mayAct(src) then return false, 'not_now' end
    if not Injuries.all[target] or not near(src, target) then return false, 'nobody_near' end
    local ped = GetPlayerPed(target)
    local list, medic, held = Injuries.view(target), isMedic(src), {}
    for _, injury in ipairs(list) do if injury.item then held[injury.item] = held[injury.item] or exports.rp_inventory:GetItemCount(src, injury.item) or 0 end end
    return { target = target, own = target == src, medic = medic, down = not alive(target), health = math.max(0, math.min(100, GetEntityHealth(ped) - 100)), bleeding = Injuries.bleeding(target) > 0, injuries = list, held = held }
end)

-- Alles, was vor und nach der Geschicklichkeit stimmen muss
local function check(src, target, id, expected)
    if not mayAct(src) then return nil, 'not_now' end
    local entry = target and Injuries.all[target]
    if not entry or not near(src, target) then return nil, 'nobody_near' end
    if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 and target ~= src then return nil, 'in_vehicle' end
    local injury
    for _, candidate in ipairs(entry.list) do if candidate.id == id then injury = candidate end end
    local name = injury and Injuries.step(injury)
    if not name or expected and expected ~= name then return nil, 'already_done' end
    local step = Config.Steps[name]
    if step.medic and (target == src or not isMedic(src)) then return nil, 'need_medic' end
    if (exports.rp_inventory:GetItemCount(src, step.item) or 0) < 1 then return nil, 'no_' .. step.item end
    return injury, name
end

local working = {} -- [src] = { target, id, name, at }: angefangene Behandlung

Core.RegisterCallback('rp_injuries:begin', function(src, target, id)
    if busy[src] then return false, 'busy' end
    target = math.tointeger(tonumber(target))
    local injury, name = check(src, target, id)
    if not injury then return false, name end
    local step = Config.Steps[name]
    working[src] = { target = target, id = id, name = name, at = GetGameTimer() }
    return { game = step.game, label = step.label, seconds = step.seconds, part = injury.part, place = Config.Parts[injury.part] }
end)

-- success: geschafft | slips: so oft abgerutscht. Misslingt es, ist das Material trotzdem verbraucht.
Core.RegisterCallback('rp_injuries:finish', function(src, success, slips)
    local work = working[src]
    working[src] = nil
    if busy[src] then return false, 'busy' end
    if not work or GetGameTimer() - work.at > Config.GameSeconds * 1000 then return false, 'too_slow' end
    local step, target = Config.Steps[work.name], work.target
    if GetGameTimer() - work.at < step.seconds * 1000 then return false, 'not_now' end
    local now, err = check(src, target, work.id, work.name)
    if not now then return false, err end
    slips = math.max(0, math.min(3, math.tointeger(tonumber(slips)) or 0))
    if success ~= true then slips = math.max(1, slips) end
    if not step.keep then
        local ok, why = exports.rp_inventory:RemoveItem(src, step.item, 1)
        if not ok then return false, why end
    end
    if slips > 0 and step.game then TriggerClientEvent('rp_injuries:client:slip', target, slips * Config.SlipDamage) end
    if success ~= true then return false, 'slipped' end
    local entry, kind = Injuries.all[target], Config.Kinds[now.kind]
    now.step = now.step + 1
    if work.name == 'pills' then entry.painUntil = GetGameTimer() + Config.PainSeconds * 1000 end
    if now.step > #kind.steps then
        now.left = kind.rest
        if not kind.rest then for index, other in ipairs(entry.list) do if other == now then table.remove(entry.list, index) break end end end
    end
    Injuries.changed(target)
    if isMedic(src) and target ~= src then TriggerEvent('rp_injuries:server:treated', src, target, ('%s, %s: %s'):format(Injuries.label(now), Config.Parts[now.part], step.label)) end
    if target ~= src then Notice(target, ('%s: %s ist erledigt.'):format(Injuries.label(now), step.label)) end
    return true
end)
AddEventHandler('playerDropped', function() busy[source], working[source] = nil, nil end)

-- Schmerztablette aus dem Inventar: Man spürt eine Weile nichts, geheilt ist damit nichts.
AddEventHandler('rp_inventory:server:use', function(src, item)
    if item.name ~= 'painkillers' or not Injuries.all[src] then return end
    local entry = Injuries.all[src]
    if entry.painUntil and entry.painUntil > GetGameTimer() then return Notice(src, 'Die letzte Tablette wirkt noch.', true) end
    if not exports.rp_inventory:RemoveItem(src, 'painkillers', 1) then return end
    entry.painUntil = GetGameTimer() + Config.PainSeconds * 1000
    Injuries.send(src)
    Notice(src, 'Die Schmerzen lassen nach.')
end)

-- Aufnahme im Krankenhaus, wenn kein Rettungsdienst da ist -------------------------------------------

local function atReception(src)
    local own = GetEntityCoords(GetPlayerPed(src))
    for _, place in ipairs(Config.Reception.places) do if #(own - vector3(place.x, place.y, place.z)) <= Config.Reception.reach + 1.0 then return true end end
    return false
end

Core.RegisterCallback('rp_injuries:reception', function(src)
    if busy[src] then return false, 'busy' end
    local function check()
        if not mayAct(src) or not Injuries.all[src] then return 'not_now' end
        if not atReception(src) then return 'too_far' end
        for _, medic in ipairs(exports.rp_jobs:GetOnDuty('medic')) do if medic ~= src then return 'medic_there' end end -- sich selbst kann niemand operieren
        if #Injuries.all[src].list == 0 and GetEntityHealth(GetPlayerPed(src)) >= 200 then return 'healthy' end
    end
    local wrong = check()
    if wrong then return false, wrong end
    busy[src] = true
    TriggerClientEvent('rp_injuries:client:work', src, 'Du wirst behandelt', Config.Reception.seconds * 1000, true)
    Wait(Config.Reception.seconds * 1000)
    busy[src] = nil
    wrong = check()
    if wrong then return false, wrong end
    local price = Config.Reception.price
    local ok = Core.RemoveMoney(src, 'cash', price, 'Behandlung im Krankenhaus') or Core.RemoveMoney(src, 'bank', price, 'Behandlung im Krankenhaus')
    if not ok then return false, 'insufficient_funds' end
    Injuries.clear(src)
    TriggerClientEvent('rp_inventory:client:heal', src, 100)
    return true
end)
