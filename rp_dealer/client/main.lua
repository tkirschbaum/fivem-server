-- Punkt im Autohaus, Karte und Fenster
Menu = { open = false }
local uiReady, playing, atDesk, loading = false, false, false, false
local desk = vector3(Config.Desk.x, Config.Desk.y, Config.Desk.z)

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_ready = 'Das Autohaus öffnet gleich.',
    too_far = 'Du bist zu weit weg.', leave_vehicle = 'Steig dafür aus.',
}
local function notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = text, error = isError == true }) end

-- Eingangstüren aufschließen, die im Spiel sonst zu sein können
local DOORS = { { 1417577297, -37.33, -1108.87, 26.72 }, { 2059227086, -39.13, -1108.22, 26.72 }, { 1417577297, -60.55, -1094.75, 26.89 }, { 2059227086, -59.89, -1092.95, 26.88 } }

CreateThread(function()
    local handle = AddBlipForCoord(desk.x, desk.y, desk.z)
    SetBlipSprite(handle, 326)
    SetBlipColour(handle, 3)
    SetBlipScale(handle, 0.8)
    SetBlipAsShortRange(handle, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName('Autohaus')
    EndTextCommandSetBlipName(handle)
end)

-- Fahrleistungen kennt nur das Spiel, sie ändern sich nie.
local stats = {}
local function statsOf(model)
    if not stats[model] then
        local hash = joaat(model)
        stats[model] = {
            speed = math.floor(GetVehicleModelEstimatedMaxSpeed(hash) * 3.6 + 0.5), acceleration = GetVehicleModelAcceleration(hash),
            braking = GetVehicleModelMaxBraking(hash), traction = GetVehicleModelMaxTraction(hash),
        }
    end
    return stats[model]
end

local function fetch()
    local data, err = Core.Await('rp_dealer:open')
    if not data then return nil, err end
    for _, entry in ipairs(data.models) do entry.stats = statsOf(entry.model) end
    return data
end

function Menu.show()
    if not uiReady or loading or Menu.open or Test.active then return end
    loading = true
    local data, err = fetch()
    loading = false
    if not data then return notice(MESSAGES[err] or 'Das hat nicht geklappt.', true) end
    if IsNuiFocused() or IsEntityDead(PlayerPedId()) then return end
    data.label, data.colours = Config.Label, Config.Colours
    Menu.open = true
    SetNuiFocus(true, true)
    Showroom.open()
    SendNUIMessage({ action = 'open', data = data })
end

function Menu.hide()
    if not Menu.open then return end
    Menu.open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    Showroom.close()
end

-- Freie Stellen auf der Straße, falls die Plätze vor dem Autohaus belegt sind
local function streetSpots()
    local list = {}
    for index = 1, 10 do
        local found, coords, heading = GetNthClosestVehicleNodeWithHeading(desk.x, desk.y, desk.z, index, 1, 3.0, 0)
        if found then list[#list + 1] = { x = coords.x, y = coords.y, z = coords.z + 0.5, h = heading } end
    end
    return list
end

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) Menu.hide() end)
RegisterNUICallback('show', function(data, cb) cb({ ok = true }) Showroom.show(data.model, tonumber(data.colour) or 111) end)
RegisterNUICallback('turn', function(data, cb) cb({ ok = true }) Showroom.turn((tonumber(data.delta) or 0) + 0.0) end)
RegisterNUICallback('zoom', function(data, cb) cb({ ok = true }) Showroom.zoom((tonumber(data.delta) or 0) + 0.0) end)

RegisterNUICallback('test', function(data, cb)
    local ok, err = Core.Await('rp_dealer:test', data.model, data.colour)
    cb({ ok = ok == true, error = err })
end)

RegisterNUICallback('buy', function(data, cb)
    local result, err = Core.Await('rp_dealer:buy', data.model, data.colour, data.account, streetSpots())
    cb({ ok = result and true or false, error = err })
    if not result then return end
    Menu.hide()
    local position = result.position
    if position then SetNewWaypoint(position.x, position.y) end
    notice((position and 'Dein neues Fahrzeug steht draußen, der Ort ist markiert.' or 'Draußen ist kein Platz. Dein neues Fahrzeug steht in der Garage.')
        .. (result.key and '' or ' Für den Schlüssel war kein Platz, in der Garage gibt es Ersatz.'))
end)

RegisterNUICallback('sell', function(data, cb)
    local ok, err = Core.Await('rp_dealer:sell', data.id, data.price)
    local fresh = ok and fetch() or nil
    cb({ ok = ok == true, error = err, data = fresh })
end)

AddEventHandler('rp_characters:client:spawned', function() playing = true end)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing = false
    Menu.hide()
end)

local function keyName()
    local text = GetControlInstructionalButton(0, joaat('autohaus') | 0x80000000, true) or ''
    return text:match('^t_(.+)') or 'E'
end

CreateThread(function()
    playing = playing or Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam())
    local shown, unlocked = false, false
    while true do
        Wait(300)
        local ped = PlayerPedId()
        local gap = #(GetEntityCoords(ped) - desk)
        Menu.near = playing and gap < 25.0
        if gap < 50.0 ~= unlocked then
            unlocked = gap < 50.0
            if unlocked then for _, door in ipairs(DOORS) do SetStateOfClosestDoorOfType(door[1], door[2], door[3], door[4], false, 0.0, false) end end
        end
        atDesk = playing and gap < 2.0 and not Menu.open and not Test.active and not IsNuiFocused() and not IsPauseMenuActive()
            and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, true)
        if atDesk ~= shown then
            shown = atDesk
            SendNUIMessage({ action = 'hint', data = atDesk and { key = keyName(), text = Config.Label } or false })
        end
        if Menu.open and (IsEntityDead(ped) or gap > 6.0) then Menu.hide() end
    end
end)

CreateThread(function()
    while true do
        if Menu.near and not Menu.open and not Test.active then
            DrawMarker(1, desk.x, desk.y, desk.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.6, 1.6, 0.4, 90, 146, 245, 110, false, false, 2, false, nil, nil, false)
            Wait(0)
        else
            Wait(300)
        end
    end
end)

RegisterCommand('autohaus', function() if atDesk and not IsNuiFocused() then Menu.show() end end, false)
RegisterKeyMapping('autohaus', 'Autohaus öffnen', 'keyboard', 'E')

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then Menu.hide() end
end)
