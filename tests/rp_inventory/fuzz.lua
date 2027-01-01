-- Zufällige Aktionen: Kein Item und kein Dollar darf entstehen oder verschwinden
dofile 'boot.lua' FX.quiet = true
for _, t in ipairs { 'inventories','character_appearance','money_log','characters','users','core_migrations' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end
boot() math.randomseed(tonumber(arg[1]) or 1)
join(1) play(1) join(2) play(2)
for s = 1, 2 do for _, i in ipairs { {'weapon_belt',1},{'weapon_pistol',1},{'ammo_9mm',90},{'vest',1},{'cigarettes',1},{'papers',9},{'ecola',12},{'medkit',2},{'bandage',7},{'weapon_knife',1},{'keys',3} } do assert(ex('AddItem', s, i[1], i[2])) end end
local Inv = inv.Inv
local function total()
  local t, ids = {}, {}
  local function add(item) t[item.name] = (t[item.name] or 0) + item.count assert(item.count >= 1 and math.type(item.count) == 'integer') assert(not ids[item.id], 'ID doppelt') ids[item.id] = true for _, x in pairs(item.items or {}) do add(x) end end
  local drops = {}
  for s = 1, 2 do local r = Inv.players[s] for _, l in ipairs { r.equip, r.pockets, r.keys } do for _, i in pairs(l) do add(i) end end if Inv.open[s] and Inv.open[s].other then drops[Inv.open[s].other] = true end end
  for d in pairs(drops) do for _, i in pairs(d.items) do add(i) end end
  t.cash = (t.cash or 0) + core('GetMoney', 1, 'cash', true) + core('GetMoney', 2, 'cash', true)
  local l = {} for k, v in pairs(t) do l[#l + 1] = k .. '=' .. v end table.sort(l) return table.concat(l, ' ')
end
view(1) view(2) local start, good, fails = total(), 0, {}
local zones = { 'equip','pockets','bag','belt','wallet','other','inner','keys' }
local eq = { 'hat','glasses','top','legs','shoes','vest','bag','belt' }
local r = math.random
for step = 1, 1500 do
  local s = r(2) local v = view(s) local list = {}
  for _, z in ipairs(zones) do for _, i in ipairs(z == 'equip' and v.equip or v[z] and v[z].items or {}) do list[#list + 1] = { zone = z, slot = i.slot, id = i.id, bag = z == 'inner' and v.inner.id or nil } end end
  local from = list[r(#list)] local z = zones[r(8)] local cnt = r(3) == 1 and r(6) or nil
  local acts = { function() return act(s, 'move', { from = from, to = { zone = z, slot = z == 'equip' and eq[r(8)] or r(20), bag = v.inner and v.inner.id }, count = cnt }) end, function() return act(s, 'store', { from = from, count = cnt }) end, function() return act(s, 'take', { from = from, count = cnt }) end, function() return act(s, 'give', { from = from, count = cnt, target = 3 - s }) end, function() return act(s, 'split', { from = from, count = r(4) }) end, function() return act(s, 'sort', {}) end, function() return act(s, 'cash', { mode = ({'out','drop','give'})[r(3)], amount = r(200), target = 3 - s }) end, function() return act(s, 'repack', { bag = v.inner and v.inner.id, take = r(2) == 1, from = r(2) == 1 and from or nil }) end, function() return act(s, 'open', { from = from }) end }
  local ok, e = acts[({1,1,1,1,2,3,3,4,5,6,7,8,8,9})[r(14)]]() if ok then good = good + 1 else fails[e or '?'] = (fails[e or '?'] or 0) + 1 end
  if step % 10 == 0 then local now = total() assert(now == start, 'Schritt ' .. step .. '\n' .. start .. '\n' .. now) end
end
local l = {} for k, v in pairs(fails) do l[#l + 1] = k .. ' ' .. v end
assert(not FX.errors) print('OK', good, 'erfolgreich;', table.concat(l, ', '))
