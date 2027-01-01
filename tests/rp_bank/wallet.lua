-- Portemonnaie voll (Ausweis, Führerschein, Karte): fremde Karte landet in der Hosentasche und geht am Automaten
dofile 'vehicles_env.lua' FX.quiet = true for _, t in ipairs { 'bank_accounts', 'dealer_orders' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end dropTables() boot() join(1) play(1)
assert(ex('AddItem', 1, 'driver_license', 1, { name = 'A' })) assert(ex('AddItem', 1, 'bank_card', 1, { card = 'a' })) assert(ex('AddItem', 1, 'bank_card', 1, { card = 'b' }))
local v = view(1) assert(v.wallet.slots == 3 and #v.wallet.items == 3) assert(find(v, 'pockets', 'bank_card').meta.card == 'b') assert(#ex('GetItems', 1, 'bank_card') == 2) print 'OK Portemonnaie'
