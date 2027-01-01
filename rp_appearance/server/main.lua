local ready = false
local sessions = {} -- [src] = { characterId, sections, shop }: Der Server hat diesen Editor erlaubt
local busy = {}

-- Datenbank: ok, ergebnis
local function db(method, sql, params)
    local p = promise.new()
    local called, callError = pcall(function()
        exports.oxmysql[method](nil, sql, params or {}, function(result, err)
            if err then p:reject(err) else p:resolve(result) end
        end, GetCurrentResourceName(), true)
    end)
    local ok, result = false, callError
    if called then ok, result = pcall(Citizen.Await, p) end
    if ok then return true, result end
    print('^1[rp_appearance] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false
end

local function decode(text)
    local ok, value = pcall(json.decode, text)
    return ok and Look.normalize(value) or nil
end

-- ok, look (nil = noch keins gespeichert)
local function read(characterId)
    if not ready then return false end
    local ok, text = db('scalar', 'SELECT data FROM character_appearance WHERE character_id = ?', { characterId })
    if not ok then return false end
    return true, text and decode(text) or nil
end

-- Der Körper folgt dem Geschlecht. Nur bei "divers" ist er frei wählbar.
local function fixBody(look, gender)
    if gender ~= 'diverse' then look.body = gender end
    return look
end

local function write(src, characterId, look)
    local ok = db('update', [[INSERT INTO character_appearance (character_id, data) VALUES (?, ?)
        ON DUPLICATE KEY UPDATE data = VALUES(data)]], { characterId, json.encode(look) })
    if ok then TriggerEvent('rp_appearance:server:saved', src, characterId, look) end
    return ok
end

local function checkSections(sections)
    if sections == nil then return Look.SECTIONS end
    if type(sections) ~= 'table' or #sections == 0 then return nil end
    for _, section in ipairs(sections) do
        local known = false
        for _, name in ipairs(Look.SECTIONS) do known = known or name == section end
        if not known then return nil end
    end
    return sections
end

-- Anfragen vom Client ---------------------------------------------------------

-- Aussehen aller eigenen Charaktere, auch für die Auswahl
Core.RegisterCallback('rp_appearance:load', function(src)
    local deadline = GetGameTimer() + 10000
    while not ready and GetGameTimer() < deadline do Wait(100) end
    if not ready then return false, 'database_error' end
    local player = Core.GetPlayer(src)
    if not player then return false, 'player_not_loaded' end
    local ok, rows = db('query', [[SELECT a.character_id AS id, a.data FROM character_appearance a
        JOIN characters c ON c.id = a.character_id
        WHERE c.user_id = ? AND c.deleted_at IS NULL]], { player.userId })
    if not ok then return false, 'database_error' end
    local result = {}
    for _, row in ipairs(rows) do result[#result + 1] = { id = row.id, look = decode(row.data) } end
    return result
end)

local function save(src, input)
    local character = Core.GetCharacter(src)
    if not character then return false, 'no_character' end
    local change = Look.normalize(input)
    if not change then return false, 'invalid_data' end
    fixBody(change, character.gender)

    local ok, stored = read(character.id)
    if not ok then return false, 'database_error' end

    local session = sessions[src]
    if session and session.shop then return false, 'not_open' end -- im Laden speichert nur das Bezahlen
    if session and session.characterId ~= character.id then session = nil end
    local look
    if not stored then
        look = change -- das erste Aussehen darf jeder Charakter selbst festlegen
    elseif session then
        look = Look.merge(stored, change, session.sections)
    elseif Look.equal(stored, change) then
        return stored -- schon gespeichert, nur die Antwort kam nicht an
    else
        return false, 'not_open'
    end
    if not write(src, character.id, look) then return false, 'database_error' end
    if sessions[src] == session then sessions[src] = nil end
    return look
end

Core.RegisterCallback('rp_appearance:save', function(src, input)
    if busy[src] then return false, 'busy' end
    busy[src] = true
    local result = table.pack(pcall(save, src, input))
    busy[src] = nil
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end)

RegisterNetEvent('rp_appearance:server:closed', function() sessions[source] = nil end)
AddEventHandler('rp_core:server:characterUnloaded', function(src) sessions[src] = nil end)
AddEventHandler('playerDropped', function()
    local src = source
    sessions[src], busy[src] = nil, nil
end)

-- Für andere Skripte ----------------------------------------------------------

-- shop (Laden mit Preisen): siehe README
local function openEditor(src, sections, shop)
    local character, err = Core.GetCharacter(src)
    if not character then return false, err end
    sections = checkSections(sections)
    if not sections then return false, 'invalid_sections' end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetEntityHealth(ped) <= 0 then return false, 'dead' end
    if GetVehiclePedIsIn(ped, false) ~= 0 then return false, 'in_vehicle' end
    sessions[src] = { characterId = character.id, sections = sections, shop = shop and shop.id }
    TriggerClientEvent('rp_appearance:client:openEditor', src, sections, shop)
    return true
end
exports('OpenEditor', openEditor)

-- Für einen Laden: gespeichertes Aussehen und der geprüfte Wunsch aus dem offenen Editor
exports('GetDraft', function(src, shopId, input)
    local character, err = Core.GetCharacter(src)
    if not character then return false, err end
    local session = sessions[src]
    if not session or session.characterId ~= character.id or not shopId or session.shop ~= shopId then return false, 'not_open' end
    local wish = Look.normalize(input)
    if not wish then return false, 'invalid_data' end
    local ok, stored = read(character.id)
    if not ok then return false, 'database_error' end
    if not stored then return false, 'no_appearance' end
    if stored.body ~= wish.body then return false, 'invalid_data' end
    return stored, wish
end)

exports('GetAppearance', function(src)
    local character, err = Core.GetCharacter(src)
    if not character then return false, err end
    local ok, look = read(character.id)
    if not ok then return false, 'database_error' end
    if not look then return false, 'no_appearance' end
    return look
end)

exports('SetAppearance', function(src, input, sections)
    local character, err = Core.GetCharacter(src)
    if not character then return false, err end
    sections = checkSections(sections)
    if not sections then return false, 'invalid_sections' end
    local change = Look.normalize(input)
    if not change then return false, 'invalid_data' end
    local ok, stored = read(character.id)
    if not ok then return false, 'database_error' end
    if not stored then return false, 'no_appearance' end
    local look = fixBody(Look.merge(stored, change, sections), character.gender)
    if not write(src, character.id, look) then return false, 'database_error' end
    TriggerClientEvent('rp_appearance:client:updated', src, character.id, look)
    return true
end)

local ERRORS = {
    no_character = 'Dieser Spieler hat gerade keinen Charakter geladen.',
    player_not_loaded = 'Dieser Spieler ist nicht da.',
    dead = 'Das geht nicht, solange der Charakter tot ist.',
    in_vehicle = 'Der Charakter muss erst aus dem Fahrzeug aussteigen.',
}

RegisterCommand('aussehen', function(src, args)
    local target = tonumber(args[1]) or src
    local ok, err = false, 'player_not_loaded'
    if target ~= 0 then ok, err = openEditor(target) end
    local text = ok and 'Editor geöffnet.' or ERRORS[err] or ('Fehler: ' .. tostring(err))
    if src == 0 then return print('[rp_appearance] ' .. text) end
    if not ok or target ~= src then TriggerClientEvent('chat:addMessage', src, { args = { 'Aussehen', text } }) end
end, true)

CreateThread(function()
    while GetResourceState('rp_core') ~= 'started' or not Core.IsReady() do Wait(200) end
    while not db('query', [[CREATE TABLE IF NOT EXISTS character_appearance (
        character_id INT UNSIGNED NOT NULL PRIMARY KEY,
        data LONGTEXT NOT NULL,
        updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        CONSTRAINT fk_character_appearance FOREIGN KEY (character_id) REFERENCES characters (id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]) do Wait(5000) end
    ready = true
    print('^5[rp_appearance]^7 ^2Bereit.^7')
end)
