-- Lager, Cheftisch, Spinde, Kontrollzentrum
Places = {}
local current, marker, blip, shown

local function setHint(text)
    if text == shown then return end
    shown = text
    SendNUIMessage({ action = 'hint', data = text and { key = 'E', text = text } or false })
end

local function colorOf(id)
    for _, color in ipairs(Config.Colors) do if color.id == id then return tonumber(color.hex:sub(2), 16) end end
    return 0xffffff
end

-- Nur Mitglieder sehen ihr Versteck auf der Karte.
function Places.changed()
    if blip then RemoveBlip(blip) blip = nil end
    local faction = State.faction
    local home = faction and (faction.places.control or faction.places.desk or faction.places.stash or faction.places.lockers)
    if not home then return end
    blip = AddBlipForCoord(home.x, home.y, home.z)
    SetBlipSprite(blip, 40)
    SetBlipColour(blip, (colorOf(faction.color) << 8) | 0xff)
    SetBlipScale(blip, 0.8)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(faction.name)
    EndTextCommandSetBlipName(blip)
end

local RUN = {
    stash = function()
        local ok, err = Core.Await('rp_gangs:stash')
        if not ok then Notice(err) end
    end,
    desk = function() Panel.open('desk') end,
    control = function() Panel.open('control') end,
}

local function openLockers(factionId)
    local data, err = Core.Await('rp_gangs:lockers', factionId)
    if not data then return Notice(err) end
    Show('lockers', data)
end

local function nearest(own)
    local best, gap = nil, 15.0
    local function try(place, kind, label, run)
        local distance = #(own - vector3(place.x, place.y, place.z))
        if distance < gap then best, gap = { pos = vector3(place.x, place.y, place.z), text = label, run = run, member = kind }, distance end
    end
    Labs.targets(try)
    if Labs.inside() then return best, gap end
    local faction = State.faction
    for _, place in ipairs(Config.Places) do
        local pos = faction and faction.places[place.kind]
        if pos and RUN[place.kind] then try(pos, true, place.label, RUN[place.kind]) end
    end
    for _, locker in ipairs(State.lockers or {}) do try(locker, faction ~= nil and faction.id == locker.id, 'Spinde', function() openLockers(locker.id) end) end
    return best, gap
end

CreateThread(function()
    while true do
        Wait(300)
        current, marker = nil, nil
        local ped = PlayerPedId()
        if IsPlaying() and not IsNuiFocused() and not IsPauseMenuActive() and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false) then
            local best, gap = nearest(GetEntityCoords(ped))
            if best then
                if best.member then marker = best.pos end -- Fremde müssen die Spinde selbst finden
                if gap < 1.5 then current = best end
            end
        end
        setHint(current and current.text or nil)
    end
end)

CreateThread(function()
    while true do
        if marker then DrawMarker(1, marker.x, marker.y, marker.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 0.3, 90, 146, 245, 90, false, false, 2, false, nil, nil, false) end
        Wait(marker and 0 or 300)
    end
end)

local running = false
RegisterCommand('fraktionsort', function()
    local action = current
    if not action or running or IsNuiFocused() then return end
    running = true
    local ok, err = pcall(action.run)
    running = false
    if not ok then print('^1[rp_gangs] ' .. tostring(err) .. '^7') end
end, false)
RegisterKeyMapping('fraktionsort', 'Fraktion: Lager, Cheftisch, Spinde, Labore, Händler', 'keyboard', 'E')
