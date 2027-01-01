dofile 'fx.lua'
function boot()
  FX.resource('rp_core', { 'rp_core/shared/config.lua','rp_core/server/util.lua','rp_core/server/database.lua','rp_core/server/migrations.lua','rp_core/server/players.lua','rp_core/server/characters.lua','rp_core/server/money.lua','rp_core/server/api.lua','rp_core/server/main.lua','rp_core/server/commands.lua' })
  FX.resource('rp_appearance', { 'rp_core/import.lua','rp_appearance/config.lua','rp_appearance/shared/look.lua','rp_appearance/server/main.lua' })
  FX.resource('rp_characters', { 'rp_core/import.lua','rp_core/shared/config.lua','rp_characters/config.lua','rp_characters/server/main.lua' })
  inv = FX.resource('rp_inventory', { 'rp_core/import.lua','rp_inventory/shared/config.lua','rp_inventory/shared/items.lua','rp_inventory/server/storage.lua','rp_inventory/server/inventory.lua','rp_inventory/server/drops.lua','rp_inventory/server/clothes.lua','rp_inventory/server/weapons.lua','rp_inventory/server/needs.lua','rp_inventory/server/use.lua','rp_inventory/server/actions.lua','rp_inventory/server/main.lua','rp_inventory/server/api.lua' })
  FX.run(3000)
end
local n = 0
function ask(src, name, ...)
  n = n + 1 local id, res = 'q' .. n, nil
  local old = FX.onClient
  FX.onClient = function(e, s, i, ...) if e == 'rp_core:cb:response' and i == id then res = table.pack(...) end end
  FX.net(src, 'rp_core:cb:request:' .. name, id, ...)
  for _ = 1, 2000 do if res then break end FX.run(10) end
  FX.onClient = old
  assert(res, 'keine Antwort ' .. name)
  return table.unpack(res, 1, res.n)
end
function act(src, action, data) return ask(src, 'rp_inventory:act', action, data) end
function view(src) return ask(src, 'rp_inventory:open') end
function core(name, ...) local r local a = table.pack(...) local done CreateT(function() r = table.pack(FX.exportsOf.rp_core[name](table.unpack(a, 1, a.n))) done = true end) for _ = 1, 500 do if done then break end FX.run(10) end return table.unpack(r, 1, r.n) end
function ex(name, ...) local r local a = table.pack(...) local done CreateT(function() r = table.pack(FX.exportsOf.rp_inventory[name](table.unpack(a, 1, a.n))) done = true end) for _ = 1, 500 do if done then break end FX.run(10) end return table.unpack(r, 1, r.n) end
function CreateT(fn) local t = { co = coroutine.create(fn), at = FX.now } FX.resume(t) end
function join(src, x)
  FX.players[src] = { coords = { x = x or 0, y = 0, z = 30 }, health = 200 }
  FX.net(src, 'playerJoining') FX.run(200)
  FX.net(src, 'rp_core:server:clientReady') FX.run(200)
  FX.net(src, 'rp_characters:server:clientReady') FX.run(200)
end
function play(src, look)
  local list = core('GetCharacters', src)
  local id = list[1] and list[1].id or core('CreateCharacter', src, { firstname = 'Max', lastname = 'Muster', birthdate = '1990-01-02', gender = 'male' })
  assert(core('SelectCharacter', src, id)) FX.run(100)
  if look then assert(ask(src, 'rp_appearance:save', look)) end
  local c = FX.players[src].coords
  local target = core('GetCharacter', src).position or { x = -1037.87, y = -2737.98, z = 20.17 }
  FX.players[src].coords = { x = target.x, y = target.y, z = target.z }
  assert(ask(src, 'rp_characters:spawned')) FX.run(1000)
  return id
end
function leave(src) FX.net(src, 'playerDropped') FX.players[src] = nil FX.run(1000) end
function find(v, zone, name) for _, i in ipairs(zone == 'equip' and v.equip or v[zone] and v[zone].items or {}) do if i.name == name then return i end end end
function P(zone, i) return { zone = zone, slot = i.slot, id = i.id } end
