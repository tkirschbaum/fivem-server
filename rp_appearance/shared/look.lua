-- Aufbau und Prüfung eines Aussehens. Gilt für Client und Server.
--
-- look = {
--   body     = 'male' | 'female',
--   parents  = { mother, father, shape, skin },        shape/skin: 0 = Mutter, 1 = Vater
--   features = { 20 Werte von -1 bis 1 },
--   eyes     = 0..31,
--   overlays = { beard = { style, opacity, color }, ... },   style -1 = keine
--   hair     = { style, color, highlight },
--   clothes  = { top = { style, texture }, hat = { ... }, ... },   style -1 = nichts (nur bei Hut, Brille usw.)
-- }
Look = {}

Look.MODELS = { male = 'mp_m_freemode_01', female = 'mp_f_freemode_01' }
Look.FEATURES = 20

Look.OVERLAYS = {
    blemishes  = { id = 0, section = 'skin' },
    beard      = { id = 1, section = 'hair', colorType = 1 },
    eyebrows   = { id = 2, section = 'hair', colorType = 1 },
    ageing     = { id = 3, section = 'skin' },
    makeup     = { id = 4, section = 'skin' },
    blush      = { id = 5, section = 'skin', colorType = 2 },
    complexion = { id = 6, section = 'skin' },
    sundamage  = { id = 7, section = 'skin' },
    lipstick   = { id = 8, section = 'skin', colorType = 2 },
    moles      = { id = 9, section = 'skin' },
}

Look.CLOTHES = {
    mask       = { component = 1 },
    arms       = { component = 3 },
    legs       = { component = 4 },
    bag        = { component = 5 },
    shoes      = { component = 6 },
    accessory  = { component = 7 },
    undershirt = { component = 8 },
    vest       = { component = 9 },
    decals     = { component = 10 },
    top        = { component = 11 },
    hat        = { prop = 0 },
    glasses    = { prop = 1 },
    ears       = { prop = 2 },
    watch      = { prop = 6 },
    bracelet   = { prop = 7 },
}

-- Bereiche des Editors, in dieser Reihenfolge
Look.SECTIONS = { 'parents', 'face', 'skin', 'hair', 'clothes' }

function Look.copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Look.copy(item) end
    return result
end

function Look.equal(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then return a == b end
    for key, item in pairs(a) do if not Look.equal(item, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end

local function number(value, min, max, default)
    value = tonumber(value)
    if not value or value ~= value then return default end
    return math.max(min, math.min(max, value))
end

local function whole(value, min, max, default)
    return math.floor(number(value, min, max, default))
end

-- Zwei Nachkommastellen reichen und machen gespeicherte Werte vergleichbar.
local function fraction(value, min, max, default)
    return math.floor(number(value, min, max, default) * 100 + 0.5) / 100
end

local function sub(value, key)
    local item = value[key]
    return type(item) == 'table' and item or {}
end

-- Liefert immer ein vollständiges, gültiges Aussehen. Unbekannte Felder fallen weg.
function Look.normalize(input)
    if type(input) ~= 'table' then return nil end
    local body = input.body == 'female' and 'female' or 'male'
    local parents, hair = sub(input, 'parents'), sub(input, 'hair')
    local features, overlays, clothes = sub(input, 'features'), sub(input, 'overlays'), sub(input, 'clothes')

    local look = {
        body = body,
        parents = {
            mother = whole(parents.mother, 0, 45, 21),
            father = whole(parents.father, 0, 45, 0),
            shape = fraction(parents.shape, 0, 1, body == 'female' and 0.2 or 0.8),
            skin = fraction(parents.skin, 0, 1, 0.5),
        },
        features = {},
        eyes = whole(input.eyes, 0, 31, 0),
        overlays = {},
        hair = {
            style = whole(hair.style, 0, 2000, 0),
            color = whole(hair.color, 0, 63, 0),
            highlight = whole(hair.highlight, 0, 63, 0),
        },
        clothes = {},
    }
    for i = 1, Look.FEATURES do look.features[i] = fraction(features[i], -1, 1, 0) end
    for name in pairs(Look.OVERLAYS) do
        local overlay = sub(overlays, name)
        look.overlays[name] = {
            style = whole(overlay.style, -1, 254, name == 'eyebrows' and 0 or -1),
            opacity = fraction(overlay.opacity, 0, 1, 1),
            color = whole(overlay.color, 0, 63, 0),
        }
    end
    for name, slot in pairs(Look.CLOTHES) do
        local item, lowest = sub(clothes, name), slot.prop and -1 or 0
        look.clothes[name] = {
            style = whole(item.style, lowest, 5000, lowest),
            texture = whole(item.texture, 0, 255, 0),
        }
    end
    return look
end

-- Übernimmt aus change nur die erlaubten Bereiche. Beide müssen normalisiert sein.
function Look.merge(base, change, sections)
    local result = Look.copy(base)
    for _, section in ipairs(sections) do
        if section == 'parents' then
            result.body, result.parents = change.body, Look.copy(change.parents)
        elseif section == 'face' then
            result.features, result.eyes = Look.copy(change.features), change.eyes
        elseif section == 'hair' or section == 'clothes' then
            result[section] = Look.copy(change[section])
        end
        for name, overlay in pairs(Look.OVERLAYS) do
            if overlay.section == section then result.overlays[name] = Look.copy(change.overlays[name]) end
        end
    end
    return result
end
