-- Nachgebaute FiveM-Serverumgebung mit echter MariaDB
local cjson = require 'cjson'
cjson.encode_sparse_array(false)
local luasql = require('luasql.mysql').mysql()
FX = { now = 0, exportsOf = {}, handlers = {}, clientLog = {}, players = {}, state = {}, latency = 0, dbFail = false }
local con = assert(luasql:connect(os.getenv('TESTDB') or 't', 't', 't', '127.0.0.1'))
FX.con = con
local function copy(v, seen)
  if type(v) ~= 'table' then return v end
  local r = {} for k, x in pairs(v) do r[k] = copy(x) end return r
end
FX.copy = copy
local threads = {}
local function resume(t)
  local ok, w = coroutine.resume(t.co)
  if not ok then print('THREAD ERROR ' .. tostring(w) .. debug.traceback(t.co)) FX.errors = (FX.errors or 0) + 1 return end
  if coroutine.status(t.co) ~= 'dead' and type(w) == 'number' then t.at = FX.now + w threads[#threads + 1] = t end
end
FX.resume = resume
local function spawn(fn) local t = { co = coroutine.create(fn), at = FX.now } t.self = t; FX.cur = FX.cur; resume(t) return t end
function FX.run(ms)
  local stop = FX.now + ms
  while true do
    local best
    for i, t in ipairs(threads) do if t.at <= stop and (not best or t.at < threads[best].at) then best = i end end
    if not best then break end
    local t = table.remove(threads, best)
    FX.now = math.max(FX.now, t.at)
    resume(t)
  end
  FX.now = stop
end
local function esc(v)
  if v == nil then return 'NULL' end
  if type(v) == 'number' then return tostring(math.tointeger(v) or v) end
  return "'" .. con:escape(tostring(v)) .. "'"
end
local function bind(sql, params) local i = 0 return (sql:gsub('%?', function() i = i + 1 return (esc(params[i]):gsub('%%', '%%')) end)) end
local INT = { id=1, cash=1, bank=1, n=1 }
local function exec(sql, params)
  local r, err = con:execute(bind(sql, params or {}))
  if not r then return nil, err end
  if type(r) == 'number' then return r end
  local rows, types = {}, r:getcoltypes() local names = r:getcolnames()
  local row = r:fetch({}, 'a')
  while row do
    local o = {}
    for i, n in ipairs(names) do local v = row[n] if v ~= nil and types[i]:match('number') then v = math.tointeger(tonumber(v)) or tonumber(v) end o[n] = v end
    o.__first = row[names[1]] and o[names[1]] rows[#rows + 1] = o row = r:fetch({}, 'a')
  end
  r:close() return rows
end
local function later(cb, ...) local a = table.pack(...) threads[#threads + 1] = { at = FX.now + 5, co = coroutine.create(function() cb(table.unpack(a, 1, a.n)) end) } end
local function strip(rows) for _, r in ipairs(rows) do r.__first = nil end return rows end
FX.exportsOf.oxmysql = {
  query = function(sql, p, cb) if FX.dbFail then return later(cb, nil, 'fail') end local r, e = exec(sql, p) later(cb, r and (type(r)=='table' and strip(r) or r), e) end,
  single = function(sql, p, cb) local r, e = exec(sql, p) later(cb, r and r[1] and strip(r)[1] or nil, e) end,
  scalar = function(sql, p, cb) local r, e = exec(sql, p) later(cb, r and r[1] and r[1].__first or nil, e) end,
  insert = function(sql, p, cb) local r, e = exec(sql, p) later(cb, r and con:getlastautoid(), e) end,
  update = function(sql, p, cb) local r, e = exec(sql, p) later(cb, r, e) end,
  transaction = function(qs, p, cb)
    if FX.dbFail then return later(cb, false) end
    con:execute('START TRANSACTION')
    for _, q in ipairs(qs) do local r, e = exec(q.query, q.values) if not r then print('SQL', e) con:execute('ROLLBACK') return later(cb, false) end end
    con:execute('COMMIT') later(cb, true)
  end,
}
local function trigger(name, ...)
  for _, h in ipairs(FX.handlers[name] or {}) do
    local a = copy(table.pack(...)) local src = FX.source
    local t = { at = FX.now, co = coroutine.create(function() h.env.source = src h.fn(table.unpack(a, 1, a.n)) end) }
    resume(t)
  end
end
FX.trigger = trigger
function FX.net(src, name, ...) FX.source = src trigger(name, ...) FX.source = nil end
function FX.resource(name, files)
  local env = setmetatable({}, { __index = _G }) env._G = env
  FX.exportsOf[name] = FX.exportsOf[name] or {}
  env.json = { encode = cjson.encode, decode = cjson.decode }
  env.print = function(s) if not FX.quiet then print('  [' .. name .. '] ' .. tostring(s):gsub('%^%d', '')) end end
  env.CreateThread = spawn env.Wait = function(ms) coroutine.yield(math.max(ms or 0, 1)) end
  env.SetTimeout = function(ms, fn) threads[#threads + 1] = { at = FX.now + ms, co = coroutine.create(fn) } end
  env.Citizen = { CreateThreadNow = spawn, Await = function(p) while p.s == nil do coroutine.yield(1) end if p.s then return p.v end error(p.v, 0) end }
  env.promise = { new = function() return { resolve = function(self, v) self.s = true self.v = v end, reject = function(self, v) self.s = false self.v = v end } end }
  env.GetCurrentResourceName = function() return name end
  env.GetInvokingResource = function() return FX.invoker or name end
  env.GetResourceState = function(n) return FX.exportsOf[n] and not (FX.stopped and FX.stopped[n]) and 'started' or 'missing' end
  env.GetGameTimer = function() return FX.now end
  env.IsDuplicityVersion = function() return true end
  env.GetConvar = function(_, d) return 'on' end
  env.AddEventHandler = function(n, fn) FX.handlers[n] = FX.handlers[n] or {} table.insert(FX.handlers[n], { fn = fn, env = env, res = name }) end
  env.RegisterNetEvent = function(n, fn) if fn then env.AddEventHandler(n, fn) end end
  env.TriggerEvent = trigger
  env.TriggerClientEvent = function(n, src, ...) FX.clientLog[#FX.clientLog + 1] = { name = n, src = src, args = copy(table.pack(...)) } if FX.onClient then FX.onClient(n, src, ...) end end
  env.RegisterCommand = function(n, fn) FX['cmd_' .. n] = fn end
  env.exports = setmetatable({}, { __call = function(_, n, fn) FX.exportsOf[name][n] = fn end,
    __index = function(_, res) return setmetatable({}, { __index = function(_, fname) return function(_, ...) local f = assert(FX.exportsOf[res] and FX.exportsOf[res][fname], res .. '.' .. fname) local a = copy(table.pack(...)) FX.invoker = name return copy_ret(f(table.unpack(a, 1, a.n))) end end }) end })
  local P = FX.players
  env.GetPlayers = function() local r = {} for s in pairs(P) do r[#r + 1] = tostring(s) end return r end
  env.GetPlayerName = function(s) return P[tonumber(s)] and 'P' .. s end
  env.GetPlayerIdentifierByType = function(s) return 'license:' .. s end
  env.GetPlayerPed = function(s) return P[tonumber(s)] and tonumber(s) + 100 or 0 end
  env.DoesEntityExist = function() return true end
  env.GetEntityCoords = function(ped) local c = P[ped - 100].coords return { x = c.x, y = c.y, z = c.z } end
  env.GetEntityHeading = function() return 0.0 end
  env.GetEntityHealth = function(ped) return P[ped - 100].health end
  env.GetVehiclePedIsIn = function(ped) return P[ped - 100].vehicle or 0 end
  env.GetPlayerRoutingBucket = function(s) return P[tonumber(s)].bucket or 0 end
  env.SetPlayerRoutingBucket = function(s, b) P[tonumber(s)].bucket = b end
  env.SetRoutingBucketPopulationEnabled = function() end
  env.DropPlayer = function(s, r) print('DROP', s, r) end
  env.Player = function(s) FX.state[s] = FX.state[s] or {} return { state = { set = function(_, k, v) FX.state[s][k] = v end } } end
  for k, v in pairs(FX.over or {}) do env[k] = v end
  for _, f in ipairs(files) do local fn = assert(loadfile('../' .. f, 't', env)) spawn(fn) end
  return env
end
function copy_ret(...) local a = copy(table.pack(...)) return table.unpack(a, 1, a.n) end
