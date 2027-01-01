-- Karte, Läden finden, Fenster öffnen
local uiReady, playing, loading = false, false, false
local current -- Laden, vor dem der Spieler steht
local open    -- Laden, dessen Fenster offen ist

local shops = {}
for i, shop in ipairs(Config.Shops) do shops[i] = { data = shop, pos = vector3(shop.x, shop.y, shop.z) } end

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_ready = 'Der Laden öffnet gleich.',
    too_far = 'Das geht hier gerade nicht.', closed = 'Der Laden hat gerade geschlossen.',
}
local function notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = text, error = isError == true }) end

CreateThread(function()
    for _, shop in ipairs(shops) do
        local kind = Config.Types[shop.data.type]
        local handle = AddBlipForCoord(shop.pos.x, shop.pos.y, shop.pos.z)
        SetBlipSprite(handle, kind.blip.sprite)
        SetBlipColour(handle, kind.blip.colour)
        SetBlipScale(handle, 0.7)
        SetBlipAsShortRange(handle, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(kind.label)
        EndTextCommandSetBlipName(handle)
    end
end)

local function hide()
    if not open then return end
    open = nil
    SetNuiFocus(false, false)
    TriggerScreenblurFadeOut(200)
    SendNUIMessage({ action = 'close' })
end

local function show(shop)
    if not uiReady or loading or open then return end
    loading = true
    if Config.Types[shop.data.type].studio then
        local ok, why = Core.Await('rp_shops:studio', shop.data.id)
        Wait(ok and 500 or 0) -- der Editor öffnet sich
        loading = false
        if not ok then notice(MESSAGES[why] or 'Das hat nicht geklappt. Versuche es gleich noch einmal.', true) end
        return
    end
    local data, err = Core.Await('rp_shops:open', shop.data.id)
    loading = false
    if not data then return notice(MESSAGES[err] or 'Das hat nicht geklappt. Versuche es gleich noch einmal.', true) end
    if IsNuiFocused() or IsEntityDead(PlayerPedId()) or not playing then return end
    open = shop
    SetNuiFocus(true, true)
    TriggerScreenblurFadeIn(200)
    SendNUIMessage({ action = 'open', data = data })
end

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) hide() end)

RegisterNUICallback('buy', function(data, cb)
    if not open then return cb({ ok = false, error = 'too_far' }) end
    local ok, result, item = Core.Await('rp_shops:buy', open.data.id, data.cart, data.payment)
    cb({ ok = ok == true, error = not ok and result or nil, item = item, data = ok and result or nil })
end)

-- Geld kam oder ging, während das Fenster offen ist
RegisterNetEvent('rp_core:client:moneyChanged', function(account, balance)
    if open and account == 'cash' then SendNUIMessage({ action = 'cash', data = balance }) end
end)

RegisterNetEvent('rp_shops:client:closed', function(id)
    if open and open.data.id == id then
        hide()
        notice(MESSAGES.closed)
    end
end)

AddEventHandler('rp_characters:client:spawned', function() playing = true end)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing = false
    hide()
end)

local function keyName()
    local text = GetControlInstructionalButton(0, joaat('laden') | 0x80000000, true) or ''
    return text:match('^t_(.+)') or 'E'
end

CreateThread(function()
    playing = playing or Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam())
    local shown
    while true do
        Wait(300)
        local ped = PlayerPedId()
        local own, dead = GetEntityCoords(ped), IsEntityDead(ped)
        local best, gap
        for _, shop in ipairs(shops) do
            local distance = #(own - shop.pos)
            Clerks.update(shop.data, distance)
            if distance <= Config.Reach and (not gap or distance < gap) then best, gap = shop, distance end
        end
        if open and (dead or #(own - open.pos) > Config.Reach + 1.0) then hide() end
        current = playing and not dead and not open and not IsNuiFocused() and not IsPauseMenuActive() and not IsPedInAnyVehicle(ped, true) and best or nil
        local text = current and current.data.label or nil
        if text ~= shown then
            shown = text
            SendNUIMessage({ action = 'hint', data = text and { key = keyName(), text = text } or false })
        end
    end
end)

RegisterCommand('laden', function() if current and not IsNuiFocused() then show(current) end end, false)
RegisterKeyMapping('laden', 'Laden öffnen', 'keyboard', 'E')

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then hide() end
end)
