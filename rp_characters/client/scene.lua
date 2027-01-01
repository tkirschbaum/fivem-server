-- Kameraszene der Auswahl: Figur rechts im Bild, links liegt das Menü
Scene = {}
local camera

-- Punkt relativ zur Figur: rechts, vorne, oben
local function offset(pos, right, forward, up)
    local angle = math.rad(pos.heading)
    return pos.x + math.cos(angle) * right - math.sin(angle) * forward,
        pos.y + math.sin(angle) * right + math.cos(angle) * forward,
        pos.z + up
end

function Scene.start()
    if camera then return end
    local pos = Config.Scene.position
    local cx, cy, cz = offset(pos, 0.0, 3.2, 0.1)
    local tx, ty, tz = offset(pos, 0.75, 0.0, -0.05)
    camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(camera, cx, cy, cz)
    PointCamAtCoord(camera, tx, ty, tz)
    SetCamFov(camera, 40.0)
    RenderScriptCams(true, false, 0, true, false)

    CreateThread(function()
        while camera do
            HideHudAndRadarThisFrame()
            NetworkOverrideClockTime(Config.Scene.hour, 0, 0)
            Wait(0)
        end
        NetworkClearClockTimeOverride()
    end)
end

function Scene.stop()
    if not camera then return end
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(camera, false)
    camera = nil
end
