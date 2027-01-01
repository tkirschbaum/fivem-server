-- Das Rad: öffnet sich mit Alt, man kann dabei weiterlaufen. Jede Kategorie kommt von einem Skript, siehe README.md.
Wheel = {}
local categories = {} -- [id] = { id, label, icon, order, entries, select, resource }
local playing, ready, isOpen, blocked = false, false, false, false
local path, context, shown = {}, {}, nil
local opened = 0

function Notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = text, error = isError ~= false }) end

-- entries(context) liefert die Einträge, false = Kategorie ausblenden, false und ein Text = ausgegraut mit Grund.
-- select(id, context) führt den gewählten Eintrag aus. Das Rad ist dann schon zu.
function Wheel.register(id, def, resource)
    if type(id) ~= 'string' or type(def) ~= 'table' or type(def.label) ~= 'string' or not def.entries or not def.select then return false, 'invalid_data' end
    if categories[id] and categories[id].resource ~= resource then return false, 'category_taken' end
    categories[id] = { id = id, label = def.label, icon = def.icon, order = tonumber(def.order) or 50, entries = def.entries, select = def.select, resource = resource }
    return true
end

-- Wer und was steht neben mir?
local function look()
    local ped = PlayerPedId()
    local own, sitting = GetEntityCoords(ped), GetVehiclePedIsIn(ped, false)
    local result = { person = false, vehicle = false, seated = sitting ~= 0, driving = sitting ~= 0 and GetPedInVehicleSeat(sitting, -1) == ped }
    local gap = Config.PersonReach
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local other = GetPlayerPed(player)
            local distance = #(own - GetEntityCoords(other))
            if distance < gap and IsEntityVisible(other) then result.person, gap = GetPlayerServerId(player), distance end
        end
    end
    local vehicle = sitting ~= 0 and sitting or nil
    if not vehicle then
        gap = Config.VehicleReach
        for _, candidate in ipairs(GetGamePool('CVehicle')) do
            local distance = #(own - GetEntityCoords(candidate))
            if distance < gap and NetworkGetEntityIsNetworked(candidate) then vehicle, gap = candidate, distance end
        end
    end
    if vehicle then result.vehicle, result.entity = NetworkGetNetworkIdFromEntity(vehicle), vehicle end
    return result
end

local function root()
    local list = {}
    for _, category in pairs(categories) do
        local ok, entries, reason = pcall(category.entries, context)
        if not ok then print(('^1[rp_wheel] %s: %s^7'):format(category.id, tostring(entries))) end
        if ok and (entries or reason) then
            list[#list + 1] = { id = category.id, label = category.label, icon = category.icon, off = not entries and reason or nil, entries = entries or nil, order = category.order }
        end
    end
    table.sort(list, function(a, b) return a.order == b.order and a.id < b.id or a.order < b.order end)
    return list
end

-- Die Seite, auf der man gerade ist. Gibt es sie nicht mehr, geht es eine zurück.
local function page()
    local list, title = root(), nil
    for depth, id in ipairs(path) do
        local found
        for _, entry in ipairs(list) do if entry.id == id and entry.entries then found = entry end end
        if not found then
            for index = #path, depth, -1 do path[index] = nil end
            break
        end
        list, title = found.entries, found.label
    end
    return list, title
end

local function push()
    local entries, title = page()
    local list = {}
    for index, entry in ipairs(entries) do list[index] = { id = entry.id, label = entry.label, icon = entry.icon, off = entry.off or nil, more = entry.entries ~= nil } end
    local data = { entries = list, title = title or 'Was möchtest du tun?', back = #path > 0 }
    local text = json.encode(data)
    if text == shown then return end
    shown = text
    SendNUIMessage({ action = 'wheel', data = data })
end

-- Umsehen, Schießen, Schlagen, Zielen, Waffenrad, Pausemenü, Figurenrad: gehört der Maus, solange das Rad offen ist
local MOUSE = { 1, 2, 24, 25, 68, 69, 70, 91, 92, 106, 114, 140, 141, 142, 257, 263, 264, 14, 15, 16, 17, 37, 99, 100, 199, 200, 19 }
local function holdMouse() for _, control in ipairs(MOUSE) do DisableControlAction(0, control, true) end end

function Wheel.close()
    if not isOpen then return end
    isOpen, shown = false, nil
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

function Wheel.papers() return Wheel.held or {} end

local function open()
    if not ready or not playing or blocked or IsNuiFocused() or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return end
    isOpen, path, opened = true, {}, opened + 1
    local mine = opened
    context = look()
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SetCursorLocation(0.5, 0.5)
    push()
    CreateThread(function()
        local held = Core.Await('rp_wheel:papers')
        if held then Wheel.held = held end
    end)
    CreateThread(function()
        while isOpen and opened == mine do
            Wait(250)
            if not isOpen or opened ~= mine then return end
            if blocked or IsEntityDead(PlayerPedId()) or IsPauseMenuActive() then return Wheel.close() end
            context = look()
            push()
        end
    end)
    while isOpen and opened == mine do
        holdMouse()
        local player = context.person and GetPlayerFromServerId(context.person) or -1
        if player ~= -1 then
            local pos = GetEntityCoords(GetPlayerPed(player))
            DrawMarker(2, pos.x, pos.y, pos.z + 1.1, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.18, 0.18, 0.18, 90, 146, 245, 200, false, true, 2, false, nil, nil, false)
        end
        Wait(0)
    end
    -- Der letzte Klick soll keinen Schlag oder Schuss auslösen.
    local last = GetGameTimer() + 250
    while GetGameTimer() < last and not isOpen do
        holdMouse()
        Wait(0)
    end
end

RegisterCommand('rad', function() if isOpen then Wheel.close() else open() end end, false)
RegisterKeyMapping('rad', 'Rad mit allen Aktionen', 'keyboard', Config.Key)

RegisterNUICallback('ready', function(_, cb) ready = true cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) Wheel.close() end)
RegisterNUICallback('back', function(_, cb)
    cb({ ok = true })
    if not isOpen then return end
    if #path == 0 then return Wheel.close() end
    path[#path] = nil
    push()
end)
RegisterNUICallback('select', function(data, cb)
    cb({ ok = true })
    if not isOpen then return end
    for _, entry in ipairs((page())) do
        if entry.id == data.id and not entry.off then
            if entry.entries then
                path[#path + 1] = entry.id
                return push()
            end
            local category, target = categories[path[1]], context
            Wheel.close()
            if not category then return end
            -- Andere Fenster öffnen sich erst, wenn die Maus wieder frei ist.
            local deadline = GetGameTimer() + 1000
            while IsNuiFocused() and GetGameTimer() < deadline do Wait(0) end
            category.select(entry.id, target)
            return
        end
    end
end)

exports('Register', function(id, def) return Wheel.register(id, def, GetInvokingResource()) end)
exports('Close', Wheel.close)
exports('IsOpen', function() return isOpen end)
-- Für Zustände, in denen man nichts tun kann, zum Beispiel Handschellen
exports('SetBlocked', function(value)
    blocked = value == true
    if blocked then Wheel.close() end
end)

AddEventHandler('rp_characters:client:spawned', function() playing = true end)
RegisterNetEvent('rp_core:client:characterUnloaded', function() playing = false Wheel.close() end)
AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() then return Wheel.close() end
    for id, category in pairs(categories) do if category.resource == resource then categories[id] = nil end end
end)

CreateThread(function()
    Wait(500)
    playing = playing or Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam())
    TriggerEvent('rp_wheel:client:ready') -- andere Skripte melden ihre Kategorie (noch einmal) an
end)
