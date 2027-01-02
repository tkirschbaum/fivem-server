Characters = {}

local GENDERS = { male = true, female = true, diverse = true }

local LIST_COLUMNS = [[id, firstname, lastname, DATE_FORMAT(birthdate, '%Y-%m-%d') AS birthdate, gender, cash, bank]]

local function decode(text)
    if type(text) ~= 'string' or text == '' then return nil end
    local ok, value = pcall(json.decode, text)
    return ok and type(value) == 'table' and value or nil
end

-- Kopie für andere Skripte, ohne interne Felder
function Characters.snapshot(character)
    return {
        id = character.id,
        source = character.source,
        firstname = character.firstname,
        lastname = character.lastname,
        name = character.firstname .. ' ' .. character.lastname,
        birthdate = character.birthdate,
        gender = character.gender,
        money = { cash = character.money.cash, bank = character.money.bank },
        position = character.position,
        metadata = character.metadata,
    }
end

-- Alles, was Charaktere eines Kontos ändert, läuft nacheinander.
local function withPlayer(src, fn)
    local player = Players.get(src)
    if not player then return false, 'player_not_loaded' end
    return Util.withLock('user:' .. player.userId, function()
        if not Players.isOnline(player) then return false, 'player_not_loaded' end
        return fn(player)
    end)
end

function Characters.list(src)
    local player = Players.get(src)
    if not player then return false, 'player_not_loaded' end
    local ok, rows = DB.query(('SELECT %s FROM characters WHERE user_id = ? AND deleted_at IS NULL ORDER BY id')
        :format(LIST_COLUMNS), { player.userId })
    if not ok then return false, 'database_error' end
    return rows
end

function Characters.create(src, data, resource)
    if type(data) ~= 'table' then return false, 'invalid_data' end
    local firstname = Util.validateCharacterName(data.firstname)
    if not firstname then return false, 'invalid_firstname' end
    local lastname = Util.validateCharacterName(data.lastname)
    if not lastname then return false, 'invalid_lastname' end
    local birthdate = Util.validateBirthdate(data.birthdate)
    if not birthdate then return false, 'invalid_birthdate' end
    local gender = data.gender
    if not GENDERS[gender] then return false, 'invalid_gender' end

    return withPlayer(src, function(player)
        local ok, count = DB.scalar('SELECT COUNT(*) FROM characters WHERE user_id = ? AND deleted_at IS NULL',
            { player.userId })
        if not ok then return false, 'database_error' end
        if count >= Config.MaxCharacters then return false, 'too_many_characters' end

        local cash, bank = Config.StartMoney.cash, Config.StartMoney.bank
        local queries = {
            {
                query = [[INSERT INTO characters (user_id, firstname, lastname, birthdate, gender, cash, bank)
                    VALUES (?, ?, ?, ?, ?, ?, ?)]],
                values = { player.userId, firstname, lastname, birthdate, gender, cash, bank },
            },
            {
                query = [[INSERT INTO money_log (character_id, account, delta, balance, reason, resource)
                    SELECT c.id, a.account, IF(a.account = 'cash', c.cash, c.bank), IF(a.account = 'cash', c.cash, c.bank),
                        'Startguthaben', ?
                    FROM characters c JOIN (SELECT 'cash' AS account UNION ALL SELECT 'bank') a
                    WHERE c.id = (SELECT MAX(id) FROM characters WHERE user_id = ?)]],
                values = { resource, player.userId },
            },
        }
        if not DB.transaction(queries) then return false, 'database_error' end

        local okId, id = DB.scalar('SELECT MAX(id) FROM characters WHERE user_id = ?', { player.userId })
        if not okId then return false, 'database_error' end
        return id
    end)
end

function Characters.select(src, characterId)
    characterId = math.tointeger(tonumber(characterId))
    if not characterId then return false, 'character_not_found' end

    return withPlayer(src, function(player)
        if player.character then return false, 'character_already_loaded' end

        local ok, row = DB.single(('SELECT %s, position, metadata FROM characters WHERE id = ? AND user_id = ? AND deleted_at IS NULL')
            :format(LIST_COLUMNS), { characterId, player.userId })
        if not ok then return false, 'database_error' end
        if not row then return false, 'character_not_found' end
        if not DB.update('UPDATE characters SET last_played = CURRENT_TIMESTAMP WHERE id = ?', { characterId }) then
            return false, 'database_error'
        end
        if not Players.isOnline(player) then return false, 'player_not_loaded' end

        local character = {
            id = row.id,
            source = player.source,
            firstname = row.firstname,
            lastname = row.lastname,
            birthdate = row.birthdate,
            gender = row.gender,
            money = { cash = math.tointeger(row.cash), bank = math.tointeger(row.bank) },
            position = decode(row.position),
            metadata = decode(row.metadata) or {},
            spawned = false, -- erst nach SetSpawned wird die Position verfolgt
            dirty = false,
            pending = 0,     -- laufende Speichervorgänge
        }
        player.character = character

        TriggerEvent('rp_core:server:characterLoaded', player.source, Characters.snapshot(character))
        TriggerClientEvent('rp_core:client:characterLoaded', player.source, Characters.snapshot(character))
        return true
    end)
end

function Characters.logout(src)
    return withPlayer(src, function(player)
        if not player.character then return false, 'no_character' end
        Characters.updatePosition(player.character)
        Characters.unload(player, 'logout')
        return true
    end)
end

function Characters.delete(src, characterId)
    characterId = math.tointeger(tonumber(characterId))
    if not characterId then return false, 'character_not_found' end
    return withPlayer(src, function(player)
        if player.character and player.character.id == characterId then return false, 'character_already_loaded' end
        -- Nur markieren: ein versehentlich gelöschter Charakter bleibt wiederherstellbar.
        local ok, changed = DB.update([[UPDATE characters SET deleted_at = CURRENT_TIMESTAMP
            WHERE id = ? AND user_id = ? AND deleted_at IS NULL]], { characterId, player.userId })
        if not ok then return false, 'database_error' end
        if changed == 0 then return false, 'character_not_found' end
        return true
    end)
end

function Characters.updatePosition(character)
    if not character.spawned then return end
    local ped = GetPlayerPed(character.source)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return end
    if character.place then -- in einem Innenraum: gespeichert wird der Ort davor
        character.position, character.dirty = character.place, true
        return
    end
    local coords = GetEntityCoords(ped)
    if coords.x == 0.0 and coords.y == 0.0 then return end
    local function round(n) return math.floor(n * 100 + 0.5) / 100 end
    character.position = {
        x = round(coords.x), y = round(coords.y), z = round(coords.z),
        heading = round(GetEntityHeading(ped)),
    }
    character.dirty = true
end

function Characters.save(character)
    if not character.dirty then return true end
    character.dirty = false
    character.pending = character.pending + 1
    local ok = DB.update('UPDATE characters SET position = ?, metadata = ? WHERE id = ?', {
        character.position and json.encode(character.position) or '',
        json.encode(character.metadata),
        character.id,
    })
    character.pending = character.pending - 1
    if not ok then character.dirty = true end
    return ok
end

-- Nur mit gehaltener Kontosperre aufrufen.
function Characters.unload(player, reason)
    local character = player.character
    if not character then return end
    player.character = nil -- ab hier nimmt der Charakter keine Änderungen mehr an

    TriggerEvent('rp_core:server:characterUnloaded', player.source, character.id, reason)
    if reason ~= 'dropped' then
        TriggerClientEvent('rp_core:client:characterUnloaded', player.source)
    end

    -- Laufende Buchungen abwarten, damit ein erneutes Laden den fertigen Stand liest.
    while character.pending > 0 do Wait(10) end
    if not Characters.save(character) then
        Util.error('Charakter %d konnte beim Abmelden nicht gespeichert werden.', character.id)
    end
end

function Characters.saveAll()
    for _, player in pairs(Players.all()) do
        local character = player.character
        if character then
            CreateThread(function()
                Characters.updatePosition(character)
                Characters.save(character)
            end)
        end
    end
end

function Characters.getLoaded(src)
    local player = Players.get(src)
    return player and player.character or nil
end
