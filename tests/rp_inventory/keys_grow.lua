dofile 'boot.lua'
for _, t in ipairs { 'inventories','character_appearance','money_log','characters','users','core_migrations' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end
boot()
local n=0
local function eq(a,b,m) assert(a==b, m..': '..tostring(a)..' statt '..tostring(b)) n=n+1 end
local LOOK = { body='male', clothes={ top={style=7,texture=2}, arms={style=1}, undershirt={style=4,texture=1}, legs={style=4,texture=0}, shoes={style=1}, hat={style=5}, glasses={style=-1} } }
join(1) play(1, LOOK)
local function add(i) return ex('AddItem',1,'keys',1,{vehicle=i,lock=1,plate='T '..i,model='X'}) end
eq(view(1).keys.slots,10,'leer')
for i=1,9 do assert(add(i)) end eq(view(1).keys.slots,10,'9 Schlüssel')
assert(add(10)) eq(view(1).keys.slots,20,'10 Schlüssel')
for i=11,25 do assert(add(i)) end
local v=view(1) eq(#v.keys.items,25,'alle am Bund') eq(v.keys.slots,30,'25 Schlüssel')
eq(find(v,'pockets','keys'),nil,'keiner in der Hose') eq(find(v,'bag','keys'),nil,'keiner im Rucksack')
-- in der neuen Reihe verschieben, dahinter nicht
local k for _,i in ipairs(v.keys.items) do if i.slot==25 then k=i end end
assert(act(1,'move',{from=P('keys',k),to={zone='keys',slot=30}}))
k.slot=30 local r,e=act(1,'move',{from=P('keys',k),to={zone='keys',slot=31}}) eq(r,false,'31 gesperrt') eq(e,'invalid','31 Fehler')
eq(ex('GetItemCount',1,'keys'),25,'Zahl') 
leave(1) join(1) play(1) v=view(1) eq(#v.keys.items,25,'nach Neuanmeldung') eq(v.keys.slots,30,'Plätze nach Neuanmeldung')
assert(ex('RemoveItem',1,'keys',20)) v=view(1) eq(#v.keys.items,5,'entfernt')
assert(ex('RemoveItem',1,'keys',5)) eq(view(1).keys.slots,10,'schrumpft')
print('Schlüsselbund OK '..n) os.exit(0)
