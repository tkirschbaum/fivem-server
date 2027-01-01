-- Händler-Server gegen echte MariaDB. Ausführen wie tests/rp_vehicles (README dort).
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
FX.con:execute('DROP TABLE IF EXISTS dealer_orders') dropTables()
FX.over.SetEntityRoutingBucket = function(e, b) W.cars[e].bucket = b end
FX.over.SetEntityCoords = function(ped, x, y, z) FX.players[ped - 100].coords = { x = x, y = y, z = z } end
boot() startVehicles()
local FILES = { 'rp_core/import.lua','rp_dealer/shared/config.lua','rp_dealer/shared/prices.lua','rp_dealer/server/orders.lua','rp_dealer/server/testdrive.lua','rp_dealer/server/main.lua' }
local d = FX.resource('rp_dealer', FILES) FX.run(1500)
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
join(1) local c1 = play(1) join(2) local c2 = play(2)
local D = d.Config.Desk
local function at(src, p) FX.players[src].coords = { x = p.x, y = p.y, z = p.z } end
local function bank(src) return core('GetMoney', src or 1, 'bank') end
local function cars(c) return tonumber(sql('SELECT COUNT(*) n FROM vehicles WHERE deleted_at IS NULL AND character_id=' .. (c or c1)).n) end
local function last() return sql('SELECT * FROM dealer_orders ORDER BY id DESC LIMIT 1') end
local function age() sql('UPDATE dealer_orders SET created_at = NOW() - INTERVAL 5 MINUTE') end
local function settle() age() FX.run(61000) end
err('zu weit', 'too_far', ask(1, 'rp_dealer:open')) at(1, D) at(2, D)
local o = ok(ask(1, 'rp_dealer:open'), 'open') eq(#o.models, 90, 'Modelle') eq(#o.own, 0, 'leer')
for m in pairs(d.Prices) do ok(veh.Catalog[m], 'Preis ohne Modell ' .. m) end for m in pairs(veh.Catalog) do ok(d.Prices[m], 'Modell ohne Preis ' .. m) end
-- Ablehnen kostet nichts
err('pleite', 'insufficient_funds', ask(1, 'rp_dealer:buy', 'adder', 111, 'bank')) eq(last().status, 'cancelled', 'storniert')
err('Modell', 'not_sold_here', ask(1, 'rp_dealer:buy', 'police', 111, 'bank')) err('Farbe', 'invalid', ask(1, 'rp_dealer:buy', 'asea', 9999, 'bank')) err('Konto', 'invalid_account', ask(1, 'rp_dealer:buy', 'asea', 111, 'x'))
err('Tabelle', 'not_sold_here', ask(1, 'rp_dealer:buy', {}, 111, 'bank')) eq(bank(), 5000, 'Geld da') eq(cars(), 0, 'kein Auto')
-- Kauf, doppelt geklickt
FX.net(1, 'rp_core:cb:request:rp_dealer:buy', 'a', 'faggio2', 27, 'bank') FX.net(1, 'rp_core:cb:request:rp_dealer:buy', 'b', 'faggio2', 27, 'bank') FX.run(1000)
eq(bank(), 3800, 'einmal bezahlt') eq(cars(), 1, 'ein Auto') local first = last() eq(first.status, 'done', 'fertig') local id = tonumber(first.vehicle_id)
local car, n = carOf(id) eq(n, 1, 'steht draußen') eq(vex('GetVehicle', id).props.color1, 27, 'Farbe') eq(vex('GetVehicle', id).state, 'world', 'world') ok(vex('HasKey', id, 1), 'Schlüssel')
-- Alle Plätze belegt: bleibt in der Garage
for _, s in ipairs(d.Config.Delivery) do W.nextId = W.nextId + 1 W.cars[W.nextId] = { coords = FX.copy(s), h = 0, state = {}, npc = true } end
local r = ok(ask(1, 'rp_dealer:buy', 'faggio2', 4, 'bank'), 'Kauf 2') eq(r.position, nil, 'kein Platz') ok(r.key, 'Schlüssel') eq(vex('GetVehicle', tonumber(last().vehicle_id)).state, 'garage', 'Garage')
eq(bank(), 2600, 'bezahlt') for k, c in pairs(W.cars) do if c.npc then W.cars[k] = nil end end
-- Verbindungsabbruch bei jedem Zwischenschritt: nie Geld ohne Auto oder Auto ohne Geld
for cut = 0, 60, 3 do
  local money, count = tonumber(sql('SELECT bank FROM characters WHERE id=' .. c2).bank), cars(c2)
  if money < 1200 then core('AddMoney', 2, 'bank', 50000, 'Test') money = money + 50000 end
  FX.net(2, 'rp_core:cb:request:rp_dealer:buy', 'c' .. cut, 'faggio2', 0, 'bank') FX.run(cut) leave(2) FX.run(2000) settle()
  local paid, got = (money - tonumber(sql('SELECT bank FROM characters WHERE id=' .. c2).bank)) / 1200, cars(c2) - count
  eq(paid, got, 'Abbruch nach ' .. cut .. ' ms') ok(got <= 1, 'höchstens eins')
  join(2) play(2) at(2, D)
end
eq(tonumber(sql("SELECT COUNT(*) n FROM dealer_orders WHERE status='open'").n), 0, 'nichts offen')
-- Anlegen scheitert nach der Zahlung: wird nachgeliefert, genau einmal
local real = FX.exportsOf.rp_vehicles.CreateVehicle FX.exportsOf.rp_vehicles.CreateVehicle = function() return false, 'database_error' end
local count = cars() err('Lieferung offen', 'delivery_pending', ask(1, 'rp_dealer:buy', 'faggio2', 0, 'bank')) eq(bank(), 1400, 'bezahlt') eq(cars(), count, 'noch keins') settle() eq(last().status, 'open', 'bleibt offen')
FX.exportsOf.rp_vehicles.CreateVehicle = real settle() eq(cars(), count + 1, 'nachgeliefert') eq(last().status, 'done', 'zu') settle() eq(cars(), count + 1, 'nur einmal')
-- Serverabsturz: Auftrag offen, Auto schon da oder nur bezahlt oder gar nicht bezahlt
sql("UPDATE dealer_orders SET status='open' ORDER BY id DESC LIMIT 1") settle() eq(cars(), count + 1, 'kein zweites') eq(last().status, 'done', 'gefunden')
FX.con:execute("INSERT INTO dealer_orders (kind,character_id,model,plate,amount,data) VALUES ('buy'," .. c1 .. ",'faggio2','99ZZZ999',1200,'{}')") settle() eq(last().status, 'cancelled', 'unbezahlt') eq(cars(), count + 1, 'unbezahlt ohne Auto')
-- #1 darf nicht zu #1x passen
eq(tonumber(sql("SELECT COUNT(*) n FROM money_log WHERE reason LIKE 'Autokauf #2:%'").n) <= 1, true, 'eindeutig')
-- Verkauf
applyAll() at(1, D) o = ask(1, 'rp_dealer:open') eq(#o.own, 1, 'nur was draußen steht') eq(o.own[1].price, 600, 'halber Preis')
err('fremd', 'not_owner', ask(2, 'rp_dealer:sell', id, 600)) err('Preis', 'price_changed', ask(1, 'rp_dealer:sell', id, 99999)) err('Unsinn', 'not_owner', ask(1, 'rp_dealer:sell', {}, 1))
W.cars[car].engine, W.cars[car].body = 500, 900 FX.run(6000) o = ask(1, 'rp_dealer:open') eq(o.own[1].price, 420, 'Schaden')
FX.players[2].vehicle = car err('besetzt', 'occupied', ask(1, 'rp_dealer:sell', id, 420)) FX.players[2].vehicle = nil
local before, keys = bank(), ex('GetItemCount', 1, 'keys') ok(ask(1, 'rp_dealer:sell', id, 420), 'verkauft') eq(bank(), before + 420, 'Geld') eq(ex('GetItemCount', 1, 'keys'), keys - 1, 'Schlüssel weg') ok(not W.cars[car], 'Auto weg') err('zweimal', 'not_owner', ask(1, 'rp_dealer:sell', id, 420))
-- Abbruch beim Verkauf bei jedem Zwischenschritt
for cut = 0, 45, 3 do
  local vid = vex('CreateVehicle', c2, 'faggio2') ok(vex('Release', vid, { pos = D, spots = d.Config.Delivery }), 'Release') FX.run(500) applyAll()
  local money, count = tonumber(sql('SELECT bank FROM characters WHERE id=' .. c2).bank), cars(c2)
  FX.net(2, 'rp_core:cb:request:rp_dealer:sell', 'v' .. cut, vid, 600) FX.run(cut) leave(2) FX.run(2000) join(2) play(2) at(2, D) settle() FX.run(61000)
  eq((tonumber(sql('SELECT bank FROM characters WHERE id=' .. c2).bank) - money) / 600, count - cars(c2), 'Verkauf Abbruch ' .. cut)
  if vex('GetVehicle', vid) then vex('DeleteVehicle', vid) end
end
-- Gutschrift scheitert: später, genau einmal
local vid = vex('CreateVehicle', c1, 'faggio2') vex('Release', vid, { pos = D, spots = d.Config.Delivery }) applyAll() before = bank()
local add = FX.exportsOf.rp_core.AddMoney FX.exportsOf.rp_core.AddMoney = function() return false, 'database_error' end
err('Geld später', 'payment_pending', ask(1, 'rp_dealer:sell', vid, 600)) FX.exportsOf.rp_core.AddMoney = add settle() eq(bank(), before + 600, 'nachgezahlt') settle() eq(bank(), before + 600, 'einmal')
-- Probefahrt
local function sit(src, e) FX.players[src].vehicle, FX.players[src].driving = e, true end
local function testCar() for e, c in pairs(W.cars) do if c.bucket then return e end end end
at(1, D) ok(ask(1, 'rp_dealer:test', 'adder', 27), 'Probefahrt') eq(FX.players[1].bucket, 50001, 'eigene Welt') local t = testCar() eq(W.cars[t].bucket, 50001, 'Auto dort') err('Kauf dabei', 'busy', ask(1, 'rp_dealer:buy', 'asea', 0, 'bank'))
sit(1, t) FX.run(80000) ok(testCar(), 'läuft') FX.run(20000) ok(not testCar(), 'Zeit um') eq(FX.players[1].bucket, 0, 'zurück') eq(FX.players[1].coords.x, D.x, 'am Tresen')
ok(ask(1, 'rp_dealer:test', 'bati', 27), 'Motorrad') t = testCar() eq(W.cars[t].kind, 'bike', 'Typ') sit(1, t) FX.run(1000) W.cars[t].coords = { x = 900.0, y = 0.0, z = 0.0 } FX.players[1].vehicle = nil FX.run(3000) ok(not testCar(), 'ausgestiegen') eq(FX.players[1].bucket, 0, 'zurück 2')
ok(ask(1, 'rp_dealer:test', 'bati', 27), '3') FX.run(30000) ok(not testCar(), 'nie eingestiegen') eq(FX.players[1].bucket, 0, 'zurück 3')
ok(ask(1, 'rp_dealer:test', 'bati', 27), '4') t = testCar() sit(1, t) W.cars[t].coords = { x = 900.0, y = 0.0, z = 0.0 } FX.run(5000) leave(1) FX.run(1500) ok(not testCar(), 'weg nach Trennung') ok(not sql('SELECT position p FROM characters WHERE id=' .. c1).p:find('900'), 'Position bleibt')
join(1) play(1) at(1, D) W.failSpawn = true err('Spawn', 'spawn_failed', ask(1, 'rp_dealer:test', 'bati', 27)) eq(FX.players[1].bucket, 0, 'zurück 5') W.failSpawn = false
eq(FX.errors or 0, 0, 'Skriptfehler') print('OK Händler', pass)
