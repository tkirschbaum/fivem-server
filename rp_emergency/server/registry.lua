-- Register der Polizei: Waffenschein, Notizen, Wohnungen in der Akte, Fahrzeugakte und Fahrzeugfahndung
Registry = {}
local revoked = {} -- [charakterId] = true, Waffenschein entzogen

local function started(resource) return GetResourceState(resource) == 'started' end
local function officer(src, row) return row.officer_id == CharacterId(src) or exports.rp_jobs:HasRight(src, 'hire') == true end

-- Waffenschein ---------------------------------------------------------------------------------------

local function issue(characterId, officerId)
    revoked[characterId] = nil
    return DB.run('query', 'INSERT INTO police_licenses (character_id, officer_id) VALUES (?, NULLIF(?, 0)) ON DUPLICATE KEY UPDATE revoked = 0, issued_at = NOW(), officer_id = VALUES(officer_id)', { characterId, officerId or 0 })
end

-- Was die Akte zeigt. Scheine aus der Zeit vor dem Register werden nachgetragen, sobald die Person damit im Spiel ist.
function Registry.license(characterId, src)
    local function read() return DB.run('single', "SELECT l.revoked, DATE_FORMAT(l.issued_at, '%d.%m.%Y') AS day, CONCAT(o.firstname, ' ', o.lastname) AS officer FROM police_licenses l LEFT JOIN characters o ON o.id = l.officer_id WHERE l.character_id = ?", { characterId }) end
    local ok, row = read()
    if ok and not row and src and started('rp_shops') and exports.rp_shops:HasWeaponLicense(src) then
        issue(characterId)
        ok, row = read()
    end
    if not ok or not row then return nil end
    return { revoked = tonumber(row.revoked) == 1 or row.revoked == true, day = row.day, officer = row.officer or nil }
end

-- Ein Polizist stellt ihn aus, auch nach einem Entzug.
function Registry.giveLicense(src, target)
    local characterId = CharacterId(target)
    local was = revoked[characterId]
    revoked[characterId] = nil
    local has = exports.rp_shops:HasWeaponLicense(target)
    if has and not was then return false, 'has_license' end
    if not has then
        local ok, err = exports.rp_shops:GiveWeaponLicense(target)
        if not ok then
            revoked[characterId] = was
            return false, err
        end
    end
    return issue(characterId, CharacterId(src))
end

-- on = true entzieht ihn, false gibt ihn zurück. Der Zettel bleibt bei der Person, gilt aber nicht mehr.
Do.on('police', 'mdt:license', function(src, _, _, id, on)
    id = math.tointeger(tonumber(id))
    if not exports.rp_jobs:HasRight(src, 'license') then return false, 'rank_locked' end
    if not id or not Records.names({ [id] = true })[id] then return false, 'nobody_found' end
    local target = Core.GetSourceByCharacterId(id)
    if not Registry.license(id, target) then return false, 'no_license' end
    if not DB.run('update', 'UPDATE police_licenses SET revoked = ?, officer_id = ? WHERE character_id = ?', { on == true and 1 or 0, CharacterId(src), id }) then return false, 'database_error' end
    revoked[id] = on == true or nil
    if target then Notice(target, on == true and 'Die Polizei hat dir den Waffenschein entzogen.' or 'Dein Waffenschein gilt wieder.', on == true) end
    return true
end)

AddEventHandler('rp_shops:server:sold', function(src, _, _, items)
    local characterId = DB.ready and CharacterId(src)
    for _, item in ipairs(characterId and type(items) == 'table' and items or {}) do
        if (item[1] or item.name) == 'weapon_license' then issue(characterId) end
    end
end)

-- rp_shops fragt hier, bevor es Waffen verkauft.
exports('IsLicenseRevoked', function(characterId) return revoked[characterId] == true end)

-- Notizen ------------------------------------------------------------------------------------------------

function Registry.notes(src, kind, ref)
    local ok, rows = DB.run('query', "SELECT n.id, n.text, n.officer_id, CONCAT(c.firstname, ' ', c.lastname) AS officer, DATE_FORMAT(n.created_at, '%d.%m.%Y') AS day FROM police_notes n JOIN characters c ON c.id = n.officer_id WHERE n.kind = ? AND n.ref = ? ORDER BY n.id DESC LIMIT 25", { kind, ref })
    local list = {}
    for index, row in ipairs(ok and rows or {}) do list[index] = { id = row.id, text = row.text, officer = row.officer, day = row.day, edit = officer(src, row) } end
    return list
end

Do.on('police', 'mdt:note:add', function(src, _, _, data)
    data = type(data) == 'table' and data or {}
    local ref, text = math.tointeger(tonumber(data.id)), Trim(data.text, 300)
    if data.kind ~= 'person' and data.kind ~= 'vehicle' or not ref or ref < 1 then return false, 'invalid_data' end
    if #text < 3 then return false, 'note_short' end
    if data.kind == 'person' and not Records.names({ [ref] = true })[ref] then return false, 'nobody_found' end
    if data.kind == 'vehicle' and not exports.rp_vehicles:GetVehicle(ref) then return false, 'no_vehicle' end
    local ok = DB.run('insert', 'INSERT INTO police_notes (kind, ref, officer_id, text) VALUES (?, ?, ?, ?)', { data.kind, ref, CharacterId(src), text })
    if not ok then return false, 'database_error' end
    return true
end)

Do.on('police', 'mdt:note:delete', function(src, _, _, id)
    id = math.tointeger(tonumber(id))
    local ok, row = DB.run('single', 'SELECT officer_id FROM police_notes WHERE id = ?', { id or 0 })
    if not ok then return false, 'database_error' end
    if not row then return false, 'invalid_data' end
    if not officer(src, row) then return false, 'not_yours' end
    return DB.run('update', 'DELETE FROM police_notes WHERE id = ?', { id })
end)

-- Wohnungen und Häuser, in denen die Person wohnt
function Registry.homes(characterId, name)
    if not started('rp_housing') then return {} end
    local list = {}
    for _, home in ipairs(exports.rp_housing:FindHomes(name) or {}) do
        local lives = home.characterId == characterId
        for _, member in ipairs(home.members or {}) do lives = lives or member == name end
        if lives then list[#list + 1] = { place = home.place, label = home.label, rent = home.rent, owner = home.characterId == characterId, sealed = home.sealed } end
    end
    return list
end

-- Fahrzeuge -----------------------------------------------------------------------------------------------

function Registry.wantedReason(vehicleId)
    local ok, row = DB.run('single', 'SELECT reason FROM police_wanted_vehicles WHERE vehicle_id = ?', { vehicleId })
    return ok and row and row.reason or nil
end

Do.on('police', 'mdt:vehicle', function(src, _, _, id)
    id = math.tointeger(tonumber(id))
    local vehicle = id and id > 0 and exports.rp_vehicles:GetVehicle(id)
    if not vehicle or vehicle.service then return false, 'not_registered' end
    local view = Records.car(vehicle)
    view.owner = Records.names({ [vehicle.characterId] = true })[vehicle.characterId] or 'Unbekannt'
    view.reason, view.notes = Registry.wantedReason(id), Registry.notes(src, 'vehicle', id)
    local tickets = Tickets.of(vehicle.characterId, 'police')
    view.ownerWanted = tickets and #tickets.wanted > 0 or false
    return view
end)

-- Ohne Grund endet die Fahndung.
Do.on('police', 'mdt:vehicle:wanted', function(src, _, _, id, reason)
    id = math.tointeger(tonumber(id))
    if not id then return false, 'invalid_data' end
    if not reason then return DB.run('update', 'DELETE FROM police_wanted_vehicles WHERE vehicle_id = ?', { id }) end
    reason = Trim(tostring(reason):gsub('%c', ' '), 75)
    local vehicle = id > 0 and exports.rp_vehicles:GetVehicle(id)
    if not vehicle or vehicle.service then return false, 'not_registered' end
    if #reason < 3 then return false, 'invalid_reason' end
    if not DB.run('query', 'INSERT INTO police_wanted_vehicles (vehicle_id, plate, label, officer_id, reason) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE reason = VALUES(reason), officer_id = VALUES(officer_id)', { id, vehicle.plate, Trim(vehicle.label, 60), CharacterId(src), reason }) then return false, 'database_error' end
    Tickets.tell(('Fahndung: %s, %s. %s'):format(vehicle.plate, vehicle.label, reason))
    return true
end)

-- Gesuchte Fahrzeuge stehen in derselben Liste wie gesuchte Personen.
function Registry.addWanted(list)
    local ok, rows = DB.run('query', "SELECT vehicle_id AS id, plate, label, reason, DATE_FORMAT(created_at, '%d.%m.%Y') AS day FROM police_wanted_vehicles ORDER BY created_at DESC LIMIT 100")
    for _, row in ipairs(ok and rows or {}) do list[#list + 1] = { kind = 'vehicle', id = row.id, name = row.plate, label = row.label, reasons = { row.reason }, day = row.day } end
    return list
end

CreateThread(function()
    while not DB.ready do Wait(500) end
    local ok, rows = DB.run('query', 'SELECT character_id FROM police_licenses WHERE revoked = 1')
    for _, row in ipairs(ok and rows or {}) do revoked[row.character_id] = true end
end)
