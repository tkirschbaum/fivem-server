-- Steinbruch und Erzankauf gegen echte MariaDB
dofile 'vehicles_env.lua' local KV = {} FX.over.SetResourceKvp = function(k, v) KV[k] = v end FX.over.GetResourceKvpString = function(k) return KV[k] end FX.quiet = not os.getenv 'LAUT'
for _, t in ipairs { 'shop_orders', 'bank_accounts', 'dealer_orders' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end dropTables() boot()
local G = FX.resource('rp_gathering', { 'rp_core/import.lua','rp_gathering/shared/config.lua','rp_gathering/server/main.lua','rp_gathering/server/work.lua','rp_gathering/server/prices.lua','rp_gathering/server/sale.lua' }) FX.run(500)
local GET = G.Prices.get G.Prices.get = function(_, e) return e.price end -- feste Preise, bis die Schwankung an der Reihe ist
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local Q, B, W = G.Config.Places[1], G.Config.Buyers[1], G.Config.Work.rock
local function at(src, p) FX.players[src].coords = { x = p.x + 1.5, y = p.y, z = p.z } end
local function n(src, name) return ex('GetItemCount', src, name) end
local ores = {} for _, e in ipairs(G.Config.Loot.ore) do ores[#ores + 1] = e.name end
local function total(src) local t = 0 for _, o in ipairs(ores) do t = t + n(src, o) end return t end
local function clear(src) for _, o in ipairs(ores) do if n(src, o) > 0 then ex('RemoveItem', src, o, n(src, o)) end end end
-- Jeder Fund hat Item, Bild und Preis
local price = {} for _, g in ipairs(B.goods) do price[g.name] = g.price end
for _, o in ipairs { 'pickaxe', 'bucket', table.unpack(ores) } do ok(inv.Items[o], o) local f = io.open('../rp_inventory/web/items/' .. o .. '.webp') ok(f, 'Bild ' .. o) f:close() end for _, o in ipairs(ores) do ok(price[o], 'Preis ' .. o) end
join(1) local c1 = play(1) join(2) play(2)
local function start(src, i) return ask(src, 'rp_gathering:start', 'quarry', i) end
local function clicks(d, off) local c = {} for i, h in ipairs(d.hits) do c[i] = { x = h.x, y = h.y, t = h.time + (off or 0) } end return c end
local function finish(src, c) return ask(src, 'rp_gathering:finish', c) end
local function mine(src, i, off) at(src, Q.points[i]) local d = ok(start(src, i), 'Start ' .. i) FX.run(17000) return finish(src, clicks(d, off)) end
-- Voraussetzungen
err('weit weg', 'too_far', start(1, 1)) at(1, Q.points[1]) err('falscher Fels', 'too_far', start(1, 9)) for _, x in ipairs { 0, 99, 1.5, 'a', {} } do err('Unsinn', 'too_far', start(1, x)) end err('Ort', 'too_far', ask(1, 'rp_gathering:start', 'x', 1)) err('nil', 'too_far', ask(1, 'rp_gathering:start'))
local _, e, t = start(1, 1) eq(e, 'missing', 'ohne Hacke') ok(t:find 'Spitzhacke', 'Text') ok(ex('AddItem', 1, 'pickaxe', 1), 'Hacke') _, e, t = start(1, 1) ok(t:find 'Kübel', 'ohne Kübel') ok(ex('AddItem', 1, 'bucket', 1), 'Kübel')
FX.players[1].health = 0 err('tot', 'too_far', start(1, 1)) FX.players[1].health = 200 FX.players[1].bucket = 7 err('anderer Bucket', 'too_far', start(1, 1)) FX.players[1].bucket = 0
-- Abbauen
local r = ok(mine(1, 1), 'Ergebnis') eq(r.count, 3, 'perfekt') eq(r.flawless, true, 'makellos') eq(total(1), 3, 'drei Funde')
local v = view(1) eq((function() local s = 0 for _, i in ipairs(v.bucket.items) do s = s + i.count end return s end)(), 3, 'liegen im Kübel') err('weg', 'resting', start(1, 1)) eq(#ask(1, 'rp_gathering:resting'), 1, 'Liste') eq(#ask(2, 'rp_gathering:resting'), 0, 'nur für ihn')
eq(mine(1, 2, 150).count, 2, 'nur gut') eq(mine(1, 2 + 1, 400).count, 0, 'daneben') eq(total(1), 5, 'Summe')
-- Betrug
at(1, Q.points[4]) local d = start(1, 4) FX.run(2000) err('zu schnell', 'cancelled', finish(1, clicks(d))) err('noch einmal', 'cancelled', finish(1, clicks(d))) d = start(1, 4) FX.run(60000) err('zu spät', 'cancelled', finish(1, clicks(d)))
d = start(1, 4) FX.run(17000) at(1, B) err('weggelaufen', 'too_far', finish(1, clicks(d))) at(1, Q.points[4]) d = start(1, 4) FX.run(17000) local c = clicks(d) for i = 1, 8 do c[i].x = c[i].x + 5 end eq(finish(1, c).count, 0, 'vorbei geklickt')
at(1, Q.points[5]) d = start(1, 5) FX.run(17000) eq(finish(1, { 0/0, { x = 0/0, y = 0/0, t = 0/0 }, { x = 'a' }, false, 5, { t = math.huge, x = 1, y = 1 } }).count, 0, 'Unsinn') at(1, Q.points[6]) start(1, 6) FX.run(17000) err('keine Liste', 'cancelled', finish(1, 5))
d = start(1, 6) FX.net(1, 'rp_gathering:server:cancel') FX.run(17000) err('abgebrochen', 'cancelled', finish(1, clicks(d))) ok(start(1, 6), 'danach wieder') FX.net(1, 'rp_gathering:server:cancel') eq(total(1), 5, 'nichts erschlichen')
d = start(1, 6) FX.run(17000) local pa = ex('GetItems', 1, 'pickaxe')[1] ex('RemoveItemById', 1, pa.id) err('Hacke weg', 'missing', finish(1, clicks(d))) ex('AddItem', 1, 'pickaxe', 1)
FX.run(200000) at(1, Q.points[1]) ok(start(1, 1), 'Fels wieder da') FX.net(1, 'rp_gathering:server:cancel')
-- Kübel
clear(1) ok(ex('AddItem', 1, 'coal', 15), 'Kohle') v = view(1) eq(#v.bucket.items, 2, 'zwei Stapel') eq(v.bucket.slots, 10, 'Plätze') err('zweiter Kübel', 'hands_full', ex('AddItem', 1, 'bucket', 1)) err('Paket', 'hands_full', ex('AddItem', 1, 'parcel', 1))
local water = find(v, 'bag', 'water') err('Wasser', 'not_for_bucket', act(1, 'move', { from = P('bag', water), to = { zone = 'bucket', slot = 9 } })) local coal = v.bucket.items[1] ok(act(1, 'move', { from = P('bucket', coal), to = { zone = 'bag', slot = 15 } }), 'Kohle in den Rucksack') eq(n(1, 'coal'), 15, 'gleich viel')
local b = find(view(1), 'pockets', 'bucket') ok(b, 'in den Händen') err('Kübel in Rucksack', 'only_hands', act(1, 'move', { from = P('pockets', b), to = { zone = 'bag', slot = 16 } })) err('nicht benutzbar', 'not_usable', act(1, 'use', { from = P('pockets', b) }))
local own = n(1, 'coal') ok(act(1, 'drop', { from = P('pockets', b) }), 'hinstellen') v = view(1) ok(not v.bucket, 'kein Kübel') eq(v.inner.name, 'bucket', 'Inhalt sichtbar') local inside = own - n(1, 'coal') ok(inside > 0, 'Kohle mit weg') err('Wasser hinein', 'not_for_bucket', act(1, 'move', { from = P('bag', find(v, 'bag', 'water')), to = { zone = 'inner', slot = 9, bag = v.inner.id } }))
ok(act(1, 'take', { from = { zone = 'other', slot = find(v, 'other', 'bucket').slot, id = find(v, 'other', 'bucket').id } }), 'aufheben') eq(n(1, 'coal'), own, 'alles wieder da') ok(act(1, 'sort', {}), 'sortieren') eq(n(1, 'coal'), own, 'nach Sortieren')
leave(1) join(1) play(1) eq(n(1, 'coal'), own, 'nach Neuverbinden') eq(#view(1).bucket.items > 0, true, 'Kübel gefüllt')
-- voll und zu schwer
at(1, Q.points[7]) for _ = 1, 30 do ex('AddItem', 1, 'iron_ore', 3) end err('zu schwer', 'too_heavy', start(1, 7)) ok(n(1, 'iron_ore') > 60, 'viel Erz passt: ' .. n(1, 'iron_ore'))
-- Verkauf
err('am Steinbruch', 'too_far', ask(1, 'rp_gathering:sell', 'foundry', { 'coal' }, G.Prices.stamp)) at(1, B) local o = ok(ask(1, 'rp_gathering:offer', 'foundry'), 'Angebot') eq(#o.goods, 7, 'Sorten') eq(o.goods[1].count, own, 'Kohle')
local cash, iron = core('GetMoney', 1, 'cash'), n(1, 'iron_ore') r = ok(ask(1, 'rp_gathering:sell', 'foundry', { 'coal', 'coal', 'water', 'x', 5 }, G.Prices.stamp), 'Kohle verkauft') eq(r.total, own * 4, 'Preis') eq(core('GetMoney', 1, 'cash'), cash + own * 4, 'bar') eq(n(1, 'coal'), 0, 'weg') eq(n(1, 'iron_ore'), iron, 'Eisen bleibt') ok(n(1, 'water') > 0, 'Wasser bleibt')
err('nichts', 'nothing', ask(1, 'rp_gathering:sell', 'foundry', { 'coal' }, G.Prices.stamp)) err('Unsinn', 'nothing', ask(1, 'rp_gathering:sell', 'foundry', 5, G.Prices.stamp)) err('Händler', 'too_far', ask(1, 'rp_gathering:sell', 'x', { 'coal' }, G.Prices.stamp))
-- Doppelklick, Datenbankfehler, Verbindungsabbruch
cash = core('GetMoney', 1, 'cash') FX.dbFail = true err('Datenbank weg', 'not_paid', ask(1, 'rp_gathering:sell', 'foundry', { 'iron_ore' }, G.Prices.stamp)) FX.dbFail = false eq(n(1, 'iron_ore'), iron, 'Ware zurück') eq(core('GetMoney', 1, 'cash'), cash, 'kein Geld') eq(tonumber(sql('SELECT cash n FROM characters WHERE id=' .. c1).n), cash, 'DB')
FX.net(1, 'rp_core:cb:request:rp_gathering:sell', 'a', 'foundry', { 'iron_ore' }, G.Prices.stamp) FX.net(1, 'rp_core:cb:request:rp_gathering:sell', 'b', 'foundry', { 'iron_ore' }, G.Prices.stamp) FX.run(500) eq(core('GetMoney', 1, 'cash'), cash + iron * 7, 'einmal bezahlt')
ok(ex('AddItem', 1, 'raw_diamond', 1), 'Diamant') cash = core('GetMoney', 1, 'cash') FX.net(1, 'rp_core:cb:request:rp_gathering:sell', 'c', 'foundry', { 'raw_diamond' }, G.Prices.stamp) leave(1) FX.run(500) eq(tonumber(sql('SELECT cash n FROM characters WHERE id=' .. c1).n), cash + 250, 'Geld trotz Abbruch')
-- Schwankende Preise
join(1) play(1) at(1, B) G.Prices.get = GET local lo, hi, last, jump, avg = {}, {}, {}, 0, {} for _, g in ipairs(B.goods) do lo[g.name], hi[g.name], avg[g.name] = 1e9, 0, 0 end
for _ = 1, 3000 do local stamp = G.Prices.stamp FX.run(1800000) eq(G.Prices.stamp, stamp + 1, 'Runde') for _, g in ipairs(B.goods) do local p = GET(B, g) ok(math.type(p) == 'integer' and p >= g.price * .7 and p <= g.price * 1.3, g.name .. ' ' .. p) lo[g.name], hi[g.name], avg[g.name] = math.min(lo[g.name], p), math.max(hi[g.name], p), avg[g.name] + p / 3000 if last[g.name] and g.price > 30 then jump = math.max(jump, math.abs(p - last[g.name]) / g.price) end last[g.name] = p end end
ok(jump <= .15 + 1 / 35, 'kleine Schritte ' .. jump) for _, g in ipairs(B.goods) do ok(math.abs(avg[g.name] / g.price - 1) < .04, 'Mittel ' .. g.name .. avg[g.name]) print(('  %s: %d bis %d $ (normal %d, Mittel %.1f)'):format(g.name, lo[g.name], hi[g.name], g.price, avg[g.name])) end eq(hi.raw_diamond, 325, 'Spitze') eq(lo.raw_diamond, 175, 'Tief')
ok(ex('AddItem', 1, 'gold_ore', 2), 'Gold') o = ask(1, 'rp_gathering:offer', 'foundry') local now = GET(B, B.goods[5]) eq(o.goods[5].price, now, 'angezeigt') eq(o.goods[5].normal, 35, 'normal') cash = core('GetMoney', 1, 'cash') FX.run(1800000) local r1, e1, neu = ask(1, 'rp_gathering:sell', 'foundry', { 'gold_ore' }, o.stamp) err('alte Preise', 'price_changed', r1, e1) eq(neu.stamp, G.Prices.stamp, 'neues Angebot') err('ohne Runde', 'price_changed', ask(1, 'rp_gathering:sell', 'foundry', { 'gold_ore' })) eq(n(1, 'gold_ore'), 2, 'nichts verkauft') eq(ask(1, 'rp_gathering:sell', 'foundry', { 'gold_ore' }, neu.stamp).total, neu.goods[5].price * 2, 'neuer Preis') eq(core('GetMoney', 1, 'cash'), cash + neu.goods[5].price * 2, 'bar')
-- Neustart behält den Stand, kaputter Stand schadet nicht
local function again() local x = FX.resource('rp_gathering', { 'rp_core/import.lua','rp_gathering/shared/config.lua','rp_gathering/server/prices.lua' }) FX.run(100) return x end local x = again() for _, g in ipairs(B.goods) do eq(x.Prices.get(B, g), GET(B, g), 'nach Neustart ' .. g.name) end
for _, bad in ipairs { 'kaputt', '5', '{"at":"x","offsets":5}', '{"at":0,"offsets":{"foundry:coal":99}}' } do KV.prices = bad x = again() for _, g in ipairs(B.goods) do local p = x.Prices.get(B, g) ok(p >= g.price * .7 and p <= g.price * 1.3, 'Stand ' .. bad) end end leave(1)
-- Ertrag: 20000 Funde, Mittelwert und Verteilung
math.randomseed(7) local sum, seen, k = 0, {}, 0 FX.handlers['rp_gathering:server:found'] = { { env = {}, fn = function(_, _, f) for name, a in pairs(f) do seen[name] = (seen[name] or 0) + a sum = sum + a * price[name] k = k + a end end } }
ex('AddItem', 2, 'pickaxe', 1) ex('AddItem', 2, 'bucket', 1) for round = 1, 150 do for i = 1, 14 do eq(mine(2, i, 150).count, 2, 'Runde') end clear(2) FX.run(180000) end
local mean = sum / k ok(mean > 11.3 and mean < 13.4, 'Mittelwert ' .. mean) ok(seen.coal > seen.iron_ore and seen.iron_ore > seen.copper_ore and seen.copper_ore > seen.silver_ore and seen.silver_ore > seen.gold_ore and seen.gold_ore > seen.raw_emerald and seen.raw_emerald > seen.raw_diamond, 'Seltenheit')
print(('Ertrag: %d Funde, %.2f $ im Schnitt, %d Diamanten'):format(k, mean, seen.raw_diamond))
eq(FX.errors or 0, 0, 'Skriptfehler') print('OK Steinbruch', pass)
