-- Was ein Treffer anrichtet, Bluten und Heilen. Der Client meldet nur seine eigenen Treffer: Ursache, Körperteil, verlorenes Leben.
function Notice(src, text, isError) TriggerClientEvent('rp_inventory:client:notice', src, { text = text, error = isError == true }) end

-- Der nächste nötige Schritt oder nil, wenn nur noch Zeit fehlt
function Injuries.step(injury) return Config.Kinds[injury.kind].steps[injury.step] end

function Injuries.bleeding(src)
    local entry, sum = Injuries.all[src], 0
    for _, injury in ipairs(entry and entry.list or {}) do if injury.step == 1 then sum = sum + (Config.Kinds[injury.kind].bleed or 0) end end
    return math.min(sum, Config.BleedMax)
end

function Injuries.label(injury)
    local kind = Config.Kinds[injury.kind]
    return injury.count > 1 and kind.many and kind.many:format(injury.count) or kind.label
end

function Injuries.view(src)
    local list = {}
    for index, injury in ipairs(Injuries.all[src] and Injuries.all[src].list or {}) do
        local name = Injuries.step(injury)
        local step = name and Config.Steps[name]
        list[index] = {
            id = injury.id, kind = injury.kind, part = injury.part, label = Injuries.label(injury), place = Config.Parts[injury.part], bleeding = injury.step == 1 and Config.Kinds[injury.kind].bleed ~= nil,
            need = step and step.need or nil, action = step and step.label or nil, item = step and step.item or nil, medic = step and step.medic == true or false,
            minutes = injury.left and math.max(1, math.ceil(injury.left / 60)) or nil,
        }
    end
    return list
end

-- An den Betroffenen: nur was seine Figur daraus macht
function Injuries.send(src)
    local entry = Injuries.all[src]
    if not entry then return end
    local effects = { bleed = Injuries.bleeding(src), pain = entry.painUntil and math.max(0, entry.painUntil - GetGameTimer()) or 0, count = #entry.list, parts = {}, levels = { head = 0, torso = 0, arm = 0, leg = 0 } }
    for _, injury in ipairs(entry.list) do
        local kind, area = Config.Kinds[injury.kind], injury.part:match('^(%a+)')
        local level = Injuries.step(injury) and kind.level or 1 -- fertig behandelt tut es nur noch wenig weh
        effects.levels[area] = math.max(effects.levels[area], level)
        if injury.step == 1 and kind.bleed then effects.parts[injury.part] = 'bleed' elseif not effects.parts[injury.part] then effects.parts[injury.part] = 'hurt' end
    end
    TriggerClientEvent('rp_injuries:client:state', src, effects)
end

function Injuries.changed(src)
    local entry = Injuries.all[src]
    if not entry then return end
    entry.dirty = true
    Injuries.send(src)
end

function Injuries.add(src, kind, part)
    local entry = Injuries.all[src]
    if not entry or not Config.Kinds[kind] or not Config.Parts[part] then return false, 'invalid_data' end
    local found
    for _, injury in ipairs(entry.list) do if injury.kind == kind and injury.part == part then found = injury end end
    if found then
        found.count, found.step, found.left = math.min(9, found.count + 1), 1, Config.Kinds[kind].self
    else
        table.insert(entry.list, { id = Injuries.newId(), kind = kind, part = part, step = 1, count = 1, left = Config.Kinds[kind].self })
    end
    Injuries.changed(src)
    TriggerClientEvent('rp_injuries:client:new', src, { text = ('%s: %s'):format(Config.Parts[part], Config.Kinds[kind].label), area = part:match('^(%a+)'), level = Config.Kinds[kind].level })
    return true
end

function Injuries.clear(src)
    local entry = Injuries.all[src]
    if not entry then return false, 'not_loaded' end
    entry.list, entry.painUntil = {}, nil
    Injuries.changed(src)
    return true
end

local LIMBS, LEGS = { 'arm_l', 'arm_r', 'leg_l', 'leg_r' }, { 'leg_l', 'leg_r' }
local function any(list) return list[math.random(#list)] end
local function blow(part, hard)
    if not hard then return 'bruise', part end
    if part == 'head' then return 'concussion', part end
    return 'fracture', part == 'torso' and any(LIMBS) or part
end
local CAUSES = {
    bullet = function(part) return 'gunshot', part end,
    blade = function(part) return 'cut', part end,
    blunt = function(part, lost) return blow(part, lost >= Config.Hard.blunt) end,
    fall = function(_, lost) return blow(any(LEGS), lost >= Config.Hard.fall) end,
    vehicle = function(part, lost) return blow(part, lost >= Config.Hard.vehicle) end,
    fire = function(part) return 'burn', part end,
}

local recent = {} -- [src] = { at, count }: höchstens 10 Meldungen je Sekunde
RegisterNetEvent('rp_injuries:server:hit', function(cause, part, lost)
    local src, now = source, GetGameTimer()
    lost = tonumber(lost)
    if not Injuries.all[src] or type(cause) ~= 'string' or not CAUSES[cause] or type(part) ~= 'string' or not Config.Parts[part] or not lost or lost < Config.Light then return end
    local window = recent[src]
    if not window or now - window.at > 1000 then
        window = { at = now, count = 0 }
        recent[src] = window
    end
    window.count = window.count + 1
    if window.count > 10 then return end
    Injuries.add(src, CAUSES[cause](part, lost))
    if cause == 'fall' and lost >= Config.Hard.fall * 3 then Injuries.add(src, 'concussion', 'head') end
end)
AddEventHandler('playerDropped', function() recent[source] = nil end)

-- Zeit heilt Prellungen und behandelte Brüche, aber nur im Spiel.
CreateThread(function()
    while true do
        Wait(5000)
        for src, entry in pairs(Injuries.all) do
            local healed = false
            for index = #entry.list, 1, -1 do
                local injury = entry.list[index]
                if injury.left then
                    injury.left = injury.left - 5
                    if injury.left <= 0 then
                        table.remove(entry.list, index)
                        healed = true
                    end
                end
            end
            if healed then Injuries.changed(src) end
        end
    end
end)

-- Im Krankenhaus aufgewacht: alles versorgt
AddEventHandler('rp_characters:server:respawned', function(src) Injuries.clear(src) end)
-- Heilen im txAdmin-Menü: Leben und Wiederbeleben macht txAdmin selbst. target -1 sind alle.
AddEventHandler('txAdmin:events:playerHealed', function(data)
    local target = tonumber(data.target)
    if target ~= -1 then return Injuries.clear(target) end
    for src in pairs(Injuries.all) do Injuries.clear(src) end
end)
-- Verband und Verbandskasten aus dem Inventar stoppen auch Blutungen.
AddEventHandler('rp_inventory:server:used', function(src, name)
    if name ~= 'bandage' and name ~= 'medkit' then return end
    local entry, stopped = Injuries.all[src], false
    for _, injury in ipairs(entry and entry.list or {}) do
        if injury.step == 1 and Config.Kinds[injury.kind].bleed and (name == 'medkit' or not stopped) then injury.step, stopped = 2, true end
    end
    if stopped then Injuries.changed(src) end
end)

exports('GetInjuries', function(src) return Injuries.view(tonumber(src)) end)
exports('IsBleeding', function(src) return Injuries.bleeding(tonumber(src)) > 0 end)
exports('AddInjury', function(src, kind, part) return Injuries.add(tonumber(src), kind, part) end)
exports('Heal', function(src) return Injuries.clear(tonumber(src)) end)
