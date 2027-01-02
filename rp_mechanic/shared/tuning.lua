-- Was kostet eine Änderung, und wie sieht das Fahrzeug danach aus? Läuft auf beiden Seiten:
-- der Client zeigt damit Vorschau und Preis, der Server rechnet vor dem Bezahlen alles noch einmal.
--
-- changes: { mods = { ['11'] = 2, ... } (-1 = Serie), turbo, xenon = true/false, xenonColor, paint1/paint2 = { finish, rgb },
--            pearl, wheelColor, interiorColor, dashColor, wheels = { type, index }, customTyres, tyreSmoke/neon = rgb oder false,
--            windowTint, plateStyle, livery, repair = true }
Tuning = {}

local MODS, FINISHES = {}, {}
for _, part in ipairs(Config.Performance) do MODS[part.mod] = part end
for _, part in ipairs(Config.Parts) do MODS[part.mod] = part end
for _, finish in ipairs(Config.Finishes) do FINISHES[finish.id] = finish end

local function int(value, low, high)
    value = math.tointeger(tonumber(value))
    return value and value >= low and value <= high and value or nil
end

local function colour(value)
    if type(value) ~= 'table' then return nil end
    local r, g, b = int(value[1], 0, 255), int(value[2], 0, 255), int(value[3], 0, 255)
    return r and g and b and { r, g, b } or nil
end

local function same(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then return (a or false) == (b or false) end
    return a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

local function has(list, id)
    for _, entry in ipairs(list) do if entry.id == id then return true end end
    return false
end

function Tuning.factor(class) return Config.Factors[class] or 1.0 end
function Tuning.price(base, factor) return base > 0 and math.max(10, math.floor(base * factor / 10 + 0.5) * 10) or 0 end

-- Liefert nil, wenn nichts kaputt ist.
function Tuning.repairPrice(condition, factor, roadside)
    local prices, sum = Config.Repair, 0
    for _, key in ipairs({ 'engine', 'body', 'tank' }) do sum = sum + prices[key] * (1 - math.max(0, math.min(1000, condition[key] or 1000)) / 1000) end
    sum = sum + #(condition.tyres or {}) * prices.tyre + #(condition.doors or {}) * prices.door + #(condition.windows or {}) * prices.window
    if sum < 1 then return nil end
    return math.max(prices.least, Tuning.price(sum, factor)) + (roadside and prices.roadside or 0)
end

-- vehicle: { props, class, condition }. Liefert { lines = { { label, price } }, total, props = nur die neuen Werte, repair } oder nil, 'invalid_data'.
function Tuning.quote(vehicle, changes, roadside)
    if type(changes) ~= 'table' then return nil, 'invalid_data' end
    local factor, old, new, lines, total = Tuning.factor(vehicle.class), vehicle.props, {}, {}, 0
    local bike = vehicle.class == 'Motorrad'
    local wrong = false
    local function add(label, base) -- base 0: Ausbau
        local price = Tuning.price(base, factor)
        lines[#lines + 1], total = { label = label, price = price }, total + price
    end

    local result = { lines = lines, props = new }
    if changes.repair then
        local price = Tuning.repairPrice(vehicle.condition, factor, roadside)
        if price then
            lines[1], total, result.repair = { label = roadside and 'Reparatur vor Ort' or 'Reparatur', price = price }, price, true
        end
    end

    local mods, toggles, changed = {}, {}, false
    for _, mod in ipairs(old.mods or {}) do mods[mod[1]] = mod[2] end
    for _, toggle in ipairs(old.toggles or {}) do toggles[toggle] = true end

    local wanted = {}
    if changes.mods ~= nil and type(changes.mods) ~= 'table' then return nil, 'invalid_data' end
    for key, value in pairs(changes.mods or {}) do
        local mod = math.tointeger(tonumber(key))
        local part = MODS[mod or -1]
        local index = part and int(value, -1, part.prices and #part.prices - 1 or 250)
        if not index then return nil, 'invalid_data' end
        wanted[#wanted + 1] = { mod = mod, index = index, part = part }
    end
    table.sort(wanted, function(a, b) return a.mod < b.mod end)
    for _, entry in ipairs(wanted) do
        local part, index = entry.part, entry.index
        if index ~= (mods[entry.mod] or -1) then
            mods[entry.mod], changed = index >= 0 and index or nil, true
            if index < 0 then add(part.label .. ': Serie', 0)
            elseif part.prices then add(('%s: Stufe %d'):format(part.label, index + 1), part.prices[index + 1])
            else add(('%s: Variante %d'):format(part.label, index + 1), part.price) end
        end
    end

    local function toggle(id, value, label, base)
        if value == nil then return end
        value = value == true
        if value == (toggles[id] == true) then return end
        toggles[id], changed = value or nil, true
        add(label .. (value and '' or ': ausbauen'), value and base or 0)
    end
    local P = Config.Prices
    toggle(18, changes.turbo, 'Turbolader', Config.TurboPrice)
    toggle(22, changes.xenon, 'Xenonlicht', P.xenon)

    if changes.wheels ~= nil then
        local w = type(changes.wheels) == 'table' and changes.wheels or {}
        local kind, index = int(w.type, 0, 12), int(w.index, -1, 250)
        if not kind or not index or bike ~= (kind == 6) then return nil, 'invalid_data' end
        if index ~= (mods[23] or -1) or index >= 0 and kind ~= old.wheelType then
            mods[23], mods[24], changed = index >= 0 and index or nil, bike and index >= 0 and index or nil, true
            new.wheelType = kind
            add(index < 0 and 'Felgen: Serie' or ('Felgen: %s %d'):format(Config.WheelTypes[kind], index + 1), index < 0 and 0 or P.wheels)
        end
    end

    -- Lack: Der Glanz kommt von der Farbnummer, der Ton ist frei. Ein neuer Hauptlack überdeckt den alten Perleffekt.
    for number, label in ipairs({ 'Hauptlack', 'Zweitlack' }) do
        local paint = changes['paint' .. number]
        if paint ~= nil then
            local finish = type(paint) == 'table' and FINISHES[int(paint.finish, 0, 200) or -1]
            local rgb = finish and not finish.plain and colour(paint.rgb) or false
            if not finish or not finish.plain and not rgb then return nil, 'invalid_data' end
            if finish.id ~= old['color' .. number] or not same(rgb, old['rgb' .. number]) then
                new['color' .. number], new['rgb' .. number] = finish.id, rgb
                if number == 1 then new.pearl = 0 end
                add(('%s: %s'):format(label, finish.label), P.paint)
            end
        end
    end

    local function simple(key, label, valid)
        local value = changes[key]
        if value == nil then return end
        value = math.tointeger(tonumber(value))
        if not value or not valid(value) then wrong = true return end
        if value == old[key] and new[key] == nil or value == new[key] then return end
        new[key] = value
        add(label, P[key])
    end
    local function listed(value) return has(Config.Colours, value) end
    simple('pearl', 'Perleffekt', listed)
    simple('wheelColor', 'Felgenfarbe', listed)
    simple('interiorColor', 'Farbe Innenraum', listed)
    simple('dashColor', 'Farbe Anzeigen', listed)
    simple('windowTint', 'Scheibentönung', function(value) return has(Config.Tints, value) end)
    simple('plateStyle', 'Kennzeichen', function(value) return has(Config.Plates, value) end)
    simple('xenonColor', 'Farbe Xenonlicht', function(value) return toggles[22] == true and has(Config.Xenon, value) end)
    simple('livery', 'Folierung', function(value) return value >= 0 and value <= 100 end)
    if wrong then return nil, 'invalid_data' end

    if changes.customTyres ~= nil and (changes.customTyres == true) ~= (old.customTyres == true) then
        new.customTyres = changes.customTyres == true
        add(new.customTyres and 'Reifen mit Schriftzug' or 'Reifen: Serie', new.customTyres and P.customTyres or 0)
    end

    local function light(key, label)
        local value = changes[key]
        if value == nil then return end
        local rgb = value and colour(value) or false
        if value and not rgb then wrong = true return end
        if same(rgb, old[key]) then return end
        new[key] = rgb
        add(label .. (rgb and '' or ': ausbauen'), rgb and P[key] or 0)
        return rgb
    end
    light('neon', 'Unterbodenlicht')
    light('tyreSmoke', 'Reifenrauch')
    if wrong then return nil, 'invalid_data' end
    if new.tyreSmoke ~= nil then toggles[20], changed = new.tyreSmoke and true or nil, true end

    if changed then
        new.mods, new.toggles = {}, {}
        for mod, index in pairs(mods) do new.mods[#new.mods + 1] = { mod, index } end
        for id in pairs(toggles) do new.toggles[#new.toggles + 1] = id end
        table.sort(new.mods, function(a, b) return a[1] < b[1] end)
        table.sort(new.toggles)
    end
    result.total = total
    return result
end
