-- Bewusstlose und Verletzte
local helped = {} -- [src] = Zeitpunkt des letzten Notrufs

Do.on('any', 'down', function(src)
    if not IsDown(src) then return false, 'not_down' end
    local medics = #exports.rp_jobs:GetOnDuty('medic')
    return { medics = medics, wait = medics > 0 and Config.Down.withMedics or Config.Down.alone }
end)

Do.on('any', 'help', function(src)
    if not IsDown(src) then return false, 'not_down' end
    if helped[src] and GetGameTimer() - helped[src] < 60000 then return false, 'help_sent' end
    if #exports.rp_jobs:GetOnDuty('medic') == 0 then return false, 'no_medics' end
    helped[src] = GetGameTimer()
    local coords = Core.GetPlace(src) or Position(src)
    Calls.add('medic', { title = 'Bewusstlose Person', text = 'Braucht sofort Hilfe.', coords = { x = coords.x, y = coords.y, z = coords.z } })
    return true
end)
AddEventHandler('playerDropped', function() helped[source] = nil end)

-- Aus rp_injuries: Blutet jemand, hilft erst ein Verband.
function Bleeding(src) return GetResourceState('rp_injuries') == 'started' and exports.rp_injuries:IsBleeding(src) == true end

-- Mit rp_injuries gehört Geschicklichkeit dazu: Der Client meldet sich mit name:start, spielt und fragt dann nach dem Ergebnis.
-- Sonst läuft nur die Bewegung. Danach prüft der Server alles noch einmal und verbraucht das Material.
local started = {} -- [src] = { name, target, at }
AddEventHandler('playerDropped', function() started[source] = nil end)

local function treat(name, item, seconds, minimum, entry, wanted, apply)
    local function prove(src, target)
        local id, err = Person(src, target)
        if not id then return nil, err end
        if VehicleOf(src) ~= 0 then return nil, 'in_vehicle' end
        local wrong = wanted(id)
        if wrong then return nil, wrong end
        if exports.rp_inventory:GetItemCount(src, item) < 1 then return nil, 'no_' .. item end
        return id
    end
    Do.on('medic', name .. ':start', function(src, _, _, target)
        local id, err = prove(src, target)
        if not id then return false, err end
        started[src] = { name = name, target = id, at = GetGameTimer() }
        return true
    end)
    Do.on('medic', name, function(src, _, _, target)
        local function check() return prove(src, target) end
        local id, err = check()
        if not id then return false, err end
        if GetResourceState('rp_injuries') == 'started' then
            local begun = started[src]
            started[src] = nil
            local passed = begun and begun.name == name and begun.target == id and GetGameTimer() - begun.at or 0
            if passed < minimum * 1000 or passed > 90000 then return false, 'not_now' end
        else
            TriggerClientEvent('rp_emergency:client:treat', src, name, seconds * 1000)
            Wait(seconds * 1000)
        end
        if IsDown(src) then return false, 'not_now' end
        id, err = check()
        if not id then return false, err end
        local ok, why = exports.rp_inventory:RemoveItem(src, item, 1)
        if not ok then return false, why end
        apply(id)
        Patients.treated(src, id, entry)
        return true
    end)
end

treat('revive', 'medkit', Config.Down.reviveSeconds, 8, 'Wiederbelebt', function(id) return not IsDown(id) and 'not_down' or Bleeding(id) and 'bleeding' or nil end, function(id)
    helped[id] = nil
    TriggerClientEvent('rp_emergency:client:revive', id, Config.Down.reviveHealth)
    Notice(id, 'Du wurdest wiederbelebt.')
end)
treat('heal', 'bandage', Config.Down.healSeconds, 2, 'Verletzungen versorgt', function(id)
    if IsDown(id) then return 'person_down' end
    local _, ped = Position(id)
    return GetEntityHealth(ped) >= 200 and 'healthy' or nil
end, function(id)
    TriggerClientEvent('rp_inventory:client:heal', id, 100)
    Notice(id, 'Deine Verletzungen wurden versorgt.')
end)
