local db, rules, security = GangDB, GangRules, GangSecurity
local statement = db.statement
GangEconomy = {}

function GangEconomy.book(changes, gangId, actor, amount, kind, description)
    changes[#changes + 1] = statement('UPDATE gang_gangs SET balance = balance + ? WHERE id = ?', { amount, gangId })
    changes[#changes + 1] = statement([[
        INSERT INTO gang_transactions (gang_id, actor_id, amount, kind, description, created_at)
        VALUES (?, ?, ?, ?, ?, ?)
    ]], { gangId, actor, amount, kind, description, os.time() })
end

security.register('reserve_move', 'finances', function(ctx, data)
    if type(data.toReserve) ~= 'boolean' then return false, 'invalid' end
    local amount = security.int(data.amount, 1, 1000000000)
    local allowed = false
    for _, choice in ipairs(rules.reserveAmounts) do if amount == choice then allowed = true end end
    if not allowed then return false, 'invalid' end
    local reserveDelta = data.toReserve and amount or -amount
    local available = data.toReserve and ctx.member.balance or ctx.member.reserve
    if available < amount then return false, 'funds' end
    local id = ctx.member.gang_id
    return db.commit({
        statement('UPDATE gang_gangs SET balance = balance + ?, reserve = reserve + ? WHERE id = ?', { -reserveDelta, reserveDelta, id }),
        statement([[
            INSERT INTO gang_transactions (gang_id, actor_id, amount, account, kind, description, created_at)
            VALUES (?, ?, ?, 'operating', 'reserve_move', 'internal', ?), (?, ?, ?, 'reserve', 'reserve_move', 'internal', ?)
        ]], { id, ctx.char.id, -reserveDelta, os.time(), id, ctx.char.id, reserveDelta, os.time() }),
        db.log(id, ctx.char.id, 'reserve_move', tostring(reserveDelta)),
    })
end)

security.register('business_buy', 'business', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    local config = rules.businesses[key]
    if not config then return false, 'invalid' end
    if not security.near(ctx.src, config.coords, config.reach) then return false, 'distance' end
    local gangId = ctx.member.gang_id
    if db.scalar('SELECT gang_id FROM gang_businesses WHERE business = ?', { key }) then return false, 'duplicate' end
    local count = db.scalar('SELECT COUNT(*) FROM gang_businesses WHERE gang_id = ?', { gangId })
    if count >= 1 + GangProgress.skill(gangId, 'economy') then return false, 'limit' end
    if ctx.member.balance < config.price then return false, 'funds' end
    local changes = {
        statement('INSERT INTO gang_businesses (business, gang_id, last_settled) VALUES (?, ?, ?)', { key, gangId, os.time() }),
        db.log(gangId, ctx.char.id, 'business_bought', key),
    }
    GangEconomy.book(changes, gangId, ctx.char.id, -config.price, 'business_buy', key)
    GangProgress.reward(changes, gangId, config.xp, 1)
    return db.commit(changes)
end)

security.register('business_upgrade', 'business', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    local config = rules.businesses[key]
    if not config then return false, 'invalid' end
    local gangId = ctx.member.gang_id
    local row = db.one('SELECT level FROM gang_businesses WHERE business = ? AND gang_id = ?', { key, gangId })
    if not row then return false, 'not_found' end
    if row.level >= config.maxLevel then return false, 'limit' end
    local cost = config.price * row.level
    if ctx.member.balance < cost then return false, 'funds' end
    local changes = {
        statement('UPDATE gang_businesses SET level = level + 1, last_settled = ? WHERE business = ?', { os.time(), key }),
        db.log(gangId, ctx.char.id, 'business_upgraded', key),
    }
    GangEconomy.book(changes, gangId, ctx.char.id, -cost, 'business_upgrade', key)
    GangProgress.reward(changes, gangId, config.xp, 1)
    return db.commit(changes)
end)

security.register('admin_business_reset', 'admin', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    local reason = security.text(data.reason, 3, 250)
    if not key or not reason then return false, 'invalid' end
    local gangId = db.scalar('SELECT gang_id FROM gang_businesses WHERE business = ?', { key })
    if not gangId then return false, 'not_found' end
    return db.commit({
        statement('DELETE FROM gang_businesses WHERE business = ?', { key }),
        db.log(gangId, ctx.char.id, 'admin_business_reset', key .. '/' .. reason),
    })
end)

security.register('business_toggle', 'business', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    if not key or type(data.enabled) ~= 'boolean' then return false, 'invalid' end
    local id = ctx.member.gang_id
    local current = db.scalar('SELECT enabled FROM gang_businesses WHERE business = ? AND gang_id = ?', { key, id })
    if current == nil then return false, 'not_found' end
    local target = data.enabled and 1 or 0
    if current == target then return true end
    return db.commit({
        statement('UPDATE gang_businesses SET enabled = ?, last_settled = ? WHERE business = ? AND gang_id = ?',
            { target, os.time(), key, id }),
        db.log(id, ctx.char.id, 'business_toggle', key .. '/' .. target),
    })
end)

function GangEconomy.tick(now)
    for _, row in ipairs(db.query([[
        SELECT b.*, g.balance FROM gang_businesses b JOIN gang_gangs g ON g.id = b.gang_id WHERE g.status = 'active' AND b.enabled = 1
    ]])) do
        local config = rules.businesses[row.business]
        if config and now - row.last_settled >= config.interval then
            local bonus = GangProgress.skill(row.gang_id, 'economy') * rules.skills.economy.effect
            if config.district and db.scalar('SELECT owner_id FROM gang_territories WHERE district = ?', { config.district }) == row.gang_id then
                bonus = bonus + config.districtBonus
            end
            local market = 85 + (math.floor(now / config.interval) % 4) * 10
            local demand = math.max(1, math.floor(config.demand * row.level * market / 100))
            local stock = math.min(config.capacity * row.level, row.stock + config.production * row.level)
            local price = math.max(1, math.floor(config.unitPrice * market * (100 + bonus) / 10000))
            local sold = math.min(stock, demand, math.floor(config.cap / price))
            local revenue = sold * price
            local upkeep = config.upkeep * row.level
            local changes = {
                statement('UPDATE gang_businesses SET last_settled = ? WHERE business = ?', { now, row.business }),
            }
            if tonumber(row.balance) >= upkeep then
                changes[#changes + 1] = statement('UPDATE gang_businesses SET stock = ? WHERE business = ?', { stock - sold, row.business })
                GangEconomy.book(changes, row.gang_id, 0, -upkeep, 'business_upkeep', row.business)
                GangEconomy.book(changes, row.gang_id, 0, revenue, 'business_income', row.business)
            else
                changes[#changes + 1] = db.log(row.gang_id, 0, 'business_paused', row.business)
            end
            db.commit(changes)
        end
    end
end

security.register('hq_claim', 'headquarters', function(ctx, data)
    local key = security.text(data.id, 1, 32)
    local config = rules.headquarters[key]
    if not config then return false, 'invalid' end
    if not security.near(ctx.src, config.coords, config.reach) then return false, 'distance' end
    local gangId = ctx.member.gang_id
    if db.scalar('SELECT gang_id FROM gang_headquarters WHERE gang_id = ? OR site = ? LIMIT 1', { gangId, key }) then
        return false, 'duplicate'
    end
    return db.commit({
        statement('INSERT INTO gang_headquarters (gang_id, site) VALUES (?, ?)', { gangId, key }),
        db.log(gangId, ctx.char.id, 'hq_claimed', key),
    })
end)

security.register('hq_upgrade', 'headquarters', function(ctx)
    local gangId = ctx.member.gang_id
    local hq = db.one('SELECT site, level FROM gang_headquarters WHERE gang_id = ?', { gangId })
    local config = hq and rules.headquarters[hq.site]
    if not config then return false, 'not_found' end
    if hq.level >= config.maxLevel then return false, 'limit' end
    if GangProgress.level(ctx.member.xp) < hq.level + 1 then return false, 'level' end
    local cost = hq.level * config.upgradeCost
    if ctx.member.balance < cost then return false, 'funds' end
    local changes = {
        statement('UPDATE gang_headquarters SET level = level + 1 WHERE gang_id = ?', { gangId }),
        db.log(gangId, ctx.char.id, 'hq_upgraded', hq.site),
    }
    GangEconomy.book(changes, gangId, ctx.char.id, -cost, 'headquarters', hq.site)
    GangProgress.reward(changes, gangId, config.xp, 1)
    return db.commit(changes)
end)

security.register('stash', 'stash', function(ctx)
    local gangId = ctx.member.gang_id
    local hq = db.one('SELECT site, level FROM gang_headquarters WHERE gang_id = ?', { gangId })
    local config = hq and rules.headquarters[hq.site]
    if not config then return false, 'not_found' end
    if not security.near(ctx.src, config.coords, config.reach) then return false, 'distance' end
    local logistics = GangProgress.skill(gangId, 'logistics') * rules.skills.logistics.effect
    local infrastructure = GangProgress.skill(gangId, 'infrastructure') * rules.skills.infrastructure.effect
    if not security.sameCharacter(ctx) then return false, 'no_character' end
    local ok, err = GangBridge.openStash(ctx.src, ('rp_gangs:%d:main'):format(gangId), {
        label = GangSettings.locale == 'en' and 'Gang storage' or 'Gang-Lager',
        slots = config.slots + logistics + infrastructure * (hq.level - 1),
        maxWeight = config.weight + 1000 * (logistics + infrastructure * (hq.level - 1)),
        coords = config.coords, reach = config.reach,
    })
    if not ok then return false, err end
    if not security.sameCharacter(ctx) or not security.near(ctx.src, config.coords, config.reach) then
        GangBridge.closeStash(ctx.src, 'rp_gangs:' .. gangId .. ':')
        return false, 'distance'
    end
    local logged, logError = db.commit({ db.log(gangId, ctx.char.id, 'stash_opened', hq.site) })
    if not logged then GangBridge.closeStash(ctx.src, 'rp_gangs:' .. gangId .. ':') end
    return logged, logError
end)
