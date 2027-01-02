-- Lager, Tresor, Kleiderschrank

-- Lager: Bewohner, jeder mit Schlüssel, Einbrecher solange die Tür offen ist, Polizei bei einer Durchsuchung.
-- Tresor: nur der Besitzer und die Polizei.
local function access(src, id, home)
    local t, now = home.tenure, GetGameTimer()
    if ((home.search or 0) > now or t.sealed) and Inside.officer(src) then return true, true end
    if t.sealed then return false, false end
    local role = Homes.role(home, id)
    return role ~= nil or (home.open or 0) > now or Homes.hasKey(src, home), role == 'owner'
end

local function here(src, kind)
    local entry = Inside.people[src]
    if not entry or not entry.home or not entry.home.tenure then return nil, 'not_inside' end
    local point = Homes.room(entry.home)[kind]
    if not Near(src, point, Config.Reach, entry.bucket) then return nil, 'too_far' end
    return entry.home, nil, point
end

Do.read('any', 'storage', function(src, id)
    local home, err = here(src, 'stash')
    if not home then return false, err end
    local stash, safe = access(src, id, home)
    return { stash = stash, safe = safe }
end)

local function openStash(src, tenureId, safe, size, label, coords)
    local part = safe and size.safe or size.stash
    return exports.rp_inventory:OpenStash(src, Homes.stashId(tenureId, safe), { label = (safe and 'Tresor: ' or 'Lager: ') .. label, slots = part.slots, maxWeight = part.maxWeight, coords = coords, reach = 3.5 })
end

Do.read('any', 'stash', function(src, id, safe)
    local home, err, point = here(src, 'stash')
    if not home then return false, err end
    local stash, secret = access(src, id, home)
    safe = safe == true
    if (safe and not secret) or (not safe and not stash) then return false, 'not_yours' end
    return openStash(src, home.tenure.id, safe, home.size, home.label, point)
end)

-- Nach einem Rauswurf: die alten Sachen an der Tür
Do.read('any', 'old', function(src, id, tenureId, safe)
    local old = Homes.evicted[math.tointeger(tonumber(tenureId))]
    local home = old and Homes.list[old.place]
    if not home or old.owner ~= id then return false, 'not_yours' end
    if not Near(src, home.door.door) then return false, 'too_far' end
    return openStash(src, old.id, safe == true, home.size, home.label, home.door.door)
end)

-- Kleiderschrank ------------------------------------------------------------------------------------------
-- Ein Outfit gibt es nur einmal: Entweder hängt es im Schrank oder man trägt es. Beim Umziehen wandert das,
-- was man gerade anhat, in den Schrank. Sonst ließe sich Kleidung beliebig vermehren.

local function outfits(id)
    local ok, rows = DB.run('query', 'SELECT id, name, clothes, worn FROM housing_outfits WHERE character_id = ? ORDER BY name, id', { id })
    if not ok then return nil end
    local worn
    for _, row in ipairs(rows or {}) do
        row.worn = tonumber(row.worn) == 1
        if row.worn then worn = row end
    end
    return rows or {}, worn
end

-- Schrank der eigenen Wohnung
local function wardrobe(src, id)
    local home, err = here(src, 'wardrobe')
    if not home then return nil, err end
    if not Homes.role(home, id) then return nil, 'not_resident' end
    return home
end

local function clothesOf(src)
    local look, err = exports.rp_appearance:GetAppearance(src)
    if not look then return nil, err end
    return look
end

Do.read('any', 'wardrobe', function(src, id)
    local home, err = wardrobe(src, id)
    if not home then return false, err end
    local rows = outfits(id)
    if not rows then return false, 'database_error' end
    for _, row in ipairs(rows) do row.clothes = nil end
    return { outfits = rows, max = home.size.outfits }
end)

-- Was man anhat, bekommt einen Namen und einen Platz im Schrank.
Do.change('any', 'outfit:save', function(src, id, name)
    local home, err = wardrobe(src, id)
    if not home then return false, err end
    name = CleanText(name, 2, 24)
    if not name then return false, 'outfit_name' end
    local rows, worn = outfits(id)
    if not rows then return false, 'database_error' end
    if worn then
        if not DB.run('update', 'UPDATE housing_outfits SET name = ? WHERE id = ?', { name, worn.id }) then return false, 'database_error' end
        return true
    end
    if #rows >= home.size.outfits then return false, 'wardrobe_full' end
    local look, problem = clothesOf(src)
    if not look then return false, problem end
    if not DB.run('insert', 'INSERT INTO housing_outfits (character_id, name, clothes, worn) VALUES (?, ?, ?, 1)', { id, name, json.encode(look.clothes) }) then return false, 'database_error' end
    return true
end)

Do.change('any', 'outfit:wear', function(src, id, outfitId)
    local home, err = wardrobe(src, id)
    if not home then return false, err end
    local rows, worn = outfits(id)
    if not rows then return false, 'database_error' end
    local chosen
    for _, row in ipairs(rows) do if row.id == tonumber(outfitId) then chosen = row end end
    if not chosen then return false, 'outfit_gone' end
    if chosen.worn then return false, 'outfit_worn' end
    if not worn and #rows >= home.size.outfits then return false, 'wardrobe_full' end
    local look, problem = clothesOf(src)
    if not look then return false, problem end
    local now = json.encode(look.clothes)
    local queries = { { query = 'UPDATE housing_outfits SET worn = 1 WHERE id = ?', values = { chosen.id } } }
    queries[2] = worn and { query = 'UPDATE housing_outfits SET worn = 0, clothes = ? WHERE id = ?', values = { now, worn.id } }
        or { query = "INSERT INTO housing_outfits (character_id, name, clothes) VALUES (?, 'Vorherige Kleidung', ?)", values = { id, now } }
    local ok, done = DB.run('transaction', queries)
    if not ok or done == false then return false, 'database_error' end
    look.clothes = json.decode(chosen.clothes)
    ok, problem = exports.rp_appearance:SetAppearance(src, look, { 'clothes' })
    if ok then return true end
    -- Nicht umgezogen: alles zurück
    DB.run('transaction', {
        { query = 'UPDATE housing_outfits SET worn = 0 WHERE id = ?', values = { chosen.id } },
        worn and { query = 'UPDATE housing_outfits SET worn = 1 WHERE id = ?', values = { worn.id } }
            or { query = "DELETE FROM housing_outfits WHERE character_id = ? AND name = 'Vorherige Kleidung' AND clothes = ? ORDER BY id DESC LIMIT 1", values = { id, now } },
    })
    return false, problem
end)

-- Ausmisten. Was man gerade trägt, behält man an, es hat danach nur keinen Platz mehr.
Do.change('any', 'outfit:delete', function(src, id, outfitId)
    local home, err = wardrobe(src, id)
    if not home then return false, err end
    local ok, count = DB.run('update', 'DELETE FROM housing_outfits WHERE id = ? AND character_id = ?', { tonumber(outfitId) or 0, id })
    if not ok then return false, 'database_error' end
    return count ~= 0, 'outfit_gone'
end)
