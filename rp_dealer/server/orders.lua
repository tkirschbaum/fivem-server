-- Kauf und Verkauf als Auftrag in der Datenbank. Der Auftrag steht dort, bevor Geld oder Fahrzeug
-- bewegt werden. Bricht danach etwas ab, führt settle() ihn anhand von money_log und vehicles zu Ende.
--
-- Kauf:    Auftrag -> Geld abbuchen -> Fahrzeug anlegen -> fertig. Bezahlt heißt: wird geliefert.
-- Verkauf: Auftrag -> Fahrzeug abgeben -> Geld gutschreiben -> fertig. Abgegeben heißt: wird bezahlt.
Orders = { ready = false }

local RESOURCE = GetCurrentResourceName()
local active = {}   -- Aufträge, die gerade bearbeitet werden
local reported = {}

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
    print('^1[rp_dealer] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false
end

local function open(kind, characterId, model, plate, amount, vehicleId, data)
    local ok, id = db('insert', 'INSERT INTO dealer_orders (kind, character_id, model, plate, amount, vehicle_id, data) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { kind, characterId, model, plate, amount, vehicleId or 0, json.encode(data) })
    id = ok and math.tointeger(tonumber(id))
    if not id then return nil end
    active[id] = true
    return { id = id, kind = kind, character_id = characterId, model = model, plate = plate, amount = amount, vehicle_id = vehicleId, data = data }
end

local function close(order, status, vehicleId)
    return (db('update', 'UPDATE dealer_orders SET status = ?, vehicle_id = ? WHERE id = ?', { status, vehicleId or order.vehicle_id or 0, order.id }))
end

-- Die Auftragsnummer im Grund macht jede Buchung in money_log wiederauffindbar.
local function tag(order) return (order.kind == 'buy' and 'Autokauf #%d:' or 'Autoverkauf #%d:'):format(order.id) end
local function reason(order, label) return tag(order) .. ' ' .. label end

-- Liefert: Abfrage gelungen, gebucht
local function booked(order)
    local ok, id = db('scalar', 'SELECT id FROM money_log WHERE character_id = ? AND reason LIKE ? LIMIT 1', { order.character_id, tag(order) .. '%' })
    return ok, id ~= nil
end

local LETTERS = 'ABCDEFGHJKLMNPRSTUVWXYZ'
local function freePlate()
    local function letter() local i = math.random(#LETTERS) return LETTERS:sub(i, i) end
    for _ = 1, 10 do
        local plate = ('%02d%s%s%s%03d'):format(math.random(10, 99), letter(), letter(), letter(), math.random(0, 999))
        local ok, taken = db('scalar', 'SELECT plate FROM vehicles WHERE plate = ? UNION SELECT plate FROM dealer_orders WHERE plate = ? LIMIT 1', { plate, plate })
        if not ok then return nil end
        if not taken then return plate end
    end
end

-- Legt das bezahlte Fahrzeug an. Das Kennzeichen gehört nur diesem Auftrag, deshalb entsteht es nie zweimal.
local function deliver(order)
    local ok, id = db('scalar', 'SELECT id FROM vehicles WHERE plate = ?', { order.plate })
    if not ok then return nil end
    if not id then
        local err
        id, err = exports.rp_vehicles:CreateVehicle(order.character_id, order.model, { plate = order.plate, props = order.data.props })
        if not id then
            if reported[order.id] ~= err then
                reported[order.id] = err
                print(('^1[rp_dealer] Bezahlter Auftrag %d wartet auf Lieferung: %s^7'):format(order.id, tostring(err)))
            end
            return nil
        end
    end
    close(order, 'done', id) -- schlägt das fehl, findet settle() das Fahrzeug am Kennzeichen
    return id
end

-- Liefert die Fahrzeug-ID. 'delivery_pending': bezahlt, das Fahrzeug kommt später von selbst in die Garage.
function Orders.buy(src, characterId, model, label, price, account, props)
    local plate = freePlate()
    local order = plate and open('buy', characterId, model, plate, price, nil, { props = props })
    if not order then return false, 'database_error' end

    local called, result, err = pcall(function()
        local paid, why = Core.RemoveMoney(src, account, price, reason(order, label))
        if not paid then
            -- Bei einem Datenbankfehler ist unklar, ob gebucht wurde. Das entscheidet settle().
            if why ~= 'database_error' then close(order, 'cancelled') end
            return false, why
        end
        local id = deliver(order)
        if not id then return false, 'delivery_pending' end
        return id
    end)
    active[order.id] = nil
    if not called then error(result, 0) end
    return result, err
end

-- check: direkt vor der Abgabe noch einmal prüfen, das Fahrzeug kann inzwischen weggefahren sein
function Orders.sell(src, characterId, vehicle, price, check)
    local order = open('sell', characterId, vehicle.model, nil, price, vehicle.id, { label = vehicle.label })
    if not order then return false, 'database_error' end

    local called, result, err = pcall(function()
        local gone, why = check()
        if gone then gone, why = exports.rp_vehicles:DeleteVehicle(vehicle.id) end
        if not gone then
            if why ~= 'database_error' then close(order, 'cancelled') end
            return false, why
        end
        if not Core.AddMoney(src, 'bank', price, reason(order, vehicle.label)) then return false, 'payment_pending' end
        close(order, 'done')
        return true
    end)
    active[order.id] = nil
    if not called then error(result, 0) end
    return result, err
end

local function notice(characterId, text)
    local src = Core.GetSourceByCharacterId(characterId)
    if src then TriggerClientEvent('rp_inventory:client:notice', src, { text = text }) end
end

local function settle(order)
    local ok, paid = booked(order)
    if not ok then return end
    if order.kind == 'buy' then
        if not paid then return close(order, 'cancelled') end
        if deliver(order) then notice(order.character_id, ('Dein gekauftes Fahrzeug (%s) steht jetzt in der Garage.'):format(order.plate)) end
        return
    end
    if paid then return close(order, 'done') end
    local found, gone = db('scalar', 'SELECT id FROM vehicles WHERE id = ? AND deleted_at IS NOT NULL', { order.vehicle_id })
    if not found then return end
    if not gone then return close(order, 'cancelled') end
    local src = Core.GetSourceByCharacterId(order.character_id)
    if not src then return end -- wird bezahlt, sobald der Charakter wieder da ist
    if Core.AddMoney(src, 'bank', order.amount, reason(order, order.data.label or order.model)) then
        close(order, 'done')
        notice(order.character_id, 'Das Geld für dein verkauftes Fahrzeug ist auf deinem Konto.')
    end
end

-- Erst nach 2 Minuten: Bis dahin kann eine Buchung von vor einem Neustart noch unterwegs sein.
local function settleAll()
    if not exports.rp_vehicles:IsReady() then return end
    local ok, rows = db('query', "SELECT id, kind, character_id, model, plate, amount, vehicle_id, data FROM dealer_orders WHERE status = 'open' AND created_at < NOW() - INTERVAL 2 MINUTE", {})
    for _, order in ipairs(ok and rows or {}) do
        if not active[order.id] then
            active[order.id] = true
            local called, err = pcall(function()
                order.data = json.decode(order.data) or {}
                settle(order)
            end)
            active[order.id] = nil
            if not called then print(('^1[rp_dealer] Auftrag %d: %s^7'):format(order.id, tostring(err))) end
        end
    end
end

CreateThread(function()
    while GetResourceState('rp_core') ~= 'started' or GetResourceState('rp_vehicles') ~= 'started' or not Core.IsReady() or not exports.rp_vehicles:IsReady() do Wait(200) end
    while not db('query', [[CREATE TABLE IF NOT EXISTS dealer_orders (
        id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        kind VARCHAR(4) NOT NULL,
        status VARCHAR(10) NOT NULL DEFAULT 'open',
        character_id INT UNSIGNED NOT NULL,
        model VARCHAR(40) NOT NULL,
        plate VARCHAR(8) NULL,
        amount INT UNSIGNED NOT NULL,
        vehicle_id INT UNSIGNED NOT NULL DEFAULT 0,
        data LONGTEXT NOT NULL,
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        UNIQUE KEY uq_dealer_orders_plate (plate),
        KEY ix_dealer_orders_status (status),
        CONSTRAINT fk_dealer_orders_character FOREIGN KEY (character_id) REFERENCES characters (id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]], {}) do Wait(5000) end
    Orders.ready = true
    print('^5[rp_dealer]^7 ^2Bereit.^7')
    while true do
        local ok, err = pcall(settleAll)
        if not ok then print('^1[rp_dealer] ' .. tostring(err) .. '^7') end
        Wait(60000)
    end
end)
