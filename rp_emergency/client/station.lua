-- Umkleide, Waffenkammer, Dienstwagen, Uniform, Notrufe
Station = {}
local current, marker, shown
local uniform = false
local calls = {} -- [id] = Blip
local latest

function Station.streetSpots()
    local dept, list = Dept(), {}
    for index = 1, 10 do
        local found, coords, heading = GetNthClosestVehicleNodeWithHeading(dept.garage.x, dept.garage.y, dept.garage.z, index, 1, 3.0, 0)
        if found then list[#list + 1] = { x = coords.x, y = coords.y, z = coords.z + 0.5, h = heading } end
    end
    return list
end

local function setHint(text)
    if text == shown then return end
    shown = text
    SendNUIMessage({ action = 'hint', data = text and { key = 'E', text = text } or false })
end

local function returnVehicle()
    local ok, err = Core.Await('rp_emergency:vehicle:return')
    if ok then Notice('Dienstwagen abgestellt.', false) else Notice(err) end
end

local PLACES = { { 'locker', 'Umkleide' }, { 'armory', 'Waffenkammer' }, { 'desk', 'Dienstwagen' } }

local function context(dept)
    local ped = PlayerPedId()
    local own, vehicle = GetEntityCoords(ped), GetVehiclePedIsIn(ped, false)
    if vehicle == 0 then
        local cell = State.job.name == 'police' and OnDuty() and Cells.near(own)
        if cell then return { text = Cells.label(cell), run = function() Cells.toggle(cell) end } end
        local action, best
        for _, place in ipairs(PLACES) do
            local point = dept[place[1]]
            local pos = point and vector3(point.x, point.y, point.z)
            local gap = pos and #(own - pos)
            if gap and gap < 15.0 and (not best or gap < best) then
                best, marker = gap, pos
                action = gap < 1.5 and { text = dept.label .. ': ' .. (dept.armory and place[2] or 'Spind'), run = function() OpenLocker(place[1]) end } or nil
            end
        end
        return action
    elseif OnDuty() and GetPedInVehicleSeat(vehicle, -1) == ped and GetEntitySpeed(vehicle) < 2.0 then
        local state = Entity(vehicle).state.rpVehicle
        if state and state.id and state.id < 0 and #(own - vector3(dept.garage.x, dept.garage.y, dept.garage.z)) < dept.garage.radius then
            return { text = 'Dienstwagen abstellen', drive = true, run = returnVehicle }
        end
    end
end

CreateThread(function()
    while true do
        Wait(300)
        current, marker = nil, nil
        local dept = Dept()
        if dept and IsPlaying() and not IsNuiFocused() and not IsPauseMenuActive() and not IsEntityDead(PlayerPedId()) and not Police.isCuffed() then current = context(dept) end
        setHint(current and current.text or nil)
    end
end)

CreateThread(function()
    while true do
        local idle = true
        if marker then
            idle = false
            DrawMarker(1, marker.x, marker.y, marker.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.4, 1.4, 0.4, 90, 146, 245, 110, false, false, 2, false, nil, nil, false)
        end
        if current and current.drive then
            idle = false
            DisableControlAction(0, 86, true) -- E ist im Auto die Hupe
        end
        Wait(idle and 300 or 0)
    end
end)

local running = false
RegisterCommand('dienst', function()
    local action = current
    if not action or running or IsNuiFocused() then return end
    running = true
    local ok, err = pcall(action.run)
    running = false
    if not ok then print('^1[rp_emergency] ' .. tostring(err) .. '^7') end
end, false)
RegisterKeyMapping('dienst', 'Dienst: Spind, Zellentür, Dienstwagen abstellen', 'keyboard', 'E')

-- Uniform. Sie liegt nur über der eigenen Kleidung, im Inventar ändert sich nichts.
local function parts()
    local dept = Dept()
    return dept and dept.uniform[GetEntityModel(PlayerPedId()) == `mp_f_freemode_01` and 'female' or 'male'] or nil
end

local function wear()
    local ped = PlayerPedId()
    for _, part in ipairs(parts() or {}) do
        if part[2] < GetNumberOfPedDrawableVariations(ped, part[1]) then SetPedComponentVariation(ped, part[1], part[2], part[3], 0) end
    end
end

local function undress()
    if not uniform then return end
    uniform = false
    local character = Core.GetCharacter()
    -- rp_appearance zieht auf dieses Event hin die eigene Kleidung wieder an
    if character then TriggerEvent('rp_characters:client:modelApplied', PlayerPedId(), { id = character.id, gender = character.gender, preview = false }) end
end

RegisterNUICallback('uniform', function(_, cb)
    if uniform then undress() elseif OnDuty() then uniform = true wear() end
    cb({ ok = true, data = { on = uniform } })
end)
-- Umkleide der Polizei: Umziehen ist zugleich Dienstbeginn und Feierabend.
RegisterNUICallback('outfit', function(data, cb)
    local on = data.name ~= 'off'
    if on ~= OnDuty() then
        local ok, err = Core.Await('rp_emergency:duty', on)
        if not ok then return cb({ ok = false, error = err or 'internal_error' }) end
    end
    undress()
    if data.name == 'uniform' then uniform = true wear() end
    cb({ ok = true })
end)
RegisterNUICallback('uniformState', function(_, cb) cb({ ok = true, data = { on = uniform } }) end)

CreateThread(function()
    while true do
        Wait(1500)
        -- Umziehen und Wiederbeleben setzen die eigene Kleidung zurück.
        local list = uniform and parts()
        if list and GetPedDrawableVariation(PlayerPedId(), list[1][1]) ~= list[1][2] then wear() end
    end
end)

-- Notrufe ------------------------------------------------------------------------------------

local function street(call)
    local name = GetStreetNameFromHashKey((GetStreetNameAtCoord(call.x + 0.0, call.y + 0.0, call.z + 0.0)))
    return name ~= '' and name or 'Los Santos'
end
Station.street = street
RegisterNUICallback('street', function(data, cb) cb({ ok = true, data = { name = street(data) } }) end)

RegisterNetEvent('rp_emergency:client:call', function(call)
    if not OnDuty() then return end
    if calls[call.id] then RemoveBlip(calls[call.id]) end
    local handle = Blip(call, { sprite = 161, colour = 1, label = call.title }, 1.0, false)
    calls[call.id], latest = handle, call
    PlaySoundFrontend(-1, 'Event_Message_Purple', 'GTAO_FM_Events_Soundset', true)
    SendNUIMessage({ action = 'call', data = { title = call.title, text = call.text, street = street(call), key = 'G' } })
    SetTimeout(20000, function() if latest == call then latest = nil SendNUIMessage({ action = 'call', data = false }) end end)
    SetTimeout(300000, function() if calls[call.id] == handle then RemoveBlip(handle) calls[call.id] = nil end end)
end)

RegisterCommand('notrufroute', function()
    if not latest or IsNuiFocused() or IsEntityDead(PlayerPedId()) then return end
    SetNewWaypoint(latest.x + 0.0, latest.y + 0.0)
    latest = nil
    SendNUIMessage({ action = 'call', data = false })
    Notice('Der Einsatzort ist auf deiner Karte markiert.', false)
end, false)
RegisterKeyMapping('notrufroute', 'Letzten Notruf auf der Karte markieren', 'keyboard', 'G')

function Station.reset()
    undress()
    latest = nil
    for id, handle in pairs(calls) do RemoveBlip(handle) calls[id] = nil end
    SendNUIMessage({ action = 'call', data = false })
end
