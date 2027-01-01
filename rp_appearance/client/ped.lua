-- Überträgt ein Aussehen auf die Figur
Ped = {}

function Ped.applyParents(ped, look)
    local p = look.parents
    SetPedHeadBlendData(ped, p.mother, p.father, 0, p.mother, p.father, 0, p.shape + 0.0, p.skin + 0.0, 0.0, false)
end

function Ped.applyFeature(ped, look, index)
    SetPedFaceFeature(ped, index - 1, look.features[index] + 0.0)
end

function Ped.applyEyes(ped, look) SetPedEyeColor(ped, look.eyes) end

function Ped.applyOverlay(ped, look, name)
    local slot, overlay = Look.OVERLAYS[name], look.overlays[name]
    local visible = overlay.style >= 0 and overlay.style < GetPedHeadOverlayNum(slot.id)
    SetPedHeadOverlay(ped, slot.id, visible and overlay.style or 255, visible and overlay.opacity + 0.0 or 0.0)
    if slot.colorType then SetPedHeadOverlayColor(ped, slot.id, slot.colorType, overlay.color, overlay.color) end
end

function Ped.applyHair(ped, look)
    local hair = look.hair
    local style = hair.style < GetNumberOfPedDrawableVariations(ped, 2) and hair.style or 0
    SetPedComponentVariation(ped, 2, style, 0, 0)
    SetPedHairColor(ped, hair.color, hair.highlight)
end

function Ped.styleCount(ped, name)
    local slot = Look.CLOTHES[name]
    if slot.prop then return GetNumberOfPedPropDrawableVariations(ped, slot.prop) end
    return GetNumberOfPedDrawableVariations(ped, slot.component)
end

function Ped.textureCount(ped, name, style)
    local slot = Look.CLOTHES[name]
    if style < 0 then return 0 end
    if slot.prop then return GetNumberOfPedPropTextureVariations(ped, slot.prop, style) end
    return GetNumberOfPedTextureVariations(ped, slot.component, style)
end

function Ped.applyClothing(ped, look, name)
    local slot, item = Look.CLOTHES[name], look.clothes[name]
    local style, texture = item.style, item.texture
    -- Gibt es das Teil nicht mehr (entferntes Kleidungspaket), dann das erste bzw. keins.
    if style >= Ped.styleCount(ped, name) then style = slot.prop and -1 or 0 end
    if texture >= Ped.textureCount(ped, name, style) then texture = 0 end
    if not slot.prop then
        SetPedComponentVariation(ped, slot.component, style, texture, 0)
    elseif style < 0 then
        ClearPedProp(ped, slot.prop)
    else
        SetPedPropIndex(ped, slot.prop, style, texture, true)
    end
end

-- Hut, Brille und Maske verdecken, was gerade gestaltet wird.
function Ped.bareHead(ped)
    ClearPedProp(ped, 0)
    ClearPedProp(ped, 1)
    SetPedComponentVariation(ped, 1, 0, 0, 0)
end

function Ped.apply(ped, look)
    Ped.applyParents(ped, look)
    for i = 1, Look.FEATURES do Ped.applyFeature(ped, look, i) end
    Ped.applyEyes(ped, look)
    for name in pairs(Look.OVERLAYS) do Ped.applyOverlay(ped, look, name) end
    Ped.applyHair(ped, look)
    for name in pairs(Look.CLOTHES) do Ped.applyClothing(ped, look, name) end
end

-- Startpunkt für einen Charakter ohne Aussehen: Standardgesicht und die Kleidung, die er gerade trägt
function Ped.defaultLook(ped, body)
    local clothes = {}
    for name, slot in pairs(Look.CLOTHES) do
        if slot.component then
            clothes[name] = {
                style = GetPedDrawableVariation(ped, slot.component),
                texture = GetPedTextureVariation(ped, slot.component),
            }
        end
    end
    local look = Look.normalize({ body = body, clothes = clothes, hair = { style = GetPedDrawableVariation(ped, 2) } })
    Outfits.fit(body, look.clothes)
    return look
end

-- Entfernt Reste eines anderen Charakters, wenn dieselbe Figur weiterverwendet wird.
-- Kleidung und Grundgesicht hat rp_characters gerade gesetzt.
function Ped.clear(ped)
    local look = Look.normalize({})
    for i = 1, Look.FEATURES do Ped.applyFeature(ped, look, i) end
    Ped.applyEyes(ped, look)
    for name in pairs(Look.OVERLAYS) do Ped.applyOverlay(ped, look, name) end
    SetPedHairColor(ped, 0, 0)
    ClearAllPedProps(ped)
end

-- Wechselt den Körper. Liefert die neue Figur oder nil.
function Ped.setBody(body)
    local model = joaat(Look.MODELS[body])
    if GetEntityModel(PlayerPedId()) == model then return PlayerPedId() end
    RequestModel(model)
    local deadline = GetGameTimer() + 10000
    while not HasModelLoaded(model) do
        if GetGameTimer() > deadline then return nil end
        Wait(0)
    end
    local health, heading = GetEntityHealth(PlayerPedId()), GetEntityHeading(PlayerPedId())
    SetPlayerModel(PlayerId(), model)
    SetModelAsNoLongerNeeded(model)
    local ped = PlayerPedId()
    SetPedDefaultComponentVariation(ped)
    SetPedMaxHealth(ped, 200)
    SetEntityHealth(ped, health)
    SetEntityHeading(ped, heading)
    return ped
end
