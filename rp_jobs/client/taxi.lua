-- Taxi: Fahrgäste ein- und aussteigen lassen, Rufe annehmen, Taxameter
local SETTINGS = Config.Jobs.taxi
local work
local passenger, passengerRide -- Figur des Fahrgasts und die Nummer ihrer Fahrt
local call                     -- offener Ruf über das Handy
local arrived = false

local PEDS = { 'a_f_m_bevhills_01', 'a_f_y_business_01', 'a_f_y_tourist_01', 'a_f_y_hipster_02', 'a_m_m_business_01', 'a_m_y_business_02', 'a_m_m_tourist_01', 'a_m_y_hipster_01', 'a_m_y_downtown_01', 'a_f_m_downtown_01' }

local function release(ped)
    if not ped or not DoesEntityExist(ped) then return end
    CreateThread(function()
        SetBlockingOfNonTemporaryEvents(ped, false)
        TaskWanderStandard(ped, 10.0, 10)
        Wait(15000)
        if DoesEntityExist(ped) then DeleteEntity(ped) end
    end)
end

local function remove()
    local ped = passenger
    passenger, passengerRide = nil, nil
    if ped and DoesEntityExist(ped) then
        if IsPedInAnyVehicle(ped, false) then
            TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 0)
            release(ped)
        else
            DeleteEntity(ped)
        end
    end
end

local function spawnPassenger(ride, pos)
    passengerRide = ride
    CreateThread(function()
        local model = joaat(PEDS[math.random(#PEDS)])
        if not Work.load(RequestModel, HasModelLoaded, model) or passengerRide ~= ride then return end
        local x, y, z = pos.x, pos.y, pos.z
        local found, safe = GetSafeCoordForPed(x, y, z, true, 16)
        if found and #(safe - vector3(x, y, z)) < 20.0 then x, y, z = safe.x, safe.y, safe.z end
        local ped = CreatePed(4, model, x, y, z, math.random(0, 359) + 0.0, true, true)
        SetModelAsNoLongerNeeded(model)
        if passengerRide ~= ride then return DeleteEntity(ped) end
        SetEntityAsMissionEntity(ped, true, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetPedCanBeDraggedOut(ped, false)
        SetPedFleeAttributes(ped, 0, false)
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_MOBILE', 0, true)
        passenger = ped
    end)
end

local function flat(a, b) return #(vector3(a.x, a.y, 0.0) - vector3(b.x, b.y, 0.0)) end

-- Steigt hinten ein. Klappt das nicht, sitzt die Figur nach ein paar Sekunden trotzdem.
local function board(taxi)
    local ped, seat = passenger, IsVehicleSeatFree(taxi, 2) and 2 or IsVehicleSeatFree(taxi, 1) and 1 or 0
    ClearPedTasks(ped)
    TaskEnterVehicle(ped, taxi, 12000, seat, 1.5, 1, 0)
    local deadline = GetGameTimer() + 12000
    while passenger == ped and DoesEntityExist(ped) and not IsPedInVehicle(ped, taxi, false) do
        Wait(200)
        if flat(GetEntityCoords(ped), GetEntityCoords(taxi)) > 40.0 then
            ClearPedTasks(ped)
            return false
        end
        if GetGameTimer() > deadline then SetPedIntoVehicle(ped, taxi, seat) end
        if GetGameTimer() > deadline + 3000 then return false end
    end
    return passenger == ped and DoesEntityExist(ped)
end

local function drives(taxi) return taxi ~= 0 and GetPedInVehicleSeat(taxi, -1) == PlayerPedId() end

CreateThread(function()
    while true do
        Wait(400)
        local ride = work and work.ride
        local taxi = ride and Work.vehicle() or 0
        if passengerRide and passengerRide ~= ride then remove() end
        if ride and drives(taxi) then
            local at, target = GetEntityCoords(taxi), work.target
            local gap, stopped = flat(at, target), GetEntitySpeed(taxi) < 0.8
            if work.kind == 'npc' and work.phase == 'pickup' then
                if gap < 120.0 and passengerRide ~= ride then spawnPassenger(ride, target) end
                if passenger and gap < SETTINGS.reach + 10 and stopped and flat(at, GetEntityCoords(passenger)) < 18.0 then
                    if board(taxi) and work and work.ride == ride then
                        local ok, err = Core.Await('rp_jobs:taxi:pickup')
                        if not ok then Notice(err) Wait(3000) end
                    end
                end
            elseif work.kind == 'npc' and gap < SETTINGS.reach and stopped then
                local ped = passenger
                passenger, passengerRide = nil, nil
                local ok, result = Core.Await('rp_jobs:taxi:dropoff')
                if ok then
                    if ped and DoesEntityExist(ped) then TaskLeaveVehicle(ped, taxi, 0) end
                    Notice(result.tip > 0 and ('Fahrpreis %d $, dazu %d $ Trinkgeld in bar.'):format(result.fare, result.tip) or ('Fahrpreis %d $. Trinkgeld gab es diesmal nicht.'):format(result.fare), false)
                    if ped then
                        CreateThread(function()
                            Wait(4000)
                            release(ped)
                        end)
                    end
                else
                    passenger, passengerRide = ped, ride
                    Notice(result)
                    Wait(3000)
                end
            elseif work.kind == 'call' and gap < SETTINGS.reach and stopped and not arrived then
                arrived = true
                Notice('Du bist da. Sitzt dein Fahrgast im Taxi, starte das Taxameter.', false)
            end
        end
    end
end)

RegisterNetEvent('rp_jobs:client:taxiCall', function(data)
    if not State.shift or State.shift.job ~= 'taxi' then return end
    local isNew = not call or call.id ~= data.id
    call = data
    call.until_ = GetGameTimer() + data.minutes * 60000
    if isNew then
        PlaySoundFrontend(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true)
        Notice(('Taxi gerufen: %s, %d m entfernt.%s'):format(Panel.street(data.coords), math.floor(flat(GetEntityCoords(PlayerPedId()), data.coords)), data.text ~= '' and (' „%s“'):format(data.text) or ''), false)
    end
end)
RegisterNetEvent('rp_jobs:client:taxiCallGone', function(id) if call and call.id == id then call = nil end end)

RegisterNetEvent('rp_jobs:client:meter', function(data) SendNUIMessage({ action = 'meter', data = data }) end)

local function ask(name, ...)
    local ok, err = Core.Await('rp_jobs:taxi:' .. name, ...)
    if not ok then Notice(err) end
    return ok
end

local function playerInside(taxi)
    for seat = 0, 2 do
        local ped = GetPedInVehicleSeat(taxi, seat)
        if ped ~= 0 and IsPedAPlayer(ped) then return true end
    end
    return false
end

Activity.taxi = {
    changed = function(shift, before)
        local old = before and before.work
        work = shift.work
        if not old or old.ride ~= work.ride or old.phase ~= work.phase then
            arrived = false
            Work.route(work.target, work.phase == 'drive' and 'Ziel' or 'Fahrgast')
        end
    end,
    stop = function()
        work, call = nil, nil
        remove()
        Work.clearRoute()
        SendNUIMessage({ action = 'meter', data = false })
    end,
    panel = function(shift)
        local data = shift.work
        if data.meter then return { task = 'Taxameter läuft', detail = 'Halte am Ziel an und beende die Fahrt.' } end
        if data.phase == 'free' then return { task = 'Taxi ist frei', detail = 'Nimm einen Fahrgast an oder warte auf Rufe.' } end
        if data.phase == 'drive' then return { task = Panel.street(data.target), detail = 'Bring deinen Fahrgast ans Ziel.' } end
        return { task = Panel.street(data.target), detail = data.kind == 'call' and 'Ein Spieler wartet auf dich.' or 'Hol deinen Fahrgast ab.' }
    end,
    context = function(_, _, vehicle)
        if not work or not Work.isOwn(vehicle) or not drives(vehicle) then return end
        if work.meter then return { text = 'Fahrt beenden', drive = true, run = function() ask('meter') end } end
        if work.phase == 'drive' then return end
        if call and GetGameTimer() > call.until_ then call = nil end
        if call and work.kind ~= 'call' then
            local id = call.id
            return { text = ('Ruf annehmen: %s'):format(Panel.street(call.coords)), drive = true, run = function()
                call = nil
                ask('accept', id)
            end }
        end
        if playerInside(vehicle) and work.kind ~= 'npc' then return { text = 'Taxameter starten', drive = true, run = function() ask('meter') end } end
        if work.phase == 'free' then return { text = 'Nächster Fahrgast', drive = true, run = function() ask('next') end } end
    end,
    draw = function()
        if not work or not work.target then return false end
        if flat(GetEntityCoords(PlayerPedId()), work.target) > 100.0 then return false end
        Work.marker(work.target, 3.0)
        return true
    end,
}
