-- Polizei, Medic und Chefbüro gegen echte MariaDB. Ausführen wie tests/rp_jobs.
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
FX.con:execute("SET NAMES utf8mb4") FX.over.SetConvarReplicated = function() end FX.over.GetVehicleNumberPlateText = function(e) return 'NPC 1' end
for _, t in ipairs { 'police_report_people','police_reports','police_records','police_jail','job_account_log','job_accounts','job_experience','job_members','phone_contacts','phone_messages','phone_calls','phones','bank_accounts','dealer_orders','shop_orders','weapon_licenses' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end
dropTables() boot() startVehicles()
FX.resource('rp_bank', { 'rp_core/import.lua','rp_bank/shared/config.lua','rp_bank/server/accounts.lua','rp_bank/server/main.lua','rp_bank/server/api.lua' })
FX.resource('rp_voice', { 'rp_core/import.lua','rp_voice/server/main.lua' }) FX.run(1500)
FX.resource('rp_shops', { 'rp_core/import.lua','rp_shops/shared/config.lua','rp_shops/server/orders.lua','rp_shops/server/main.lua','rp_shops/server/studio.lua' })
local F = { 'rp_core/import.lua','rp_phone/shared/config.lua' } for _, n in ipairs { 'database','phones','sessions','services','messages','calls','bank','main' } do F[#F+1] = 'rp_phone/server/' .. n .. '.lua' end FX.resource('rp_phone', F) FX.run(2000)
local J = { 'rp_core/import.lua','rp_jobs/shared/config.lua','rp_jobs/shared/places.lua','rp_jobs/shared/haulage.lua' } for _, n in ipairs { 'storage','jobs','company','shift','parcel','trash','taxi','truck','boss','main','api' } do J[#J+1] = 'rp_jobs/server/' .. n .. '.lua' end
FX.resource('rp_jobs', J) FX.run(2000)
local M = { 'rp_core/import.lua','rp_emergency/shared/config.lua' } for _, n in ipairs { 'base','station','calls','records','mdt','jail','police','medic','main' } do M[#M+1] = 'rp_emergency/server/' .. n .. '.lua' end
local em = FX.resource('rp_emergency', M) FX.run(3000)
local C, D = em.Config, em.Config.Departments
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. tostring(m), debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function A(src, n, ...) return ask(src, 'rp_emergency:' .. n, ...) end
local function B(src, n, ...) return ask(src, 'rp_jobs:' .. n, ...) end
local function X(res, name, ...) local r local a = table.pack(...) CreateT(function() r = table.pack(FX.exportsOf[res][name](table.unpack(a, 1, a.n))) end) for _ = 1, 500 do if r then break end FX.run(10) end return table.unpack(r, 1, r.n) end
local function last(name, src) for i = #FX.clientLog, 1, -1 do local e = FX.clientLog[i] if e.name == name and e.src == src then return e.args[1], i end end end
local function at(src, p, dx) local q = FX.players[src] q.vehicle, q.driving = nil, nil q.coords = { x = p.x + (dx or 0), y = p.y, z = p.z } end
local function n(q) return tonumber(sql(q).n) end
local function items(src, name) return ex('GetItemCount', src, name) end
local function hello(src) FX.net(src, 'rp_emergency:server:hello') FX.run(500) end
local id = {} for s = 1, 4 do join(s) id[s] = play(s) hello(s) end
local L, O, W1, G1 = D.police.locker, D.police.office, D.police.armory, D.police.desk
-- Chefbüro
ok(X('rp_jobs', 'SetJob', id[1], 'police', 5), 'Chief') eq(X('rp_jobs', 'GetJob', 1).office.x, O.x, 'Büro bekannt')
at(1, L) err('weit weg', 'too_far', B(1, 'boss')) at(1, O) at(2, O, 1) local b = ok(B(1, 'boss'), 'Büro') eq(#b.employees, 1, 'nur Chef') eq(#b.visitors, 1, 'Besucher') eq(b.balance, 0, 'Kasse')
err('fremd', 'no_right', B(2, 'boss')) err('weg', 'visitor_gone', B(1, 'boss:hire', id[3])) ok(B(1, 'boss:hire', id[2]), 'Angebot') eq(last('rp_jobs:client:offer', 2).grade, 'Anwärter', 'Angebot da')
eq(X('rp_jobs', 'GetJob', 2).name, false, 'noch nicht') ok(B(2, 'answer', false), 'ablehnen') err('abgelaufen', 'offer_expired', B(2, 'answer', true)) ok(B(1, 'boss:hire', id[2]), 'nochmal') ok(B(2, 'answer', true), 'annehmen') eq(X('rp_jobs', 'GetJob', 2).name, 'police', 'eingestellt')
err('Anwärter', 'no_right', B(2, 'boss')) ok(B(1, 'boss:grade', { id = id[2], grade = 4 }), 'Lieutenant') at(2, O) err('nach oben', 'rank_too_high', B(2, 'boss:grade', { id = id[1], grade = 1 })) err('sich', 'rank_too_high', B(2, 'boss:grade', { id = id[2], grade = 5 })) err('Kasse', 'no_right', B(2, 'boss:withdraw', { account = 'bank', amount = 5 }))
at(3, O) ok(B(2, 'boss:hire', id[3]), 'Lt stellt ein') ok(B(3, 'answer', true), 'ja') err('zu hoch', 'rank_too_high', B(2, 'boss:grade', { id = id[3], grade = 4 })) ok(B(2, 'boss:grade', { id = id[3], grade = 3 }), 'Sergeant') ok(B(2, 'boss:fire', id[3]), 'entlassen') eq(X('rp_jobs', 'GetJob', 3).name, false, 'weg') err('nochmal', 'not_employed', B(2, 'boss:fire', id[3]))
local b1 = core('GetMoney', 1, 'bank') ok(B(1, 'boss:deposit', { account = 'bank', amount = 100 }), 'einzahlen') ok(B(1, 'boss:withdraw', { account = 'bank', amount = 40 }), 'abheben') eq(core('GetMoney', 1, 'bank'), b1 - 60, 'Konto') eq(B(1, 'boss').balance, 60, 'Stand') err('minus', 'invalid_amount', B(1, 'boss:withdraw', { account = 'bank', amount = -5 }))
ok(B(1, 'boss:grade', { id = id[2], grade = 1 }), 'Anwärter')
-- Spind
err('kein Mitarbeiter', 'no_department', A(4, 'locker')) err('weit', 'too_far', A(2, 'locker')) at(1, L) at(2, L) local lk = ok(A(2, 'locker'), 'Spind') eq(lk.duty, false, 'frei') eq(lk.place, 'locker', 'Umkleide') at(2, W1) err('ohne Dienst', 'off_duty', A(2, 'equip', 'vest'))
err('Umziehen nur dort', 'too_far', A(2, 'duty', true)) at(2, L) ok(A(2, 'duty', true), 'Dienst') ok(A(1, 'duty', true), 'Dienst') err('Waffen nur dort', 'too_far', A(2, 'equip', 'vest')) at(2, W1) at(1, W1) eq(A(2, 'locker', 'armory').place, 'armory', 'Waffenkammer') ok(A(2, 'equip', 'weapon_belt'), 'Gurt') for _, i in ipairs { 'handcuffs','weapon_combatpistol','weapon_stungun','vest','ammo_9mm' } do local r, e = A(2, 'equip', i) ok(r, i .. tostring(e)) end
err('genug', 'have_enough', A(2, 'equip', 'handcuffs')) err('Rang', 'rank_locked', A(2, 'equip', 'weapon_carbinerifle')) ok(ex('RemoveItem', 2, 'ammo_9mm', 60), 'weg') err('warten', 'restock', A(2, 'equip', 'ammo_9mm')) ok(A(1, 'store'), 'Asservate') err('Wagen nur an der Garage', 'too_far', A(2, 'vehicle', 'police', {})) at(1, L) at(2, G1) eq(A(2, 'locker', 'desk').place, 'desk', 'Garage')
-- Dienstwagen
err('Rang', 'rank_locked', A(2, 'vehicle', 'police3', {})) local car = ok(A(2, 'vehicle', 'police', {}), 'Wagen') applyAll() ok(car.plate:match '^LSPD %d%d%d$', 'Kennzeichen') err('zweiter', 'has_vehicle', A(2, 'vehicle', 'police', {}))
local ent for e, c in pairs(W.cars) do ent = e end FX.players[1].vehicle, FX.players[1].driving = ent, true ok(ask(1, 'rp_vehicles:drive', ent - 5000), 'Kollege fährt') ok(A(1, 'vehicle:return'), 'zurück') eq(W.cars[ent], nil, 'weg') at(1, L) ok(A(2, 'vehicle', 'police', {}), 'neuer') applyAll() for e in pairs(W.cars) do ent = e end at(2, L)
-- Handschellen
at(4, L, 1) at(3, L, 9) local p = ok(A(2, 'person', 4), 'Person') eq(p.cuffed, false, 'frei') err('weit', 'nobody_near', A(2, 'person', 3)) err('selbst', 'nobody_near', A(2, 'person', 2)) err('Zivilist', 'no_department', A(4, 'cuff', 2)) err('ohne Fesseln', 'not_cuffed', A(2, 'search', 4)) err('keine dabei', 'no_handcuffs', A(1, 'cuff', 4))
ok(A(2, 'cuff', 4), 'anlegen') eq(last('rp_emergency:client:cuffed', 4), true, 'Client') err('Inventar zu', 'restrained', view(4)) err('Handy zu', 'restrained', ask(4, 'rp_phone:open', {}))
ok(A(2, 'escort', 4), 'führen') eq(last('rp_emergency:client:escort', 4), 2, 'geführt') err('nicht im Wagen', 'no_vehicle', A(2, 'seat', 4, 99)) W.cars[ent].coords = { x = L.x + 3, y = L.y, z = L.z } ok(A(2, 'seat', 4, ent - 5000), 'einsteigen') eq(last('rp_emergency:client:escort', 4), false, 'los') eq(last('rp_emergency:client:seat', 4), ent - 5000, 'Sitz')
FX.players[4].vehicle = ent ok(A(2, 'person', 4).inVehicle, 'sitzt') ok(A(2, 'seat', 4, false), 'raus') eq(last('rp_emergency:client:seat', 4), false, 'raus') at(4, L, 1)
ok(ex('AddItem', 4, 'weapon_knife', 1), 'Messer') local s = ok(A(2, 'search', 4), 'durchsuchen') local knife for _, i in ipairs(s.items) do ok(i.name ~= 'wallet' and i.name ~= 'backpack', 'Taschen nicht') if i.name == 'weapon_knife' then knife = i end end ok(A(2, 'take', 4, knife.id), 'abnehmen') eq(items(4, 'weapon_knife'), 0, 'weg') eq(items(2, 'weapon_knife'), 1, 'da') eq(ex('GetItems', 2, 'weapon_knife')[1].meta.serial, knife.serial, 'dieselbe Waffe') err('nochmal', 'item_gone', A(2, 'take', 4, knife.id))
-- Bußgeld
local m4 = core('GetMoney', 4, 'bank') err('Betrag', 'invalid_amount', A(2, 'fine', 4, { amount = 0, reason = 'Test' })) err('zu viel', 'invalid_amount', A(2, 'fine', 4, { amount = 25001, reason = 'Test' })) err('Grund', 'invalid_reason', A(2, 'fine', 4, { amount = 5, reason = ' ' }))
eq(ok(A(2, 'fine', 4, { amount = 200, reason = 'Zu schnell gefahren' }), 'Bußgeld').paid, true, 'bezahlt') eq(core('GetMoney', 4, 'bank'), m4 - 200, 'abgebucht') eq(X('rp_jobs', 'GetBalance', 'police'), 260, 'in der Kasse')
eq(A(2, 'fine', 4, { amount = 20000, reason = 'Mord' }).paid, false, 'offen') local r = ok(A(2, 'identify', 4), 'Akte') eq(r.open, 20000, 'offen') eq(#r.entries, 2, 'Einträge') eq(r.birthdate, '1990-01-02', 'Geburtstag') eq(r.license, false, 'kein Schein')
core('AddMoney', 4, 'bank', 30000, 'Test') FX.run(11 * 60000) eq(n('SELECT COUNT(*) n FROM police_records WHERE paid=0'), 0, 'später bezahlt') eq(X('rp_jobs', 'GetBalance', 'police'), 20260, 'Kasse')
 ok(#A(2, 'mdt:people', 'max mus') >= 4, 'gefunden') eq(#A(2, 'mdt:people', '%%%'), 0, 'kein Platzhalter') ok(A(2, 'mdt:person', id[4]).entries, 'ansehen')
-- Waffenschein
err('Rang', 'rank_locked', A(2, 'license', 4)) ok(A(1, 'license', 4), 'Schein') err('schon', 'has_license', A(1, 'license', 4)) eq(A(2, 'identify', 4).license, true, 'dabei')
-- Fahrzeuge
local vid = ok(vex('CreateVehicle', id[4], 'asea', {}), 'Auto') ok(vex('Release', vid, { pos = { x = L.x, y = L.y, z = L.z }, spots = { { x = L.x - 5, y = L.y, z = L.z, h = 0.0 } } }, {}), 'steht') applyAll() local ve = carOf(vid) vex('SetLocked', vid, true)
local vc = ok(A(2, 'vehicle:check', ve - 5000), 'prüfen') eq(vc.owner, 'Max Muster', 'Halter') eq(vc.locked, true, 'zu') ok(A(2, 'vehicle:unlock', ve - 5000), 'auf') eq(vex('GetVehicle', vid).locked, false, 'offen') err('Gebühr', 'invalid_amount', A(2, 'vehicle:impound', ve - 5000, { fee = 1 }))
FX.players[3].vehicle, FX.players[3].driving = ve, true err('besetzt', 'occupied', A(2, 'vehicle:impound', ve - 5000, { fee = 500 })) at(3, L, 9) ok(A(2, 'vehicle:impound', ve - 5000, { fee = 500 }), 'weg') FX.run(500) eq(vex('GetVehicle', vid).state, 'impound', 'Abschlepphof') err('eigener', 'is_service', A(2, 'vehicle:impound', ent - 5000, { fee = 500 }))
-- Haft
at(2, { x = 0, y = 0, z = 30 }) at(4, { x = 1, y = 0, z = 30 }) err('nicht an der Wache', 'not_at_station', A(2, 'jail', 4, { minutes = 5, reason = 'Mord' })) at(2, L) at(4, L, 1) err('zu lang', 'invalid_minutes', A(2, 'jail', 4, { minutes = 61, reason = 'Mord' })) ok(A(2, 'jail', 4, { minutes = 5, reason = 'Mord' }), 'Haft')
local cell = last('rp_emergency:client:jail', 4) eq(cell.seconds, 300, 'Zeit') eq(X('rp_inventory', 'IsRestrained', 4), false, 'Hände frei') at(4, cell.cell) FX.run(61000) ok(n('SELECT seconds n FROM police_jail') <= 240, 'gespeichert')
leave(4) FX.run(60000) join(4) local _, before = last('rp_emergency:client:jail', 4) play(4) hello(4) local again, now = last('rp_emergency:client:jail', 4) ok(now > before and again.seconds > 200 and again.seconds <= 240, 'sitzt weiter: ' .. tostring(again.seconds)) at(4, { x = 0, y = 0, z = 30 }) local _, c1 = last('rp_emergency:client:jail', 4) FX.run(5500) local _, c2 = last('rp_emergency:client:jail', 4) ok(c2 > c1, 'zurück in die Zelle') at(4, cell.cell) FX.run(245000) eq(last('rp_emergency:client:jail', 4), false, 'frei') eq(n('SELECT COUNT(*) n FROM police_jail'), 0, 'gelöscht')
at(4, L, 1) ok(A(2, 'cuff', 4), 'an') ok(A(2, 'jail', 4, { minutes = 5, reason = 'Mord' }), 'Haft') ok(A(2, 'free', 4), 'früher frei') err('keine Haft', 'not_jailed', A(2, 'free', 4))
-- Notruf
ok(ask(3, 'rp_phone:open', {}), 'Handy') FX.run(900) ok(ask(3, 'rp_phone:send', { to = 911, text = 'Hilfe, Überfall' }), 'Notruf') FX.run(500) local call = ok(last('rp_emergency:client:call', 2), 'kommt an') eq(call.text, 'Hilfe, Überfall', 'Text') eq(#A(2, 'calls'), 1, 'Liste') FX.run(900) ok(ask(3, 'rp_phone:send', { to = 911, text = 'schnell' }), 'noch eine') FX.run(500) eq(#A(2, 'calls'), 1, 'ein Einsatz')
ok(A(2, 'calls:take', call.id), 'übernehmen') err('schon', 'call_taken', A(1, 'calls:take', call.id)) FX.run(500) ok(n("SELECT COUNT(*) n FROM phone_messages WHERE text LIKE 'Eine Streife%'") == 1, 'Antwort') FX.run(900) ok(ask(3, 'rp_phone:send', { to = 912, text = 'Aua' }), 'Medic') FX.run(500) ok(n("SELECT COUNT(*) n FROM phone_messages WHERE text LIKE '%niemand im Dienst%'") == 1, 'keiner da') eq(last('rp_emergency:client:call', 1).id, call.id, 'nicht an Polizei') ok(em.exports.rp_emergency and X('rp_emergency', 'AddCall', 'police', { title = 'Alarm', coords = L }), 'Schnittstelle')
-- Polizeicomputer
err('Zivilist', 'no_department', A(4, 'mdt:people', '')) ok(#A(2, 'mdt:people', '') >= 4, 'alle Bürger von selbst')
local mine = X('rp_vehicles', 'CreateVehicle', id[4], 'asea', {}) local pl = X('rp_vehicles', 'GetVehicle', mine).plate local list = A(2, 'mdt:vehicles', pl:lower()) eq(#list, 1, 'Kennzeichen') eq(list[1].state, 'In der Garage', 'Standort') local who = core('GetCharacter', 4) eq(list[1].owner, who.name, 'Halter') ok(#A(2, 'mdt:vehicles', who.name) >= 1, 'über den Halter') ok(#A(2, 'mdt:vehicles', '') >= 1, 'neueste')
for _, v in ipairs(A(2, 'mdt:vehicles', '')) do ok(v.id > 0, 'keine Dienstwagen') end
FX.con:execute(([[INSERT INTO shop_orders (status, character_id, payer_id, account, shop, total, items) VALUES ('done', %d, %d, 'cash', 'x', 5, '[{"name":"weapon_pistol","count":1,"meta":{"serial":"QWE-123456"}},{"name":"water","count":1,"meta":{}}]'), ('cancelled', %d, %d, 'cash', 'x', 5, '[{"name":"weapon_pistol","count":1,"meta":{"serial":"NIE-000000"}}]')]]):format(id[4], id[4], id[4], id[4]))
local w = A(2, 'mdt:weapons', 'qwe-12') eq(#w, 1, 'Seriennummer') eq(w[1].owner, who.name, 'Käufer') eq(#A(2, 'mdt:weapons', 'NIE-'), 0, 'nicht verkauft') eq(#A(2, 'mdt:weapons', who.name), 1, 'über den Käufer') eq(#A(2, 'mdt:weapons', "%' OR 1=1 --"), 0, 'kein SQL')
err('Titel', 'report_title', A(2, 'mdt:report:save', { title = 'x' })) err('Text', 'report_body', A(2, 'mdt:report:save', { title = 'Überfall', body = 'kurz' }))
local rep = ok(A(2, 'mdt:report:save', { title = 'Überfall', body = 'Der Täter floh zu Fuß.', people = { id[4], id[4], 99999, 'x' } }), 'Bericht') local r1 = A(2, 'mdt:report', rep.id) eq(#r1.people, 1, 'Beteiligte') eq(r1.edit, true, 'eigener') eq(#A(2, 'mdt:reports', 'überf'), 1, 'suchen')
local pv = ok(A(2, 'mdt:person', id[4]), 'Akte') eq(#pv.vehicles, #X('rp_vehicles', 'GetVehicles', id[4]), 'Autos') eq(#pv.weapons, 1, 'Waffe') eq(#pv.reports, 1, 'Bericht') eq(pv.reports[1].id, rep.id, 'Nummer')
ok(A(1, 'mdt:report:save', { id = rep.id, title = 'Überfall Laden', body = 'Der Täter floh zu Fuß.', people = {} }), 'Leitung ändert') eq(#A(2, 'mdt:report', rep.id).people, 0, 'entfernt') local r2 = ok(A(1, 'mdt:report:save', { title = 'Chefsache', body = 'Nur für die Leitung.' }), 'zweiter') err('fremd', 'not_yours', A(2, 'mdt:report:delete', r2.id)) ok(A(1, 'mdt:report:delete', rep.id), 'löschen') err('weg', 'report_gone', A(2, 'mdt:report', rep.id)) eq(#A(2, 'mdt:reports', ''), 1, 'einer bleibt')
local un = A(2, 'mdt:units') eq(#un, 2, 'Kollegen') eq(un[1].me or un[2].me, true, 'ich')
-- Dienstende: Geliehenes weg, letzter Polizist löst Handschellen
ok(A(2, 'cuff', 4), 'an') ok(A(1, 'duty', false), 'Chef geht') eq(X('rp_inventory', 'IsRestrained', 4), true, 'noch fest') ok(A(2, 'duty', false), 'Ende') eq(X('rp_inventory', 'IsRestrained', 4), false, 'gelöst') for _, i in ipairs { 'handcuffs','weapon_combatpistol','weapon_stungun' } do eq(items(2, i), 0, i) end for _, i in ipairs(ex('GetItems', 2)) do ok(not i.meta.issue, 'zurück') end eq(items(2, 'weapon_knife'), 1, 'Eigenes bleibt')
-- Ohne Abmelden weg
ok(A(2, 'duty', true), 'wieder') FX.run(5 * 60000) at(2, W1) ok(A(2, 'equip', 'handcuffs'), 'neu') leave(2) join(2) play(2) hello(2) FX.run(500) eq(items(2, 'handcuffs'), 0, 'eingesammelt') eq(X('rp_jobs', 'GetJob', 2).name, 'police', 'Beruf bleibt')
-- Medic
local H = D.medic.locker ok(X('rp_jobs', 'SetJob', id[3], 'medic', 1), 'Medic') at(3, H) ok(A(3, 'duty', true), 'Dienst') ok(A(3, 'equip', 'medkit'), 'Kästen') eq(items(3, 'medkit'), 4, 'vier') ok(A(3, 'equip', 'bandage'), 'Verbände') err('Polizeisache', 'no_department', A(3, 'cuff', 4)) ok(A(3, 'vehicle', 'ambulance', {}), 'RTW')
at(4, H, 1) err('lebt', 'not_down', A(4, 'down')) FX.players[4].health = 0 local d = ok(A(4, 'down'), 'bewusstlos') eq(A(3, 'locker').place, nil, 'alles am Spind') eq(d.wait, 300, 'lange') ok(A(4, 'help'), 'Hilfe') err('nochmal', 'help_sent', A(4, 'help')) eq(last('rp_emergency:client:call', 3).title, 'Bewusstlose Person', 'Ruf') eq(A(3, 'person', 4).down, true, 'Zustand')
err('heilen', 'person_down', A(3, 'heal', 4)) ok(A(3, 'revive', 4), 'wiederbeleben') eq(last('rp_emergency:client:revive', 4), 150, 'steht auf') eq(items(3, 'medkit'), 3, 'verbraucht') FX.players[4].health = 150 err('wach', 'not_down', A(3, 'revive', 4)) local bd = items(3, 'bandage') ok(A(3, 'heal', 4), 'versorgen') eq(items(3, 'bandage'), bd - 1, 'Verband') eq(last('rp_inventory:client:heal', 4), 100, 'geheilt') FX.players[4].health = 200 err('gesund', 'healthy', A(3, 'heal', 4))
-- Weglaufen während der Behandlung
FX.players[4].health = 0 local res FX.onClient = nil local co = coroutine.create(function() end) FX.net(3, 'rp_core:cb:request:rp_emergency:revive', 'weg', 4) at(4, H, 50) FX.run(9000) for _, e in ipairs(FX.clientLog) do if e.name == 'rp_core:cb:response' and e.args[1] == 'weg' then res = e.args end end eq(res[3], 'nobody_near', 'abgebrochen') eq(items(3, 'medkit'), 3, 'nichts verbraucht')
ok(A(3, 'duty', false), 'Ende') eq(items(3, 'medkit'), 0, 'zurück') eq(A(4, 'down').wait, 20, 'kurz')
-- Datenbank
FX.trigger('onResourceStop', 'rp_emergency') FX.run(200) eq(X('rp_jobs', 'GetJob', 1).name, false, 'Beruf ruht') eq(FX.errors or 0, 0, 'Fehler im Hintergrund') print('OK Emergency', pass)
