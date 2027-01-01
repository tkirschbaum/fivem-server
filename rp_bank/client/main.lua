-- Schalter und Automaten finden, Fenster öffnen
local uiReady, playing, loading = false, false, false
local open      -- 'branch' oder 'atm', solange das Fenster offen ist
local openedAt  -- hier stand der Spieler beim Öffnen
local current   -- { kind, label, entity }
local marker

local models = {}
for i, name in ipairs(Config.AtmModels) do models[i] = joaat(name) end
local branches = {}
for i, branch in ipairs(Config.Branches) do branches[i] = { label = branch.label, pos = vector3(branch.x, branch.y, branch.z) } end

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_ready = 'Die Bank öffnet gleich.',
    no_card = 'Du hast keine Bankkarte dabei. Die bekommst du in jeder Bankfiliale.', too_far = 'Das geht hier gerade nicht.',
}
local function notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = text, error = isError == true }) end

CreateThread(function()
    for _, branch in ipairs(branches) do
        local handle = AddBlipForCoord(branch.pos.x, branch.pos.y, branch.pos.z)
        SetBlipSprite(handle, 108)
        SetBlipColour(handle, 2)
        SetBlipScale(handle, 0.8)
        SetBlipAsShortRange(handle, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName('Bank')
        EndTextCommandSetBlipName(handle)
    end
end)

local function hide()
    if not open then return end
    if open == 'atm' then
        TriggerServerEvent('rp_bank:server:atmClosed')
        ClearPedTasks(PlayerPedId())
    end
    open = nil
    SetNuiFocus(false, false)
    TriggerScreenblurFadeOut(200)
    SendNUIMessage({ action = 'close' })
end

local function useAtm(entity)
    local ped = PlayerPedId()
    TaskTurnPedToFaceEntity(ped, entity, 800)
    Wait(800)
    if open == 'atm' then TaskStartScenarioInPlace(ped, 'PROP_HUMAN_ATM', 0, true) end
end

local function show(target)
    if not uiReady or loading or open then return end
    loading = true
    local data, err = Core.Await(target.kind == 'branch' and 'rp_bank:open' or 'rp_bank:atm')
    loading = false
    if not data then return notice(MESSAGES[err] or 'Das hat nicht geklappt. Versuche es gleich noch einmal.', true) end
    if IsNuiFocused() or IsEntityDead(PlayerPedId()) or not playing then return end
    open, openedAt = target.kind, GetEntityCoords(PlayerPedId())
    SetNuiFocus(true, true)
    TriggerScreenblurFadeIn(200)
    SendNUIMessage({ action = target.kind, data = target.kind == 'branch' and data or { cards = data } })
    if target.kind == 'atm' then useAtm(target.entity) end
end

RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) cb({ ok = true }) hide() end)

-- Reicht eine Anfrage weiter. fields: Namen der Werte in der richtigen Reihenfolge
local function relay(name, fields, single)
    RegisterNUICallback(name, function(data, cb)
        local values = {}
        for i, field in ipairs(fields) do values[i] = data[field] end
        local result, extra = Core.Await('rp_bank:' .. name, table.unpack(values, 1, #fields))
        if not result then return cb({ ok = false, error = extra }) end
        if single then extra = result end
        cb({ ok = true, data = extra })
    end)
end
relay('withdraw', { 'amount' })
relay('deposit', { 'amount' })
relay('transfer', { 'number', 'amount', 'purpose' })
relay('recipient', { 'number' }, true)
relay('card', { 'pin' })
relay('pin', { 'pin' })
relay('login', { 'id', 'pin' }, true)
relay('atmWithdraw', { 'amount' })

-- Geld kam oder ging, während das Fenster offen ist
RegisterNetEvent('rp_core:client:moneyChanged', function(account, balance)
    if open == 'branch' then SendNUIMessage({ action = 'money', data = { account = account, balance = balance } }) end
end)

AddEventHandler('rp_characters:client:spawned', function() playing = true end)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    playing = false
    hide()
end)

local function find(own)
    local best, gap
    for _, branch in ipairs(branches) do
        local distance = #(own - branch.pos)
        if not gap or distance < gap then best, gap = branch, distance end
    end
    marker = gap < 15.0 and best.pos or nil
    if gap < 1.8 then return { kind = 'branch', label = best.label } end
    for _, model in ipairs(models) do
        local entity = GetClosestObjectOfType(own.x, own.y, own.z, 1.5, model, false, false, false)
        if entity ~= 0 then return { kind = 'atm', label = 'Geldautomat', entity = entity } end
    end
end

local function keyName()
    local text = GetControlInstructionalButton(0, joaat('bank') | 0x80000000, true) or ''
    return text:match('^t_(.+)') or 'E'
end

CreateThread(function()
    playing = playing or Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam())
    local shown
    while true do
        Wait(300)
        local ped = PlayerPedId()
        local own, dead = GetEntityCoords(ped), IsEntityDead(ped)
        current, marker = nil, nil
        if playing and not dead and not IsPedInAnyVehicle(ped, true) then current = find(own) end
        if open and (dead or #(own - openedAt) > 2.5) then hide() end
        if open or IsNuiFocused() or IsPauseMenuActive() then current = nil end
        local text = current and current.label or nil
        if text ~= shown then
            shown = text
            SendNUIMessage({ action = 'hint', data = text and { key = keyName(), text = text } or false })
        end
    end
end)

CreateThread(function()
    while true do
        if marker and not open then
            DrawMarker(1, marker.x, marker.y, marker.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.2, 1.2, 0.3, 90, 146, 245, 110, false, false, 2, false, nil, nil, false)
            Wait(0)
        else
            Wait(300)
        end
    end
end)

RegisterCommand('bank', function() if current and not IsNuiFocused() then show(current) end end, false)
RegisterKeyMapping('bank', 'Bank und Geldautomat', 'keyboard', 'E')

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then hide() end
end)
