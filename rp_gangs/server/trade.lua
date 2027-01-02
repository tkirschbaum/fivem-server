-- Schwarzhändler, Abnehmer und Geldwäscher. Jeder Spieler, der sie findet, kann mit ihnen handeln.
Trade = {}
local M = Config.Market
local sold = {} -- [item] = { count, at } zuletzt verkaufte Stücke, baut sich mit der Zeit ab
local lastTip = -M.tipMinutes * 60

-- Zahlt zuerst mit Schwarzgeld, dann mit Bargeld. Liefert true und eine Funktion zum Zurückgeben.
function Trade.pay(src, price, reason)
    local dirty = math.min(price, exports.rp_inventory:GetItemCount(src, Config.War.item) or 0)
    local cash = price - dirty
    if cash > 0 then
        local ok, err = Core.RemoveMoney(src, 'cash', cash, reason)
        if not ok then return false, err end
    end
    if dirty > 0 and not exports.rp_inventory:RemoveItem(src, Config.War.item, dirty) then
        if cash > 0 then Core.AddMoney(src, 'cash', cash, 'Rückgabe: ' .. reason) end
        return false, 'insufficient_funds'
    end
    return true, function(id)
        if cash > 0 then Core.AddMoneyTo(id, 'cash', cash, 'Rückgabe: ' .. reason) end
        if dirty > 0 then exports.rp_inventory:AddItem(src, Config.War.item, dirty) end
    end
end

local function trader(src, id)
    local entry = type(id) == 'string' and Config.Traders[id]
    if not entry then return nil, 'invalid_data' end
    if not Near(src, Labs.trader(id), 3.5) then return nil, 'too_far' end
    return entry
end

local function pressure(item)
    local entry = sold[item]
    if not entry then return 0 end
    return math.max(0, entry.count - (os.time() - entry.at) / 3600 * M.recover)
end
-- Preis für count Stück, jedes drückt den Preis des nächsten
local function worth(item, base, count)
    local total, from = 0, pressure(item)
    for index = 0, count - 1 do total = total + base * math.max(M.lowest, 1 - (from + index) * M.drop) end
    return math.floor(total + 0.5)
end

local function washedToday(id)
    local ok, rows = DB.run('query', 'SELECT amount FROM faction_wash WHERE character_id = ? AND day = ?', { id, os.date('%Y-%m-%d') })
    if not ok then return nil end
    return rows[1] and rows[1].amount or 0
end

Do.read('any', 'trade', function(src, id, who)
    local entry, err = trader(src, who)
    if not entry then return false, err end
    local inv, view = exports.rp_inventory, { id = who, label = entry.label, hint = entry.hint, dirty = exports.rp_inventory:GetItemCount(src, Config.War.item) or 0 }
    for key, rows in pairs({ sells = entry.sells, buys = entry.buys }) do
        view[key] = {}
        for _, row in ipairs(rows) do
            local def, list = inv:GetItemDef(row[1]), view[key]
            local function add(have, quality)
                local base = row[2] * (quality and Config.Quality[quality].factor or 1)
                list[#list + 1] = { item = row[1], quality = quality, label = def.label .. (quality and (' (%s)'):format(Drugs.gradeLabel(quality)) or ''), info = def.description, have = have, price = key == 'sells' and row[2] or worth(row[1], base, 1) }
            end
            if key == 'buys' and def.graded then -- je Güte eine Zeile, aber nur, was man dabeihat
                local grades = Drugs.grades(src, row[1])
                for quality = #Config.Quality, 1, -1 do if grades[quality] then add(grades[quality], quality) end end
                if grades[0] or not next(grades) then add(grades[0] or 0) end
            else
                add(inv:GetItemCount(src, row[1]) or 0)
            end
        end
    end
    if entry.wash then
        local washed = washedToday(id)
        if not washed then return false, 'database_error' end
        view.wash = { cut = entry.wash.cut, left = math.max(0, entry.wash.daily - washed), min = entry.wash.min }
    end
    return view
end)

local function wanted(rows, data)
    if type(data) ~= 'table' then return nil end
    local count = math.tointeger(tonumber(data.count))
    if not count or count < 1 or count > M.maxCount then return nil end
    for _, row in ipairs(rows or {}) do if row[1] == data.item then return row, count end end
end

Do.change('any', 'trade:buy', function(src, id, who, data)
    local entry, err = trader(src, who)
    if not entry then return false, err end
    local row, count = wanted(entry.sells, data)
    if not row then return false, 'invalid_data' end
    local ok, failed = exports.rp_inventory:CanCarry(src, row[1], count)
    if not ok then return false, failed end
    local paid, back = Trade.pay(src, row[2] * count, 'Kauf beim Schwarzhändler')
    if not paid then return false, back end
    ok, failed = exports.rp_inventory:AddItem(src, row[1], count)
    if not ok then back(id) return false, failed end
    return row[2] * count
end)

Do.change('any', 'trade:sell', function(src, _, who, data)
    local entry, err = trader(src, who)
    if not entry then return false, err end
    local row, count = wanted(entry.buys, data)
    if not row then return false, 'invalid_data' end
    local graded, quality = exports.rp_inventory:GetItemDef(row[1]).graded, math.tointeger(tonumber(data.quality)) or 0
    local factor = Config.Quality[quality] and Config.Quality[quality].factor or 1
    local amount = worth(row[1], row[2] * (graded and factor or 1), count)
    local taken
    if graded then taken = Drugs.takeGraded(src, row[1], quality, count) else taken = exports.rp_inventory:RemoveItem(src, row[1], count) end
    if not taken then return false, 'not_enough' end
    local ok, failed = exports.rp_inventory:AddItem(src, Config.War.item, amount)
    if not ok then
        exports.rp_inventory:AddItem(src, row[1], count, graded and quality > 0 and { quality = quality } or nil)
        return false, failed
    end
    sold[row[1]] = { count = pressure(row[1]) + count, at = os.time() }
    if math.random() < M.tipChance and os.time() - lastTip >= M.tipMinutes * 60 and GetResourceState('rp_emergency') == 'started' then
        lastTip = os.time()
        exports.rp_emergency:AddCall('police', { title = 'Verdächtiges Geschäft', text = 'Ein Anrufer hat gesehen, wie Ware gegen ein Bündel Scheine getauscht wurde.', coords = Labs.trader(who) })
    end
    return amount
end)

Do.change('any', 'trade:wash', function(src, id, who, amount)
    local entry, err = trader(src, who)
    if not entry then return false, err end
    amount = math.tointeger(tonumber(amount))
    if not entry.wash or not amount or amount < entry.wash.min then return false, 'wash_min' end
    local washed = washedToday(id)
    if not washed then return false, 'database_error' end
    if washed + amount > entry.wash.daily then return false, 'wash_limit' end
    if (exports.rp_inventory:GetItemCount(src, Config.War.item) or 0) < amount then return false, 'not_enough_dirty' end
    -- Erst der Vermerk, dann das Geld: So lässt sich die Grenze nicht umgehen.
    local day = os.date('%Y-%m-%d')
    if not DB.run('query', 'INSERT INTO faction_wash (character_id, day, amount) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE amount = amount + VALUES(amount)', { id, day, amount }) then return false, 'database_error' end
    local function undo() DB.run('update', 'UPDATE faction_wash SET amount = amount - ? WHERE character_id = ? AND day = ?', { amount, id, day }) end
    if not exports.rp_inventory:RemoveItem(src, Config.War.item, amount) then undo() return false, 'not_enough_dirty' end
    local clean = math.floor(amount * (1 - entry.wash.cut))
    local ok, failed = Core.AddMoneyTo(id, 'cash', clean, 'Geldwäsche')
    if not ok then
        exports.rp_inventory:AddItem(src, Config.War.item, amount)
        undo()
        return false, failed
    end
    return clean
end)
