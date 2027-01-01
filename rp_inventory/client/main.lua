-- Menü öffnen und schließen, Anfragen weiterreichen
Menu = { open = false }
local loaded, uiReady, opening = false, false, false

function Menu.isLoaded() return loaded end

-- code: Text dazu steht in web/app.js
function Menu.notice(data) SendNUIMessage({ action = 'notice', data = data }) end

local function available()
    return loaded and uiReady and not IsPauseMenuActive() and IsScreenFadedIn() and not IsEntityDead(PlayerPedId())
        and not DoesCamExist(GetRenderingCam()) and not UseItem.isRunning()
end

local function hideHud(hidden)
    if GetResourceState('rp_hud') == 'started' then exports.rp_hud:SetHidden(hidden) end
end

function Menu.show()
    if Menu.open or opening or not available() then return end
    opening = true
    local state, err = Core.Await('rp_inventory:open')
    opening = false
    if not state then return Menu.notice({ code = err }) end
    if not available() then return TriggerServerEvent('rp_inventory:server:close') end
    Menu.open = true
    SetNuiFocus(true, true)
    TriggerScreenblurFadeIn(200)
    hideHud(true)
    SendNUIMessage({ action = 'open', data = state })
end

function Menu.hide()
    if not Menu.open then return end
    Menu.open = false
    SetNuiFocus(false, false)
    TriggerScreenblurFadeOut(200)
    hideHud(false)
    SendNUIMessage({ action = 'close' })
    TriggerServerEvent('rp_inventory:server:close')
end

RegisterCommand('inventar', function()
    if IsNuiFocused() then return end -- ein anderes Menü ist offen
    Menu.show()
end, false)
RegisterKeyMapping('inventar', 'Inventar öffnen', 'keyboard', 'TAB')

for slot = 1, Config.QuickSlots do
    RegisterCommand('schnellzugriff' .. slot, function()
        if Menu.open or IsNuiFocused() or not available() then return end
        TriggerServerEvent('rp_inventory:server:quick', slot)
    end, false)
    RegisterKeyMapping('schnellzugriff' .. slot, ('Schnellzugriff %d'):format(slot), 'keyboard', tostring(slot))
end

RegisterNetEvent('rp_inventory:client:loaded', function() loaded = true end)
RegisterNetEvent('rp_inventory:client:open', Menu.show)
RegisterNetEvent('rp_inventory:client:close', Menu.hide)
RegisterNetEvent('rp_inventory:client:notice', Menu.notice)
RegisterNetEvent('rp_inventory:client:document', function(data) SendNUIMessage({ action = 'document', data = data }) end)
RegisterNetEvent('rp_inventory:client:update', function(state)
    if Menu.open then SendNUIMessage({ action = 'update', data = state }) end
end)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    loaded = false
    Menu.hide()
end)

RegisterNUICallback('ready', function(_, cb)
    uiReady = true
    cb({ ok = true, data = { items = Items, maxWeight = Config.MaxWeight, quickSlots = Config.QuickSlots } })
end)

RegisterNUICallback('close', function(_, cb)
    cb({ ok = true })
    Menu.hide()
end)

local function nearestPlayer()
    local own, best, bestDistance = GetEntityCoords(PlayerPedId()), nil, 2.5
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local distance = #(own - GetEntityCoords(GetPlayerPed(player)))
            if distance < bestDistance then best, bestDistance = player, distance end
        end
    end
    return best and GetPlayerServerId(best) or nil
end

RegisterNUICallback('act', function(data, cb)
    if not Menu.open then return cb({ ok = false, error = 'not_loaded' }) end
    local request = data.data or {}
    if data.action == 'give' or request.mode == 'give' then request.target = nearestPlayer() end
    local ok, result = Core.Await('rp_inventory:act', data.action, request)
    cb({ ok = ok == true, error = not ok and (result or 'internal_error') or nil })
    if ok and result == 'close' then Menu.hide() end
end)

-- Gestorben oder abgeblendet: Menü zu
CreateThread(function()
    while true do
        Wait(300)
        if Menu.open and (IsEntityDead(PlayerPedId()) or not IsScreenFadedIn()) then Menu.hide() end
    end
end)

exports('IsOpen', function() return Menu.open end)
exports('Close', Menu.hide)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if Menu.open then
        SetNuiFocus(false, false)
        TriggerScreenblurFadeOut(0)
    end
end)
