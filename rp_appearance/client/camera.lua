-- Kamera des Editors: vor der Figur, links bleibt Platz für das Fenster
Camera = {}
local camera

-- Höhe über der Figurmitte und Abstand
local ZONES = {
    head = { height = 0.66, distance = 1.0 },
    body = { height = 0.25, distance = 1.9 },
    legs = { height = -0.45, distance = 1.9 },
    feet = { height = -0.8, distance = 1.3 },
    full = { height = -0.05, distance = 3.2 },
}

local function place(state)
    -- Das Ziel liegt seitlich neben der Figur, damit sie rechts im Bild steht.
    local side = state.distance * 0.234
    local x, y, z = state.x, state.y, state.z + state.height
    SetCamCoord(state.cam, x - state.sin * state.distance, y + state.cos * state.distance, z + 0.05)
    PointCamAtCoord(state.cam, x + state.cos * side, y + state.sin * side, z)
end

-- Richtung, in der vor der Figur genug Platz für die Kamera ist. Die aktuelle hat Vorrang.
local function freeHeading(ped, coords, heading)
    local need, best, most = ZONES.full.distance + 0.3, heading, -1.0
    for _, offset in ipairs({ 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 }) do
        local angle = math.rad(heading + offset)
        local x, y = coords.x - math.sin(angle) * need, coords.y + math.cos(angle) * need
        local probe = StartExpensiveSynchronousShapeTestLosProbe(coords.x, coords.y, coords.z + 0.3, x, y, coords.z + 0.3, 17, ped, 4)
        local _, hit, ending = GetShapeTestResult(probe)
        local free = (hit == 1 or hit == true) and #(ending - coords) or need
        if free > most + 0.1 then best, most = (heading + offset) % 360.0, free end
        if free >= need then break end
    end
    return best
end

-- hour: feste Uhrzeit, damit es hell ist. nil lässt die Zeit, wie sie ist.
-- indoor: die Figur dreht sich dorthin, wo die Kamera Platz hat
function Camera.start(hour, indoor)
    local ped = PlayerPedId()
    local coords, before = GetEntityCoords(ped), GetEntityHeading(ped)
    local heading = indoor and freeHeading(ped, coords, before) or before
    if indoor then SetEntityHeading(ped, heading) end
    local angle = math.rad(heading)
    local state = {
        cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true),
        x = coords.x, y = coords.y, z = coords.z,
        sin = math.sin(angle), cos = math.cos(angle),
        heading = heading, before = before, turn = 0.0, zone = ZONES.head, zoom = 1.0,
        height = ZONES.head.height, distance = ZONES.head.distance,
    }
    camera = state
    place(state)
    SetCamNearClip(state.cam, 0.05)
    SetCamFov(state.cam, 40.0)
    RenderScriptCams(true, false, 0, true, false)

    CreateThread(function()
        while camera == state do
            HideHudAndRadarThisFrame()
            if hour then NetworkOverrideClockTime(hour, 0, 0) end
            -- weich zum Ziel
            local step = math.min(1.0, GetFrameTime() * 8.0)
            state.height = state.height + (state.zone.height - state.height) * step
            state.distance = state.distance + (state.zone.distance * state.zoom - state.distance) * step
            place(state)
            Wait(0)
        end
        if hour then NetworkClearClockTimeOverride() end
    end)
end

function Camera.show(zone)
    if not camera or not ZONES[zone] or camera.zone == ZONES[zone] then return end
    camera.zone, camera.zoom = ZONES[zone], 1.0
end

function Camera.zoom(delta)
    if camera then camera.zoom = math.max(0.6, math.min(1.6, camera.zoom + delta)) end
end

function Camera.turn(delta)
    if not camera then return end
    camera.turn = (camera.turn + delta) % 360.0
    SetEntityHeading(PlayerPedId(), (camera.heading + camera.turn) % 360.0)
end

function Camera.stop()
    if not camera then return end
    SetEntityHeading(PlayerPedId(), camera.before)
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(camera.cam, false)
    camera = nil
end
