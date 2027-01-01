-- Fahrzeuge in der nachgebauten Umgebung: W.cars[entity]
dofile 'boot.lua'
W = { cars = {}, nextId = 5000, owner = 1, failSpawn = false }
local P = FX.players
local function car(e) return W.cars[e] end
FX.over = {
  joaat = function(s) return s end,
  CreateVehicleServerSetter = function(model, kind, x, y, z, h)
    assert(math.type(x) == 'float' and math.type(h) == 'float') if W.failSpawn then return 0 end
    W.nextId = W.nextId + 1
    W.cars[W.nextId] = { model = model, kind = kind, coords = { x = x, y = y, z = z }, h = h, engine = 0, body = 0, tank = 0, dirt = 0, state = {} } return W.nextId end,
  DoesEntityExist = function(e) return e and (e < 5000 or car(e) ~= nil) end,
  DeleteEntity = function(e) for _, p in pairs(P) do if p.vehicle == e then p.vehicle, p.driving = nil, nil end end W.cars[e] = nil end,
  GetEntityCoords = function(e) local c = e >= 5000 and assert(car(e), 'tote Entity').coords or P[e - 100].vehicle and car(P[e - 100].vehicle).coords or P[e - 100].coords return { x = c.x, y = c.y, z = c.z } end,
  GetEntityHeading = function(e) return e >= 5000 and car(e).h or 0.0 end,
  GetAllVehicles = function() local r = {} for e in pairs(W.cars) do r[#r + 1] = e end return r end,
  NetworkGetEntityFromNetworkId = function(n) return car(n + 5000) and n + 5000 or 0 end, NetworkGetNetworkIdFromEntity = function(e) return e - 5000 end,
  NetworkGetEntityOwner = function() return W.owner end, SetEntityOrphanMode = function(e, m) car(e).orphan = m end,
  GetVehiclePedIsIn = function(ped) return P[ped - 100].vehicle or 0 end,
  GetPedInVehicleSeat = function(e, seat) for s, p in pairs(P) do if p.vehicle == e and p.driving and seat == -1 then return s + 100 end end return 0 end,
  GetVehicleEngineHealth = function(e) return car(e).engine + 0.0 end, GetVehicleBodyHealth = function(e) return car(e).body + 0.0 end, GetVehiclePetrolTankHealth = function(e) return car(e).tank + 0.0 end,
  GetVehicleDirtLevel = function(e) return car(e).dirt + 0.0 end,
  Entity = function(e) local s = assert(car(e), 'Entity weg').state return { state = setmetatable({ set = function(_, k, v) s[k] = FX.copy(v) end }, { __index = s }) } end,
}
VEH = { 'rp_core/import.lua','rp_vehicles/shared/config.lua','rp_vehicles/shared/catalog.lua','rp_vehicles/server/storage.lua','rp_vehicles/server/vehicles.lua','rp_vehicles/server/keys.lua','rp_vehicles/server/garage.lua','rp_vehicles/server/fuel.lua','rp_vehicles/server/trunk.lua','rp_vehicles/server/api.lua','rp_vehicles/server/service.lua' }
function startVehicles() veh = FX.resource('rp_vehicles', VEH) FX.run(1500) return veh end
function dropTables() for _, t in ipairs { 'vehicles','inventories','character_appearance','money_log','characters','users','core_migrations' } do FX.con:execute('DROP TABLE IF EXISTS ' .. t) end end
-- Der Client wendet Farbe und Schäden an, wie client/world.lua
function applyAll() for e, c in pairs(W.cars) do local s = c.state.rpSetup if s then c.engine, c.body, c.tank, c.dirt = s.condition.engine, s.condition.body, s.condition.tank, s.condition.dirt c.plate = s.plate FX.net(W.owner, 'rp_vehicles:server:applied', e - 5000, s.token) end end FX.run(3500) end
function vex(name, ...) local r local a = table.pack(...) CreateT(function() r = table.pack(FX.exportsOf.rp_vehicles[name](table.unpack(a, 1, a.n))) end) for _ = 1, 500 do if r then break end FX.run(10) end return table.unpack(r, 1, r.n) end
function carOf(id) local n, found = 0, nil for e, c in pairs(W.cars) do if c.state.rpVehicle and c.state.rpVehicle.id == id then n, found = n + 1, e end end return found, n end
function sql(q) local c = assert(FX.con:execute(q)) if type(c) == 'number' then return c end local r = c:fetch({}, 'a') c:close() return r end
