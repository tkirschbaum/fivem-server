-- Anzeige während eines Kampfes: Stand am Bildschirm, Grenze des Gebiets auf der Karte
Fight = {}
local current, seen, blips = nil, 0, {}

local function border(points)
    for index, point in ipairs(points) do
        local after = points[index % #points + 1]
        local dx, dy = after[1] - point[1], after[2] - point[2]
        local steps = math.max(1, math.floor(math.sqrt(dx * dx + dy * dy) / 40.0))
        for step = 0, steps - 1 do
            local blip = AddBlipForCoord(point[1] + dx * step / steps, point[2] + dy * step / steps, 0.0)
            SetBlipSprite(blip, 1)
            SetBlipScale(blip, 0.35)
            SetBlipColour(blip, 1)
            SetBlipHiddenOnLegend(blip, true)
            blips[#blips + 1] = blip
        end
    end
end

local function inside(points, at)
    local result, j = false, #points
    for i = 1, #points do
        local a, b = points[i], points[j]
        if (a[2] > at.y) ~= (b[2] > at.y) and at.x < (b[1] - a[1]) * (at.y - a[2]) / (b[2] - a[2]) + a[1] then result = not result end
        j = i
    end
    return result
end

function Fight.clear()
    if not current then return end
    current = nil
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
    blips = {}
    SendNUIMessage({ action = 'fight', data = false })
end

RegisterNetEvent('rp_gangs:client:fight', function(fight)
    if not fight or not IsPlaying() then return Fight.clear() end
    if not current or current.id ~= fight.id then
        Fight.clear()
        border(fight.points)
    end
    current, seen = fight, GetGameTimer()
    SendNUIMessage({ action = 'fight', data = {
        name = fight.name, attack = fight.attack, we = fight.we, they = fight.they, share = fight.share, left = fight.left, need = fight.need,
        inside = inside(fight.points, GetEntityCoords(PlayerPedId())),
    } })
end)

CreateThread(function()
    while true do
        Wait(3000)
        if current and GetGameTimer() - seen > 15000 then Fight.clear() end -- der Server meldet sich nicht mehr
    end
end)
