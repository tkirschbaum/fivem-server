-- Bank-Server gegen echte MariaDB. Ausführen wie tests/rp_vehicles (README dort), Dateien liegen im selben Ordner.
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
for _, t in ipairs { 'bank_accounts', 'dealer_orders' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end dropTables() boot()
local FILES = { 'rp_core/import.lua','rp_bank/shared/config.lua','rp_bank/server/accounts.lua','rp_bank/server/main.lua','rp_bank/server/api.lua' }
join(3) local c3 = play(3) -- war schon vor der Bank da
local B = FX.resource('rp_bank', FILES) FX.run(1500)
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function at(src, p) FX.players[src].coords = { x = p.x, y = p.y, z = p.z } end
local function db(id, a) return tonumber(sql('SELECT ' .. (a or 'bank') .. ' n FROM characters WHERE id=' .. id).n) end
local function total() return tonumber(sql('SELECT SUM(bank+cash) n FROM characters').n) end
local function A(n, ...) return ask(n, ...) end
local function bex(name, ...) local r local a = table.pack(...) CreateT(function() r = table.pack(FX.exportsOf.rp_bank[name](table.unpack(a, 1, a.n))) end) for _ = 1, 500 do if r then break end FX.run(10) end return table.unpack(r, 1, r.n) end
local acc3 = ok(bex('GetAccount', c3), 'alter Charakter hat Konto')
join(1) local c1 = play(1) join(2) local c2 = play(2)
eq(tonumber(sql('SELECT COUNT(*) n FROM bank_accounts').n), 3, 'Konten von selbst')
local S, ATM = B.Config.Branches[1], { x = 500.0, y = 500.0, z = 30.0 }
at(1, { x = 0, y = 0, z = 0 }) err('zu weit', 'too_far', A(1, 'rp_bank:open')) err('zu weit 2', 'too_far', A(1, 'rp_bank:withdraw', 5)) at(1, S) at(2, S)
local o = ok(A(1, 'rp_bank:open'), 'offen') eq(o.bank, 5000, 'Stand') eq(o.cash, 500, 'bar') eq(o.card.exists, false, 'keine Karte') eq(o.card.price, 0, 'frei') eq(#o.history, 1, 'Startguthaben')
FX.players[1].bucket = 7 err('andere Welt', 'too_far', A(1, 'rp_bank:open')) FX.players[1].bucket = 0
-- Abheben, einzahlen, Unsinn
local r, s = A(1, 'rp_bank:withdraw', 200.0) ok(r, 'abheben') eq(s.bank, 4800, 'Bank') eq(s.cash, 700, 'bar') r, s = A(1, 'rp_bank:deposit', 700) eq(s.bank, 5500, 'ein') eq(s.cash, 0, 'leer')
for _, v in ipairs { -5, 0, 1.5, 'x', {}, 1e300, 0/0, true } do err('Unsinn ' .. tostring(v), 'invalid_amount', A(1, 'rp_bank:withdraw', v)) err('Unsinn', 'invalid_amount', A(1, 'rp_bank:deposit', v)) end
err('zu viel', 'insufficient_funds', A(1, 'rp_bank:withdraw', 5501)) err('zu viel bar', 'insufficient_funds', A(1, 'rp_bank:deposit', 1))
-- Doppelklick
FX.net(1, 'rp_core:cb:request:rp_bank:withdraw', 'a', 3000) FX.net(1, 'rp_core:cb:request:rp_bank:withdraw', 'b', 3000) FX.run(500) eq(core('GetMoney', 1, 'bank'), 2500, 'einmal')
A(1, 'rp_bank:deposit', 3000)
-- Überweisen, auch offline
local n1, n2 = bex('GetAccount', c1).number, bex('GetAccount', c2).number
eq(A(1, 'rp_bank:recipient', n2).name, 'Max Muster', 'Name') err('eigene', 'same_character', A(1, 'rp_bank:recipient', n1)) err('falsch', 'account_not_found', A(1, 'rp_bank:recipient', 5)) err('Tabelle', 'account_not_found', A(1, 'rp_bank:recipient', {}))
r, s = A(1, 'rp_bank:transfer', n2, 1000, 'Miete für Jänner') ok(r, 'überwiesen') eq(s.bank, 4500, 'weg') eq(s.history[1].text, 'Überweisung an Max Muster', 'Text') eq(s.history[1].purpose, 'Miete für Jänner', 'Zweck')
o = A(2, 'rp_bank:open') eq(o.bank, 6000, 'da') eq(o.history[1].text, 'Überweisung von Max Muster', 'Text 2') eq(o.history[1].delta, 1000, 'plus')
leave(2) ok(A(1, 'rp_bank:transfer', n2, 500), 'offline') eq(db(c2), 6500, 'offline da') err('an sich', 'same_character', A(1, 'rp_bank:transfer', n1, 5)) err('Zweck', 'invalid_purpose', A(1, 'rp_bank:transfer', n2, 5, ('ä'):rep(31))) err('minus', 'invalid_amount', A(1, 'rp_bank:transfer', n2, -5)) err('Zweck Typ', 'invalid_purpose', A(1, 'rp_bank:transfer', n2, 5, {}))
ok(A(1, 'rp_bank:transfer', n2, 1, ('ä'):rep(30)), 'langer Zweck') ok(A(1, 'rp_bank:transfer', n2, 1, "'; DROP TABLE x; --\n"), 'Zeichen') join(2) play(2)
-- Karte
at(1, S) err('ohne Karte', 'no_card', A(1, 'rp_bank:atm')) err('PIN ohne Karte', 'no_card', A(1, 'rp_bank:pin', '1234')) for _, p in ipairs { '123', 'abcd', 1234, '12345' } do err('PIN', 'invalid_pin', A(1, 'rp_bank:card', p)) end
local before = core('GetMoney', 1, 'bank') r, s = A(1, 'rp_bank:card', '1234') ok(r, 'Karte') eq(s.bank, before, 'kostenlos') ok(s.card.exists and s.card.held, 'da') eq(ex('GetItemCount', 1, 'bank_card'), 1, 'Item')
ok(find(A(1, 'rp_inventory:open'), 'wallet', 'bank_card'), 'im Portemonnaie') eq(sql('SELECT pin p FROM bank_accounts WHERE character_id=' .. c1).p:len(), 64, 'PIN nicht lesbar')
err('nicht benutzbar', 'not_usable', act(1, 'use', { from = P('wallet', find(view(1), 'wallet', 'bank_card')) }))
-- Automat
at(1, ATM) at(2, ATM) local cards = A(1, 'rp_bank:atm') eq(#cards, 1, 'eine') local id = cards[1].id eq(cards[1].card, nil, 'Geheimnis bleibt')
err('ohne PIN', 'logged_out', A(1, 'rp_bank:atmWithdraw', 5)) err('PIN falsch', 'wrong_pin', A(1, 'rp_bank:login', id, '0000')) o = ok(A(1, 'rp_bank:login', id, '1234'), 'rein') eq(o.left, 20000, 'Limit') eq(tonumber(sql('SELECT failed n FROM bank_accounts WHERE character_id=' .. c1).n), 0, 'zurückgesetzt')
r, s = A(1, 'rp_bank:atmWithdraw', 300) ok(r, 'ab') eq(s.left, 19700, 'Rest') eq(s.bank, before - 300, 'Stand') eq(core('GetMoney', 1, 'cash'), 300, 'bar')
core('AddMoney', 1, 'bank', 100000, 'Test') err('Limit', 'over_limit', A(1, 'rp_bank:atmWithdraw', 19701))
at(1, { x = 510, y = 500, z = 30 }) err('weggegangen', 'logged_out', A(1, 'rp_bank:atmWithdraw', 5)) at(1, ATM) FX.net(1, 'rp_bank:server:atmClosed') err('zu', 'logged_out', A(1, 'rp_bank:atmWithdraw', 5))
-- Karte weitergeben: der andere hebt ab, auch wenn der Besitzer weg ist
local meta = ex('GetItems', 1, 'bank_card')[1].meta local function give(to) ok(ex('AddItem', to, 'bank_card', 1, meta), 'gegeben') return ex('GetItems', to, 'bank_card')[1].id end
local id2 = give(2) ok(A(1, 'rp_bank:login', id, '1234'), 'Besitzer') ok(A(2, 'rp_bank:login', id2, '1234'), 'Dieb')
local sum, l1 = total(), db(c1)
FX.net(1, 'rp_core:cb:request:rp_bank:atmWithdraw', 'x', 15000) FX.net(2, 'rp_core:cb:request:rp_bank:atmWithdraw', 'y', 15000) FX.run(1000) eq(l1 - db(c1), 15000, 'Limit gilt gemeinsam') eq(total(), sum, 'Summe')
ok(ex('RemoveItemById', 1, id), 'Karte weg') err('Karte weg', 'no_card', A(1, 'rp_bank:atmWithdraw', 5)) leave(1) l1 = db(c2, 'cash') ok(A(2, 'rp_bank:atmWithdraw', 100), 'offline') eq(db(c2, 'cash'), l1 + 100, 'Bargeld') eq(total(), sum, 'Summe 2')
-- PIN raten sperrt, auch gleichzeitig
FX.net(2, 'rp_bank:server:atmClosed') err('1', 'wrong_pin', A(2, 'rp_bank:login', id2, '1111')) err('2', 'wrong_pin', A(2, 'rp_bank:login', id2, '1111')) err('3', 'card_blocked', A(2, 'rp_bank:login', id2, '1111')) err('richtig zu spät', 'card_blocked', A(2, 'rp_bank:login', id2, '1234'))
join(1) play(1) at(1, S) o = A(1, 'rp_bank:open') ok(o.card.blocked, 'gesperrt') eq(o.card.held, false, 'nicht dabei') ok(A(1, 'rp_bank:pin', '9999'), 'frei') err('alte PIN', 'wrong_pin', A(2, 'rp_bank:login', id2, '1234')) ok(A(2, 'rp_bank:login', id2, '9999'), 'neue PIN')
-- Ersatzkarte kostet und sperrt die alte sofort
before = core('GetMoney', 1, 'bank') r, s = A(1, 'rp_bank:card', '5555') ok(r, 'Ersatz') eq(s.bank, before - 100, 'Preis') err('alte Karte', 'card_invalid', A(2, 'rp_bank:atmWithdraw', 5)) err('alte Karte 2', 'card_invalid', A(2, 'rp_bank:login', id2, '9999')) ok(A(1, 'rp_bank:card', '5555'), 'noch eine') eq(ex('GetItemCount', 1, 'bank_card'), 1, 'alte eingezogen')
-- Zahlung scheitert: keine gültige Karte, kein Geld weg
before = core('GetMoney', 1, 'bank') local real = FX.exportsOf.rp_core.RemoveMoney FX.exportsOf.rp_core.RemoveMoney = function() return false, 'database_error' end err('Zahlung', 'database_error', A(1, 'rp_bank:card', '5555')) FX.exportsOf.rp_core.RemoveMoney = real eq(ex('GetItemCount', 1, 'bank_card'), 0, 'keine') eq(core('GetMoney', 1, 'bank'), before, 'Geld da') eq(A(1, 'rp_bank:open').card.exists, false, 'keine 2')
core('RemoveMoney', 1, 'bank', before - 50, 'Test') err('pleite', 'insufficient_funds', A(1, 'rp_bank:card', '5555')) core('AddMoney', 1, 'bank', 20000, 'Test') ok(A(1, 'rp_bank:card', '5555'), 'wieder')
-- Verbindungsabbruch bei jedem Zwischenschritt
sum = total()
for cut = 0, 60, 4 do for _, q in ipairs { { 'withdraw', 7 }, { 'deposit', 3 }, { 'transfer', n2, 5, 'x' } } do
  at(1, S) FX.net(1, 'rp_core:cb:request:rp_bank:' .. q[1], 'c', table.unpack(q, 2)) FX.run(cut) leave(1) eq(total(), sum, q[1] .. ' Abbruch ' .. cut) join(1) play(1) eq(core('GetMoney', 1, 'bank'), db(c1), 'Speicher') eq(core('GetMoney', 2, 'bank'), db(c2), 'Speicher 2')
end end
-- Konto deckungsgleich mit dem Protokoll
for _, c in ipairs { c1, c2, c3 } do for _, a in ipairs { 'bank', 'cash' } do eq(tonumber(sql(("SELECT SUM(delta) n FROM money_log WHERE character_id=%d AND account='%s'"):format(c, a)).n), db(c, a), 'Protokoll') end end
-- Schnittstelle
at(1, { x = 0, y = 0, z = 0 }) eq(bex('FindAccount', n1).characterId, c1, 'FindAccount') ok(bex('Transfer', c1, n2, 10, 'Handy'), 'Transfer') eq(bex('GetHistory', c1, 3)[1].purpose, 'Handy', 'History') eq(#bex('GetHistory', c1, 3), 3, 'Anzahl')
FX.con:execute('UPDATE characters SET deleted_at=NOW() WHERE id=' .. c3) err('gelöscht', 'account_not_found', bex('Transfer', c1, acc3.number, 10))
at(1, S) FX.dbFail = true ok(not A(1, 'rp_bank:withdraw', 5), 'DB weg') FX.dbFail = false eq(core('GetMoney', 1, 'bank'), db(c1), 'nach Fehler')
eq(FX.errors or 0, 0, 'Skriptfehler') print('OK Bank', pass)
