-- rp_core 1.1.0: TransferBetween, auch mit Charakteren, die nicht im Spiel sind
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT' FX.con:execute('DROP TABLE IF EXISTS bank_accounts') FX.con:execute('DROP TABLE IF EXISTS dealer_orders') dropTables() boot()
local pass = 0
local function eq(a, b, m) if a ~= b then print('FEHLT ' .. m, a, b, debug.traceback()) os.exit(1) end pass = pass + 1 end
local function db(id, a) return tonumber(sql('SELECT ' .. (a or 'bank') .. ' n FROM characters WHERE id=' .. id).n) end
local function T(...) return core('TransferBetween', ...) end
join(1) local a = play(1) join(2) local b = play(2)
eq(T(a, 'bank', b, 'bank', 100, 'raus', 'rein'), true, 'online') eq(core('GetMoney', 2, 'bank'), 5100, 'Speicher') eq(db(b), 5100, 'DB')
eq(sql('SELECT reason r FROM money_log WHERE character_id=' .. b .. ' ORDER BY id DESC LIMIT 1').r, 'rein', 'Grund')
leave(2) eq(T(a, 'bank', b, 'bank', 100, 'x'), true, 'offline') eq(db(b), 5200, 'DB') eq(db(a), 4800, 'DB a')
eq(T(b, 'bank', a, 'cash', 200, 'Karte'), true, 'von offline') eq(core('GetMoney', 1, 'cash'), 700, 'bar') eq(db(b), 5000, 'b')
eq(T(a, 'bank', a, 'cash', 50, 'x'), true, 'selbst') eq(core('GetMoney', 1, 'bank'), 4750, 'selbst bank')
eq(select(2, T(a, 'bank', a, 'bank', 50, 'x')), 'same_character', 'gleich') eq(select(2, T(b, 'bank', a, 'bank', 5001, 'x')), 'insufficient_funds', 'pleite') eq(select(2, T(a, 'bank', 999, 'bank', 1, 'x')), 'character_not_found', 'fehlt')
eq(select(2, T(a, 'bank', b, 'bank', -5, 'x')), 'invalid_amount', 'minus') eq(select(2, T(a, 'bank', b, 'bank', 5, ('x'):rep(101))), 'invalid_reason', 'Grund')
FX.con:execute('UPDATE characters SET deleted_at=NOW() WHERE id=' .. b) eq(select(2, T(a, 'bank', b, 'bank', 1, 'x')), 'character_not_found', 'gelöscht') FX.con:execute('UPDATE characters SET deleted_at=NULL WHERE id=' .. b)
-- Empfänger lädt oder geht in jedem Moment: Speicher und Datenbank stimmen danach überein
local bg = function(...) local p = table.pack(...) CreateT(function() FX.exportsOf.rp_core.TransferBetween(table.unpack(p, 1, p.n)) end) end
for cut = 0, 60, 2 do
  local sum = db(a) + db(b)
  join(2) CreateT(function() FX.exportsOf.rp_core.SelectCharacter(2, b) end) FX.run(cut) bg(a, 'bank', b, 'bank', 7, 'x') bg(b, 'bank', a, 'bank', 3, 'y') FX.run(500)
  eq(core('GetMoney', 2, 'bank'), db(b), 'Laden ' .. cut) eq(core('GetMoney', 1, 'bank'), db(a), 'a') eq(db(a) + db(b), sum, 'Summe')
  bg(a, 'bank', b, 'bank', 7, 'x') bg(b, 'bank', a, 'bank', 3, 'y') FX.run(cut) leave(2) eq(core('GetMoney', 1, 'bank'), db(a), 'Gehen ' .. cut) eq(db(a) + db(b), sum, 'Summe 2')
end
eq(db(a), 4750 - 31 * 8, 'alle gebucht')
FX.dbFail = true eq(select(2, T(a, 'bank', b, 'bank', 1, 'x')), 'database_error', 'DB') FX.dbFail = false eq(core('GetMoney', 1, 'bank'), db(a), 'nach Fehler')
eq(FX.errors or 0, 0, 'Fehler') print('OK Core', pass)
