-- Die Kategorien, die jeder Spieler hat
local function entry(id, label, icon, off, entries) return { id = id, label = label, icon = icon, off = off or nil, entries = entries } end
local function add(id, def) Wheel.register(id, def, GetCurrentResourceName()) end
local ERRORS = {
    nobody_near = 'Die Person ist nicht mehr neben dir.', insufficient_funds = 'So viel Bargeld hast du nicht dabei.', item_gone = 'Das hast du nicht dabei.', restrained = 'Das geht gerade nicht.',
    too_far = 'Geh näher ans Heck.', locked = 'Das Fahrzeug ist abgeschlossen.', no_trunk = 'Dieses Fahrzeug hat keinen Kofferraum.', busy = 'Einen Moment noch.',
    timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', dead = 'Das geht gerade nicht.',
}
local function ask(name, ...)
    local ok, err = Core.Await(name, ...)
    if not ok then Notice(ERRORS[err] or 'Das hat nicht geklappt.') end
    return ok
end

-- Person --------------------------------------------------------------------------------------------------

add('person', {
    label = 'Person', icon = 'user', order = 10,
    entries = function(context)
        if not context.person then return false, 'Niemand steht neben dir' end
        local list, cash = {}, {}
        for _, paper in ipairs(Config.Papers) do
            if Wheel.papers()[paper.item] then list[#list + 1] = entry('paper:' .. paper.item, paper.label, paper.icon) end
        end
        for index, amount in ipairs(Config.Cash) do cash[index] = entry('cash:' .. amount, amount .. ' $', 'cash') end
        cash[#cash + 1] = entry('inventory', 'Anderer Betrag', 'bag')
        list[#list + 1] = entry('cash', 'Geld geben', 'cash', nil, cash)
        list[#list + 1] = entry('inventory', 'Gegenstand geben', 'give')
        return list
    end,
    select = function(id, context)
        local kind, value = id:match('^(%a+):(.+)$')
        if kind == 'paper' then return ask('rp_wheel:show', value) end
        if kind == 'cash' then return ask('rp_inventory:act', 'cash', { mode = 'give', target = context.person, amount = tonumber(value) }) end
        if id == 'inventory' then ExecuteCommand('inventar') end -- dort steht neben jedem Gegenstand, wem man ihn geben kann
    end,
})

-- Fahrzeug ------------------------------------------------------------------------------------------------

local DOORS = { { 4, 'Motorhaube', 'bonnet' }, { 5, 'Kofferraum', 'boot' }, { 0, 'Tür vorne links', 'door_dside_f' }, { 1, 'Tür vorne rechts', 'door_pside_f' }, { 2, 'Tür hinten links', 'door_dside_r' }, { 3, 'Tür hinten rechts', 'door_pside_r' } }
local SEATS = { { -1, 'Fahrersitz' }, { 0, 'Beifahrersitz' }, { 1, 'Hinten links' }, { 2, 'Hinten rechts' } }

local function control(vehicle)
    local deadline = GetGameTimer() + 1000
    while not NetworkHasControlOfEntity(vehicle) and GetGameTimer() < deadline do
        NetworkRequestControlOfEntity(vehicle)
        Wait(0)
    end
    return NetworkHasControlOfEntity(vehicle)
end

local function doorEntries(vehicle)
    local list = {}
    for _, door in ipairs(DOORS) do
        if GetEntityBoneIndexByName(vehicle, door[3]) ~= -1 and not IsVehicleDoorDamaged(vehicle, door[1]) then
            list[#list + 1] = entry('door:' .. door[1], door[2] .. (GetVehicleDoorAngleRatio(vehicle, door[1]) > 0.1 and ' schließen' or ' öffnen'), 'door')
        end
    end
    return list
end

local function seatEntries(vehicle)
    local list, ped = {}, PlayerPedId()
    for _, seat in ipairs(SEATS) do
        if seat[1] < GetVehicleModelNumberOfSeats(GetEntityModel(vehicle)) - 1 then
            local there = GetPedInVehicleSeat(vehicle, seat[1])
            list[#list + 1] = entry('seat:' .. seat[1], seat[2], 'seat', there == ped and 'Hier sitzt du' or there ~= 0 and 'Der Platz ist besetzt')
        end
    end
    return list
end

add('vehicle', {
    label = 'Fahrzeug', icon = 'car', order = 20,
    entries = function(context)
        local vehicle = context.entity
        if not vehicle or not DoesEntityExist(vehicle) then return false, 'Kein Fahrzeug in der Nähe' end
        local state, list = Entity(vehicle).state, {}
        local info, locked = state.rpVehicle, state.rpLocked and 'Das Fahrzeug ist abgeschlossen' or nil
        if info then list[#list + 1] = entry('lock', locked and 'Aufschließen' or 'Abschließen', locked and 'key' or 'lock') end
        if context.driving then
            local on = GetIsVehicleEngineRunning(vehicle)
            list[#list + 1] = entry('engine', on and 'Motor aus' or 'Motor an', 'engine', not on and (state.rpDriver ~= GetPlayerServerId(PlayerId()) and 'Du hast keinen passenden Schlüssel' or (state.fuel or 100) <= 0 and 'Der Tank ist leer'))
        end
        if not context.seated and info and info.trunk then list[#list + 1] = entry('trunk', 'In den Kofferraum sehen', 'chest', locked) end
        local doors, seats = doorEntries(vehicle), context.seated and seatEntries(vehicle) or {}
        if #doors > 0 then list[#list + 1] = entry('doors', 'Türen und Hauben', 'door', not context.seated and locked, doors) end
        if #seats > 1 then list[#list + 1] = entry('seats', 'Platz wechseln', 'seat', nil, seats) end
        if #list == 0 then return false, 'Hier kannst du nichts tun' end
        return list
    end,
    select = function(id, context)
        local vehicle = context.entity
        if not vehicle or not DoesEntityExist(vehicle) then return end
        local kind, value = id:match('^(%a+):(.+)$')
        value = tonumber(value)
        if id == 'lock' then ExecuteCommand('fahrzeugschloss')
        elseif id == 'trunk' then ask('rp_vehicles:trunk', context.vehicle)
        elseif id == 'engine' then
            if GetPedInVehicleSeat(vehicle, -1) ~= PlayerPedId() then return end
            if GetIsVehicleEngineRunning(vehicle) then SetVehicleEngineOn(vehicle, false, false, true) else SetVehicleEngineOn(vehicle, true, false, false) end
        elseif kind == 'door' then
            if not control(vehicle) then return Notice('Das hat nicht geklappt. Versuche es noch einmal.') end
            if GetVehicleDoorAngleRatio(vehicle, value) > 0.1 then SetVehicleDoorShut(vehicle, value, false) else SetVehicleDoorOpen(vehicle, value, false, false) end
        elseif kind == 'seat' then
            if GetVehiclePedIsIn(PlayerPedId(), false) ~= vehicle then return end
            if GetEntitySpeed(vehicle) > 3.0 then return Notice('Dafür muss das Fahrzeug stehen.') end
            if not IsVehicleSeatFree(vehicle, value) then return Notice('Der Platz ist besetzt.') end
            SetPedIntoVehicle(PlayerPedId(), vehicle, value)
        end
    end,
})

-- Ich -----------------------------------------------------------------------------------------------------

add('self', {
    label = 'Ich', icon = 'hand', order = 30,
    entries = function(context)
        local gestures = {}
        for index, anim in ipairs(Config.Animations) do gestures[index] = entry('anim:' .. anim.id, anim.label, anim.icon) end
        if Animations.isPlaying() then table.insert(gestures, 1, entry('stop', 'Geste beenden', 'close')) end
        local list = { entry('gestures', 'Gesten', 'hand', context.seated and 'Steig dafür aus', gestures), entry('inventory', 'Inventar', 'bag') }
        if GetResourceState('rp_phone') == 'started' then list[#list + 1] = entry('phone', 'Handy', 'phone') end
        if GetResourceState('rp_voice') == 'started' then 
            local modes = {}
            for index, mode in ipairs(exports.rp_voice:GetModes() or {}) do modes[index] = entry('voice:' .. index, mode.label, 'mic', mode.active and 'Ist eingestellt') end
            list[#list + 1] = entry('voice', 'Sprachreichweite', 'mic', nil, modes)
        end
        return list
    end,
    select = function(id)
        if id == 'stop' then Animations.stop()
        elseif id == 'inventory' then ExecuteCommand('inventar')
        elseif id == 'phone' then ExecuteCommand('handy')
        elseif id:find('^voice:') then ExecuteCommand('sprachreichweite ' .. id:sub(7))
        elseif id:find('^anim:') then Animations.play(id:sub(6)) end
    end,
})
