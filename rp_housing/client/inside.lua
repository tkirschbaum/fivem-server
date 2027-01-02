-- Hinein, hinaus und die Kamera über der Haustür
Inside = { moving = false }
Camera = {}
local current -- { room, label, place, visit }

function Inside.current() return current end
function Inside.room() return current and current.room end
function Inside.reset() current = nil end

local function move(pos)
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    SetEntityCoords(ped, pos.x, pos.y, pos.z - 0.9, false, false, false, false)
    SetEntityHeading(ped, pos.h or 0.0)
    SetGameplayCamRelativeHeading(0.0)
    RequestCollisionAtCoord(pos.x, pos.y, pos.z)
    local limit = GetGameTimer() + 5000
    repeat Wait(100) until HasCollisionLoadedAroundEntity(ped) or GetGameTimer() > limit
    FreezeEntityPosition(ped, false)
end

-- Immer nur ein Weg zur Zeit, mit schwarzem Bild
local function through(action)
    while Inside.moving do Wait(50) end
    Inside.moving = true
    HideWindow()
    DoScreenFadeOut(300)
    Wait(350)
    local ok, err = pcall(action)
    Inside.moving = false
    DoScreenFadeIn(500)
    if not ok then print('^1[rp_housing] ' .. tostring(err) .. '^7') end
end

-- Der Server hat ihn schon in die Dimension gesetzt. Fehlt der Innenraum, geht es zurück.
local function arrive(data)
    local room, door = State.places.rooms[data.room], GetEntityCoords(PlayerPedId())
    if room.ipl and not IsIplActive(room.ipl) then RequestIpl(room.ipl) end
    local limit, interior = GetGameTimer() + 4000, 0
    repeat
        interior = GetInteriorAtCoords(room.exit.x, room.exit.y, room.exit.z)
        if interior == 0 then Wait(200) end
    until interior ~= 0 or GetGameTimer() > limit
    if interior ~= 0 then
        PinInteriorInMemory(interior)
        move(room.exit)
        Wait(700)
        if GetEntityCoords(PlayerPedId()).z > room.exit.z - 2.5 then current = data return true end
    end
    local back = Core.Await('rp_housing:leave')
    move(back or { x = door.x, y = door.y, z = door.z })
    Notice('interior_missing')
    return false
end

-- kind: 'enter', 'visit', 'admin:room'
function Inside.enter(kind, id)
    through(function()
        local data, err = Core.Await('rp_housing:' .. kind, id)
        if not data then return Notice(err) end
        if arrive(data) and data.visit and kind == 'visit' then Notice(('Besichtigung: %s. Du hast %d Minuten.'):format(data.label, Config.VisitMinutes), false) end
    end)
end
function Inside.leave()
    through(function()
        local door, err = Core.Await('rp_housing:leave')
        if not door then return Notice(err) end
        current = nil
        move(door)
    end)
end
function Inside.teleport(id)
    through(function()
        local door, err = Core.Await('rp_housing:admin:goto', id)
        if not door then return Notice(err) end
        current = nil
        move(door)
    end)
end

RegisterNetEvent('rp_housing:client:moved', function(data) through(function() arrive(data) end) end) -- abgeführt
RegisterNetEvent('rp_housing:client:out', function(door)
    Camera.stop()
    through(function()
        current = nil
        move(door)
    end)
end)
RegisterNetEvent('rp_housing:client:welcome', function(place)
    if IsPlaying() and not current then Inside.enter('enter', place) end
end)

-- Ins Gefängnis gebracht oder aus dem Innenraum gefallen: Der Server merkt es auch selbst.
CreateThread(function()
    while true do
        Wait(1000)
        local room = current and not Inside.moving and not Camera.on and State.places.rooms[current.room]
        if room and #(GetEntityCoords(PlayerPedId()) - vector3(room.exit.x, room.exit.y, room.exit.z)) > 60.0 then current = nil end
    end
end)

-- Kamera ----------------------------------------------------------------------------------------------

-- Von der Tür aus dorthin, wo am meisten Platz ist. So hängt sie nicht in der Wand.
local function bestSpot(pos)
    local best, room = vector3(pos.x, pos.y, pos.z + 1.2), 0.0
    for angle = 0, 330, 30 do
        local dir = vector3(math.cos(math.rad(angle)), math.sin(math.rad(angle)), 0.0)
        local from, to = vector3(pos.x, pos.y, pos.z + 0.4), vector3(pos.x + dir.x * 4.5, pos.y + dir.y * 4.5, pos.z + 1.6)
        local _, hit, at = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1, 0, 7))
        local free = hit == 1 and #(at - from) - 0.4 or 4.5
        if free > room then best, room = vector3(pos.x + dir.x * free * 0.9, pos.y + dir.y * free * 0.9, pos.z + 1.6), free end
    end
    return best
end

local cam
function Camera.stop()
    if not Camera.on then return end
    Camera.on = false
    if cam then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(cam, false)
        cam = nil
    end
    ClearFocus()
    ClearTimecycleModifier()
    FreezeEntityPosition(PlayerPedId(), false)
    if GetResourceState('rp_hud') == 'started' then exports.rp_hud:SetHidden(false) end
    SendNUIMessage({ action = 'hint', data = false })
    TriggerServerEvent('rp_housing:server:cameraEnd')
end

function Camera.show(place)
    local ped = PlayerPedId()
    if Camera.on or Inside.moving or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then return Notice('not_now') end
    local data, err = Core.Await('rp_housing:camera', place)
    if not data then return Notice(err) end
    Camera.on = true
    TriggerEvent('rp_phone:client:close')
    FreezeEntityPosition(ped, true)
    DoScreenFadeOut(200)
    Wait(250)
    local pos = data.pos
    SetFocusPosAndVel(pos.x, pos.y, pos.z, 0.0, 0.0, 0.0)
    RequestCollisionAtCoord(pos.x, pos.y, pos.z)
    Wait(1500)
    if Camera.on then
        local at = bestSpot(pos)
        cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', at.x, at.y, at.z, 0.0, 0.0, 0.0, 70.0, false, 2)
        PointCamAtCoord(cam, pos.x, pos.y, pos.z)
        SetCamActive(cam, true)
        RenderScriptCams(true, false, 0, true, true)
        SetTimecycleModifier('scanline_cam_cheap')
        SetTimecycleModifierStrength(0.8)
        if GetResourceState('rp_hud') == 'started' then exports.rp_hud:SetHidden(true) end
        SendNUIMessage({ action = 'hint', data = { key = 'X', text = 'Kamera beenden' } })
    end
    DoScreenFadeIn(200)
    local ends = GetGameTimer() + data.seconds * 1000
    while Camera.on and GetGameTimer() < ends and not IsEntityDead(PlayerPedId()) do
        DisableAllControlActions(0)
        EnableControlAction(0, 249, true) -- sprechen
        if IsDisabledControlJustPressed(0, 73) then break end
        Wait(0)
    end
    Camera.stop()
end
