-- Akte und Bußgelder. Reicht das Konto nicht, bleibt das Bußgeld offen und wird später abgebucht.
Records = {}

function Records.add(characterId, officerId, kind, reason, amount)
    local ok, id = DB.run('insert', 'INSERT INTO police_records (character_id, officer_id, kind, reason, amount) VALUES (?, ?, ?, ?, ?)', { characterId, officerId, kind, reason, amount })
    return ok and id or false
end

-- Erst als bezahlt markieren, dann abbuchen: So wird nie doppelt kassiert.
function Records.collect(row)
    local ok, changed = DB.run('update', 'UPDATE police_records SET paid = 1 WHERE id = ? AND paid = 0', { row.id })
    if not ok or changed ~= 1 then return false end
    if Core.RemoveMoneyFrom(row.character_id, 'bank', row.amount, 'Bußgeld: ' .. row.reason) then
        exports.rp_jobs:AddFunds('police', row.amount, 'Bußgeld: ' .. row.reason, row.character_id)
        return true
    end
    DB.run('update', 'UPDATE police_records SET paid = 0 WHERE id = ?', { row.id })
    return false
end

function Records.retry(src)
    local characterId = CharacterId(src)
    if not characterId then return end
    local ok, rows = DB.run('query', "SELECT id, character_id, reason, amount FROM police_records WHERE character_id = ? AND kind = 'fine' AND paid = 0 ORDER BY id", { characterId })
    for _, row in ipairs(ok and rows or {}) do
        if Records.collect(row) then Notice(src, ('Offenes Bußgeld bezahlt: %d $.'):format(row.amount)) end
    end
end

function Records.view(characterId)
    local ok, person = DB.run('single', "SELECT id, CONCAT(firstname, ' ', lastname) AS name, DATE_FORMAT(birthdate, '%Y-%m-%d') AS birthdate FROM characters WHERE id = ? AND deleted_at IS NULL", { characterId })
    if not ok then return false, 'database_error' end
    if not person then return false, 'nobody_found' end
    local okRows, rows = DB.run('query', "SELECT id, kind, reason, amount, paid, DATE_FORMAT(created_at, '%d.%m.%Y') AS day FROM police_records WHERE character_id = ? ORDER BY id DESC LIMIT 25", { characterId })
    local okSum, open = DB.run('scalar', "SELECT COALESCE(SUM(amount), 0) AS n FROM police_records WHERE character_id = ? AND kind = 'fine' AND paid = 0", { characterId })
    if not okRows or not okSum then return false, 'database_error' end
    local src = Core.GetSourceByCharacterId(characterId)
    local entries = {}
    for index, row in ipairs(rows or {}) do entries[index] = { kind = row.kind, reason = row.reason, amount = row.amount, paid = row.paid == 1 or row.paid == true, day = row.day } end
    return {
        name = person.name, birthdate = person.birthdate, open = math.tointeger(tonumber(open)) or 0, entries = entries,
        license = src and GetResourceState('rp_shops') == 'started' and exports.rp_shops:HasWeaponLicense(src) == true or false,
    }
end

Do.on('police', 'records:search', function(_, _, _, text)
    text = tostring(text or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if #text < 3 or #text > 60 then return false, 'search_short' end
    local pattern = '%' .. text:gsub('[\\%%_]', '\\%0') .. '%'
    local ok, rows = DB.run('query', "SELECT id, CONCAT(firstname, ' ', lastname) AS name, DATE_FORMAT(birthdate, '%Y-%m-%d') AS birthdate FROM characters WHERE deleted_at IS NULL AND CONCAT(firstname, ' ', lastname) LIKE ? ORDER BY lastname, firstname LIMIT 8", { pattern })
    if not ok then return false, 'database_error' end
    return rows or {}
end)
Do.on('police', 'records:view', function(_, _, _, id)
    id = math.tointeger(tonumber(id))
    if not id then return false, 'invalid_data' end
    return Records.view(id)
end)
