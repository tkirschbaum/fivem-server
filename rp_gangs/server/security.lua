GangSecurity = { handlers = {}, sessions = {}, rate = {}, suspicious = {} }
local writer = false
local contexts = setmetatable({}, { __mode = 'k' })
local featureActions = {
    territories = { 'territory_start', 'admin_territory', 'admin_conflict' },
    businesses = { 'business_buy', 'business_upgrade', 'business_toggle', 'admin_business_reset' },
    diplomacy = { 'diplomacy' },
    headquarters = { 'hq_claim', 'hq_upgrade', 'stash' },
    garage = { 'fleet_buy', 'fleet_out', 'fleet_in' },
    missions = { 'mission_start', 'mission_step', 'mission_cancel', 'weekly_claim', 'admin_mission_cancel' },
}
local disabled = {}
for feature, actions in pairs(featureActions) do
    if GangRules.features[feature] == false or feature == 'garage' and GangRules.features.headquarters == false then
        for _, name in ipairs(actions) do disabled[name] = true end
    end
end

function GangSecurity.int(value, minimum, maximum)
    if type(value) ~= 'number' then return end
    local integer = math.tointeger(value)
    if integer and integer >= minimum and integer <= maximum then return integer end
end

function GangSecurity.text(value, minimum, maximum)
    if type(value) ~= 'string' or #value > maximum or value:find('%c') or not utf8.len(value) then return end
    value = value:match('^%s*(.-)%s*$')
    if #value >= minimum then return value end
end

function GangSecurity.near(src, coords, radius)
    local pos = GangBridge.position(src)
    if not pos or GetPlayerRoutingBucket(src) ~= 0 then return false end
    return (pos.x - coords.x)^2 + (pos.y - coords.y)^2 + (pos.z - coords.z)^2 <= radius^2
end

function GangSecurity.contains(pos, district)
    if not pos or pos.z < district.zMin or pos.z > district.zMax then return false end
    local inside = false
    local previous = district.polygon[#district.polygon]
    for _, point in ipairs(district.polygon) do
        if (point[2] > pos.y) ~= (previous[2] > pos.y)
            and pos.x < (previous[1] - point[1]) * (pos.y - point[2]) / (previous[2] - point[2]) + point[1] then
            inside = not inside
        end
        previous = point
    end
    return inside
end

function GangSecurity.run(handler, ...)
    if writer then return false, 'busy' end
    writer = true
    local ok, success, result = xpcall(handler, debug.traceback, ...)
    writer = false
    if not ok then
        print(('[rp_gangs] %s'):format(success))
        return false, 'internal_error'
    end
    return success, result
end

function GangSecurity.register(name, permission, handler)
    assert(not GangSecurity.handlers[name], name)
    GangSecurity.handlers[name] = { permission = permission, handler = handler }
end

function GangSecurity.sameCharacter(ctx)
    local current = GangBridge.character(ctx.src)
    return current and current.id == ctx.char.id
end

function GangSecurity.mutationAllowed()
    local ctx = contexts[coroutine.running()]
    if not ctx then return true end
    return GangSecurity.sameCharacter(ctx) and GetPlayerRoutingBucket(ctx.src) == 0 and GangBridge.canAct(ctx.src)
end

function GangSecurity.context(src)
    local char = GangBridge.character(src)
    local session = GangSecurity.sessions[src]
    if not char or not session or session.characterId ~= char.id or GetPlayerRoutingBucket(src) ~= 0 or not GangBridge.canAct(src) then
        return nil, 'no_character'
    end
    local membership = GangDB.one([[
        SELECT m.gang_id, m.rank_id, r.priority, g.status, g.leader_id, g.balance, g.reserve, g.xp, g.reputation
        FROM gang_members m JOIN gang_gangs g ON g.id = m.gang_id
        LEFT JOIN gang_ranks r ON r.id = m.rank_id WHERE m.character_id = ?
    ]], { char.id })
    if not GangSecurity.sameCharacter({ src = src, char = char }) then return nil, 'no_character' end
    local ctx = { src = src, char = char, member = membership, admin = GangBridge.admin(src), permissions = {} }
    if membership then
        membership.balance = tonumber(membership.balance)
        membership.reserve = tonumber(membership.reserve)
        ctx.leader = membership.leader_id == char.id
        if ctx.leader then
            ctx.permissions = GangRules.permissions
        elseif membership.rank_id then
            for _, row in ipairs(GangDB.query('SELECT permission FROM gang_permissions WHERE rank_id = ?', { membership.rank_id })) do
                ctx.permissions[row.permission] = true
            end
        end
    end
    return ctx
end

function GangSecurity.dispatch(src, name, payload)
    if not GangDB.online then return false, 'starting' end
    local now = GetGameTimer()
    local limit = GangSecurity.rate[src]
    if not limit or now - limit.start >= 10000 then
        limit = { start = now, count = 0 }
        GangSecurity.rate[src] = limit
    end
    limit.count = limit.count + 1
    if limit.count > 16 then
        local session = GangSecurity.sessions[src]
        if session and limit.count == 17 then
            local id = session.characterId
            GangSecurity.suspicious[id] = math.min(1000, (GangSecurity.suspicious[id] or 0) + 1)
        end
        return false, 'rate_limited'
    end
    if type(name) ~= 'string' or #name > 36 or type(payload) ~= 'table' then return false, 'invalid' end
    local action = GangSecurity.handlers[name]
    if not action then return false, 'invalid' end
    if disabled[name] then return false, 'feature_disabled' end
    return GangSecurity.run(function()
        local ctx, err = GangSecurity.context(src)
        if not ctx then return false, err end
        local permission = action.permission
        if permission == 'admin' then
            if not ctx.admin then return false, 'forbidden' end
        elseif permission then
            if not ctx.member or ctx.member.status ~= 'active'
                or (permission ~= 'member' and not ctx.permissions[permission]) then
                return false, 'forbidden'
            end
        end
        if not GangSecurity.sameCharacter(ctx) then return false, 'no_character' end
        local thread = coroutine.running()
        contexts[thread] = ctx
        local ok, success, result = xpcall(action.handler, debug.traceback, ctx, payload)
        contexts[thread] = nil
        if not ok then error(success, 0) end
        return success, result
    end)
end
