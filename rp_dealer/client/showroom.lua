-- Verkaufsraum und Ausstellungsfahrzeug. Das Fahrzeug sieht nur der eigene Spieler.
-- Es ist immer höchstens ein Modell geladen, das vorherige wird vorher freigegeben.
Showroom = {}
local session -- { cam, vehicle, wanted, turn, zoom }

local INTERIOR_ID = 7170 -- Simeons Autohaus
CreateThread(function()
    RequestIpl('shr_int')
    local interior = GetInteriorAtCoords(Config.Showroom.x, Config.Showroom.y, Config.Showroom.z)
    if interior == 0 then interior = INTERIOR_ID end
    ActivateInteriorEntitySet(interior, 'csr_beforeMission')
    ActivateInteriorEntitySet(interior, 'shutter_open')
    RefreshInterior(interior)
end)

local function removeVehicle(s)
    if s.vehicle and DoesEntityExist(s.vehicle) then
        SetEntityAsMissionEntity(s.vehicle, true, true)
        DeleteVehicle(s.vehicle)
    end
    s.vehicle, s.shown = nil, nil
end

function Showroom.paint(vehicle, colour)
    SetVehicleModKit(vehicle, 0)
    SetVehicleColours(vehicle, colour, colour)
    local _, wheel = GetVehicleExtraColours(vehicle)
    SetVehicleExtraColours(vehicle, colour, wheel)
end

local function load(s, model)
    local hash = joaat(model)
    if not IsModelInCdimage(hash) then return end
    RequestModel(hash)
    local deadline = GetGameTimer() + 10000
    while not HasModelLoaded(hash) and session == s and s.wanted == model and GetGameTimer() < deadline do Wait(0) end
    if not HasModelLoaded(hash) or session ~= s or s.wanted ~= model then return SetModelAsNoLongerNeeded(hash) end

    local spot = Config.Showroom
    local vehicle = CreateVehicle(hash, spot.x, spot.y, spot.z, spot.h + s.turn, false, false)
    SetModelAsNoLongerNeeded(hash)
    if vehicle == 0 then return end
    s.vehicle, s.shown = vehicle, model
    SetEntityAsMissionEntity(vehicle, true, true)
    Showroom.paint(vehicle, s.colour)
    SetVehicleDirtLevel(vehicle, 0.0)
    SetVehicleDoorsLocked(vehicle, 2)
    SetVehicleOnGroundProperly(vehicle)
    FreezeEntityPosition(vehicle, true)
    SetEntityCollision(vehicle, false, false)
    local low, high = GetModelDimensions(hash)
    s.size, s.height = high.y - low.y, high.z - low.z
end

local function aim(s)
    local spot, desk = Config.Showroom, Config.Desk
    local dx, dy = desk.x - spot.x, desk.y - spot.y
    local length = math.sqrt(dx * dx + dy * dy)
    local distance = math.max(4.5, math.min(11.0, (3.2 + (s.size or 4.6) * 0.85) * s.zoom))
    s.distance = s.distance and s.distance + (distance - s.distance) * math.min(1.0, GetFrameTime() * 8.0) or distance
    SetCamCoord(s.cam, spot.x + dx / length * s.distance, spot.y + dy / length * s.distance, spot.z + 1.1)
    PointCamAtCoord(s.cam, spot.x, spot.y, spot.z + (s.height or 1.5) * 0.3)
end

function Showroom.open()
    if session then return end
    local s = { turn = 0.0, zoom = 1.0, colour = 111, cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true) }
    session = s
    SetCamFov(s.cam, 45.0)
    aim(s)
    RenderScriptCams(true, false, 0, true, false)
    FreezeEntityPosition(PlayerPedId(), true)

    CreateThread(function()
        while session == s do
            HideHudAndRadarThisFrame()
            for _, player in ipairs(GetActivePlayers()) do SetEntityLocallyInvisible(GetPlayerPed(player)) end
            if s.vehicle then SetEntityHeading(s.vehicle, (Config.Showroom.h + s.turn) % 360.0) end
            aim(s)
            Wait(0)
        end
    end)
    CreateThread(function()
        while session == s do
            if s.wanted ~= s.shown and s.wanted ~= s.failed then
                -- Beim schnellen Durchklicken nur laden, was stehen bleibt
                local wanted = s.wanted
                Wait(120)
                if session == s and s.wanted == wanted then
                    removeVehicle(s)
                    if wanted then load(s, wanted) end
                    s.failed = s.wanted == wanted and s.shown ~= wanted and wanted or nil
                end
            end
            Wait(30)
        end
    end)
end

function Showroom.show(model, colour)
    if not session then return end
    session.wanted, session.colour, session.failed = model, colour, nil
    if session.vehicle and session.shown == model then Showroom.paint(session.vehicle, colour) end
end

function Showroom.turn(delta) if session then session.turn = (session.turn + delta) % 360.0 end end
function Showroom.zoom(delta) if session then session.zoom = math.max(0.75, math.min(1.4, session.zoom + delta)) end end

function Showroom.close()
    local s = session
    if not s then return end
    session = nil
    removeVehicle(s)
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(s.cam, false)
    FreezeEntityPosition(PlayerPedId(), false)
end
