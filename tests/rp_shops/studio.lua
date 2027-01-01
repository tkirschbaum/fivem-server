-- Kleidungsladen und Friseur gegen echte MariaDB. Ausführen wie shops.lua.
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
for _, t in ipairs { 'shop_orders', 'bank_accounts', 'dealer_orders' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end dropTables() boot()
FX.resource('rp_bank', { 'rp_core/import.lua','rp_bank/shared/config.lua','rp_bank/server/accounts.lua','rp_bank/server/main.lua','rp_bank/server/api.lua' })
local S = FX.resource('rp_shops', { 'rp_core/import.lua','rp_shops/shared/config.lua','rp_shops/server/orders.lua','rp_shops/server/main.lua','rp_shops/server/studio.lua' }) FX.run(1500)
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local ids = {} for _, s in ipairs(S.Config.Shops) do ok(not ids[s.id] and S.Config.Types[s.type], s.id) ids[s.id] = true end
local function at(id) for _, s in ipairs(S.Config.Shops) do if s.id == id then FX.players[1].coords = { x = s.x + 1.5, y = s.y, z = s.z } end end end
local A = FX.exportsOf.rp_appearance
local function app(name, ...) local a, r = table.pack(...) CreateT(function() r = table.pack(A[name](table.unpack(a, 1, a.n))) end) for _ = 1, 200 do if r then break end FX.run(10) end return table.unpack(r, 1, r.n) end
local function deep(v) if type(v) ~= 'table' then return v end local r = {} for k, x in pairs(v) do r[k] = deep(x) end return r end
local C, B, CASH = 'clothes_textile', 'barber_davis', { method = 'cash' }
local function buy(id, look, total, pay) return ask(1, 'rp_shops:studioBuy', id, look, pay or CASH, total) end
local function status() return sql('SELECT status s FROM shop_orders ORDER BY id DESC LIMIT 1').s end
local start = { body = 'male', clothes = { top = { style = 3, texture = 0 }, undershirt = { style = 1, texture = 0 }, arms = { style = 1, texture = 0 }, legs = { style = 1, texture = 0 }, shoes = { style = 1, texture = 0 } } }
join(1) local id = play(1, start) FX.run(500) local root = inv.Inv.players[1]
local function cash() return core('GetMoney', 1, 'cash') end
local function tops() return #ex('GetItems', 1, 'top') end
err('weit weg', 'too_far', ask(1, 'rp_shops:studio', C)) at(C) err('kein Warenladen', 'invalid_cart', ask(1, 'rp_shops:open', C)) err('Warenkauf', 'invalid_cart', ask(1, 'rp_shops:buy', C, { { name = 'water', count = 1 } }, CASH))
local look = app('GetAppearance', 1) err('Editor zu', 'not_open', buy(C, look, 0))
ok(ask(1, 'rp_shops:studio', C), 'auf') err('nichts gewählt', 'empty_cart', buy(C, look, 0)) err('Unsinn', 'invalid_data', buy(C, 5, 0))
local w = deep(look) w.clothes.top = { style = 4, texture = 2 } err('gratis speichern', 'not_open', ask(1, 'rp_appearance:save', w)) err('falscher Preis', 'price_changed', buy(C, w, 1))
-- Kauf: neues Teil an, altes in der Tasche, Schummelteile bleiben weg
local c0 = cash() w.clothes.vest = { style = 11, texture = 1 } w.hair.style = 9 local r, got = buy(C, w, 120) ok(r, 'Kauf ' .. tostring(got)) eq(cash(), c0 - 120, 'bezahlt') eq(root.equip.top.meta.style, 4, 'an') eq(tops(), 2, 'altes Teil da') eq(got.clothes.top.style, 4, 'Antwort') eq(got.clothes.vest.style, 0, 'keine Weste') eq(got.hair.style, look.hair.style, 'keine Frisur') eq(status(), 'done', 'fertig')
FX.run(1000) local saved = app('GetAppearance', 1) eq(saved.clothes.top.style, 4, 'gespeichert') eq(saved.clothes.top.texture, 2, 'Farbe')
-- nur Unterhemd: kein zweites Oberteil
w = deep(saved) w.clothes.undershirt = { style = 9, texture = 0 } ok(buy(C, w, 30), 'Unterhemd') eq(tops(), 2, 'nicht verdoppelt') eq(root.equip.top.meta.undershirt.style, 9, 'am Oberteil')
-- Zubehör ohne Item, dann ausziehen
w = deep(app('GetAppearance', 1)) w.clothes.watch = { style = 2, texture = 0 } w.clothes.hat = { style = 4, texture = 0 } c0 = cash() w.clothes.legs = { style = 1, texture = 3 } r, got = buy(C, w, 250 + 40 + 90) err('zu wenig Geld', 'insufficient_funds', r, got) eq(cash(), c0, 'nichts weg') eq(app('GetAppearance', 1).clothes.watch.style, -1, 'keine Uhr')
core('AddMoney', 1, 'cash', 5000, 'Test') ok(buy(C, w, 380), 'drei Teile') FX.run(1000) eq(app('GetAppearance', 1).clothes.watch.style, 2, 'Uhr bleibt') ok(root.equip.hat, 'Hut') eq(#ex('GetItems', 1, 'legs'), 2, 'alte Hose')
w = deep(app('GetAppearance', 1)) w.clothes.hat = { style = -1, texture = 0 } c0 = cash() ok(buy(C, w, 0), 'ausziehen') eq(cash(), c0, 'kostenlos') ok(not root.equip.hat, 'Hut ab') eq(#ex('GetItems', 1, 'hat'), 1, 'Hut in der Tasche')
-- kein Platz: vor dem Bezahlen
w = deep(app('GetAppearance', 1)) w.clothes.shoes = { style = 7, texture = 0 } local keep = root.equip.bag.items root.equip.bag.items = {} for i = 1, 20 do root.equip.bag.items[i] = inv.Inv.newItem('ducttape', 5) end r, got = buy(C, w, 110) err('voll', 'no_space', r, got) eq(cash(), c0, 'nichts weg') root.equip.bag.items = keep
-- Tasche füllt sich während der Zahlung: Geld zurück, Kleidung wie vorher
FX.net(1, 'rp_core:cb:request:rp_shops:studioBuy', 'z', C, w, CASH, 110) local n = 0 while status() ~= 'open' and n < 40 do FX.run(1) n = n + 1 end for i = 1, 20 do if not keep[i] then keep[i] = inv.Inv.newItem('ducttape', 5) end end FX.run(1500) eq(status(), 'refunded', 'erstattet') eq(cash(), c0, 'Geld da') eq(app('GetAppearance', 1).clothes.shoes.style, 1, 'alte Schuhe') eq(root.equip.shoes.meta.style, 1, 'Item alt') for i = 1, 20 do if keep[i] and keep[i].name == 'ducttape' then keep[i] = nil end end
-- Verbindungsabbruch: Geld weg nur mit neuen Schuhen
local outcomes = {} for cut = 0, 48, 4 do
  at(C) ok(ask(1, 'rp_shops:studio', C), 'auf ' .. cut) w = deep(app('GetAppearance', 1)) local new = w.clothes.shoes.style == 7 and 8 or 7 w.clothes.shoes = { style = new, texture = 0 } local m = tonumber(sql('SELECT cash n FROM characters').n)
  FX.net(1, 'rp_core:cb:request:rp_shops:studioBuy', 'q', C, w, CASH, 110) FX.run(cut) leave(1) FX.run(500) local paid = m - tonumber(sql('SELECT cash n FROM characters').n)
  join(1) play(1) FX.run(1500) root = inv.Inv.players[1] eq(root.equip.shoes.meta.style == new, paid == 110, 'Abbruch ' .. cut .. ' ' .. paid) eq(app('GetAppearance', 1).clothes.shoes.style, root.equip.shoes.meta.style, 'Aussehen passt ' .. cut) outcomes[paid] = true
  for _, i in ipairs(ex('GetItems', 1, 'shoes')) do if i.id ~= root.equip.shoes.id then ex('RemoveItemById', 1, i.id) end end
end ok(outcomes[110] and outcomes[0], 'beide Ausgänge')
-- Friseur
at(B) ok(ask(1, 'rp_shops:studio', B), 'Friseur') err('anderer Laden', 'too_far', buy(C, w, 0)) w = deep(app('GetAppearance', 1)) w.hair = { style = 12, color = 5, highlight = 0 } w.overlays.beard = { style = 3, opacity = 0.8, color = 5 } w.clothes.top = { style = 9, texture = 0 } c0 = cash()
ok(buy(B, w, 100), 'Haarschnitt') eq(cash(), c0 - 100, 'bezahlt') look = app('GetAppearance', 1) eq(look.hair.style, 12, 'Frisur') eq(look.overlays.beard.style, 3, 'Bart') eq(look.clothes.top.style, 4, 'keine Kleidung')
FX.net(1, 'rp_appearance:server:closed') err('danach zu', 'not_open', buy(B, look, 0)) eq(FX.errors or 0, 0, 'Skriptfehler') print('OK Studio', pass)
