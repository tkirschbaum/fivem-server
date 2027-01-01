-- Läden gegen echte MariaDB. Ausführen wie tests/rp_vehicles (README dort), Dateien liegen im selben Ordner.
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
for _, t in ipairs { 'shop_orders', 'bank_accounts', 'dealer_orders' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end dropTables() boot()
local bank = FX.resource('rp_bank', { 'rp_core/import.lua','rp_bank/shared/config.lua','rp_bank/server/accounts.lua','rp_bank/server/main.lua','rp_bank/server/api.lua' })
local SH = { 'rp_core/import.lua','rp_shops/shared/config.lua','rp_shops/server/orders.lua','rp_shops/server/main.lua','rp_shops/server/studio.lua' }
local S = FX.resource('rp_shops', SH) FX.run(1500)
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function at(src, id) for _, s in ipairs(S.Config.Shops) do if s.id == id then FX.players[src].coords = { x = s.x + 1.5, y = s.y, z = s.z } end end end
local function db(id, a) return tonumber(sql('SELECT ' .. a .. ' n FROM characters WHERE id=' .. id).n) end
local function status(n) return sql('SELECT status s FROM shop_orders ORDER BY id DESC LIMIT 1 OFFSET ' .. (n or 0)).s end
local function open_() return tonumber(sql("SELECT COUNT(*) n FROM shop_orders WHERE status='open'").n) end
local function buy(src, shop, cart, pay) local c = {} for i = 1, #cart, 2 do c[#c + 1] = { name = cart[i], count = cart[i + 1] } end return ask(src, 'rp_shops:buy', shop, c, pay or { method = 'cash' }) end
local function n(src, name) return ex('GetItemCount', src, name) end
local function money(src, a) return core('GetMoney', src, a) end
local function rest() FX.con:execute('UPDATE shop_orders SET created_at = NOW() - INTERVAL 5 MINUTE') FX.run(61000) end
for _, t in pairs(S.Config.Types) do for _, g in ipairs(t.goods or {}) do ok(inv.Items[g.name], g.name) local f = io.open('../rp_inventory/web/items/' .. g.name .. '.webp') ok(f, 'Bild ' .. g.name) f:close() ok(not g.pack or g.pack <= inv.Items[g.name].stack, 'Packung') end end
local ids = {} for _, s in ipairs(S.Config.Shops) do ok(not ids[s.id] and S.Config.Types[s.type], s.id) ids[s.id] = true end
join(1) local c1 = play(1) join(2) local c2 = play(2)
local M, W, H = 'market_strawberry', 'ammu_pillbox', 'hardware_davis'
err('weit weg', 'too_far', ask(1, 'rp_shops:open', M)) at(1, M) err('anderer Laden', 'too_far', ask(1, 'rp_shops:open', W)) err('Unsinn', 'too_far', ask(1, 'rp_shops:open', {})) err('nil', 'too_far', ask(1, 'rp_shops:open'))
local o = ok(ask(1, 'rp_shops:open', M), 'offen') eq(#o.goods, 8, 'Waren') eq(o.goods[1].label, 'Wasser', 'Name') eq(o.cash, 500, 'bar') eq(#o.cards, 0, 'keine Karte') eq(o.contactless, 100, 'Limit')
-- Barkauf
local w0 = n(1, 'water') local r, s = buy(1, M, { 'water', 2, 'sandwich', 1 }) ok(r, 'Kauf') eq(s.cash, 482, 'Stand') eq(n(1, 'water'), w0 + 2, 'Ware') eq(db(c1, 'cash'), 482, 'DB') eq(status(), 'done', 'fertig')
-- Unsinn
for _, c in ipairs { { 'water', 0 }, { 'water', -1 }, { 'water', 1.5 }, { 'water', 51 }, { 'water', 'x' }, { 'water', 0/0 }, { 'weapon_pistol', 1 }, { 'gibtsnicht', 1 }, { 'water', 1, 'water', 1 } } do err('Unsinn ' .. tostring(c[2]), 'invalid_cart', buy(1, M, c)) end
err('leer', 'empty_cart', buy(1, M, {})) err('kein Korb', 'empty_cart', ask(1, 'rp_shops:buy', M, 5, {})) err('Zahlart', 'invalid_payment', buy(1, M, { 'water', 1 }, { method = 'x' })) err('Zahlart2', 'invalid_payment', ask(1, 'rp_shops:buy', M, { { name = 'water', count = 1 } }))
err('Eintrag', 'invalid_cart', ask(1, 'rp_shops:buy', M, { 'water' }, {})) err('Karte fehlt', 'no_card', buy(1, M, { 'water', 1 }, { method = 'card', card = 'x' }))
at(1, H) err('zu teuer', 'insufficient_funds', buy(1, H, { 'weapon_flashlight', 13 })) eq(money(1, 'cash'), 482, 'nichts weg')
-- Platz
at(1, M) core('AddMoney', 1, 'cash', 50000, 'Test') local cash = money(1, 'cash') local _, e, which = buy(1, M, { 'snack', 1, 'cigarettes', 50 }) eq(e, 'no_space', 'voll') eq(which, 'cigarettes', 'welches') eq(money(1, 'cash'), cash, 'kein Geld weg') eq(n(1, 'snack'), 0, 'keine Ware')
at(1, H) _, e, which = buy(1, H, { 'dufflebag', 1 }) eq(e, 'no_bag_in_bag', 'zweite Tasche') eq(which, 'dufflebag', 'Name')
-- Ohne Tasche: Rucksack und Inhalt in einem Einkauf, egal in welcher Reihenfolge
at(2, H) local root = inv.Inv.players[2] root.equip.bag = nil inv.Inv.changed(root) at(2, M) ok(buy(2, M, { 'water', 1 }), 'Getränk in die Hosentasche') _, e, which = buy(2, M, { 'sandwich', 1 }) eq(e, 'too_big_pockets', 'zu groß') eq(which, 'sandwich', 'Name')
at(2, H) ok(buy(2, H, { 'ducttape', 3, 'backpack', 1 }), 'Rucksack dazu') eq(root.equip.bag.name, 'backpack', 'gleich an') eq(n(2, 'ducttape'), 3, 'drin')
-- Waffenschein
at(1, W) at(2, W) o = ask(1, 'rp_shops:open', W) eq(o.goods[2].locked, true, 'gesperrt') eq(o.goods[1].name, 'weapon_license', 'Schein da') err('ohne Schein', 'needs_license', buy(1, W, { 'weapon_pistol', 1 })) err('zusammen', 'needs_license', buy(1, W, { 'weapon_license', 1, 'weapon_pistol', 1 })) err('zwei', 'has_license', buy(1, W, { 'weapon_license', 2 }))
r, s = buy(1, W, { 'weapon_license', 1 }) ok(r, 'Schein') eq(s.goods[1].name, 'weapon_pistol', 'Schein weg aus Liste') eq(s.goods[1].locked, false, 'frei') err('zweiter', 'has_license', buy(1, W, { 'weapon_license', 1 }))
eq(ex('GetItems', 1, 'weapon_license')[1].meta.name, 'Max Muster', 'Name drauf')
local sold FX.handlers['rp_shops:server:sold'] = { { fn = function(_, id, t, items) sold = { id, t, items } end, env = {} } }
ok(buy(1, W, { 'weapon_pistol', 1, 'ammo_9mm', 2 }), 'Pistole') eq(n(1, 'ammo_9mm'), 24, 'Packungen') eq(sold[2], 3560, 'Ereignis') local serial = ex('GetItems', 1, 'weapon_pistol')[1].meta.serial ok(sql('SELECT items i FROM shop_orders ORDER BY id DESC LIMIT 1').i:find(serial, 1, true), 'Seriennummer') eq(sold[3][1].meta.serial, serial, 'im Ereignis')
_, e = buy(1, W, { 'weapon_pumpshotgun', 1 }) eq(e, 'too_long', 'Langwaffe')
local lic = ex('GetItems', 1, 'weapon_license')[1] ok(ex('RemoveItemById', 1, lic.id), 'weg') ok(ex('AddItem', 2, 'weapon_license', 1, lic.meta), 'geklaut') err('fremder Schein', 'needs_license', buy(2, W, { 'ammo_9mm', 1 })) err('verloren', 'needs_license', buy(1, W, { 'ammo_9mm', 1 }))
eq(FX.exportsOf.rp_shops.HasWeaponLicense(1), false, 'Export') ok(FX.exportsOf.rp_shops.GiveWeaponLicense(1), 'Polizei') eq(FX.exportsOf.rp_shops.HasWeaponLicense(1), true, 'Export 2')
ok(act(1, 'use', { from = (function() local v = view(1) for _, z in ipairs { 'wallet', 'pockets', 'bag' } do local i = find(v, z, 'weapon_license') if i then return P(z, i) end end end)() }), 'vorzeigen')
-- Bankkarte
FX.players[1].coords = { x = bank.Config.Branches[1].x, y = bank.Config.Branches[1].y, z = bank.Config.Branches[1].z } ok(ask(1, 'rp_bank:card', '1234'), 'Karte') at(1, M)
local card = ask(1, 'rp_shops:open', M).cards[1] ok(card and card.number and not card.card, 'Karte ohne Geheimnis') local function K(pin) return { method = 'card', card = card.id, pin = pin } end
cash = money(1, 'cash') r, s = buy(1, M, { 'snack', 1 }, K()) ok(r, 'kontaktlos') eq(db(c1, 'bank'), 4997, 'Bank') eq(money(1, 'bank'), 4997, 'Speicher') eq(money(1, 'cash'), cash, 'bar gleich')
at(1, H) err('PIN nötig', 'pin_required', buy(1, H, { 'weapon_flashlight', 3 }, K())) err('PIN falsch', 'wrong_pin', buy(1, H, { 'weapon_flashlight', 3 }, K('0000'))) eq(status(), 'cancelled', 'zu') eq(money(1, 'bank'), 4997, 'nichts weg') ok(buy(1, H, { 'weapon_flashlight', 3 }, K('1234')), 'mit PIN') eq(money(1, 'bank'), 4877, 'ab')
-- Karte geklaut, Besitzer offline
local ci = ex('GetItems', 1, 'bank_card')[1] ex('RemoveItemById', 1, ci.id) ok(ex('AddItem', 2, 'bank_card', 1, ci.meta), 'geklaut') leave(1) at(2, M) card = ask(2, 'rp_shops:open', M).cards[1]
local c2cash, c2bank = db(c2, 'cash'), db(c2, 'bank') ok(buy(2, M, { 'snack', 2 }, K()), 'fremde Karte') eq(db(c1, 'bank'), 4871, 'Besitzer zahlt') eq(db(c2, 'bank'), c2bank, 'Dieb nicht') eq(db(c2, 'cash'), c2cash, 'Dieb bar nicht')
at(2, H)
ex('RemoveItem', 2, 'ducttape', 3) for i = 1, 3 do local _, x = buy(2, H, { 'weapon_flashlight', 3 }, K('000' .. i)) ok(x == (i < 3 and 'wrong_pin' or 'card_blocked'), 'Versuch ' .. i .. tostring(x)) end at(2, M) err('gesperrt auch ohne PIN', 'card_blocked', buy(2, M, { 'snack', 1 }, K()))
-- Karte ohne Deckung
FX.con:execute('UPDATE bank_accounts SET failed=0') FX.con:execute('UPDATE characters SET bank=2 WHERE id=' .. c1) err('leer', 'insufficient_funds', buy(2, M, { 'snack', 1 }, K())) eq(status(), 'cancelled', 'zu') FX.con:execute('UPDATE characters SET bank=4871 WHERE id=' .. c1)
-- Doppelklick
cash = money(2, 'cash') local before = n(2, 'snack') local a = { { name = 'snack', count = 1 } } FX.net(2, 'rp_core:cb:request:rp_shops:buy', 'a', M, a, { method = 'cash' }) FX.net(2, 'rp_core:cb:request:rp_shops:buy', 'b', M, a, { method = 'cash' }) FX.run(500) eq(money(2, 'cash'), cash - 3, 'einmal') eq(n(2, 'snack'), before + 1, 'einmal Ware')
-- Verbindungsabbruch zu jedem Zeitpunkt: Geld und Ware passen immer zusammen
join(1) play(1) local function water(id) local d = sql("SELECT data d FROM inventories WHERE id='char:" .. id .. "'").d local t = 0 for c in d:gmatch('{[^{}]*}[^{}]*}') do if c:find('"lighter"', 1, true) then t = t + 1 end end return select(2, d:gsub('"lighter"', '')) end
local seen = {} for cut = 0, 60, 3 do for _, m in ipairs { 'cash', 'card' } do at(2, M) local sum, l = db(c1, 'bank') + db(c2, 'cash'), water(c2)
  FX.net(2, 'rp_core:cb:request:rp_shops:buy', 'z', M, { { name = 'lighter', count = 1 } }, m == 'cash' and { method = 'cash' } or K()) FX.run(cut) leave(2) FX.run(500) local paid, got = sum - db(c1, 'bank') - db(c2, 'cash'), water(c2) - l
  eq(paid, got * 3, 'Abbruch ' .. m .. cut) eq(open_(), 0, 'nichts offen ' .. cut) seen[status()] = true join(2) play(2) root = inv.Inv.players[2] ex('RemoveItem', 2, 'lighter', n(2, 'lighter')) FX.run(200) end end
ok(seen.done and seen.refunded, 'beide Ausgänge kamen vor')
-- Inventar füllt sich während der Zahlung
at(2, M) cash = money(2, 'cash') root = inv.Inv.players[2] local kept = {} FX.net(2, 'rp_core:cb:request:rp_shops:buy', 'y', M, { { name = 'sandwich', count = 1 } }, { method = 'cash' }) FX.run(7) for i = 1, 20 do kept[i] = root.equip.bag.items[i] or false root.equip.bag.items[i] = root.equip.bag.items[i] or inv.Inv.newItem('ducttape', 5) end for i = 1, 20 do if root.equip.bag.items[i].name == 'sandwich' then root.equip.bag.items[i] = inv.Inv.newItem('ducttape', 5) end end FX.run(500) eq(status(), 'refunded', 'zurück') eq(money(2, 'cash'), cash, 'Geld da')
for i = 1, 20 do root.equip.bag.items[i] = nil end
-- Datenbank fällt aus: beim Zahlen und beim Erstatten
FX.net(2, 'rp_core:cb:request:rp_shops:buy', 'x', M, { { name = 'water', count = 1 } }, { method = 'cash' }) FX.run(2) FX.dbFail = true FX.run(300) FX.dbFail = false eq(open_() + (status() == 'done' and 1 or 0), 1, 'unklar oder fertig') rest() eq(open_(), 0, 'geklärt') eq(money(2, 'cash'), db(c2, 'cash'), 'Speicher')
-- Absturz nach der Zahlung: neuer Start erstattet genau einmal
local p0 = db(c2, 'cash') ok(core('RemoveMoney', 2, 'cash', 9, 'Einkauf #9000: Test'), 'x') FX.con:execute(("INSERT INTO shop_orders (id,character_id,payer_id,account,shop,total,items) VALUES (9000,%d,%d,'cash','%s',9,'[]')"):format(c2, c2, M)) rest() eq(db(c2, 'cash'), p0, 'erstattet') eq(status(), 'refunded', 'Status') FX.con:execute("UPDATE shop_orders SET status='open' WHERE id=9000") rest() eq(db(c2, 'cash'), p0, 'nur einmal') eq(open_(), 0, 'zu')
FX.con:execute(("INSERT INTO shop_orders (id,character_id,payer_id,account,shop,total,items) VALUES (9001,%d,%d,'cash','%s',9,'[]')"):format(c2, c2, M)) rest() eq(status(), 'cancelled', 'nie bezahlt') eq(db(c2, 'cash'), p0, 'nichts geschenkt')
-- geschlossen, tot, Fahrzeug
at(2, M) ok(FX.exportsOf.rp_shops.SetShopOpen(M, false), 'zu') err('zu', 'closed', ask(2, 'rp_shops:open', M)) FX.exportsOf.rp_shops.SetShopOpen(M, true) FX.players[2].health = 0 err('tot', 'too_far', ask(2, 'rp_shops:open', M)) FX.players[2].health = 200
for _, c in ipairs { c1, c2 } do for _, a in ipairs { 'cash', 'bank' } do eq(money(c == c1 and 1 or 2, a), db(c, a), 'Speicher ' .. a) end end
eq(FX.errors or 0, 0, 'Skriptfehler') print('OK Läden', pass)
