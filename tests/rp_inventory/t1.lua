dofile 'boot.lua'
for _, t in ipairs { 'inventories','character_appearance','money_log','characters','users','core_migrations' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end
boot()
local pass = 0
local function ok(c, m) if c then pass = pass + 1 else print('FEHLT: ' .. m, debug.traceback()) os.exit(1) end end
local function eq(a, b, m) ok(a == b, m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b)) end
local function err(m, want, r, e) ok(not r and e == want, m .. ': ' .. tostring(r) .. ' ' .. tostring(e)) end
local LOOK = { body = 'male', clothes = { top = { style = 7, texture = 2 }, arms = { style = 1 }, undershirt = { style = 4, texture = 1 }, legs = { style = 4, texture = 0 }, shoes = { style = 1 }, hat = { style = 5 }, glasses = { style = -1 } } }
join(1) local c1 = play(1, LOOK)
local v = view(1)
-- Start
ok(find(v,'pockets','wallet') and find(v,'wallet','id_card') and find(v,'equip','backpack') and find(v,'bag','water').count == 2, 'Startausrüstung')
eq(v.wallet.cash, 500, 'Bargeld bleibt'); eq(find(v,'equip','top').meta.style, 7, 'Oberteil'); ok(not find(v,'equip','glasses'), 'keine Brille')
eq(core('GetMetadata', 1, 'hunger'), 100, 'Hunger'); eq(FX.state[1].rpBackpack, true, 'Rucksack sichtbar')
-- Regeln
err('Sandwich in Hose', 'too_big_pockets', act(1,'move',{ from=P('bag',find(v,'bag','sandwich')), to={zone='pockets',slot=5} }))
err('Portemonnaie ablegen', 'fixed', act(1,'drop',{ from=P('pockets',find(v,'pockets','wallet')) }))
err('Menge 0', 'invalid', act(1,'move',{ from=P('bag',find(v,'bag','water')), to={zone='bag',slot=9}, count=0 }))
err('Menge -5', 'invalid', act(1,'move',{ from=P('bag',find(v,'bag','water')), to={zone='bag',slot=9}, count=-5 }))
err('Platz 99', 'invalid', act(1,'move',{ from=P('bag',find(v,'bag','water')), to={zone='bag',slot=99} }))
ok(ex('AddItem',1,'weapon_pistol',1),'Pistole'); 
v = view(1) ok(find(v,'bag','weapon_pistol'),'Pistole im Rucksack')
ok(act(1,'move',{ from=P('bag',find(v,'bag','weapon_pistol')), to={zone='pockets',slot=6} }),'Pistole in Tasche')
ok(ex('AddItem',1,'weapon_combatpistol',1),'2. Pistole') v = view(1)
err('zweite Pistole Hose','one_handgun', act(1,'move',{ from=P('bag',find(v,'bag','weapon_combatpistol')), to={zone='pockets',slot=5} }))
ok(act(1,'move',{ from=P('bag',find(v,'bag','weapon_combatpistol')), to={zone='pockets',slot=6} }),'Pistolen tauschen')
err('Gewehr ohne Dufflebag','too_long', ex('AddItem',1,'weapon_carbinerifle',1))
err('zweite Tasche','no_bag_in_bag', ex('AddItem',1,'dufflebag',1))
-- Teilen, stapeln, sortieren
v = view(1) ok(act(1,'split',{ from=P('bag',find(v,'bag','water')), count=1 }),'teilen')
eq(ex('GetItemCount',1,'water'),2,'Wasser gleich viel') ok(act(1,'sort',{}),'sortieren') v = view(1) eq(find(v,'bag','water').count,2,'zusammengelegt')
-- Geld
local function money() return core('GetMoney',1,'cash',true) + ex('GetItemCount',1,'cash') end
ok(act(1,'cash',{ mode='out', amount=120 }),'Geld raus') eq(core('GetMoney',1,'cash',true),380,'Konto') eq(ex('GetItemCount',1,'cash'),120,'lose') eq(money(),500,'Summe')
err('zu viel Geld','insufficient_funds', act(1,'cash',{ mode='out', amount=5000 })) eq(money(),500,'Summe') err('Geld -1','invalid_amount',act(1,'cash',{mode='out',amount=-1}))
v = view(1) ok(act(1,'move',{ from=P('pockets',find(v,'pockets','cash')), to={zone='wallet',slot=1} }),'Geld rein') eq(core('GetMoney',1,'cash',true),500,'wieder drin') eq(ex('GetItemCount',1,'cash'),0,'keins lose')
-- Boden, zweiter Spieler
ok(act(1,'cash',{ mode='drop', amount=50 }),'Geld ablegen') eq(core('GetMoney',1,'cash',true),450,'450')
join(2) play(2, LOOK) local w = view(2) ok(w.other and find(w,'other','cash').count == 50,'Spieler 2 sieht Geld')
ok(act(2,'take',{ from=P('other',find(w,'other','cash')) }),'aufheben') eq(ex('GetItemCount',2,'cash'),50,'50 bei 2') err('doppelt aufheben','not_found',act(1,'take',{ from={zone='other',slot=1} }))
-- Rucksack samt Inhalt ablegen, 2 hebt auf
v = view(1) local before = #v.bag.items ok(act(1,'drop',{ from=P('equip',find(v,'equip','backpack')) }),'Rucksack ab') v = view(1) ok(not v.bag,'kein Fach') eq(FX.state[1].rpBackpack,false,'nicht mehr sichtbar')
w = view(2) ok(act(2,'take',{ from=P('other',find(w,'other','backpack')) }),'tauscht mit eigenem') w = view(2) eq(#w.bag.items, before, 'jetzt meiner') ok(act(2,'take',{ from=P('other',find(w,'other','backpack')) }),'zurück tauschen') w = view(2)
ok(act(2,'move',{ from=P('equip',find(w,'equip','backpack')), to={zone='other',slot=2} }),'2 legt ab') w = view(2)
local mine for _, i in ipairs(w.other.items) do if i.filled == before then mine = i end end ok(mine,'meiner') ok(act(2,'take',{ from=P('other',mine) }),'2 nimmt meinen') w = view(2) ok(find(w,'bag','weapon_pistol'),'Inhalt dabei')
-- Geben
err('niemand','nobody_near',act(2,'give',{ from=P('bag',find(w,'bag','water')), target=77 }))
err('1 hat keine Tasche','target_full',act(2,'give',{ from=P('bag',find(w,'bag','sandwich')), target=1 }))
ok(act(2,'give',{ from=P('pockets',find(w,'pockets','cash')), count=20, target=1 }),'20 geben') eq(ex('GetItemCount',1,'cash'),20,'20 da') eq(ex('GetItemCount',2,'cash'),30,'30 übrig')
ok(act(2,'cash',{ mode='give', amount=100, target=1 }),'aus Portemonnaie geben') eq(core('GetMoney',1,'cash',true),550,'550')
FX.players[1].coords.x = FX.players[1].coords.x + 50 err('zu weit','nobody_near',act(2,'give',{ from=P('pockets',find(w,'pockets','cash')), target=1 }))
view(1) local v1 = view(1) ok(not v1.other,'Haufen außer Reichweite')
FX.players[1].coords.x = FX.players[1].coords.x - 50
-- Dufflebag und Gewehr
v = view(1) local bp = find(v,'other','backpack') ok(ex('AddItem',1,'dufflebag',1),'Dufflebag') ok(ex('AddItem',1,'weapon_carbinerifle',1),'Gewehr') ok(ex('AddItem',1,'ammo_rifle',70),'Munition') FX.run(500)
eq(ex('GetItemCount',1,'ammo_rifle'),70,'70 Schuss')
local look FX.exportsOf.test = {} CreateT(function() look = FX.exportsOf.rp_appearance.GetAppearance(1) end) FX.run(100) eq(look.clothes.bag.style,45,'Dufflebag sichtbar') eq(look.clothes.top.style,7,'Oberteil gleich') eq(look.clothes.undershirt.style,4,'Unterhemd gleich')
v = view(1) local gun = find(v,'bag','weapon_carbinerifle') local a, b = act(1,'use',{ from=P('bag',gun) }) ok(a and b == 'close','ziehen') eq(view(1).hand,gun.id,'in der Hand')
FX.net(1,'rp_inventory:server:reload',gun.id,0) FX.run(100) eq(ex('GetItemCount',1,'ammo_rifle'),40,'nachgeladen') FX.net(1,'rp_inventory:server:ammo',gun.id,12) FX.net(1,'rp_inventory:server:ammo',gun.id,30) FX.run(50)
v = view(1) eq(find(v,'bag','weapon_carbinerifle').meta.ammo,12,'12 im Magazin') FX.net(1,'rp_inventory:server:reload',gun.id,5) FX.run(50) eq(ex('GetItemCount',1,'ammo_rifle'),15,'25 verbraucht')
v = view(1) ok(act(1,'drop',{ from=P('bag',find(v,'bag','weapon_carbinerifle')) }),'Gewehr weg') eq(view(1).hand,nil,'Hand leer')
-- Kleidung ausziehen
v = view(1) ok(act(1,'use',{ from=P('equip',find(v,'equip','top')) }),'ausziehen') FX.run(500) CreateT(function() look = FX.exportsOf.rp_appearance.GetAppearance(1) end) FX.run(100) eq(look.clothes.top.style,15,'nackt') eq(look.clothes.arms.style,15,'Arme')
v = view(1) ok(act(1,'use',{ from=P('bag',find(v,'bag','top')) }),'anziehen') FX.run(500) CreateT(function() look = FX.exportsOf.rp_appearance.GetAppearance(1) end) FX.run(100) eq(look.clothes.top.style,7,'an') eq(look.clothes.undershirt.style,4,'Unterhemd zurück')
err('Hose in Kopf','wrong_place',act(1,'move',{ from=P('equip',find(view(1),'equip','legs')), to={zone='equip',slot='hat'} }))
-- Essen
core('SetMetadata',1,'thirst',30) ok(ex('AddItem',1,'water',1),'Wasser') v = view(1) ok(act(1,'use',{ from=P('bag',find(v,'bag','water')) }),'trinken') local tok for _, e in ipairs(FX.clientLog) do if e.name == 'rp_inventory:client:use' then tok = e.args[2] end end
FX.net(1,'rp_inventory:server:useDone',tok,true) FX.run(20) eq(ex('GetItemCount',1,'water'),1,'zu früh zählt nicht')
FX.run(6000) act(1,'use',{ from=P('bag',find(view(1),'bag','water')) }) for _, e in ipairs(FX.clientLog) do if e.name == 'rp_inventory:client:use' then tok = e.args[2] end end FX.run(4000) FX.net(1,'rp_inventory:server:useDone',tok,true) FX.run(50) eq(ex('GetItemCount',1,'water'),0,'getrunken') ok(core('GetMetadata',1,'thirst') > 65,'Durst gelöscht')
err('Rauchen ohne Feuerzeug','needs_lighter',(function() ex('AddItem',1,'cigarettes',1) return act(1,'use',{ from=P('pockets',find(view(1),'pockets','cigarettes')) }) end)())
-- Lager
ok(ex('OpenStash',1,'test',{ label='Schrank', slots=5, maxWeight=5000 }),'Lager') v = view(1) eq(v.other.kind,'stash','Lager offen') ok(act(1,'store',{ from=P('pockets',find(v,'pockets','cigarettes')) }),'einlagern') ok(ex('AddItem',1,'medkit',4),'4 Kästen') 
for i = 1, 3 do ok(act(1,'store',{ from=P('bag',find(view(1),'bag','medkit')) }),'Kasten ' .. i) end err('Lager zu schwer','other_too_heavy',act(1,'store',{ from=P('bag',find(view(1),'bag','medkit')) }))
FX.net(1,'rp_inventory:server:close')
-- Neu verbinden
ok(act(1,'quick',{ slot=1, from=P('pockets',find(view(1),'pockets','phone')) }) ,'Handy im Schnellzugriff') ok(act(1,'quick',{ slot=2, from=P('bag',find(view(1),'bag','medkit')) }),'Schnellzugriff')
local function dump(v) local r = {} for _, z in ipairs { 'equip','pockets','bag','belt','wallet' } do for _, i in ipairs(z=='equip' and v.equip or v[z] and v[z].items or {}) do r[#r+1] = z..i.slot..i.name..i.count..i.id end end table.sort(r) return table.concat(r,'|') end
local was = dump(view(1)) leave(1) join(1) play(1) eq(dump(view(1)),was,'nach Neuverbinden gleich') eq(#view(1).quick,2,'Schnellzugriff noch da')
-- Umpacken: Rucksack liegt am Boden, Dufflebag wird getragen
join(3) play(3) join(4) play(4) for i = 3, 4 do FX.players[i].coords.x = 900 end
local function I(v, name) local p = P('inner', find(v,'inner',name)) p.bag = v.inner.id return p end
ok(ex('AddItem',3,'medkit',2),'Kästen') v = view(3) ok(act(3,'drop',{ from=P('equip',find(v,'equip','backpack')) }),'ab') ok(ex('AddItem',3,'dufflebag',1),'Duffle') ok(ex('AddItem',3,'weapon_carbinerifle',1),'Gewehr')
v = view(3) ok(v.inner and v.inner.name == 'backpack' and #v.inner.items >= 3,'Rucksack offen') local n = #v.inner.items
ok(act(3,'move',{ from=I(v,'water'), to={zone='bag',slot=20} }),'einzeln ziehen') v = view(3) eq(find(v,'bag','water').slot,20,'in der Dufflebag') eq(#v.inner.items,n-1,'einer weniger')
err('Gewehr in Rucksack','too_long',act(3,'move',{ from=P('bag',find(v,'bag','weapon_carbinerifle')), to={zone='inner',slot=15,bag=v.inner.id} }))
err('ohne Taschen-ID','not_found',act(3,'move',{ from=P('bag',find(v,'bag','water')), to={zone='inner',slot=15} }))
err('Tasche in sich','no_bag_in_bag',act(3,'move',{ from=P('other',find(v,'other','backpack')), to={zone='inner',slot=15,bag=v.inner.id} }))
err('Portemonnaie hinein','fixed',act(3,'repack',{ bag=v.inner.id, from=P('pockets',find(v,'pockets','wallet')) }))
err('benutzen am Boden','take_first',act(3,'use',{ from=I(v,'sandwich') }))
w = view(4) eq(w.inner.id,v.inner.id,'4 sieht dieselbe')
ok(act(3,'repack',{ bag=v.inner.id, take=true }),'alles nehmen') v = view(3) eq(#v.inner.items,0,'leer') ok(find(v,'bag','sandwich') and find(v,'bag','weapon_carbinerifle'),'alles da')
ok(act(3,'repack',{ bag=v.inner.id }),'alles zurück') v = view(3) eq(#v.bag.items,1,'nur das Gewehr bleibt') ok(find(v,'bag','weapon_carbinerifle'),'Gewehr')
ok(act(3,'repack',{ bag=v.inner.id, from=P('pockets',find(v,'pockets','phone')) }),'Handy hinein') v = view(3) ok(find(v,'inner','phone'),'Handy drin') ok(act(3,'take',{ from=I(v,'phone') }),'Handy raus') v = view(3) ok(find(v,'pockets','phone'),'in der Hose')
ok(act(4,'drop',{ from=P('equip',find(w,'equip','backpack')) }),'4 legt ab') ok(act(4,'take',{ from=P('other',find(v,'other','backpack')) }),'4 nimmt den offenen')
err('weg','not_found',act(3,'take',{ from=I(v,'sandwich') })) err('weg 2','not_found',act(3,'repack',{ bag=v.inner.id, take=true }))
v = view(3) ok(v.inner,'nächste Tasche offen') ok(act(3,'take',{ from=P('other',find(v,'other','backpack')) }),'tauschen') v = view(3) eq(v.bag.name,'backpack','Rucksack an') eq(v.inner.name,'dufflebag','Dufflebag liegt')
ok(act(3,'move',{ from=P('other',find(v,'other','dufflebag')), to={zone='equip',slot='bag'} }),'ziehen tauscht') v = view(3) ok(find(v,'bag','weapon_carbinerifle'),'Gewehr dabei')
ok(ex('AddItem',3,'weapon_belt',1),'Gurt') v = view(3) act(3,'drop',{ from=P('equip',find(v,'equip','weapon_belt')) }) v = view(3) eq(v.inner.name,'backpack','Tasche vor Gurt') ok(act(3,'open',{ from=P('other',find(v,'other','weapon_belt')) }),'Gurt öffnen') eq(view(3).inner.name,'weapon_belt','Gurt offen')
err('fremde Tasche öffnen','invalid',act(3,'open',{ from=P('equip',find(view(3),'equip','dufflebag')) }))
ok(ex('OpenStash',3,'zwei',{ label='Schrank', slots=5, maxWeight=9000 }),'Lager') v = view(3) ok(not v.inner,'keine Tasche') ok(act(3,'store',{ from=P('equip',find(v,'equip','dufflebag')) }),'Dufflebag ins Lager') v = view(3) eq(v.inner.name,'dufflebag','im Lager offen')
ok(ex('AddItem',3,'ammo_9mm',20),'Munition') v = view(3) ok(act(3,'repack',{ bag=v.inner.id, from=P('pockets',find(v,'pockets','ammo_9mm')) }),'hinein') ex('CloseInventory',3) ok(ex('OpenStash',3,'zwei',{ label='Schrank', slots=5, maxWeight=9000 }),'wieder auf') ok(find(view(3),'inner','ammo_9mm'),'gespeichert')
leave(3) leave(4)
-- Tod
v = view(1) ok(act(1,'cash',{mode='out',amount=30}),'30 lose') ask(1,'rp_characters:respawning') FX.run(200) v = view(1) ok(not v.bag and find(v,'pockets','wallet') and find(v,'pockets','phone') and find(v,'equip','top') and not find(v,'pockets','cash'),'Persönliches bleibt') eq(core('GetMoney',1,'cash',true),520,'Portemonnaie bleibt') ok(v.other and find(v,'other','dufflebag') and find(v,'other','cash'),'Rest liegt da')
-- Tot = gesperrt
FX.players[1].health = 0 err('tot','dead',act(1,'sort',{})) FX.players[1].health = 200
-- Datenbankausfall
FX.dbFail = true ok(act(1,'take',{ from=P('other',find(view(1),'other','dufflebag')) }),'trotz Ausfall') FX.run(3000) FX.dbFail = false FX.run(7000) local s = dump(view(1)) leave(1) join(1) play(1) eq(dump(view(1)),s,'nach Ausfall gespeichert')
-- Editor
ok(ex and true) local new = FX.copy(LOOK) new.clothes.top = { style = 1, texture = 0 } CreateT(function() assert(FX.exportsOf.rp_appearance.SetAppearance(1,new,{'clothes'})) end) FX.run(1000) eq(find(view(1),'equip','top').meta.style,1,'neues Oberteil als Item') CreateT(function() look = FX.exportsOf.rp_appearance.GetAppearance(1) end) FX.run(100) eq(look.clothes.bag.style,45,'Dufflebag bleibt sichtbar')
FX.cmd_item(0,{'1','Verband','2'}) FX.run(50)
ok(not FX.errors,'Threadfehler')
print('OK, ' .. pass .. ' Prüfungen')
