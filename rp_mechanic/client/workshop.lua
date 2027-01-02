-- Hebebühnen, Umkleide, Vorschau am Fahrzeug und Arbeit
local session -- { vehicle, data, stock = Werte, die nicht in props stehen, working }
local current, marker, shown

function Workshop.active() return session ~= nil end

-- Was am Fahrzeug möglich ist ------------------------------------------------------------------------

local function nameOf(vehicle, mod, index)
    local key = GetModTextLabel(vehicle, mod, index)
    local text = key and key ~= '' and GetLabelText(key)
    return text and text ~= 'NULL' and text ~= '' and text or ('Variante %d'):format(index + 1)
end

local function names(vehicle, mod, count)
    local list = {}
    for index = 0, count - 1 do list[index + 1] = nameOf(vehicle, mod, index) end
    return list
end

local function read(vehicle, props)
    local color1, color2 = GetVehicleColours(vehicle)
    local pearl, wheel = GetVehicleExtraColours(vehicle)
    local livery = GetVehicleLivery(vehicle)
    local stock = {
        color1 = color1, color2 = color2, pearl = pearl, wheelColor = wheel, windowTint = math.max(0, GetVehicleWindowTint(vehicle)), plateStyle = GetVehicleNumberPlateTextIndex(vehicle),
        livery = livery >= 0 and livery or nil, wheelType = GetVehicleWheelType(vehicle), interiorColor = GetVehicleInteriorColor(vehicle), dashColor = GetVehicleDashboardColor(vehicle),
    }
    for key, value in pairs(props) do stock[key] = value end
    return stock
end

local function optionsOf(vehicle, class, now)
    SetVehicleModKit(vehicle, 0)
    local factor, parts, levels = Tuning.factor(class), {}, {}
    local function price(base) return Tuning.price(base, factor) end
    for _, part in ipairs(Config.Performance) do
        local count, prices = math.min(GetNumVehicleMods(vehicle, part.mod), #part.prices), {}
        for index = 1, count do prices[index] = price(part.prices[index]) end
        if count > 0 then levels[#levels + 1] = { mod = part.mod, label = part.label, prices = prices } end
    end
    for _, part in ipairs(Config.Parts) do
        local count = GetNumVehicleMods(vehicle, part.mod)
        if count > 0 then parts[#parts + 1] = { mod = part.mod, label = part.label, group = part.group, price = price(part.price), names = names(vehicle, part.mod, count) } end
    end

    -- Die Zahl der Felgen hängt von der eingestellten Art ab.
    local wheels = {}
    for kind = 0, 12 do
        if (kind == 6) == (class == 'Motorrad') then
            SetVehicleWheelType(vehicle, kind)
            local count = GetNumVehicleMods(vehicle, 23)
            if count > 0 then wheels[#wheels + 1] = { type = kind, label = Config.WheelTypes[kind], names = names(vehicle, 23, count) } end
        end
    end
    SetVehicleWheelType(vehicle, now.wheelType)

    local mods, toggles, prices = {}, {}, { turbo = price(Config.TurboPrice) }
    for _, mod in ipairs(now.mods or {}) do mods[tostring(mod[1])] = mod[2] end
    for _, toggle in ipairs(now.toggles or {}) do toggles[toggle] = true end
    for key, base in pairs(Config.Prices) do prices[key] = price(base) end
    return {
        levels = levels, parts = parts, wheels = wheels, liveries = math.max(0, GetVehicleLiveryCount(vehicle)), bike = class == 'Motorrad', prices = prices,
        colours = Config.Colours, finishes = Config.Finishes, tints = Config.Tints, plates = Config.Plates, xenons = Config.Xenon,
        now = {
            mods = mods, turbo = toggles[18] == true, xenon = toggles[22] == true, xenonColor = now.xenonColor or -1, wheels = { type = now.wheelType, index = mods['23'] or -1 }, customTyres = now.customTyres == true,
            paint1 = { finish = now.color1, rgb = now.rgb1 or nil }, paint2 = { finish = now.color2, rgb = now.rgb2 or nil }, pearl = now.pearl, wheelColor = now.wheelColor, interiorColor = now.interiorColor, dashColor = now.dashColor,
            neon = now.neon or false, tyreSmoke = now.tyreSmoke or false, windowTint = now.windowTint, plateStyle = now.plateStyle, livery = now.livery or 0,
        },
    }
end

-- Anzeigen, was die Auswahl am Auto ändert. Gespeichert wird hier nichts.
local function apply(new)
    local props = {}
    for key, value in pairs(session.stock) do props[key] = value end
    for key, value in pairs(new or {}) do props[key] = value end
    exports.rp_vehicles:ApplyProperties(session.vehicle, props)
end

local function takeControl(vehicle)
    local deadline = GetGameTimer() + 2500
    while not NetworkHasControlOfEntity(vehicle) and GetGameTimer() < deadline do
        NetworkRequestControlOfEntity(vehicle)
        Wait(50)
    end
    return NetworkHasControlOfEntity(vehicle)
end

local function finish()
    local s = session
    if not s then return end
    session = nil
    Camera.stop()
    Hide()
    SendNUIMessage({ action = 'progress', data = false })
    if DoesEntityExist(s.vehicle) then
        FreezeEntityPosition(s.vehicle, false)
        SetVehicleLights(s.vehicle, 0)
        if IsVehicleSeatFree(s.vehicle, -1) then SetVehicleEngineOn(s.vehicle, false, true, false) end
    end
    if s.working then ClearPedTasks(PlayerPedId()) end
end

-- Ohne Auftrag beenden: alles zurück auf den gespeicherten Stand
function Workshop.stop()
    if not session then return end
    if not session.working and DoesEntityExist(session.vehicle) then apply() end
    finish()
    TriggerServerEvent('rp_mechanic:server:close')
end

function Workshop.open(vehicle)
    if session or Window then return end
    local data, err = Core.Await('rp_mechanic:open', NetworkGetNetworkIdFromEntity(vehicle))
    if not data then return Notice(err) end
    local function cancel(reason)
        TriggerServerEvent('rp_mechanic:server:close')
        if reason then Notice(reason) end
    end
    if not DoesEntityExist(vehicle) or not takeControl(vehicle) then return cancel('no_control') end
    local repair = Tuning.repairPrice(data.condition, Tuning.factor(data.class), data.roadside)
    if data.repairOnly and not repair then return cancel('nothing_broken') end

    session = { vehicle = vehicle, data = data, stock = read(vehicle, data.props) }
    FreezeEntityPosition(vehicle, true)
    local options = not data.repairOnly and optionsOf(vehicle, data.class, session.stock) or nil
    apply()
    if not Show('tune', { role = data.role, roadside = data.roadside, label = data.label, plate = data.plate, repair = repair, condition = data.condition, options = options, customers = data.customers }) then
        return Workshop.stop()
    end
    Camera.start(vehicle)
    if not data.repairOnly then
        SetVehicleEngineOn(vehicle, true, true, false) -- sonst leuchtet das Unterbodenlicht nicht
        SetVehicleLights(vehicle, 2)
    end

    CreateThread(function()
        local s = session
        while session == s do
            Wait(500)
            if session == s and not s.working and (not DoesEntityExist(vehicle) or IsEntityDead(PlayerPedId())) then Workshop.stop() end
        end
    end)
end

RegisterNUICallback('preview', function(data, cb)
    if not session or session.working then return cb({ ok = false, error = 'no_session' }) end
    local s = session
    local result, err = Tuning.quote(s.data, data.changes, s.data.roadside)
    if not result then return cb({ ok = false, error = err }) end
    apply(result.props)
    if data.horn then StartVehicleHorn(s.vehicle, 1200, `HELDDOWN`, false) end
    cb({ ok = true, data = { lines = result.lines, total = result.total } })
end)

-- Arbeit ---------------------------------------------------------------------------------------------------

RegisterNetEvent('rp_mechanic:client:work', function(ms)
    local s = session
    if not s then return end
    s.working = true
    Camera.stop()
    Hide()
    SendNUIMessage({ action = 'progress', data = { ms = ms, text = 'Arbeit läuft' } })
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then return end
    TaskTurnPedToFaceEntity(ped, s.vehicle, 600)
    Wait(600)
    local dict = 'mini@repair'
    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 2000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < deadline do Wait(0) end
    if session == s and HasAnimDictLoaded(dict) then TaskPlayAnim(ped, dict, 'fixing_a_ped', 4.0, -4.0, -1, 1, 0.0, false, false, false) end
    RemoveAnimDict(dict)
end)
-- Fertig oder abgebrochen. Den richtigen Stand stellt der Server her.
RegisterNetEvent('rp_mechanic:client:done', function() finish() end)

-- Was E gerade tut ---------------------------------------------------------------------------------------------

local function bayOf(coords)
    for _, bay in ipairs(Config.Bays) do if #(coords - vector3(bay.x, bay.y, bay.z)) <= Config.BayReach then return bay end end
end

function Workshop.nearest(own, reach)
    local best, gap
    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
        if Entity(vehicle).state.rpVehicle then
            local distance = #(own - GetEntityCoords(vehicle))
            if distance < (gap or reach) then best, gap = vehicle, distance end
        end
    end
    return best
end

local function returnVehicle()
    local ok, err = Core.Await('rp_mechanic:vehicle:return')
    if ok then Notice('Firmenwagen abgestellt.', false) else Notice(err) end
end

local function context()
    local ped = PlayerPedId()
    local own, vehicle = GetEntityCoords(ped), GetVehiclePedIsIn(ped, false)
    local inside = #(own - vector3(Config.Bays[3].x, Config.Bays[3].y, Config.Bays[3].z)) < 60.0
    if not inside then return end
    local driving = vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped
    if vehicle ~= 0 and (not driving or GetEntitySpeed(vehicle) > 1.0) then return end

    if IsMechanic() then
        local locker = vector3(Config.Locker.x, Config.Locker.y, Config.Locker.z)
        if vehicle == 0 and #(own - locker) < 12.0 then
            marker = locker
            if #(own - locker) < 1.5 then return { text = 'Werkstatt: Umkleide', run = OpenLocker } end
        end
        local info = driving and OnDuty() and Entity(vehicle).state.rpVehicle
        if info and info.service and #(own - vector3(Config.Garage.x, Config.Garage.y, Config.Garage.z)) < Config.Garage.radius then
            return { text = 'Firmenwagen abstellen', drive = true, run = returnVehicle }
        end
    end

    local target = driving and vehicle or vehicle == 0 and Workshop.nearest(own, 5.0)
    if not target or not Entity(target).state.rpVehicle or not bayOf(GetEntityCoords(target)) then return end
    if not OnDuty() and (GlobalState.rpMechanics or 0) > 0 then
        return { text = ('Ein Mechaniker ist im Dienst: %d anrufen'):format(Config.Service.number), drive = driving, run = function() Notice('mechanic_on_duty', false) end }
    end
    return { text = 'Fahrzeug tunen und reparieren', drive = driving, run = function() Workshop.open(target) end }
end

CreateThread(function()
    while true do
        Wait(300)
        current, marker = nil, nil
        if IsPlaying() and not session and not IsNuiFocused() and not IsPauseMenuActive() and not IsEntityDead(PlayerPedId()) then current = context() end
        local text = current and current.text
        if text ~= shown then
            shown = text
            local key = (GetControlInstructionalButton(0, joaat('werkstatt') | 0x80000000, true) or ''):match('^t_(.+)') or 'E'
            SendNUIMessage({ action = 'hint', data = text and { key = key, text = text } or false })
        end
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
        if session then
            idle = false
            DisableControlAction(0, 75, true) -- nicht aussteigen
            if session.working then for _, control in ipairs({ 21, 22, 23, 24, 25, 30, 31, 140, 141, 142 }) do DisableControlAction(0, control, true) end end
        end
        Wait(idle and 300 or 0)
    end
end)

local running = false
RegisterCommand('werkstatt', function()
    local action = current
    if not action or running or IsNuiFocused() then return end
    running = true
    local ok, err = pcall(action.run)
    running = false
    if not ok then print('^1[rp_mechanic] ' .. tostring(err) .. '^7') end
end, false)
RegisterKeyMapping('werkstatt', 'Werkstatt: Umkleide, Fahrzeug bearbeiten', 'keyboard', 'E')
