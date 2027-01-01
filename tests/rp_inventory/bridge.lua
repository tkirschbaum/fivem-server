dofile 'boot.lua'
FX.quiet = true
for _, t in ipairs { 'inventories','character_appearance','money_log','characters','users','core_migrations' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end
boot()
local cjson = require 'cjson'
local LOOK = { body = 'male', clothes = { top = { style = 7, texture = 2 }, arms = { style = 1 }, undershirt = { style = 4, texture = 1 }, legs = { style = 4 }, shoes = { style = 1 }, hat = { style = 5 }, glasses = { style = 3 } } }
join(1) play(1, LOOK)
for _, i in ipairs { {'weapon_belt',1},{'weapon_pistol',1},{'ammo_9mm',48},{'vest',1},{'cigarettes',1},{'lighter',1},{'ecola',3},{'medkit',1},{'ducttape',2},{'bandage',3},{'weapon_knife',1},{'weapon_flashlight',1},{'papers',3},{'snack',2},{'ammo_shotgun',12} } do assert(ex('AddItem', 1, i[1], i[2])) end
for _, k in ipairs { {'46EEK572','Karin Sultan'},{'12ABC003','Gallivanter Baller'} } do assert(ex('AddItem',1,'keys',1,{ vehicle = 1, lock = 1, plate = k[1], model = k[2] })) end
local function out(t) io.stdout:write('@' .. cjson.encode(t) .. '\n') io.stdout:flush() end
out { ok = true, items = inv.Items }
for line in io.stdin:lines() do
  local function clean(t) for k, v in pairs(t) do if v == cjson.null then t[k] = nil elseif type(v) == 'table' then clean(v) end end return t end
  local m = clean(cjson.decode(line))
  if m.kind == 'open' then out { ok = true, state = view(1) }
  elseif m.kind == 'act' then local ok, err = act(1, m.action, m.data) FX.run(300) out { ok = ok == true, error = not ok and err or nil, state = view(1) }
  elseif m.kind == 'ex' then local ok, err = ex(table.unpack(m.args)) out { ok = ok and true or false, error = err, state = view(1) }
  end
end
