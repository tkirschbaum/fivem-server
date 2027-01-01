-- Kleidungsläden und Friseure: Anprobe im Editor von rp_appearance, bezahlt wird nur, was sich geändert hat.
local WORN = { 'top', 'undershirt', 'legs', 'shoes', 'hat', 'glasses', 'ears', 'watch', 'bracelet' }

local function copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = copy(item) end
    return result
end

local function differs(a, b, ...)
    for _, key in ipairs({ ... }) do if math.abs(a[key] - b[key]) > 0.001 then return true end end
    return false
end

-- Übernimmt aus dem Wunsch nur, was dieser Laden verkauft. Gleiche Regeln wie cartLines() in rp_appearance/web/app.js
-- Liefert neues Aussehen, Posten { { name, price }, ... } und Summe.
local BILL = {}

function BILL.clothes(look, wish, prices)
    local target, lines, total = copy(look), {}, 0
    for _, name in ipairs(WORN) do
        local want = wish.clothes[name]
        local withTop = name == 'undershirt' and lines[1] and lines[1].name == 'top' -- gehört zum Oberteil
        if not withTop and differs(want, look.clothes[name], 'style', 'texture') then
            local price = want.style < 0 and 0 or prices[name]
            target.clothes[name] = want
            if name == 'top' then target.clothes.arms, target.clothes.undershirt = wish.clothes.arms, wish.clothes.undershirt end
            lines[#lines + 1], total = { name = name, price = price }, total + price
        end
    end
    return target, lines, total
end

function BILL.hair(look, wish, prices)
    local target, lines, total = copy(look), {}, 0
    local function add(name) lines[#lines + 1], total = { name = name, price = prices[name] }, total + prices[name] end
    if differs(wish.hair, look.hair, 'style') then
        target.hair.style = wish.hair.style
        add('hair')
    end
    if differs(wish.hair, look.hair, 'color', 'highlight') then
        target.hair.color, target.hair.highlight = wish.hair.color, wish.hair.highlight
        add('color')
    end
    for _, name in ipairs({ 'beard', 'eyebrows' }) do
        local want, now = wish.overlays[name], look.overlays[name]
        if differs(want, now, 'style') or want.style >= 0 and differs(want, now, 'opacity', 'color') then
            target.overlays[name] = want
            add(name)
        end
    end
    return target, lines, total
end

Shops.callback('studio', function(src, _, shop)
    local kind = Config.Types[shop.type]
    if not kind.studio then return false, 'too_far' end
    return exports.rp_appearance:OpenEditor(src, { kind.studio }, {
        id = shop.id, callback = 'rp_shops:studioBuy', label = shop.label, note = kind.note, thanks = kind.thanks, prices = kind.prices,
        cash = Core.GetMoney(src, 'cash') or 0, cards = exports.rp_bank:GetCards(src), contactless = exports.rp_bank:GetContactlessLimit(),
    })
end)

-- shown: Summe, die der Spieler gesehen hat
Shops.callback('studioBuy', function(src, character, shop, input, payment, shown)
    local kind = Config.Types[shop.type]
    if not kind.studio then return false, 'too_far' end
    local look, wish = exports.rp_appearance:GetDraft(src, shop.id, input)
    if not look then return false, wish end
    local target, lines, total = BILL[kind.studio](look, wish, kind.prices)
    if #lines == 0 then return false, 'empty_cart' end
    if total ~= shown then return false, 'price_changed' end

    local clothes = kind.studio == 'clothes'
    if clothes then
        local fits, why, name = exports.rp_inventory:CanChangeClothes(src, target)
        if not fits then return false, why, name end
    end

    local function give()
        local current = Core.GetCharacter(src)
        if not current or current.id ~= character.id then return false, 'no_character' end
        local ok, why, name
        if clothes then ok, why, name = exports.rp_inventory:ChangeClothes(src, target)
        else ok, why = exports.rp_appearance:SetAppearance(src, target, { 'hair' }) end
        if not ok then return false, why, name end
        return true, lines
    end

    local ok, err, name
    if total == 0 then
        ok, err, name = give() -- nur etwas ausgezogen
    else
        local payer, account, pay = Shops.prepare(src, character, total, payment)
        if not payer then return false, account end
        ok, err, name = Orders.run({ characterId = character.id, payerId = payer, account = account, shop = shop.id, total = total, items = lines }, shop.label, pay, give)
    end
    if not ok then return false, err, name end
    if total > 0 then TriggerEvent('rp_shops:server:sold', src, shop.id, total, lines) end
    return true, exports.rp_appearance:GetAppearance(src) or target
end)
