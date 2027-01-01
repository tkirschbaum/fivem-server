-- Ankauf
local buyers = {}
for _, buyer in ipairs(Config.Buyers) do buyers[buyer.id] = buyer end

local function overview(src, buyer)
    local goods = {}
    for i, entry in ipairs(buyer.goods) do
        local def = exports.rp_inventory:GetItemDef(entry.name)
        goods[i] = { name = entry.name, label = def and def.label or entry.name, price = Prices.get(buyer, entry), normal = entry.price, count = exports.rp_inventory:GetItemCount(src, entry.name) or 0 }
    end
    return { label = buyer.label, subtitle = buyer.subtitle, stamp = Prices.stamp, goods = goods }
end

Callback('offer', function(src, _, id)
    local buyer = buyers[id]
    if not buyer or not IsNear(src, buyer) then return false, 'too_far' end
    return overview(src, buyer)
end)

-- names: Liste der Sorten. Verkauft wird immer alles, was der Spieler davon bei sich hat.
-- stamp: Preisrunde, die der Spieler gesehen hat. Ist sie vorbei, sieht er erst die neuen Preise.
Callback('sell', function(src, character, id, names, stamp)
    local buyer = buyers[id]
    if not buyer or not IsNear(src, buyer) then return false, 'too_far' end
    if type(names) ~= 'table' then return false, 'nothing' end
    if stamp ~= Prices.stamp then return false, 'price_changed', overview(src, buyer) end
    local wanted = {}
    for _, name in ipairs(names) do if type(name) == 'string' then wanted[name] = true end end

    local items, total, pieces = {}, 0, 0
    for _, entry in ipairs(buyer.goods) do
        local count = wanted[entry.name] and exports.rp_inventory:GetItemCount(src, entry.name) or 0
        if count > 0 then
            items[#items + 1] = { entry.name, count }
            total, pieces = total + count * Prices.get(buyer, entry), pieces + count
        end
    end
    if #items == 0 then return false, 'nothing' end

    -- Erst die Ware, dann das Geld. So kann nichts doppelt verkauft werden. Das Geld kommt auch an, wenn der Spieler gerade geht.
    if not exports.rp_inventory:RemoveItems(src, items) then return false, 'nothing' end
    local paid, err = Core.AddMoneyTo(character.id, 'cash', total, ('%s: %d Stück'):format(buyer.label, pieces))
    if not paid then
        local current = Core.GetCharacter(src)
        local back = current and current.id == character.id
        if back then for _, item in ipairs(items) do Give(src, item[1], item[2]) end end
        print(('^1[rp_gathering] Verkauf von Charakter %d über %d $ nicht gebucht (%s), Ware zurückgegeben: %s^7'):format(character.id, total, tostring(err), back and 'ja' or 'nein'))
        return false, 'not_paid'
    end
    TriggerEvent('rp_gathering:server:sold', src, buyer.id, total, items)
    return { total = total, pieces = pieces, offer = Core.GetCharacter(src) and overview(src, buyer) or nil }
end)
