-- Loses Bargeld zählt beim Bezahlen mit. Ausführen wie tests/rp_vehicles (README dort).
dofile 'vehicles_env.lua' FX.quiet = true
for _, t in ipairs { 'shop_orders', 'bank_accounts', 'dealer_orders' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end dropTables() boot()
local function eq(a, b, m) if a ~= b then error(m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b), 2) end end
local function db(id, a) return tonumber(sql('SELECT ' .. a .. ' n FROM characters WHERE id=' .. id).n) end
local function total(src) return core('GetMoney', src, 'cash') end
local function wallet(src) return core('GetMoney', src, 'cash', true) end
local function loose(src) return ex('GetItemCount', src, 'cash') end
join(1) local c1 = play(1) join(2) local c2 = play(2)
eq(total(1), 500, 'Start')
-- 400 aus dem Portemonnaie nehmen und in den Rucksack legen
assert(act(1, 'cash', { amount = 400, mode = 'take' })) local v = view(1) local item = find(v, 'pockets', 'cash')
local free = 1 local used = {} for _, i in ipairs(v.bag.items) do used[i.slot] = true end while used[free] do free = free + 1 end
assert(act(1, 'move', { from = P('pockets', item), to = { zone = 'bag', slot = free } })) v = view(1)
eq(find(v, 'bag', 'cash').count, 400, 'im Rucksack') eq(v.wallet.cash, 100, 'Menü zeigt nur das Portemonnaie') eq(total(1), 500, 'Summe') eq(wallet(1), 100, 'Portemonnaie')
-- Zahlen: erst Portemonnaie, dann Rucksack; Ereignis meldet die Summe
FX.clientLog = {} assert(core('RemoveMoney', 1, 'cash', 50, 'Kauf')) eq(loose(1), 400, 'Rucksack unberührt')
assert(core('RemoveMoney', 1, 'cash', 250, 'Kauf')) eq(total(1), 200, 'Rest') eq(loose(1), 200, 'aus dem Rucksack') eq(wallet(1), 0, 'leer') eq(db(c1, 'cash'), 0, 'DB')
local last for _, e in ipairs(FX.clientLog) do if e.name == 'rp_core:client:moneyChanged' then last = e.args end end eq(last[2], 200, 'Ereignis')
local ok, err = core('RemoveMoney', 1, 'cash', 201, 'Kauf') eq(ok, false, 'zu viel') eq(err, 'insufficient_funds', 'Code') eq(loose(1), 200, 'nichts weg')
for _, bad in ipairs { 0, -5, 1.5 } do eq(select(2, core('RemoveMoney', 1, 'cash', bad, 'x')), 'invalid_amount', 'Betrag') end eq(select(2, core('RemoveMoney', 1, 'cash', 100, '')), 'invalid_reason', 'Grund') eq(loose(1), 200, 'nichts umgebucht')
-- Einzahlen, Übergeben, Überweisung per ID, Abbuchung per ID
assert(core('MoveMoney', 1, 'cash', 'bank', 50, 'Einzahlung')) eq(loose(1), 150, 'eingezahlt') eq(db(c1, 'bank'), 5050, 'Bank')
assert(core('TransferMoney', 1, 2, 'cash', 30, 'Übergabe')) eq(loose(1), 120, 'übergeben') eq(total(2), 530, 'erhalten')
assert(core('TransferBetween', c1, 'cash', c2, 'cash', 20, 'Taxi')) eq(loose(1), 100, 'Taxi') eq(total(2), 550, 'Fahrer')
assert(core('RemoveMoneyFrom', c1, 'cash', 10, 'x')) eq(loose(1), 90, 'per ID')
-- Datenbank weg: nichts verloren, nichts doppelt
FX.dbFail = true ok, err = core('RemoveMoney', 1, 'cash', 40, 'Kauf') eq(ok, false, 'Ausfall') eq(err, 'database_error', 'Code') FX.dbFail = false FX.run(1000) eq(total(1), 90, 'noch alles da')
-- Zwei Käufe gleichzeitig, zusammen mehr als da ist: genau einer klappt
local r = {} for i = 1, 2 do CreateT(function() r[i] = FX.exportsOf.rp_core.RemoveMoney(1, 'cash', 60, 'Kauf') end) end FX.run(2000)
eq((r[1] and 1 or 0) + (r[2] and 1 or 0), 1, 'einer') eq(total(1), 30, 'Rest')
-- Geld im Lager zählt nicht, mehr als ein Stapel geht
for _ = 1, 3 do assert(ex('AddItem', 1, 'cash', 833333)) end assert(core('RemoveMoney', 1, 'cash', 2400000, 'Auto')) eq(total(1), 100029, 'mehrere Stapel')
-- Neu anmelden
leave(1) join(1) play(1) eq(total(1), 100029, 'nach Anmelden') eq(loose(1), 100029, 'weiter lose')
-- Inventar nicht gestartet
FX.stopped = { rp_inventory = true } eq(total(1), wallet(1), 'ohne Inventar') FX.stopped = nil
eq(FX.errors, nil, 'Fehler') print 'OK Bargeld'
