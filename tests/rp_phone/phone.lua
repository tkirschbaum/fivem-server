-- Telefon und Sprache gegen echte MariaDB. Ausführen wie tests/rp_vehicles (README dort).
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
FX.con:execute("SET NAMES utf8mb4")
FX.over.SetConvarReplicated = function() end
for _, t in ipairs { 'phone_contacts','phone_messages','phone_calls','phones','bank_accounts','dealer_orders','shop_orders','weapon_licenses' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end dropTables() boot()
FX.resource('rp_bank', { 'rp_core/import.lua','rp_bank/shared/config.lua','rp_bank/server/accounts.lua','rp_bank/server/main.lua','rp_bank/server/api.lua' })
FX.resource('rp_voice', { 'rp_core/import.lua','rp_voice/server/main.lua' }) FX.run(1500)
join(3) local c3 = play(3) -- spielte schon, bevor es das Telefon gab
local F = { 'rp_core/import.lua','rp_phone/shared/config.lua' } for _, n in ipairs { 'database','phones','sessions','services','messages','calls','bank','main' } do F[#F+1] = 'rp_phone/server/' .. n .. '.lua' end
local T = FX.resource('rp_phone', F) FX.run(2000)
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function A(src, n, d) FX.run(800) return ask(src, 'rp_phone:' .. n, d) end
local function X(res, name, ...) local r local a = table.pack(...) CreateT(function() r = table.pack(FX.exportsOf[res][name](table.unpack(a, 1, a.n))) end) for _ = 1, 500 do if r then break end FX.run(10) end return table.unpack(r, 1, r.n) end
local function last(name, src) for i = #FX.clientLog, 1, -1 do local e = FX.clientLog[i] if e.name == name and e.src == src then return e.args[1], i end end end
local function clear() FX.clientLog = {} end
local function n(q) return tonumber(sql(q).n) end
local function phoneItem(src) return ex('GetItems', src, 'phone')[1] end
-- Nummern von selbst
ok(phoneItem(3).meta.number, 'alter Spieler hat Nummer')
join(1) local c1 = play(1) join(2) local c2 = play(2) FX.run(1000)
local n1, n2, n3 = phoneItem(1).meta.number, phoneItem(2).meta.number, phoneItem(3).meta.number
ok(n1 ~= n2 and n1 >= 100000 and n1 <= 999999, 'Nummern') eq(n('SELECT COUNT(*) n FROM phones'), 3, 'drei')
eq(X('rp_phone', 'GetNumber', 1), n1, 'GetNumber')
-- Ohne offenes Handy geht nichts
for _, name in ipairs { 'send','thread','calls','bankLogin','settings','code','saveContact','dial','refresh','unlock','clearCalls' } do err(name .. ' zu', 'no_phone', A(1, name, { to = n2, text = 'x' })) end
local d = ok(A(1, 'open'), 'offen') eq(d.number, n1, 'meine') eq(d.owner, 'Max Muster', 'Besitzer') eq(#d.threads, 0, 'leer') ok(A(2, 'open'), '2 offen')
-- Kontakte
err('Name', 'invalid_name', A(1, 'saveContact', { name = '  ', number = n2 })) err('Nr', 'invalid_number', A(1, 'saveContact', { name = 'a', number = 'x' })) err('eigene', 'own_number', A(1, 'saveContact', { name = 'a', number = n1 })) err('lang', 'invalid_name', A(1, 'saveContact', { name = ('ä'):rep(31), number = n2 }))
local list = ok(A(1, 'saveContact', { name = 'Jürgen Groß', number = n2 }), 'Kontakt') eq(list[1].name, 'Jürgen Groß', 'Umlaute') err('doppelt', 'contact_exists', A(1, 'saveContact', { name = 'b', number = n2 }))
local cid = list[1].id list = ok(A(1, 'saveContact', { id = cid, name = "O'Neil; DROP TABLE phones", number = n2 }), 'ändern') eq(#list, 1, 'einer')
A(2, 'deleteContact', { id = cid }) eq(#A(1, 'refresh').contacts, 1, 'fremder Kontakt sicher') ok(A(2, 'saveContact', { id = cid, name = 'Hack', number = n3 }), 'fremd') eq(A(1, 'refresh').contacts[1].name, "O'Neil; DROP TABLE phones", 'unverändert')
-- Nachrichten
clear() local m = ok(A(1, 'send', { to = n2, text = ' Grüße 🚗\nzweite Zeile ' }), 'senden') eq(m.text, 'Grüße 🚗\nzweite Zeile', 'Text') local got = last('rp_phone:client:message', 2) eq(got.message.text, m.text, 'da') ok(got.readable, 'lesbar')
for _, v in ipairs { '', '   ', 5, {}, ('x'):rep(501), '\xff\xfe' } do err('Unsinn', 'invalid_text', A(1, 'send', { to = n2, text = v })) end ok(A(1, 'send', { to = n2, text = ('ü'):rep(500) }), '500 Zeichen')
err('unbekannt', 'number_unknown', A(1, 'send', { to = 99999, text = 'x' })) err('selbst', 'own_number', A(1, 'send', { to = n1, text = 'x' })) err('Typ', 'number_unknown', A(1, 'send', { to = {}, text = 'x' }))
ok(A(1, 'send', { to = n2, text = 'eins' }), 'eins') err('Spam', 'too_fast', ask(1, 'rp_phone:send', { to = n2, text = 'zwei' }))
FX.players[1].coords = { x = 12.5, y = -30.25, z = 5 } m = ok(A(1, 'send', { to = n2, location = true, x = 9999 }), 'Standort') eq(m.x, 12.5, 'x vom Server')
d = A(2, 'refresh') eq(#d.threads, 1, 'Unterhaltung') eq(d.threads[1].unread, 4, 'ungelesen') eq(d.threads[1].last.x, 12.5, 'x') local th = A(2, 'thread', { partner = n1 }) eq(#th, 4, 'vier') eq(th[1].text, 'Grüße 🚗\nzweite Zeile', 'Reihenfolge') eq(th[1].x, nil, 'kein Ort') eq(A(2, 'refresh').threads[1].unread, 0, 'gelesen')
eq(#A(3, 'open').threads, 0, 'andere sehen nichts') eq(#A(3, 'thread', { partner = n1 }), 0, 'fremde Unterhaltung')
ok(A(1, 'deleteThread', { partner = n2 }), 'löschen') eq(#A(1, 'refresh').threads, 0, 'weg') eq(#A(2, 'thread', { partner = n1 }), 4, 'beim anderen noch da') A(2, 'deleteThread', { partner = n1 }) eq(n('SELECT COUNT(*) n FROM phone_messages'), 0, 'ganz gelöscht')
-- Offline
leave(2) ok(A(1, 'send', { to = n2, text = 'bist du da?' }), 'offline') err('nicht da', 'unreachable', A(1, 'dial', { number = n2 })) FX.run(200) join(2) play(2) FX.run(1000) d = ok(A(2, 'open'), 'wieder') eq(d.threads[1].unread, 1, 'wartet') eq(#d.calls, 1, 'verpasst') eq(d.calls[1].number, n1, 'von') eq(d.calls[1].answered, false, 'nicht') ok(d.calls[1].id > d.seenCall, 'neu')
A(2, 'seenCalls', { id = 1e15 }) eq(A(2, 'open').seenCall, d.calls[1].id, 'gesehen, nicht zu weit')
-- Anrufe
clear() local call = ok(A(1, 'dial', { number = n2 }), 'wählen') FX.run(50) local inc = last('rp_phone:client:call', 2) eq(inc.state, 'incoming', 'klingelt') eq(inc.number, n1, 'Nummer')
err('besetzt', 'line_busy', A(3, 'dial', { number = n1 })) err('schon', 'in_call', A(1, 'dial', { number = n3 })) err('fremd annehmen', 'call_over', A(3, 'accept', { id = call.id })) err('selbst annehmen', 'call_over', A(1, 'accept', { id = call.id }))
eq(X('rp_voice', 'GetCall', 1), false, 'noch kein Ton') ok(A(2, 'accept', { id = call.id }), 'annehmen') local v = X('rp_voice', 'GetCall', 1) ok(v and v == X('rp_voice', 'GetCall', 2), 'verbunden') eq(last('rp_voice:client:call', 1)[1], 2, 'Partner') eq(last('rp_phone:client:call', 1).state, 'active', 'aktiv')
FX.run(35000) ok(X('rp_voice', 'GetCall', 1), 'läuft weiter') ok(A(2, 'hangup'), 'auflegen') eq(X('rp_voice', 'GetCall', 1), false, 'getrennt') eq(last('rp_phone:client:call', 1).reason, 'ended', 'Grund') err('nochmal', 'call_over', A(2, 'hangup')) FX.run(100) eq(A(1, 'calls')[1].answered, true, 'Liste')
call = ok(A(1, 'dial', { number = n2 }), '2') A(2, 'hangup') eq(last('rp_phone:client:call', 1).reason, 'declined', 'abgelehnt') call = A(1, 'dial', { number = n2 }) FX.run(31000) eq(last('rp_phone:client:call', 2).reason, 'no_answer', 'Zeit') eq(last('rp_phone:client:call', 2).missed, true, 'verpasst')
A(1, 'settings', { hideNumber = true }) A(1, 'dial', { number = n2 }) FX.run(50) eq(last('rp_phone:client:call', 2).number, nil, 'unterdrückt') A(1, 'hangup') FX.run(100) eq(A(2, 'calls')[1].number, nil, 'auch in der Liste') A(1, 'settings', { hideNumber = false })
A(1, 'dial', { number = n2 }) FX.run(20) A(2, 'accept', { id = last('rp_phone:client:call', 2).id }) leave(1) eq(last('rp_phone:client:call', 2).state, 'ended', 'Verbindungsabbruch') eq(X('rp_voice', 'GetCall', 2), false, 'Ton weg') join(1) play(1) FX.run(1000) ok(A(1, 'open'), 'auf')
A(1, 'clearCalls') eq(#A(1, 'calls'), 0, 'geleert') ok(#A(2, 'calls') > 0, 'nur bei mir')
-- Favoriten, Gelesen, Nummer teilen
A(1, 'open') A(2, 'open') local contact = A(1, 'refresh').contacts[1] eq(contact.favorite, false, 'kein Favorit') d = ok(A(1, 'favorite', { id = contact.id, favorite = true }), 'Favorit') for _, c in ipairs(d) do eq(c.favorite, c.id == contact.id, 'nur dieser') end err('Favorit Unsinn', 'invalid_data', A(1, 'favorite', { id = contact.id, favorite = 1 })) A(2, 'favorite', { id = contact.id, favorite = false }) eq(A(1, 'refresh').contacts[1].favorite, true, 'fremde Kontakte bleiben')
FX.run(1000) clear() ok(A(2, 'send', { to = n1, text = 'Gelesen?' }), 'senden') eq(last('rp_phone:client:read', 2), nil, 'noch nicht') ok(A(1, 'thread', { partner = n2 }), 'öffnen') got = last('rp_phone:client:read', 2) eq(got.phone, n2, 'an dieses Handy') eq(got.partner, n1, 'gelesen von') clear() A(1, 'thread', { partner = n2 }) eq(last('rp_phone:client:read', 2), nil, 'nur beim ersten Mal')
do local V = {} local function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
V.__sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, a.z - b.z) end V.__len = function(a) return math.sqrt(a.x ^ 2 + a.y ^ 2 + a.z ^ 2) end
local old = rawget(T, 'GetEntityCoords') T.GetEntityCoords = function(ped) return FX.players[ped - 100].coords end
local p = FX.players local a, b, c = p[1].coords, p[2].coords, p[3].coords p[1].coords = vector3(10.0, 10.0, 10.0) p[2].coords = vector3(13.0, 10.0, 10.0) p[3].coords = vector3(40.0, 10.0, 10.0) clear()
err('ohne Name', 'invalid_name', A(1, 'share', { name = ' ' })) eq(ok(A(1, 'share', { name = 'Jan' }), 'teilen').count, 1, 'einer nah') got = last('rp_phone:client:shared', 2) eq(got.number, n1, 'Nummer') eq(got.name, 'Jan', 'Name') eq(last('rp_phone:client:shared', 3), nil, 'zu weit') err('zu schnell', 'too_fast', A(1, 'share', { name = 'Jan' })) p[2].coords = vector3(90.0, 10.0, 10.0) FX.run(3100) err('allein', 'nobody_near', A(1, 'share', { name = 'Jan' })) p[1].coords, p[2].coords, p[3].coords = a, b, c T.GetEntityCoords = old end
-- Dienste
local agents = { 2, 3 } local heard = {} T.AddEventHandler('rp_phone:server:serviceMessage', function(num, data) heard = { num, data } end)
ok(X('rp_phone', 'RegisterService', 911, { label = 'Notruf' }), 'Dienst') err('niemand', 'nobody_there', A(1, 'dial', { number = 911 })) ok(X('rp_phone', 'SetServiceAgents', 911, agents), 'im Dienst') A(1, 'settings', { hideNumber = true }) call = ok(A(1, 'dial', { number = 911 }), 'Notruf') FX.run(50)
eq(last('rp_phone:client:call', 3).service, 'Notruf', 'Dienst sichtbar') eq(last('rp_phone:client:call', 2).number, n1, 'Notruf zeigt Nummer') A(2, 'hangup') ok(A(3, 'accept', { id = call.id }), 'Kollege') A(1, 'hangup') A(1, 'settings', { hideNumber = false })
ok(A(1, 'send', { to = 911, text = 'Hilfe' }), 'Text') eq(heard[1], 911, 'Event') eq(heard[2].from, n1, 'von') eq(heard[2].coords.x, FX.players[1].coords.x, 'Ort') ok(X('rp_phone', 'SendServiceMessage', 911, n1, 'Wir kommen'), 'Antwort') eq(#A(1, 'thread', { partner = 911 }), 2, 'Verlauf') eq(#A(1, 'refresh').services, 1, 'Liste')
FX.trigger('onResourceStop', 'rp_phone') eq(#A(1, 'refresh').services, 0, 'Skript weg, Dienst weg')
-- Code
err('Code', 'invalid_code', A(1, 'code', { code = '12' })) ok(A(1, 'code', { code = '4711' }), 'Code') eq(sql('SELECT code c FROM phones WHERE number=' .. n1).c:len(), 64, 'nicht lesbar') ok(not A(1, 'open').locked, 'Besitzer frei')
A(1, 'saveContact', { name = 'Geheim', number = n3 })
-- Diebstahl: Spieler 2 bekommt das Handy von 1
local stolen = phoneItem(1) ok(ex('RemoveItemById', 1, stolen.id), 'weg') FX.run(300) err('ohne Handy', 'no_phone', A(1, 'open')) err('Sitzung zu', 'no_phone', A(1, 'thread', { partner = n2 })) eq(last('rp_phone:client:close', 1), nil, 'geschlossen')
ok(ex('AddItem', 2, 'phone', 1, stolen.meta), 'geklaut') FX.run(500) local id2 for _, i in ipairs(ex('GetItems', 2, 'phone')) do if i.meta.number == n1 then id2 = i.id end end
eq(X('rp_phone', 'GetHolder', n1), 2, 'Besitz') d = ok(A(2, 'open', { item = id2 }), 'Dieb') ok(d.locked and not d.contacts, 'gesperrt, keine Daten') err('gesperrt', 'locked', A(2, 'thread', { partner = n2 })) err('gesperrt 2', 'locked', A(2, 'dial', { number = n3 })) err('gesperrt 3', 'locked', A(2, 'code', {}))
clear() A(3, 'open') A(3, 'send', { to = n1, text = 'geheimer Text' }) got = last('rp_phone:client:message', 2) ok(not got.readable and not got.message and not got.name, 'Dieb sieht nur, dass etwas kam')
for i = 1, 4 do err('falsch', 'wrong_code', A(2, 'unlock', { code = '000' .. i })) end err('5', 'code_locked', A(2, 'unlock', { code = '0009' })) err('richtig zu spät', 'code_locked', A(2, 'unlock', { code = '4711' })) T.Phones.get(n1).lockedUntil = 0
d = ok(A(2, 'unlock', { code = '4711' }), 'Code bekannt') eq(#d.contacts, 2, 'jetzt lesbar') err('Code ändern', 'wrong_code', A(2, 'code', { code = false })) err('Code ändern 2', 'wrong_code', A(2, 'code', { code = false, old = '1111' }))
-- Bank am geklauten Handy braucht die PIN
err('Karte fehlt', 'no_card', A(2, 'bankLogin', { pin = '1234' }))
local S = { x = 149.9, y = -1040.46, z = 29.37 } FX.players[1].coords = S ok(ask(1, 'rp_bank:card', '1234'), 'Karte') err('PIN', 'wrong_pin', A(2, 'bankLogin', { pin = '9999' })) err('ohne Anmeldung', 'bank_locked', A(2, 'bankTransfer', { number = 1, amount = 5 }))
d = ok(A(2, 'bankLogin', { pin = '1234' }), 'rein') local bal = d.balance local a1, a2 = X('rp_bank', 'GetAccount', c1).number, X('rp_bank', 'GetAccount', c2).number eq(d.number, a1, 'Konto des Besitzers') err('eigenes', 'same_character', A(2, 'bankRecipient', { number = a1 })) eq(A(2, 'bankRecipient', { number = a2 }).name, 'Max Muster', 'Name')
for _, x in ipairs { -5, 0, 1.5, 'x', {}, bal + 1 } do local r = A(2, 'bankTransfer', { number = a2, amount = x }) ok(not r, 'Unsinn ' .. tostring(x)) end clear() d = ok(A(2, 'bankTransfer', { number = a2, amount = 100, purpose = 'Test' }), 'überweisen') eq(d.balance, bal - 100, 'Stand') eq(core('GetMoney', 1, 'bank'), bal - 100, 'Spielerstand')
eq(last('rp_phone:client:notify', 2).money, 100, 'Hinweis') A(2, 'bankLogout') err('abgemeldet', 'bank_locked', A(2, 'bankOverview')) A(2, 'bankLogin', { pin = '1234' }) A(2, 'open', { item = id2 }) A(2, 'unlock', { code = '4711' }) err('neu geöffnet', 'bank_locked', A(2, 'bankOverview'))
-- Neues Handy übernimmt die Nummer, das alte stirbt sofort, auch mitten im Anruf
ok(A(2, 'dial', { number = n3 }), 'Dieb ruft an') FX.run(50) ok(ex('AddItem', 1, 'phone', 1), 'gekauft') FX.run(500) d = ok(A(1, 'open'), 'neu') ok(d.setup and #d.numbers == 1 and d.numbers[1] == n1, 'Einrichtung') err('fremde Nummer', 'number_unknown', A(1, 'setup', { item = d.item, number = n3 })) err('fremdes Gerät', 'no_phone', A(1, 'setup', { item = id2 }))
clear() d = ok(A(1, 'setup', { item = d.item, number = n1 }), 'übernommen') eq(d.number, n1, 'gleiche Nummer') eq(#d.contacts, 2, 'Kontakte da') eq(d.hasCode, false, 'Code weg') FX.run(300) eq(last('rp_phone:client:call', 3).state, 'ended', 'Anruf beendet') ok(select(2, last('rp_phone:client:close', 2)), 'altes zu')
eq(X('rp_phone', 'GetHolder', n1), 1, 'Besitzer') ok(A(2, 'open', { item = id2 }).dead, 'gesperrt') eq(A(2, 'open').number, n2, 'eigenes geht') err('altes einrichten', 'no_phone', A(2, 'setup', { item = id2, number = n2 }))
-- Zweites Handy mit neuer Nummer, Grenze
for i = 2, 5 do ok(ex('AddItem', 1, 'phone', 1), 'Handy') FX.run(300) local new for _, it in ipairs(ex('GetItems', 1, 'phone')) do if not it.meta.number then new = it.id end end ok(A(1, 'setup', { item = new }), 'Nummer ' .. i) end ok(ex('AddItem', 1, 'phone', 1), 'Handy 6') FX.run(300) local new for _, it in ipairs(ex('GetItems', 1, 'phone')) do if not it.meta.number then new = it.id end end d = A(1, 'open', { item = new }) eq(d.canAdd, false, 'Grenze') err('Grenze', 'too_many_numbers', A(1, 'setup', { item = new }))
-- Benutzen im Inventar
clear() local v1 = view(3) ok(act(3, 'use', { from = P('pockets', find(v1, 'pockets', 'phone')) }), 'benutzen') eq(last('rp_phone:client:open', 3), phoneItem(3).id, 'öffnet dieses Handy')
-- Tod: Handy bleibt. Einstellungen
for _, bad in ipairs { { wallpaper = 10 }, { ringtone = 7 }, { size = 79 }, { size = 116 }, { case = 6 }, { volume = 'x' }, { silent = 1 }, { hack = true }, { hack = 1 } } do err('Einstellung', 'invalid_data', A(3, 'settings', bad)) end A(3, 'open') ok(A(3, 'settings', { wallpaper = 3.0, silent = true }), 'ok') FX.players[3].health = 0 err('tot', 'not_now', A(3, 'open')) FX.players[3].health = 200
eq(FX.errors or 0, 0, 'keine Fehler')
print('OK Telefon ' .. pass)
