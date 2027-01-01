-- Jobs gegen echte MariaDB. Ausführen wie tests/rp_phone (README dort).
io.stdout:setvbuf("line") if os.getenv "SPUR" then local t0 = os.clock() debug.sethook(function(_, l) local i = debug.getinfo(2, "S") if i.short_src == "jobs.lua" and l ~= LASTL then LASTL = l io.stderr:write(l, " ", ("%.1f"):format(os.clock() - t0), "\n") end end, "l") end
dofile 'vehicles_env.lua' FX.quiet = not os.getenv 'LAUT'
FX.con:execute("SET NAMES utf8mb4") FX.over.SetConvarReplicated = function() end
for _, t in ipairs { 'job_account_log','job_accounts','job_experience','job_members','phone_contacts','phone_messages','phone_calls','phones','bank_accounts','dealer_orders','shop_orders','weapon_licenses' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end dropTables() boot() startVehicles()
FX.resource('rp_bank', { 'rp_core/import.lua','rp_bank/shared/config.lua','rp_bank/server/accounts.lua','rp_bank/server/main.lua','rp_bank/server/api.lua' })
FX.resource('rp_voice', { 'rp_core/import.lua','rp_voice/server/main.lua' }) FX.run(1500)
local F = { 'rp_core/import.lua','rp_phone/shared/config.lua' } for _, n in ipairs { 'database','phones','sessions','services','messages','calls','bank','main' } do F[#F+1] = 'rp_phone/server/' .. n .. '.lua' end
FX.resource('rp_phone', F) FX.run(2000)
join(5) local c5 = play(5) -- spielt schon, bevor es Jobs gibt
local J = { 'rp_core/import.lua','rp_jobs/shared/config.lua','rp_jobs/shared/places.lua','rp_jobs/shared/haulage.lua' } for _, n in ipairs { 'storage','jobs','company','shift','parcel','trash','taxi','truck','boss','main','api' } do J[#J+1] = 'rp_jobs/server/' .. n .. '.lua' end
local jobs = FX.resource('rp_jobs', J) FX.run(2000)
local C = jobs.Config
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end return c end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function near(a, b, t, m) ok(math.abs(a - b) <= t, m .. ': ' .. tostring(a) .. ' statt etwa ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local function A(src, n, ...) return ask(src, 'rp_jobs:' .. n, ...) end
local function X(res, name, ...) local r local a = table.pack(...) CreateT(function() r = table.pack(FX.exportsOf[res][name](table.unpack(a, 1, a.n))) end) for _ = 1, 500 do if r then break end FX.run(10) end return table.unpack(r, 1, r.n) end
local function JX(name, ...) return X('rp_jobs', name, ...) end
local function last(name, src) for i = #FX.clientLog, 1, -1 do local e = FX.clientLog[i] if e.name == name and e.src == src then return e.args[1] end end end
local function n(q) return tonumber(sql(q).n) end
local function bank(src) return core('GetMoney', src, 'bank') end
local function cash(src) return core('GetMoney', src, 'cash') end
local function at(src, p, dx) local q = FX.players[src] q.vehicle, q.driving = nil, nil q.coords = { x = p.x + (dx or 0), y = p.y, z = p.z } end
local function sit(src, e, d) FX.players[src].vehicle, FX.players[src].driving = e, d end
local function shift(src) return last('rp_jobs:client:shift', src) end
local function van(src) return shift(src).netId + 5000 end
local function carTo(e, p) W.cars[e].coords = { x = p.x, y = p.y, z = p.z } end
local function secs(s) for _ = 1, math.ceil(s / 5) do FX.run(5000) end end
local function serve(id) applyAll() end
eq(JX('GetJob', 5).name, false, 'wer schon spielt, wird geladen')
join(1) local c1 = play(1) join(2) local c2 = play(2) join(3) local c3 = play(3) FX.run(500)
-- Jobcenter
at(1, { x = 0, y = 0, z = 30 }) err('weit weg', 'too_far', A(1, 'center')) err('nehmen', 'too_far', A(1, 'take', 'parcel'))
for s = 1, 3 do at(s, C.JobCenter.pos) end
local c = ok(A(1, 'center'), 'Jobcenter') eq(#c.jobs, 4, 'vier Jobs') eq(c.current.name, false, 'kein Beruf') eq(c.jobs[1].wage, 2000, 'Lohn')
err('Unsinn', 'unknown_job', A(1, 'take', 'quatsch')) err('Menü ohne', 'no_job', A(1, 'menu'))
for s = 1, 3 do ok(A(s, 'take', 'parcel'), 'annehmen') end
eq(JX('GetJob', 1).label, 'Paketbote', 'Beruf') eq(JX('GetJob', 1).gradeLabel, 'Einstieg', 'Rang') eq(JX('GetJob', 1).duty, false, 'kein Dienst')
-- Schicht beginnen
err('nicht am Depot', 'too_far', A(1, 'begin', 'bank')) local depot = C.Jobs.parcel.depot.pos for s = 1, 3 do at(s, depot) end
err('Konto', 'invalid_account', A(1, 'begin', 'gold')) local b0 = bank(1)
W.failSpawn = true err('kein Auto', 'spawn_failed', A(1, 'begin', 'bank')) W.failSpawn = false FX.run(500) eq(bank(1), b0, 'Kaution zurück') eq(n('SELECT deposit n FROM job_members WHERE character_id=' .. c1), 0, 'keine offene')
ok(A(1, 'begin', 'bank'), 'Schicht') eq(bank(1), b0 - 250, 'Kaution') eq(n('SELECT deposit n FROM job_members WHERE character_id=' .. c1), 250, 'gemerkt')
eq(JX('IsOnDuty', 1, 'parcel'), true, 'im Dienst') err('zweite', 'on_shift', A(1, 'begin', 'bank')) err('Jobwechsel', 'too_far', A(1, 'take', 'taxi'))
serve() local v = van(1) eq(W.cars[v].plate, shift(1).plate, 'Kennzeichen') eq(W.cars[v].model, 'boxville2', 'Modell')
-- Fahren: nur wer zur Schicht gehört
sit(1, v, true) ok(ask(1, 'rp_vehicles:drive', v - 5000), 'fahren') at(2, depot) sit(1, nil) sit(2, v, true) err('fremd', 'no_key', ask(2, 'rp_vehicles:drive', v - 5000)) at(2, depot)
-- Gruppe
err('zu', 'group_gone', A(2, 'join', shift(1).id)) ok(A(1, 'open', true), 'öffnen') at(2, depot) eq(#A(2, 'menu').groups, 1, 'sichtbar') ok(A(2, 'join', shift(1).id), 'mitarbeiten') eq(#shift(1).members, 2, 'zwei')
sit(2, v, true) ok(ask(2, 'rp_vehicles:drive', v - 5000), 'Kollege fährt') err('nicht Leiter', 'not_leader', A(2, 'open', false)) err('nicht Leiter', 'not_leader', A(2, 'close', false))
-- Tour zu zweit: 1 trägt, 2 fährt
local w = shift(1).work eq(w.total, 8, 'Halte') eq(w.phase, 'stops', 'los') at(1, W.cars[v].coords) err('zu früh', 'vehicle_far', A(1, 'parcel:take')) err('nicht fertig', 'not_done', A(1, 'tour'))
local function deliver(src, wait)
  local t = shift(src).work.target secs(wait or 90) carTo(v, { x = t.x + 20, y = t.y, z = t.z }) secs(5)
  at(src, t, 20) ok(A(src, 'parcel:take'), 'nehmen') eq(ex('GetItemCount', src, 'parcel'), 1, 'Item') at(src, t) return A(src, 'parcel:deliver')
end
local t1 = w.target secs(90) carTo(v, { x = t1.x + 20, y = t1.y, z = t1.z }) at(1, t1) err('kein Paket', 'no_parcel', A(1, 'parcel:deliver')) err('zu weit vom Wagen', 'too_far', A(1, 'parcel:take'))
at(1, t1, 20) ok(A(1, 'parcel:take'), 'nehmen') ok(A(1, 'parcel:take'), 'neu nehmen') eq(ex('GetItemCount', 1, 'parcel'), 1, 'nie zwei') eq(last('rp_jobs:client:carry', 1), 'parcel', 'trägt sichtbar')
err('zu weit von der Tür', 'too_far', A(1, 'parcel:deliver')) at(1, t1) ok(A(1, 'parcel:deliver'), 'zustellen') eq(ex('GetItemCount', 1, 'parcel'), 0, 'weg') eq(last('rp_jobs:client:carry', 1), false, 'Hände frei')
ok(shift(1).earned > 0, 'verdient') local e1 = shift(1).earned eq(shift(2).earned, e1, 'beide gleich') err('nochmal', 'too_far', A(1, 'parcel:deliver'))
-- 2 steht nur noch herum: nach zwei Halten gibt es nichts mehr
local e2 for i = 2, 8 do local t = shift(1).work.target at(2, t, 5) sit(1, v, true) if i == 5 then e2 = shift(2).earned end ok(deliver(1), 'Halt ' .. i) end
-- 2 sitzt nicht am Steuer, 1 fährt: Beitrag nur bis Halt 3
eq(shift(2).earned, e2, 'Trittbrettfahrer') ok(shift(1).earned > e2, 'Arbeiter bekommt mehr') eq(shift(1).work.phase, 'return', 'Rückweg') err('kein Halt', 'no_stop', A(1, 'parcel:take'))
err('Wagen fehlt', 'vehicle_missing', A(1, 'tour')) carTo(v, depot) at(1, depot) at(2, depot) secs(60) local bb, before = bank(1), shift(1).earned
ok(A(1, 'tour'), 'neue Tour') FX.run(1000) eq(shift(1).work.index, 1, 'von vorn') near(bank(1) - bb, shift(1).earned, 0, 'ausgezahlt') ok(shift(1).earned > before, 'Rückweg bezahlt') eq(n('SELECT pending n FROM job_members WHERE character_id=' .. c1), 0, 'nichts offen')
-- Verdienst je Stunde solo prüfen, unten. Kollege geht
ok(A(2, 'leave'), 'verlassen') eq(shift(2), false, 'raus') eq(JX('IsOnDuty', 2, 'parcel'), false, 'kein Dienst') eq(#shift(1).members, 1, 'allein') sit(2, v, true) err('Schlüssel weg', 'no_key', ask(2, 'rp_vehicles:drive', v - 5000)) at(2, depot)
-- Beenden mit Kaution
ok(A(1, 'close', false), 'Ende') FX.run(1000) eq(shift(1), false, 'vorbei') eq(W.cars[v], nil, 'Wagen weg') eq(n('SELECT deposit n FROM job_members WHERE character_id=' .. c1), 0, 'zurück') eq(bank(1), b0 + n('SELECT SUM(delta) n FROM money_log WHERE reason LIKE "Lohn%" AND character_id=' .. c1), 'Rechnung stimmt')
eq(JX('IsOnDuty', 1), false, 'Feierabend')
-- Teleport-Cheat: Halte ohne Fahrzeit
ok(A(3, 'begin', 'cash'), 'bar') v = van(3) local cheatStart = FX.now for _ = 1, 8 do local t = shift(3).work.target carTo(v, t) at(3, t, 3) A(3, 'parcel:take') at(3, t) A(3, 'parcel:deliver') end
ok(shift(3).earned <= (C.PaceBuffer + (FX.now - cheatStart) / 1000 * C.MaxPace) / 3600 * 2000 + 8, 'Cheater gebremst: ' .. shift(3).earned) local c0 = shift(3).earned
at(3, { x = 0, y = 0, z = 30 }) err('Ende nur am Depot', 'vehicle_missing', A(3, 'close', false)) local cc = cash(3) ok(A(3, 'close', true), 'abbrechen') FX.run(1000) eq(cash(3), cc, 'Kaution weg') eq(n('SELECT deposit n FROM job_members WHERE character_id=' .. c3), 0, 'nicht später')
at(3, depot) ok(A(3, 'begin', 'cash'), 'neu') v = van(3) local t = shift(3).work.target carTo(v, t) at(3, t, 3) A(3, 'parcel:take') at(3, t) A(3, 'parcel:deliver') ok(shift(3).earned < 5, 'kein neuer Vorsprung')
-- Zerstört
local idV for id, r in pairs(veh.Vehicles.all) do if r.service then idV = id end end ok(idV < 0, 'negative Nummer') ok(vex('Impound', idV, 'wreck', 0), 'Wrack') FX.run(1000) eq(shift(3), false, 'Schicht vorbei') eq(n('SELECT deposit n FROM job_members WHERE character_id=' .. c3), 0, 'Kaution weg') eq(n('SELECT COUNT(*) n FROM vehicles'), 0, 'nie in der Datenbank')
-- Verbindung weg mitten in der Tour, Paket in der Hand: Lohn und Kaution kommen
at(1, depot) ok(A(1, 'begin', 'bank'), 'wieder') v = van(1) secs(600) ok(deliver(1), 'ein Halt') local earned, t = shift(1).earned, shift(1).work.target carTo(v, t) at(1, t, 3) ok(A(1, 'parcel:take'), 'in der Hand')
leave(1) FX.run(1000) eq(W.cars[v], nil, 'Wagen weg') local db = n('SELECT bank n FROM characters WHERE id=' .. c1) eq(n('SELECT pending+deposit n FROM job_members WHERE character_id=' .. c1), 0, 'alles offline ausgezahlt')
join(1) play(1) FX.run(500) eq(bank(1), db, 'stimmt') eq(ex('GetItemCount', 1, 'parcel'), 0, 'altes Paket weg') eq(JX('GetJob', 1).label, 'Paketbote', 'Beruf gemerkt')
-- Absturz: offener Lohn und Kaution kommen beim nächsten Mal
sql('UPDATE job_members SET pending=100, deposit=250 WHERE character_id=' .. c2) local bs = bank(2) + cash(2) leave(2) join(2) play(2) FX.run(1000) eq(bank(2) + cash(2), bs + 350, 'Nachzahlung')
-- Müllabfuhr
for _, s in ipairs { 1, 2 } do ok(JX('SetJob', s == 1 and c1 or c2, 'trash'), 'Wechsel') end depot = C.Jobs.trash.depot.pos at(1, depot) at(2, depot) ok(A(1, 'begin', 'bank'), 'Müll') ok(A(1, 'open', true), 'offen') ok(A(2, 'join', shift(1).id), 'dabei') serve() v = van(1)
local s = shift(1).work.target carTo(v, s) local bin = { x = s.x + 10, y = s.y, z = s.z } at(1, bin) err('zu weit', 'too_far', A(1, 'trash:grab', s.x + 30, s.y, s.z)) err('Unsinn', 'invalid_data', A(1, 'trash:grab', 'a')) err('kein Sack', 'no_bag', A(1, 'trash:dump'))
at(1, { x = s.x + 90, y = s.y, z = s.z }) err('Radius', 'too_far', A(1, 'trash:grab', s.x + 90, s.y, s.z))
local function bag(src, p) at(src, p) local r, e = A(src, 'trash:grab', p.x, p.y, p.z) if not r then return r, e end FX.run(1500) at(src, W.cars[v].coords) return A(src, 'trash:dump') end
ok(bag(1, bin), '1') ok(bag(1, bin), '2') ok(bag(2, bin), '3') err('leer', 'bin_empty', bag(1, bin)) eq(shift(2).work.done, 3, 'drei')
local bin2 = { x = s.x, y = s.y + 10, z = s.z } at(1, bin2) ok(A(1, 'trash:grab', bin2.x, bin2.y, bin2.z), '4') err('voll', 'hands_full', A(1, 'trash:grab', bin2.x, bin2.y, bin2.z)) at(1, W.cars[v].coords) err('zu schnell', 'busy', A(1, 'trash:dump')) FX.run(1200)
at(2, bin2) ok(A(2, 'trash:grab', bin2.x, bin2.y, bin2.z), '5') at(2, W.cars[v].coords) ok(A(1, 'trash:dump'), 'rein') at(1, bin2) err('nicht mehr als nötig', 'enough_bags', A(1, 'trash:grab', bin2.x + 3, bin2.y, bin2.z))
FX.run(1500) local before = shift(1).earned ok(A(2, 'trash:dump'), 'fertig') eq(shift(1).work.index, 2, 'nächster Halt') ok(shift(1).earned > before, 'Lohn')
-- Überspringen: nur der Leiter, nur für erledigte Säcke
err('Leiter', 'not_leader', A(2, 'skip')) local e = shift(1).earned ok(A(1, 'skip'), 'überspringen') eq(shift(1).earned, e, 'kein Lohn') eq(shift(1).work.index, 3, 'weiter')
-- Der Leiter geht: Der Kollege macht weiter
local lead = bank(1) ok(A(1, 'leave'), 'Leiter geht') FX.run(1000) eq(shift(1), false, 'raus') eq(shift(2).leader, true, 'übernimmt') eq(bank(1), lead + e + 250, 'Lohn und Kaution') ok(W.cars[v], 'Wagen bleibt')
for _ = 1, 4 do ok(A(2, 'skip'), 'weiter') end eq(shift(2).work.phase, 'return', 'zurück') carTo(v, depot) at(2, depot) local b2 = bank(2) ok(A(2, 'close', false), 'Ende') FX.run(1000) eq(bank(2) - b2, n('SELECT delta n FROM money_log WHERE character_id=' .. c2 .. ' ORDER BY id DESC LIMIT 1'), 'nur Lohn')
-- Alles übersprungen: kein Lohn für den Rückweg
at(2, depot) secs(300) ok(A(2, 'begin', 'bank'), 'leer') b2 = bank(2) for _ = 1, 6 do ok(A(2, 'skip'), 'weiter') end carTo(van(2), depot) ok(A(2, 'close', false), 'Ende') FX.run(1000) eq(bank(2), b2 + 250, 'nur Kaution')
-- Kündigen, Rang bleibt
at(1, C.JobCenter.pos) sql('INSERT INTO job_experience (character_id, job, seconds) VALUES (' .. c1 .. ', "taxi", 10795)') leave(1) join(1) play(1) FX.run(500) at(1, C.JobCenter.pos) ok(A(1, 'take', 'taxi'), 'Taxi') eq(JX('GetJob', 1).grade, 1, 'noch Rang 1')
-- Taxi
depot = C.Jobs.taxi.depot.pos at(1, depot) ok(A(1, 'begin', 'bank'), 'Taxischicht') serve() v = van(1) err('nicht am Steuer', 'not_driver', A(1, 'taxi:next')) sit(1, v, true) ok(ask(1, 'rp_vehicles:drive', v - 5000), 'fahren') err('kein Kollege', 'invalid_data', A(1, 'open', true))
err('niemand da', 'no_passenger', A(1, 'taxi:meter')) local o = W.cars[v].coords ok(A(1, 'taxi:next'), 'Fahrgast') err('schon einer', 'busy', A(1, 'taxi:next')) local r = shift(1).work eq(r.phase, 'pickup', 'abholen') local first = r.target err('zu weit', 'too_far', A(1, 'taxi:pickup')) err('Reihenfolge', 'no_ride', A(1, 'taxi:dropoff'))
secs(90) carTo(v, r.target) ok(A(1, 'taxi:pickup'), 'eingestiegen') r = shift(1).work eq(r.phase, 'drive', 'fahren') local a1, a2 = first, r.target err('zu weit', 'too_far', A(1, 'taxi:dropoff')) secs(120) carTo(v, r.target) local b1, c1c = bank(1), cash(1)
local okay, pay = A(1, 'taxi:dropoff') ok(okay and pay.fare > 0, 'bezahlt') local T = C.Jobs.taxi local function way(p, q) return math.sqrt((p.x - q.x) ^ 2 + (p.y - q.y) ^ 2) * C.Detour / T.speed end near(pay.fare, 2000 * (way(o, a1) + way(a1, a2) + T.handling) / 3600 * T.wageShare, 1, 'Fahrpreis') FX.run(1000) eq(bank(1), b1 + pay.fare, 'aufs Konto') eq(cash(1), c1c + pay.tip, 'Trinkgeld bar') ok(pay.tip >= pay.fare * .05 - 1 and pay.tip <= pay.fare * .2 + 1, 'Trinkgeld') eq(JX('GetJob', 1).gradeLabel, 'Geübt', 'aufgestiegen')
-- Unfall: weniger Trinkgeld
ok(A(1, 'taxi:next'), 'noch einer') secs(200) carTo(v, shift(1).work.target) ok(A(1, 'taxi:pickup'), 'rein') secs(100) W.cars[v].body = 700 carTo(v, shift(1).work.target) okay, pay = A(1, 'taxi:dropoff') eq(pay.tip, 0, 'kein Trinkgeld') ok(A(1, 'taxi:next'), 'und') ok(A(1, 'taxi:cancel'), 'absagen') eq(shift(1).work.phase, 'free', 'frei')
-- Ruf übers Handy
local function P(src, name, d) FX.run(800) return ask(src, 'rp_phone:' .. name, d) end
at(5, { x = 100, y = -500, z = 30 }) ok(P(5, 'open'), 'Handy') local taxi for _, s in ipairs(P(5, 'open').services or {}) do if s.number == 8294 then taxi = s end end ok(taxi and taxi.name == 'Taxi', 'steht in den Kontakten')
ok(P(5, 'send', { to = 8294, text = 'Zum Strand bitte' }), 'rufen') FX.run(500) local call = ok(last('rp_jobs:client:taxiCall', 1), 'Ruf kommt an') eq(call.text, 'Zum Strand bitte', 'Text') eq(call.coords.x, 100, 'Ort') eq(last('rp_jobs:client:taxiCall', 2), nil, 'nur Fahrer')
err('falsch', 'call_gone', A(1, 'taxi:accept', 999)) ok(A(1, 'taxi:accept', call.id), 'annehmen') err('weg', 'call_gone', A(1, 'taxi:accept', call.id)) eq(shift(1).work.kind, 'call', 'unterwegs') FX.run(500) ok(n('SELECT COUNT(*) n FROM phone_messages WHERE text LIKE "%unterwegs%"') == 1, 'Antwort aufs Handy')
carTo(v, { x = 105, y = -500, z = 30 }) sit(5, v, false) ok(A(1, 'taxi:meter'), 'Uhr läuft') eq(shift(1).work.meter, true, 'läuft') FX.run(100) for i = 1, 20 do carTo(v, { x = 105 + i * 50, y = -500, z = 30 }) FX.run(2000) end near(last('rp_jobs:client:meter', 5).amount, 50, 1, 'ein Kilometer')
local b5, d1 = bank(5), bank(1) ok(A(1, 'taxi:meter'), 'Ende') local bill = ok(last('rp_jobs:client:bill', 5), 'Rechnung') err('erst zahlen', 'open_bill', A(1, 'taxi:meter')) err('Konto', 'invalid_account', A(5, 'pay', 'gold')) ok(A(5, 'pay', 'bank'), 'zahlen') eq(bank(5), b5 - bill.amount, 'abgebucht') eq(bank(1), d1 + bill.amount, 'gutgeschrieben') err('nur einmal', 'no_bill', A(5, 'pay', 'bank'))
-- Aussteigen stoppt die Uhr, ablehnen geht
ok(A(1, 'taxi:meter'), 'noch mal') at(5, { x = 1105, y = -500, z = 30 }) FX.run(2500) eq(shift(1).work.meter, false, 'gestoppt') ok(A(5, 'pay', false), 'ablehnen')
sit(1, v, true) carTo(v, depot) ok(A(1, 'close', false), 'Feierabend') FX.run(500) ok(P(5, 'send', { to = 8294, text = 'Hallo?' }), 'keiner da') FX.run(500) ok(n('SELECT COUNT(*) n FROM phone_messages WHERE text LIKE "%kein Taxi%"') == 1, 'Absage')
-- Polizei als Beispiel für ein fremdes Skript
local env = FX.resource('rp_police', { 'rp_core/import.lua' }) local function PX(name, ...) local r local a = table.pack(...) CreateT(function() r = table.pack(env.exports.rp_jobs[name](nil, table.unpack(a, 1, a.n))) end) for _ = 1, 500 do if r then break end FX.run(10) end return table.unpack(r, 1, r.n) end
err('Name', 'job_taken', PX('RegisterJob', 'taxi', { label = 'x', grades = { { label = 'a' } } }))
ok(PX('RegisterJob', 'police', { label = 'Polizei', salary = true, salaryFrom = 'account', account = true, service = { number = 911, label = 'Notruf' }, grades = { { label = 'Anwärter', wage = 2400 }, { label = 'Chef', wage = 4000, rights = { 'hire', 'funds' } } } }), 'anmelden')
at(1, C.JobCenter.pos) eq(#A(1, 'center').jobs, 4, 'nicht im Jobcenter') err('nicht frei', 'unknown_job', A(1, 'take', 'police')) err('Rang', 'invalid_grade', PX('SetJob', c1, 'police', 3)) err('wer', 'character_not_found', PX('SetJob', 9999, 'police', 1))
ok(PX('SetJob', c1, 'police', 2), 'Chef') ok(PX('SetJob', c2, 'police', 1), 'Anwärter') leave(2) ok(PX('SetJob', c2, 'police', 2), 'befördert, offline') ok(PX('SetJob', c2, 'police', 1), 'zurück') eq(#PX('GetEmployees', 'police'), 2, 'Mitarbeiter')
eq(PX('HasRight', 1, 'hire'), true, 'Recht') eq(PX('HasRight', 1, 'x'), false, 'kein Recht') ok(PX('SetDuty', 1, true), 'Dienst') eq(#PX('GetOnDuty', 'police'), 1, 'einer') FX.run(200)
b1 = bank(1) for i = 1, 11 do at(1, { x = i * 20, y = 0, z = 30 }) FX.run(60000) end eq(bank(1), b1, 'Kasse leer') ok(PX('AddFunds', 'police', 5000, 'Start'), 'Kasse') err('zu viel', 'insufficient_funds', PX('RemoveFunds', 'police', 6000, 'x'))
for i = 1, 11 do at(1, { x = i * 20, y = 0, z = 30 }) FX.run(60000) end eq(bank(1), b1 + 667, 'Gehalt') eq(PX('GetBalance', 'police'), 4333, 'aus der Kasse') for _ = 1, 40 do FX.run(60000) end ok(bank(1) <= b1 + 667, 'AFK verdient nichts')
ok(PX('WithdrawFunds', 1, 'bank', 333), 'abheben') eq(PX('GetBalance', 'police'), 4000, 'weniger') ok(PX('DepositFunds', 1, 'bank', 100), 'einzahlen') eq(#PX('GetFundsLog', 'police', 10), 4, 'Verlauf') err('Betrag', 'invalid_amount', PX('WithdrawFunds', 1, 'bank', -5))
FX.trigger('onResourceStop', 'rp_police') eq(JX('GetJob', 1).name, false, 'Skript aus') ok(PX('RegisterJob', 'police', { label = 'Polizei', grades = { { label = 'A' }, { label = 'B' } } }), 'wieder da') eq(JX('GetJob', 1).gradeLabel, 'B', 'Rang noch da') ok(PX('SetJob', c1, nil), 'entlassen') eq(JX('GetJob', 1).name, false, 'arbeitslos')
-- Zwei Klicks auf einmal, Datenbank weg
ok(JX('SetJob', c1, 'parcel'), 'Post') at(1, C.Jobs.parcel.depot.pos) b1 = bank(1) FX.net(1, 'rp_core:cb:request:rp_jobs:begin', 'a', 'bank') FX.net(1, 'rp_core:cb:request:rp_jobs:begin', 'b', 'bank') FX.run(5000) eq(bank(1), b1 - 250, 'nur eine Kaution') local count = 0 for _ in pairs(W.cars) do count = count + 1 end eq(count, 1, 'nur ein Wagen')
FX.trigger('onResourceStop', 'rp_jobs') FX.run(100) count = 0 for _ in pairs(W.cars) do count = count + 1 end eq(count, 0, 'aufgeräumt')
-- Verdienst je Stunde: gemütliches Tempo (wie eingestellt) über viele Touren
for _, name in ipairs { 'parcel', 'trash' } do
  local set, meters, time, stops = C.Jobs[name], 0, 0, 0
  for _ = 1, 300 do local from = set.depot.pos for _, s in ipairs(jobs.Shift.route(name, name == 'parcel' and jobs.Places.Doors or jobs.Places.Bins)) do time = time + jobs.Shift.driveSeconds(name, from, s) + set.handling * (set.bags or 1) stops = stops + 1 from = s end time = time + jobs.Shift.driveSeconds(name, from, set.depot.pos) end
  if os.getenv 'LAUT' then print(('%s: Tour %.0f min, %.0f $, je Halt %.0f $'):format(name, time / 300 / 60, time / 300 / 3600 * 2000, time / stops / 3600 * 2000)) end
  ok(time / 300 > 360 and time / 300 < 2400, name .. ': Tour zu kurz oder zu lang') eq(stops, 300 * set.stops, 'Halte')
end
eq(FX.errors or 0, 0, 'Fehler im Hintergrund') print('OK Jobs', pass)
