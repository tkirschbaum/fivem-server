-- Konten, Karten und PIN. Das Geld selbst liegt immer in rp_core, hier steht nur, was dazugehört.
Accounts = { ready = false }
local RESOURCE = GetCurrentResourceName()

local function db(method, sql, params)
    local p = promise.new()
    local called, callError = pcall(function()
        exports.oxmysql[method](nil, sql, params or {}, function(result, err)
            if err then p:reject(err) else p:resolve(result) end
        end, RESOURCE, true)
    end)
    local ok, result = false, callError
    if called then ok, result = pcall(Citizen.Await, p) end
    if ok then return true, result end
    print('^1[rp_bank] Datenbankfehler: ' .. tostring(result) .. '^7')
    return false
end

local function int(value) return math.tointeger(tonumber(value)) end

-- Pro Konto läuft immer nur ein Vorgang, sonst ließen sich Tageslimit und PIN-Versuche umgehen.
local locks = {}
function Accounts.lock(characterId, fn)
    while locks[characterId] do Wait(10) end
    locks[characterId] = true
    local result = table.pack(pcall(fn))
    locks[characterId] = nil
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end

local SELECT = [[SELECT b.character_id, b.number, b.card, b.cards, b.failed,
    CONCAT(c.firstname, ' ', c.lastname) AS name, c.bank
    FROM bank_accounts b JOIN characters c ON c.id = b.character_id AND c.deleted_at IS NULL ]]

-- Konten von Behörden und Firmen. Sie gehören keinem Charakter, das Geld verwaltet das Skript, das sie anmeldet.
-- Ihre Nummern liegen unter 20000000, die der Spieler darüber.
local companies = {} -- [nummer] = { number, name, receive, resource }

function Accounts.registerCompany(number, name, receive, resource)
    number = int(number)
    if not number or number < 10000000 or number >= 20000000 or type(name) ~= 'string' or name == '' or not receive then return false, 'invalid_data' end
    if companies[number] and companies[number].resource ~= resource then return false, 'number_taken' end
    companies[number] = { number = number, name = name, receive = receive, resource = resource }
    return true
end
AddEventHandler('onResourceStop', function(resource)
    for number, company in pairs(companies) do if company.resource == resource then companies[number] = nil end end
end)

local function find(where, params)
    local ok, row = db('single', SELECT .. where, params)
    if not ok then return false, 'database_error' end
    if not row then return false, 'account_not_found' end
    return {
        characterId = int(row.character_id), number = int(row.number), name = row.name, balance = int(row.bank),
        card = row.card ~= '' and row.card or nil, cards = int(row.cards), failed = int(row.failed),
    }
end

-- Jeder Charakter hat genau ein Konto. Fehlt es noch, bekommt er hier seine Nummer.
function Accounts.get(characterId)
    local account, err = find('WHERE b.character_id = ?', { characterId })
    if account or err ~= 'account_not_found' then return account, err end
    for _ = 1, 20 do -- die Nummer kann schon vergeben sein
        if not db('update', 'INSERT IGNORE INTO bank_accounts (character_id, number) SELECT id, ? FROM characters WHERE id = ? AND deleted_at IS NULL',
            { math.random(20000000, 99999999), characterId }) then return false, 'database_error' end
        account, err = find('WHERE b.character_id = ?', { characterId })
        if account or err ~= 'account_not_found' then return account, err end
    end
    return false, 'account_not_found'
end

function Accounts.byNumber(number)
    number = int(number)
    if not number then return false, 'account_not_found' end
    if companies[number] then return companies[number] end
    return find('WHERE b.number = ?', { number })
end

function Accounts.byCard(card)
    if type(card) ~= 'string' or card == '' then return false, 'card_invalid' end
    local account, err = find('WHERE b.card = ?', { card })
    if not account then return false, err == 'account_not_found' and 'card_invalid' or err end
    return account
end

-- PIN und Karte -----------------------------------------------------------------

function Accounts.validPin(pin) return type(pin) == 'string' and pin:match('^%d%d%d%d$') ~= nil end

function Accounts.setPin(characterId, pin)
    if not Accounts.validPin(pin) then return false, 'invalid_pin' end
    local ok = db('update', "UPDATE bank_accounts SET pin = SHA2(CONCAT(number, ':', ?), 256), failed = 0 WHERE character_id = ?", { pin, characterId })
    if not ok then return false, 'database_error' end
    return true
end

-- Nur mit Accounts.lock aufrufen. Der Versuch zählt, bevor das Ergebnis bekannt wird.
function Accounts.checkPin(account, pin)
    if account.failed >= Config.PinAttempts then return false, 'card_blocked' end
    if not Accounts.validPin(pin) then return false, 'invalid_pin' end
    local ok, right = db('scalar', "SELECT pin = SHA2(CONCAT(number, ':', ?), 256) FROM bank_accounts WHERE character_id = ?", { pin, account.characterId })
    if not ok then return false, 'database_error' end
    right = int(right) == 1
    if right and account.failed == 0 then return true end
    if not db('update', 'UPDATE bank_accounts SET failed = ? WHERE character_id = ?', { right and 0 or account.failed + 1, account.characterId }) then
        return false, 'database_error'
    end
    if right then return true end
    if account.failed + 1 >= Config.PinAttempts then return false, 'card_blocked' end
    return false, 'wrong_pin'
end

-- card = '' heißt: keine Karte. Eine neue Nummer macht die alte Karte ungültig.
function Accounts.setCard(characterId, card, cards)
    local ok = db('update', 'UPDATE bank_accounts SET card = ?, cards = ? WHERE character_id = ?', { card, cards, characterId })
    if not ok then return false, 'database_error' end
    return true
end

-- Buchungen ---------------------------------------------------------------------

-- Daran erkennt das Tageslimit die Abhebungen am Automaten. Nicht ändern.
Accounts.ATM_REASON = 'Geldautomat: Abhebung'

function Accounts.atmLeft(characterId)
    local ok, sum = db('scalar', [[SELECT CAST(COALESCE(SUM(-delta), 0) AS SIGNED) FROM money_log
        WHERE character_id = ? AND account = 'bank' AND reason = ? AND resource = ? AND created_at >= CURDATE()]],
        { characterId, Accounts.ATM_REASON, RESOURCE })
    if not ok then return false, 'database_error' end
    return math.max(0, Config.AtmDailyLimit - (int(sum) or 0))
end

local TO, FROM = 'Überweisung an %d', 'Überweisung von %d'

local function cleanPurpose(text)
    if text == nil then return '' end
    if type(text) ~= 'string' or #text > 60 or not utf8.len(text) then return nil end
    return (text:gsub('%c', ' '):gsub('^%s+', ''):gsub('%s+$', ''))
end

-- Erst abbuchen, dann dem zuständigen Skript geben. Nimmt es das Geld nicht an, kommt es zurück.
local function toCompany(from, company, amount, purpose, suffix)
    local text = TO:format(company.number)
    local ok, err = Core.RemoveMoneyFrom(from.characterId, 'bank', amount, text .. suffix)
    if not ok then return false, err end
    local called, accepted = pcall(company.receive, { characterId = from.characterId, name = from.name, number = from.number, amount = amount, purpose = purpose })
    if called and accepted == true then return true end
    Core.AddMoneyTo(from.characterId, 'bank', amount, 'Rückgabe: ' .. text)
    return false, 'company_unreachable'
end

-- Von einem Charakter an eine Kontonummer. Beide dürfen gerade nicht im Spiel sein.
function Accounts.transfer(characterId, number, amount, purpose)
    purpose = cleanPurpose(purpose)
    if not purpose then return false, 'invalid_purpose' end
    local from, err = Accounts.get(characterId)
    if not from then return false, err end
    local to, reason = Accounts.byNumber(number)
    if not to then return false, reason end
    if to.characterId == characterId then return false, 'same_character' end
    local suffix = purpose ~= '' and ': ' .. purpose or ''
    if to.receive then return toCompany(from, to, int(amount), purpose, suffix) end
    return Core.TransferBetween(characterId, 'bank', to.characterId, 'bank', int(amount), TO:format(to.number) .. suffix, FROM:format(from.number) .. suffix)
end

-- Neueste zuerst: { id, delta, balance, time, text, purpose }. Aus Kontonummern werden hier Namen.
function Accounts.history(characterId, count)
    local ok, rows = db('query', [[SELECT id, delta, balance, reason, resource, UNIX_TIMESTAMP(created_at) AS time FROM money_log
        WHERE character_id = ? AND account = 'bank' ORDER BY id DESC LIMIT ?]], { characterId, count })
    if not ok then return false, 'database_error' end
    local names, numbers, result = {}, {}, {}
    for i, row in ipairs(rows) do
        local entry = { id = int(row.id), delta = int(row.delta), balance = int(row.balance), time = int(row.time), text = row.reason }
        if row.resource == RESOURCE then
            local direction, number, purpose = row.reason:match('^Überweisung (%a+) (%d+):? ?(.*)$')
            if number then
                entry.direction, entry.number, entry.purpose = direction, int(number), purpose ~= '' and purpose or nil
                if not names[entry.number] then
                    local company = companies[entry.number]
                    names[entry.number] = company and company.name or 'unbekannt'
                    if not company then numbers[#numbers + 1] = entry.number end
                end
            end
        end
        result[i] = entry
    end
    if #numbers > 0 then
        local okNames, list = db('query', ([[SELECT b.number, CONCAT(c.firstname, ' ', c.lastname) AS name FROM bank_accounts b
            JOIN characters c ON c.id = b.character_id WHERE b.number IN (%s)]]):format(('?, '):rep(#numbers):sub(1, -3)), numbers)
        if not okNames then return false, 'database_error' end
        for _, row in ipairs(list) do names[int(row.number)] = row.name end
    end
    for _, entry in ipairs(result) do
        if entry.number then entry.text = ('Überweisung %s %s'):format(entry.direction, names[entry.number]) end
        entry.direction = nil
    end
    return result
end

-- Start -------------------------------------------------------------------------

CreateThread(function()
    while not Core.IsReady() do Wait(200) end
    while not db('query', [[CREATE TABLE IF NOT EXISTS bank_accounts (
        character_id INT UNSIGNED NOT NULL PRIMARY KEY,
        number INT UNSIGNED NOT NULL,
        pin CHAR(64) NULL,
        card VARCHAR(32) NOT NULL DEFAULT '',
        cards INT UNSIGNED NOT NULL DEFAULT 0,
        failed TINYINT UNSIGNED NOT NULL DEFAULT 0,
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        UNIQUE KEY uq_bank_accounts_number (number),
        KEY ix_bank_accounts_card (card),
        CONSTRAINT fk_bank_accounts_character FOREIGN KEY (character_id) REFERENCES characters (id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]) do Wait(10000) end

    -- Wer schon vor der Bank da war, soll auch Überweisungen bekommen können.
    local ok, rows = db('query', [[SELECT c.id FROM characters c LEFT JOIN bank_accounts b ON b.character_id = c.id
        WHERE b.character_id IS NULL AND c.deleted_at IS NULL]])
    for _, row in ipairs(ok and rows or {}) do Accounts.get(int(row.id)) end
    Accounts.ready = true
    print('[rp_bank] Bereit.')
end)

AddEventHandler('rp_core:server:characterLoaded', function(_, character)
    while not Accounts.ready do Wait(200) end
    Accounts.get(character.id)
end)
