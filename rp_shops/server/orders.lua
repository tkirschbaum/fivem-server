-- Jeder Einkauf steht als Auftrag in der Datenbank, bevor Geld fließt:
-- Auftrag -> bezahlen -> Ware geben -> fertig. Bricht es nach dem Bezahlen ab, gibt settle() das Geld
-- zurück, auch wenn der Zahler nicht mehr im Spiel ist. Die Auftragsnummer im Buchungsgrund zeigt,
-- was schon gebucht ist, deshalb wird nie doppelt erstattet.
Orders = { ready = false }

local RESOURCE = GetCurrentResourceName()
local active = {}    -- wird gerade bearbeitet
local delivered = {} -- Ware ist übergeben, nur der Eintrag fehlt noch: nie erstatten

local function db(method, sql, params)
    local p = promise.new()
    local called, callError = pcall(function()
        exports.oxmysql[method](nil, sql, params or {}, function(result, err)
            if err then p:reject(err) else p:resolve(result) end
        end, RESOURCE, true)
    end)
    local ok, result = false, callError
    if called then ok, result = pcall(Citizen.Await, p) end
    if ok then return true, result end
    print('^1[rp_shops] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false
end

local function close(order, status, items)
    local ok
    if items then ok = db('update', 'UPDATE shop_orders SET status = ?, items = ? WHERE id = ?', { status, json.encode(items), order.id })
    else ok = db('update', 'UPDATE shop_orders SET status = ? WHERE id = ?', { status, order.id }) end
    if ok then delivered[order.id] = nil end
    return ok
end

local function payTag(order) return ('Einkauf #%d:'):format(order.id) end
local function refundTag(order) return ('Erstattung Einkauf #%d'):format(order.id) end

local function refund(order)
    local ok, err = Core.AddMoneyTo(order.payer_id, order.account, order.total, refundTag(order))
    if ok then return close(order, 'refunded') end
    if err == 'character_not_found' then return close(order, 'cancelled') end -- den Zahler gibt es nicht mehr
    return false
end

-- order: { characterId, payerId, account, shop, total, items }
-- pay(grund) bucht ab, give() übergibt die Ware und liefert true, items. Beide liefern sonst false, code, name.
function Orders.run(data, label, pay, give)
    local ok, id = db('insert', 'INSERT INTO shop_orders (character_id, payer_id, account, shop, total, items) VALUES (?, ?, ?, ?, ?, ?)',
        { data.characterId, data.payerId, data.account, data.shop, data.total, json.encode(data.items) })
    id = ok and math.tointeger(tonumber(id))
    if not id then return false, 'database_error' end
    local order = { id = id, payer_id = data.payerId, account = data.account, total = data.total }

    active[id] = true
    local result = table.pack(pcall(function()
        local paid, why = pay(payTag(order) .. ' ' .. label)
        if not paid then
            -- Bei einem Datenbankfehler ist unklar, ob gebucht wurde. Das entscheidet settle().
            if why == 'database_error' then return false, 'payment_unclear' end
            close(order, 'cancelled')
            return false, why
        end
        local given, items, name = give()
        if not given then
            if not refund(order) then return false, 'refund_pending' end
            return false, items, name
        end
        delivered[id] = true
        close(order, 'done', items)
        return true, items
    end))
    active[id] = nil
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end

-- Liefert: Abfrage gelungen, gebucht
local function booked(order, text)
    local ok, id = db('scalar', 'SELECT id FROM money_log WHERE character_id = ? AND reason LIKE ? LIMIT 1', { order.payer_id, text })
    return ok, id ~= nil
end

local function settle(order)
    if delivered[order.id] then return close(order, 'done') end
    local ok, paid = booked(order, payTag(order) .. '%')
    if not ok then return end
    if not paid then return close(order, 'cancelled') end
    local found, back = booked(order, refundTag(order))
    if not found then return end
    if back then return close(order, 'refunded') end
    if refund(order) then
        local src = Core.GetSourceByCharacterId(order.payer_id)
        if src then TriggerClientEvent('rp_inventory:client:notice', src, { text = ('Du hast %d $ für einen abgebrochenen Einkauf zurückbekommen.'):format(order.total) }) end
    end
end

-- Erst nach 2 Minuten: Bis dahin kann eine Buchung von vor einem Neustart noch unterwegs sein.
local function settleAll()
    local ok, rows = db('query', "SELECT id, payer_id, account, total FROM shop_orders WHERE status = 'open' AND created_at < NOW() - INTERVAL 2 MINUTE")
    for _, order in ipairs(ok and rows or {}) do
        if not active[order.id] then
            active[order.id] = true
            local called, err = pcall(settle, order)
            active[order.id] = nil
            if not called then print(('^1[rp_shops] Einkauf %d: %s^7'):format(order.id, tostring(err))) end
        end
    end
end

CreateThread(function()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    while not db('query', [[CREATE TABLE IF NOT EXISTS shop_orders (
        id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        status VARCHAR(10) NOT NULL DEFAULT 'open',
        character_id INT UNSIGNED NOT NULL,
        payer_id INT UNSIGNED NOT NULL,
        account VARCHAR(10) NOT NULL,
        shop VARCHAR(40) NOT NULL,
        total INT UNSIGNED NOT NULL,
        items LONGTEXT NOT NULL,
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        KEY ix_shop_orders_status (status),
        KEY ix_shop_orders_shop (shop, id),
        CONSTRAINT fk_shop_orders_character FOREIGN KEY (character_id) REFERENCES characters (id),
        CONSTRAINT fk_shop_orders_payer FOREIGN KEY (payer_id) REFERENCES characters (id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]) do Wait(5000) end
    Orders.ready = true
    print('^5[rp_shops]^7 ^2Bereit.^7')
    while true do
        local ok, err = pcall(settleAll)
        if not ok then print('^1[rp_shops] ' .. tostring(err) .. '^7') end
        Wait(60000)
    end
end)

-- Für die Polizei: im Laden verkaufte Waffen mit Seriennummer, neueste zuerst.
-- filter: { text = Teil der Seriennummer oder des Namens der Waffe, characterId = Käufer }, beides freiwillig.
exports('FindWeapons', function(filter, limit)
    filter, limit = type(filter) == 'table' and filter or {}, math.tointeger(limit) or 30
    if not Orders.ready then return false, 'not_ready' end
    local sql, params = "SELECT character_id, items, DATE_FORMAT(created_at, '%d.%m.%Y') AS day FROM shop_orders WHERE status = 'done' AND items LIKE '%\"serial\"%'", {}
    local owner = math.tointeger(tonumber(filter.characterId))
    if owner then sql, params[1] = sql .. ' AND character_id = ?', owner end
    local ok, orders = db('query', sql .. ' ORDER BY id DESC LIMIT 2000', params)
    if not ok then return false, 'database_error' end
    local text, list = tostring(filter.text or ''):upper(), {}
    for _, order in ipairs(orders or {}) do
        for _, item in ipairs(json.decode(order.items) or {}) do
            local serial = type(item.meta) == 'table' and item.meta.serial
            local def = serial and exports.rp_inventory:GetItemDef(item.name)
            local label = def and def.label or item.name
            if serial and (serial:upper():find(text, 1, true) or label:upper():find(text, 1, true)) then
                list[#list + 1] = { serial = serial, name = item.name, label = label, characterId = order.character_id, day = order.day }
                if #list >= limit then return list end
            end
        end
    end
    return list
end)
