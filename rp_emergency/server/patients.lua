-- Patientenakten. Behandlungen stehen von selbst drin, dazu schreibt der Rettungsdienst eigene Einträge. Die Polizei sieht sie nicht.
Patients = {}

function Patients.add(characterId, medicId, text)
    return (DB.run('insert', 'INSERT INTO medic_entries (character_id, medic_id, text) VALUES (?, ?, ?)', { characterId, medicId, Trim(text, 250) }))
end

-- Nach einer Behandlung im Spiel
function Patients.treated(src, target, text)
    local medic, patient = CharacterId(src), CharacterId(target)
    if DB.ready and medic and patient then CreateThread(function() Patients.add(patient, medic, text) end) end
end
AddEventHandler('rp_injuries:server:treated', Patients.treated)

Do.on('medic', 'medic:patient', function(_, _, _, id)
    id = math.tointeger(tonumber(id))
    if not id then return false, 'invalid_data' end
    local ok, person = DB.run('single', "SELECT id, CONCAT(firstname, ' ', lastname) AS name, DATE_FORMAT(birthdate, '%Y-%m-%d') AS birthdate FROM characters WHERE id = ? AND deleted_at IS NULL", { id })
    if not ok then return false, 'database_error' end
    if not person then return false, 'nobody_found' end
    local okRows, rows = DB.run('query', "SELECT e.id, e.text, CONCAT(c.firstname, ' ', c.lastname) AS medic, DATE_FORMAT(e.created_at, '%d.%m.%Y, %H:%i') AS day FROM medic_entries e JOIN characters c ON c.id = e.medic_id WHERE e.character_id = ? ORDER BY e.id DESC LIMIT 40", { id })
    local bills = Tickets.of(id, 'medic')
    if not okRows or not bills then return false, 'database_error' end
    return { id = id, name = person.name, birthdate = person.birthdate, entries = rows or {}, tickets = bills.list, open = bills.open, reports = Records.reports(id, 'medic') }
end)

Do.on('medic', 'medic:note', function(src, _, _, id, text)
    id, text = math.tointeger(tonumber(id)), Trim(text, 250)
    if not id or not Records.names({ [id] = true })[id] then return false, 'nobody_found' end
    if #text < 3 then return false, 'note_short' end
    if not Patients.add(id, CharacterId(src), text) then return false, 'database_error' end
    return true
end)
