local uiReady = false
local session -- { shop, id, gender, sections, original, draft, hour, fadeOut, visible }

local function freeze(frozen)
    FreezeEntityPosition(PlayerPedId(), frozen)
    SetPlayerInvincible(PlayerId(), frozen)
    SetPlayerControl(PlayerId(), not frozen, 0)
end

local function colors(count, read)
    local list = {}
    for i = 0, count - 1 do
        local r, g, b = read(i)
        list[#list + 1] = { r, g, b }
    end
    return list
end

-- Im Laden steht das getragene Teil mit in der Liste, auch wenn es sonst nicht angeboten wird. Nacktheit verkauft niemand.
local function shopStyles(s, look, name, styles)
    local worn, bare = s.original.clothes[name].style, (Outfits.BARE[look.body] or {})[name]
    local result, found = {}, false
    for _, style in ipairs(styles) do
        found = found or style == worn
        if style ~= bare or style == worn then result[#result + 1] = style end
    end
    if name == 'undershirt' and (#styles == 0 or look.clothes.top.style ~= s.original.clothes.top.style) then return result end
    if not found then table.insert(result, 1, worn) end
    return result
end

-- Was der Editor zu einem Kleidungsteil anbietet
local function clothingInfo(ped, look, name)
    local count, styles = Ped.styleCount(ped, name), {}
    if name == 'undershirt' then
        styles = Outfits.undershirts(look.body, look.clothes.top.style)
        -- Kein Unterhemd: nichts zu wählen
        if #styles == 1 and styles[1] == Outfits[look.body].NONE then styles = {} end
    elseif Look.CLOTHES[name].prop then
        for style = -1, count - 1 do styles[#styles + 1] = style end
    else
        styles = Outfits.styles(look.body, name, count)
    end
    if session and session.shop then styles = shopStyles(session, look, name, styles) end
    return { styles = styles, textures = Ped.textureCount(ped, name, look.clothes[name].style) }
end

-- Reihenfolge und Beschriftung stehen in web/app.js
local OFFERED = { 'top', 'undershirt', 'legs', 'shoes', 'hat', 'glasses', 'ears', 'watch', 'bracelet' }

local function payload(s)
    local ped, look = PlayerPedId(), s.draft
    local hair, overlays, clothes = {}, {}, {}
    for style = 0, GetNumberOfPedDrawableVariations(ped, 2) - 1 do
        if not Config.HiddenHair[look.body][style] then hair[#hair + 1] = style end
    end
    for name, slot in pairs(Look.OVERLAYS) do overlays[name] = GetPedHeadOverlayNum(slot.id) end
    for _, name in ipairs(OFFERED) do clothes[name] = clothingInfo(ped, look, name) end
    return {
        look = look,
        shop = s.shop, original = s.shop and s.original,
        sections = s.sections,
        canCancel = s.original ~= false,
        chooseBody = s.gender == 'diverse',
        hair = hair, overlays = overlays, clothes = clothes,
        colors = {
            hair = colors(GetNumHairColors(), GetPedHairRgbColor),
            makeup = colors(GetNumMakeupColors(), GetPedMakeupRgbColor),
        },
    }
end

local function close(s, fade)
    if session ~= s then return end
    SendNUIMessage({ action = 'close' })
    if s.visible then
        SetNuiFocus(false, false)
        if fade and s.fadeOut then
            DoScreenFadeOut(400)
            while not IsScreenFadedOut() do Wait(0) end
            if session ~= s then return end
        end
        Camera.stop()
        freeze(false)
    end
    session = nil
end

-- options: shop (Laden mit Preisen), id, gender, sections (nil = alle), hour, fadeOut (Bild vor dem Schließen abblenden)
local function open(options)
    if session then return false end
    local original = Store.get(options.id)
    if original == nil or options.shop and not original then return false end -- nicht geladen: nichts überschreiben
    local s = {
        id = options.id, gender = options.gender, sections = options.sections or Look.SECTIONS,
        hour = options.hour, fadeOut = options.fadeOut, original = original, shop = options.shop,
    }
    session = s
    CreateThread(function()
        while not uiReady do Wait(50) end
        if session ~= s then return end
        local ped = PlayerPedId()
        ClearPedTasksImmediately(ped)
        if original then
            s.draft = Look.copy(original)
            for _, section in ipairs(s.sections) do
                if section == 'clothes' and not s.shop then Outfits.fit(s.draft.body, s.draft.clothes) end
            end
        else
            s.draft = Ped.defaultLook(ped, s.gender == 'female' and 'female' or 'male')
        end
        Ped.apply(ped, s.draft)
        freeze(true)
        s.visible = true
        Camera.start(s.hour, s.shop ~= nil)
        SetNuiFocus(true, true)
        SendNUIMessage({ action = 'open', data = payload(s) })
    end)
    return true
end

exports('Open', open)
exports('IsOpen', function() return session ~= nil end)

-- Vom Server geöffnet: /aussehen, Friseur und Kleidungsladen
RegisterNetEvent('rp_appearance:client:openEditor', function(sections, shop)
    local character = Core.GetCharacter()
    if session or not character then return end
    Store.load()
    while Store.isLoading() do Wait(50) end
    if not open({ id = character.id, gender = character.gender, sections = sections, shop = shop }) then
        TriggerServerEvent('rp_appearance:server:closed')
        TriggerEvent('chat:addMessage', { args = { 'Aussehen', 'Dein Aussehen konnte nicht geladen werden. Versuche es gleich noch einmal.' } })
    end
end)

RegisterNetEvent('rp_appearance:client:updated', function(id, look)
    Store.set(id, look)
    if session and session.shop and session.id == id then session.original = look end -- bezahlt, auch wenn die Antwort ausbleibt
    local character = Core.GetCharacter()
    if session or not character or character.id ~= id then return end
    local ped = Ped.setBody(look.body)
    if ped then Ped.apply(ped, look) end
end)

RegisterNetEvent('rp_core:client:characterUnloaded', function()
    if session then close(session, false) end
end)

-- Menü ------------------------------------------------------------------------

RegisterNUICallback('ready', function(_, cb)
    uiReady = true
    cb({ ok = true })
end)

-- Nur bei sichtbarem Editor
local function on(name, fn)
    RegisterNUICallback(name, function(data, cb)
        local s = session
        if not s or not s.visible then return cb({ ok = false, error = 'not_open' }) end
        fn(s, data, cb)
    end)
end

-- data.path = { 'overlays', 'beard', 'style' }, data.value = 3
on('change', function(s, data, cb)
    local path, draft, ped = data.path, s.draft, PlayerPedId()
    local target = draft
    for i = 1, #path - 1 do target = target[path[i]] end
    target[path[#path]] = data.value

    local group, name = path[1], path[2]
    if group == 'parents' then
        Ped.applyParents(ped, draft)
    elseif group == 'features' then
        Ped.applyFeature(ped, draft, name)
    elseif group == 'eyes' then
        Ped.applyEyes(ped, draft)
    elseif group == 'overlays' then
        Ped.applyOverlay(ped, draft, name)
    elseif group == 'hair' then
        Ped.applyHair(ped, draft)
    elseif group == 'clothes' then
        local item = draft.clothes[name]
        if path[3] == 'style' then item.texture = 0 end
        -- Zurück zum getragenen Teil: im Laden wieder genau so wie vorher
        local worn = s.shop and path[3] == 'style' and s.original.clothes
        worn = worn and worn[name].style == data.value and worn or nil
        if worn then
            draft.clothes[name] = Look.copy(worn[name])
            if name == 'top' then
                for _, part in ipairs({ 'arms', 'undershirt' }) do
                    draft.clothes[part] = Look.copy(worn[part])
                    Ped.applyClothing(ped, draft, part)
                end
            end
        elseif name == 'top' and path[3] == 'style' then
            -- Arme und Unterhemd folgen dem Oberteil.
            Outfits.fit(draft.body, draft.clothes)
            for _, part in ipairs({ 'arms', 'undershirt' }) do Ped.applyClothing(ped, draft, part) end
        end
        Ped.applyClothing(ped, draft, name)
        local result = { info = clothingInfo(ped, draft, name), item = draft.clothes[name] }
        if name == 'top' then
            result.undershirt = { info = clothingInfo(ped, draft, 'undershirt'), item = draft.clothes.undershirt }
        end
        return cb({ ok = true, data = result })
    end
    cb({ ok = true })
end)

on('body', function(s, data, cb)
    if s.gender ~= 'diverse' or not Look.MODELS[data.body] then return cb({ ok = false, error = 'invalid_data' }) end
    local ped = Ped.setBody(data.body)
    if session ~= s then return cb({ ok = false, error = 'not_open' }) end
    if not ped then return cb({ ok = false, error = 'model_not_loaded' }) end
    -- Kleidung und Frisuren haben je Körper andere Nummern.
    local fresh = Ped.defaultLook(ped, data.body)
    s.draft.body, s.draft.clothes, s.draft.hair.style = data.body, fresh.clothes, fresh.hair.style
    s.draft.parents.shape = fresh.parents.shape
    s.draft.overlays.beard.style = -1
    Ped.apply(ped, s.draft)
    freeze(true)
    cb({ ok = true, data = payload(s) })
end)

on('section', function(s, data, cb)
    local ped = PlayerPedId()
    if data.section == 'clothes' then
        for _, name in ipairs({ 'hat', 'glasses', 'mask' }) do Ped.applyClothing(ped, s.draft, name) end
    else
        Ped.bareHead(ped)
    end
    cb({ ok = true })
end)

on('camera', function(_, data, cb)
    if data.zone then Camera.show(data.zone) end
    if data.turn then Camera.turn(data.turn + 0.0) end
    if data.zoom then Camera.zoom(data.zoom + 0.0) end
    cb({ ok = true })
end)

on('save', function(s, _, cb)
    if s.saving or s.shop then return cb({ ok = false, error = 'busy' }) end
    s.saving = true
    local look, err = Core.Await('rp_appearance:save', s.draft)
    s.saving = false
    if not look then return cb({ ok = false, error = err or 'internal_error' }) end
    Store.set(s.id, look)
    cb({ ok = true })
    if session ~= s then return end
    Ped.apply(PlayerPedId(), look)
    close(s, true)
end)

-- Laden: Der Server des Ladens prüft Preis und Zahlung und speichert.
on('buy', function(s, data, cb)
    if s.saving or not s.shop then return cb({ ok = false, error = 'busy' }) end
    s.saving = true
    local ok, result, item = Core.Await(s.shop.callback, s.shop.id, s.draft, data.payment, data.total)
    s.saving = false
    if not ok then return cb({ ok = false, error = result or 'internal_error', data = item }) end
    Store.set(s.id, result)
    cb({ ok = true })
    if session ~= s then return end
    TriggerServerEvent('rp_appearance:server:closed')
    Ped.apply(PlayerPedId(), result)
    close(s, true)
    TriggerEvent('rp_inventory:client:notice', { text = s.shop.thanks or 'Bezahlt.' })
end)

on('cancel', function(s, _, cb)
    if s.saving or not s.original then return cb({ ok = false, error = 'busy' }) end
    cb({ ok = true })
    TriggerServerEvent('rp_appearance:server:closed')
    local ped = Ped.setBody(s.original.body)
    if session ~= s then return end
    if ped then Ped.apply(ped, s.original) end
    close(s, true)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() or not session or not session.visible then return end
    SetNuiFocus(false, false)
    Camera.stop()
    NetworkClearClockTimeOverride()
    freeze(false)
end)
