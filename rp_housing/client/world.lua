-- Türen, Lager und Schrank mit E, Punkte auf der Karte
World = {}
local current, marker, shown
local blips = {}

local function setHint(text)
    if text == shown then return end
    shown = text
    SendNUIMessage({ action = 'hint', data = text and { key = 'E', text = text } or false })
end

local function at(pos) return vector3(pos.x, pos.y, pos.z) end

function World.clear()
    for _, blip in ipairs(blips) do RemoveBlip(blip) end
    blips = {}
end
-- Wohnanlagen sehen alle, Häuser nur wer dort wohnt. Freie Häuser stehen im Handy.
function World.changed()
    World.clear()
    local own = {}
    for _, home in ipairs(State.own) do own[home.door] = home end
    for _, door in ipairs(State.places.doors) do
        if door.building or own[door.id] then
            local blip = AddBlipForCoord(door.pos.x, door.pos.y, door.pos.z)
            SetBlipSprite(blip, own[door.id] and 40 or 475)
            SetBlipColour(blip, own[door.id] and 2 or 0)
            SetBlipScale(blip, 0.7)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(own[door.id] and 'Zuhause: ' .. own[door.id].label or 'Wohnungen')
            EndTextCommandSetBlipName(blip)
            blips[#blips + 1] = blip
        end
    end
end

local function openDoor(id)
    local data, err = Core.Await('rp_housing:door', id)
    if not data then return Notice(err) end
    Show('door', data)
end
local function openStorage()
    local can, err = Core.Await('rp_housing:storage')
    if not can then return Notice(err) end
    if can.stash and can.safe then return Show('storage', can) end
    if not can.stash and not can.safe then return Notice('not_yours') end
    local ok, problem = Core.Await('rp_housing:stash', can.safe)
    if not ok then Notice(problem) end
end
local function openWardrobe()
    local data, err = Core.Await('rp_housing:wardrobe')
    if not data then return Notice(err) end
    Show('wardrobe', data)
end

local function nearest(own)
    local best, gap = nil, 12.0
    local function try(pos, text, run)
        local distance = #(own - at(pos))
        if distance < gap then best, gap = { pos = at(pos), text = text, run = run }, distance end
    end
    local inside = Inside.current()
    local room = inside and State.places.rooms[inside.room]
    if room then
        try(room.exit, 'Rausgehen', Inside.leave)
        if not inside.visit then
            try(room.stash, 'Lager', openStorage)
            try(room.wardrobe, 'Kleiderschrank', openWardrobe)
        end
    else
        for _, door in ipairs(State.places.doors) do try(door.pos, door.label, function() openDoor(door.id) end) end
    end
    return best, gap
end

CreateThread(function()
    while true do
        Wait(300)
        current, marker = nil, nil
        local ped = PlayerPedId()
        if IsPlaying() and not Inside.moving and not Camera.on and not IsNuiFocused() and not IsPauseMenuActive() and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false) then
            local best, gap = nearest(GetEntityCoords(ped))
            if best then
                marker = best.pos
                if gap < 1.5 then current = best end
            end
        end
        if not Camera.on then setHint(current and current.text or nil) else shown = nil end
    end
end)

CreateThread(function()
    while true do
        if marker then DrawMarker(1, marker.x, marker.y, marker.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.8, 0.25, 90, 146, 245, 90, false, false, 2, false, nil, nil, false) end
        Wait(marker and 0 or 300)
    end
end)

local running = false
RegisterCommand('wohnung', function()
    local action = current
    if not action or running or IsNuiFocused() or Inside.moving then return end
    running = true
    local ok, err = pcall(action.run)
    running = false
    if not ok then print('^1[rp_housing] ' .. tostring(err) .. '^7') end
end, false)
RegisterKeyMapping('wohnung', 'Wohnung: Tür, Lager, Kleiderschrank', 'keyboard', 'E')
