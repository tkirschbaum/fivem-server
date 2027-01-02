-- Anfragen aus dem Laden. Preise, Waffenschein, Platz im Inventar und Entfernung prüft immer der Server.
local shops = {}  -- [id] = Eintrag aus Config.Shops
local closed = {} -- [id] = true
local busy = {}
local discounts = {} -- [id] = { percent, until_ }
local quotes = {}    -- [src] = { shop, percent, at }: Der angezeigte Preis gilt, auch wenn der Rabatt beim Bezahlen gerade abläuft.
for _, shop in ipairs(Config.Shops) do shops[shop.id] = shop end

local function near(src, shop)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetEntityHealth(ped) <= 0 or GetPlayerRoutingBucket(src) ~= 0 then return false end
    if GetVehiclePedIsIn(ped, false) ~= 0 then return false end
    local c = GetEntityCoords(ped)
    return math.sqrt((c.x - shop.x) ^ 2 + (c.y - shop.y) ^ 2 + (c.z - shop.z) ^ 2) <= Config.Reach + 2.0
end

-- Die Polizei kann den Waffenschein entziehen (rp_emergency).
local function isRevoked(character)
    return GetResourceState('rp_emergency') == 'started' and exports.rp_emergency:IsLicenseRevoked(character.id) == true
end

-- Der Schein gilt nur für die Person, die darauf steht.
local function hasLicense(src, character)
    if isRevoked(character) then return false end
    for _, item in ipairs(exports.rp_inventory:GetItems(src, 'weapon_license') or {}) do
        if item.meta.character == character.id then return true end
    end
    return false
end

local function licenseMeta(character)
    return { character = character.id, name = character.name, birthdate = character.birthdate, gender = character.gender, number = ('WS%06d'):format(character.id) }
end

local function callback(name, fn)
    Core.RegisterCallback('rp_shops:' .. name, function(src, id, ...)
        if not Orders.ready then return false, 'not_ready' end
        if busy[src] then return false, 'busy' end
        local character = Core.GetCharacter(src)
        if not character then return false, 'no_character' end
        local shop = shops[id]
        if not shop or not near(src, shop) then return false, 'too_far' end
        if closed[id] then return false, 'closed' end
        busy[src] = true
        local result = table.pack(pcall(fn, src, character, shop, ...))
        busy[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end
AddEventHandler('playerDropped', function() busy[source], quotes[source] = nil, nil end)

local function discountOf(id)
    local entry = discounts[id]
    if entry and GetGameTimer() >= entry.until_ then entry, discounts[id] = nil, nil end
    return entry and entry.percent or 0
end

local function reduced(product, percent)
    if product.sells then return product.price end
    return math.max(1, math.floor(product.price * (100 - percent) / 100 + 0.5))
end

local function overview(src, character, shop)
    local licensed, goods, percent = hasLicense(src, character), {}, discountOf(shop.id)
    quotes[src] = { shop = shop.id, percent = percent, at = GetGameTimer() }
    for _, product in ipairs(Config.Types[shop.type].goods) do
        local def = exports.rp_inventory:GetItemDef(product.name)
        if def and not (product.sells == 'license' and licensed) then
            goods[#goods + 1] = {
                name = product.name, label = def.label, description = def.description, price = reduced(product, percent), pack = product.pack,
                locked = product.license and not licensed or false, max = product.sells and 1 or Config.MaxPerProduct,
            }
        end
    end
    return {
        label = shop.label, logo = Config.Logos[shop.label], branch = Config.Branches[shop.id:match('_(.+)$')], discount = percent, goods = goods, cash = Core.GetMoney(src, 'cash') or 0,
        cards = exports.rp_bank:GetCards(src), contactless = exports.rp_bank:GetContactlessLimit(),
    }
end
callback('open', function(src, character, shop)
    if not Config.Types[shop.type].goods then return false, 'invalid_cart' end
    return overview(src, character, shop)
end)

-- Liefert items für das Inventar und den Preis. cart: { { name, count }, ... } vom Client
local function price(src, character, shop, cart)
    if type(cart) ~= 'table' or #cart == 0 or #cart > 30 then return nil, 'empty_cart' end
    local products, items, total, seen = {}, {}, 0, {}
    local quote = quotes[src]
    local percent = quote and quote.shop == shop.id and GetGameTimer() - quote.at < 600000 and quote.percent or discountOf(shop.id)
    for _, product in ipairs(Config.Types[shop.type].goods) do products[product.name] = product end
    for i, entry in ipairs(cart) do
        local product = type(entry) == 'table' and products[entry.name]
        local count = product and type(entry.count) == 'number' and math.tointeger(entry.count)
        if not count or count < 1 or count > Config.MaxPerProduct or seen[product.name] then return nil, 'invalid_cart' end
        seen[product.name] = true
        if product.license and not hasLicense(src, character) then return nil, 'needs_license' end
        local meta
        if product.sells == 'license' then
            if isRevoked(character) then return nil, 'license_revoked' end
            if count > 1 or hasLicense(src, character) then return nil, 'has_license' end
            meta = licenseMeta(character)
        end
        items[i] = { product.name, count * (product.pack or 1), meta }
        total = total + count * reduced(product, percent)
    end
    return items, total
end

-- Prüft die Zahlung, bevor etwas gebucht wird. Liefert Zahler, Konto, pay(grund) oder nil, code.
-- payment: { method = 'cash' } oder { method = 'card', card = Item-ID, pin = '1234' oder nil }
local function prepare(src, character, total, payment)
    payment = type(payment) == 'table' and payment or {}
    local payer, account, pay
    if payment.method == 'cash' then
        payer, account = character.id, 'cash'
        pay = function(reason) return Core.RemoveMoney(src, 'cash', total, reason) end
        if (Core.GetMoney(src, 'cash') or 0) < total then return nil, 'insufficient_funds' end
    elseif payment.method == 'card' then
        local number
        for _, card in ipairs(exports.rp_bank:GetCards(src)) do if card.id == payment.card then number = card.number end end
        if not number then return nil, 'no_card' end
        if total > exports.rp_bank:GetContactlessLimit() and payment.pin == nil then return nil, 'pin_required' end
        local owner, err = exports.rp_bank:FindAccount(number)
        if not owner then return nil, err == 'account_not_found' and 'card_invalid' or err end
        payer, account = owner.characterId, 'bank'
        pay = function(reason) return exports.rp_bank:PayByCard(src, payment.card, payment.pin, total, reason) end
    else
        return nil, 'invalid_payment'
    end
    return payer, account, pay
end

callback('buy', function(src, character, shop, cart, payment)
    if not Config.Types[shop.type].goods then return false, 'invalid_cart' end
    local items, total = price(src, character, shop, cart)
    if not items then return false, total end
    local fits, why, name = exports.rp_inventory:CanCarryItems(src, items)
    if not fits then return false, why, name end

    local payer, account, pay = prepare(src, character, total, payment)
    if not payer then return false, account end

    local ok, err, which = Orders.run(
        { characterId = character.id, payerId = payer, account = account, shop = shop.id, total = total, items = items }, shop.label, pay,
        function()
            -- Während der Buchung kann der Spieler gegangen sein oder das Inventar gefüllt haben.
            local current = Core.GetCharacter(src)
            if not current or current.id ~= character.id then return false, 'no_character' end
            return exports.rp_inventory:AddItems(src, items)
        end)
    if not ok then return false, err, which end
    TriggerEvent('rp_shops:server:sold', src, shop.id, total, err) -- err: hier die übergebenen Items
    return true, Core.GetCharacter(src) and overview(src, character, shop) or nil
end)

Shops = { callback = callback, prepare = prepare } -- für studio.lua

-- Für andere Skripte, siehe README.md --------------------------------------------------

exports('GetShops', function() return Config.Shops end)

-- Geschlossen verkauft der Laden nichts, zum Beispiel nach einem Überfall.
exports('SetShopOpen', function(id, isOpen)
    if not shops[id] then return false, 'not_found' end
    closed[id] = not isOpen or nil
    if closed[id] then TriggerClientEvent('rp_shops:client:closed', -1, id) end
    return true
end)

-- Alles im Laden ist eine Weile billiger, zum Beispiel nach einer Lieferung. percent = 0 beendet es.
exports('SetDiscount', function(id, percent, minutes)
    percent, minutes = tonumber(percent), tonumber(minutes)
    if not shops[id] then return false, 'not_found' end
    if not percent or percent < 0 or percent > 90 or not minutes or minutes <= 0 then return false, 'invalid' end
    discounts[id] = percent > 0 and { percent = percent, until_ = GetGameTimer() + minutes * 60000 } or nil
    return true
end)

exports('HasWeaponLicense', function(src)
    local character, err = Core.GetCharacter(src)
    if not character then return false, err end
    return hasLicense(src, character)
end)

-- Stellt einen Waffenschein kostenlos aus, zum Beispiel durch die Polizei.
exports('GiveWeaponLicense', function(src)
    local character, err = Core.GetCharacter(src)
    if not character then return false, err end
    if hasLicense(src, character) then return false, 'has_license' end
    return exports.rp_inventory:AddItem(src, 'weapon_license', 1, licenseMeta(character))
end)
