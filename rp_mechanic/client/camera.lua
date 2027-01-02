-- Kamera rund um das Fahrzeug. Ziehen dreht, Mausrad zoomt.
local view -- { cam, vehicle, yaw, pitch, zoom, size, height }

local function aim()
    local centre = GetEntityCoords(view.vehicle)
    local yaw, pitch = math.rad(view.yaw), math.rad(view.pitch)
    local distance = (2.2 + view.size * 0.75) * view.zoom
    SetCamCoord(view.cam, centre.x + math.cos(yaw) * math.cos(pitch) * distance, centre.y + math.sin(yaw) * math.cos(pitch) * distance, centre.z + math.sin(pitch) * distance)
    PointCamAtCoord(view.cam, centre.x, centre.y, centre.z)
end

function Camera.start(vehicle)
    local low, high = GetModelDimensions(GetEntityModel(vehicle))
    -- Anfang: schräg von vorn
    view = { cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true), vehicle = vehicle, yaw = GetEntityHeading(vehicle) + 125.0, pitch = 14.0, zoom = 1.0, size = high.y - low.y }
    SetCamFov(view.cam, 50.0)
    aim()
    RenderScriptCams(true, true, 400, true, false)
end

function Camera.stop()
    if not view then return end
    RenderScriptCams(false, true, 300, true, false)
    DestroyCam(view.cam, false)
    view = nil
end

RegisterNUICallback('turn', function(data, cb)
    cb({ ok = true })
    if not view or not DoesEntityExist(view.vehicle) then return end
    view.yaw = (view.yaw - (tonumber(data.x) or 0)) % 360.0
    view.pitch = math.max(2.0, math.min(55.0, view.pitch + (tonumber(data.y) or 0)))
    aim()
end)
RegisterNUICallback('zoom', function(data, cb)
    cb({ ok = true })
    if not view or not DoesEntityExist(view.vehicle) then return end
    view.zoom = math.max(0.6, math.min(1.5, view.zoom + (tonumber(data.delta) or 0)))
    aim()
end)
