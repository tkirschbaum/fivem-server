local security = GangSecurity
local assertions = 0

local function equal(actual, expected)
    assertions = assertions + 1
    assert(actual == expected, ('expected %s, got %s'):format(tostring(expected), tostring(actual)))
end

local function actor(leader)
    return { char = { id = 1, name = 'Character' }, src = 1, leader = leader,
        member = { gang_id = 10, leader_id = leader and 1 or 2, priority = 25, balance = 300, xp = 100, reputation = 0 },
        permissions = { members = true } }
end

local function handler(name, ctx, data)
    return security.handlers[name].handler(ctx, data or {})
end

Test.reset()
equal(security.int(18, 1, 20), 18)
equal(security.int('18', 1, 20), nil)
equal(security.int(0/0, 1, 20), nil)
equal(security.int(2.4, 1, 20), nil)
equal(security.text('  Café  ', 1, 12), 'Café')
equal(security.text('x\0y', 1, 10), nil)
equal(security.text(string.char(255), 1, 10), nil)
local district = GangRules.territories.docks
equal(security.contains({ x = 120, y = -3100, z = 6 }, district), true)
equal(security.contains({ x = 120, y = -3100, z = 90 }, district), false)
equal(security.contains({ x = -120, y = -3100, z = 6 }, district), false)
equal(GangProgress.level(0), 1)
equal(GangProgress.level(100), 2)
equal(GangProgress.level(999999), #GangRules.levels)

local callback = Test.callbacks.request
local ok, err = callback(1, 'read', { page = 'overview' })
equal(ok, false)
equal(err, 'no_character')
Test.ev.spawn(1, { id = 1 })
Test.one = function() return nil end
Test.bucket = 89
ok, err = callback(1, 'read', { page = 'overview' })
equal(err, 'no_character')
Test.bucket = 0
ok, err = callback(1, 'admin_progress', { id = 10, xp = 200, reason = 'test correction' })
equal(ok, false)
equal(err, 'forbidden')
for _ = 1, 13 do callback(1, 'invalid', {}) end
ok, err = callback(1, 'read', {})
equal(err, 'rate_limited')
equal(GangSecurity.suspicious[1], 1)
equal(#Test.commits, 0)
Test.ev.unload(1)
equal(GangSecurity.sessions[1], nil)

Test.reset()
local state, nested
state = security.run(function()
    local _, inner = security.run(function() error('Concurrent writer was admitted') end)
    nested = inner
    return true
end)
equal(state, true)
equal(nested, 'busy')

Test.reset()
ok, err = handler('found', { char = { id = 1, name = 'Test' } }, {
    name = 'Valid name', tag = 'TAG', description = '', color = '#123456', secondary = '#abcdef', logo = 'external.svg',
})
equal(ok, false)
equal(err, 'invalid')
Test.scalar = function(sql)
    if sql:find('COUNT', 1, true) then return 0 end
    return nil
end
ok = handler('found', { char = { id = 1, name = 'Test' } }, {
    name = 'Valid name', tag = 'tag', description = '', color = '#123456', secondary = '#abcdef', logo = 'shield',
})
equal(ok, true)
equal(#Test.commits[1], 4)
equal(Test.commits[1][1].values[2], 'TAG')
equal(Test.commits[1][1].values[9], 'pending')
equal(Test.commits[1][2].query:find("'Recruit', 0", 1, true) ~= nil, true)

Test.reset()
Test.one = function() return { character_id = 3, priority = 25 } end
ok, err = handler('remove', actor(false), { target = 3 })
equal(ok, false)
equal(err, 'forbidden')
ok, err = handler('remove', actor(true), { target = 1 })
equal(err, 'forbidden')
ok, err = handler('leave', actor(true))
equal(err, 'forbidden')
Test.one = function() return { priority = 0 } end
ok, err = handler('set_rank', actor(true), { id = 3, label = 'Manager', priority = 30, permissions = {} })
equal(err, 'forbidden')

Test.reset()
Test.one = function() return { priority = 10, character_id = 3 } end
Test.query = function() return { { permission = 'finances' } } end
ok, err = handler('assign_rank', actor(false), { target = 3, rank = 4 })
equal(err, 'forbidden')
equal(#Test.commits, 0)

Test.reset()
local done = false
local now = os.time()
local mission = GangRules.missions.delivery
Test.position = mission.stops[2]
GangSecurity.sessions[1] = { characterId = 1 }
Test.one = function()
    if not done then
        return { id = 5, template = 'delivery', current_step = 2, expires_at = now + 60, step_at = now - 60 }
    end
end
Test.query = function() return { { character_id = 1 } } end
Test.commit = function(statements)
    equal(statements[1].query:find("state = 'completed'", 1, true) ~= nil, true)
    equal(statements[5].values[2], 1)
    equal(statements[5].values[3], mission.money)
    done = true
    return true
end
ok, err = handler('mission_step', actor(false), { id = 5, step = 1 })
equal(err, 'not_found')
ok = handler('mission_step', actor(false), { id = 5, step = 2 })
equal(ok, true)
ok, err = handler('mission_step', actor(false), { id = 5, step = 2 })
equal(err, 'not_found')
equal(#Test.commits, 1)

Test.reset()
local weeklyClaimed = nil
Test.scalar = function(sql)
    if sql:find('COUNT', 1, true) then return GangRules.weekly.count end
    return weeklyClaimed
end
Test.commit = function(statements)
    equal(statements[1].query:find('INSERT INTO gang_weeklies', 1, true) ~= nil, true)
    weeklyClaimed = os.time()
    return true
end
ok = handler('weekly_claim', actor(false))
equal(ok, true)
ok, err = handler('weekly_claim', actor(false))
equal(err, 'not_found')
equal(#Test.commits, 1)

Test.reset()
Test.one = function(sql)
    if sql:find('gang_headquarters') then return { site = 'docks', level = 1 } end
    return { model = 'speedo', fuel = 50 }
end
Test.position = GangRules.headquarters.docks.garage.pos
Test.query = function() return { { character_id = 1 } } end
Test.spawn = function(model, extra, spot)
    equal(model, 'speedo')
    equal(extra.plate, 'RG000002')
    equal(spot.spots[1].h, Test.position.heading)
    return -100
end
ok = handler('fleet_out', actor(true), { id = 2 })
equal(ok, true)
ok, err = handler('fleet_out', actor(true), { id = 2 })
equal(err, 'already_pending')
equal(#Test.commits, 1)
Test.ev.vehicleLost(-100, 'parked')
equal(GangGarage.out[2], nil)

Test.reset()
Test.position = GangRules.headquarters.docks.coords
Test.scalar = function(sql)
    if sql:find('gang_businesses') then return nil end
    return 0
end
-- Unbekannte Geschäftsschlüssel geben keinen Datenbankzugriff frei.
ok, err = handler('business_buy', actor(true), { id = 'missing' })
equal(err, 'invalid')
equal(#Test.commits, 0)

Test.reset()
local previousHours = district.hours
district.hours = { 0, 24 }
Test.position = { x = 120, y = -3100, z = 6 }
Test.one = function() return { owner_id = 11, changed_at = 0 } end
Test.scalar = function(sql)
    if sql:find('COUNT', 1, true) or sql:find('gang_skills', 1, true) then return 0 end
    return nil
end
local online = { { character_id = 1, gang_id = 10 }, { character_id = 2, gang_id = 10 } }
Test.query = function() return online end
GangSecurity.sessions[1] = { characterId = 1 }
GangSecurity.sessions[2] = { characterId = 2 }
ok, err = handler('territory_start', actor(true), { id = 'docks' })
equal(err, 'min_members')
equal(GangTerritories.contests.docks, nil)
online[3], online[4] = { character_id = 3, gang_id = 11 }, { character_id = 4, gang_id = 11 }
GangSecurity.sessions[3] = { characterId = 3 }
GangSecurity.sessions[4] = { characterId = 4 }
ok = handler('territory_start', actor(true), { id = 'docks' })
equal(ok, true)
equal(GangTerritories.contests.docks.ownerId, 11)
equal(GangTerritories.contests.docks.progress, 0)
district.hours = previousHours

Test.reset()
local treasury = actor(true)
treasury.member.reserve = 100
ok, err = handler('reserve_move', treasury, { amount = 24, toReserve = true })
equal(err, 'invalid')
ok = handler('reserve_move', treasury, { amount = 25, toReserve = true })
equal(ok, true)
equal(Test.commits[1][1].values[1], -25)
equal(Test.commits[1][1].values[2], 25)

print(('%d Lua-Prüfungen bestanden'):format(assertions))
