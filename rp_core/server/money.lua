-- Geldbuchungen. Jede Buchung landet sofort in der Datenbank, zusammen mit einem
-- Eintrag in money_log. Abbuchungen werden im Speicher zuerst reserviert,
-- Gutschriften erst nach dem Speichern sichtbar. So kann Geld weder doppelt
-- ausgegeben werden noch ins Minus rutschen.
Money = {}

local ACCOUNTS = { cash = true, bank = true } -- auch Spaltennamen, daher feste Liste

local function validAmount(amount)
    if type(amount) ~= 'number' or amount ~= amount then return nil end
    if amount <= 0 or amount > Config.MaxMoney then return nil end
    return math.tointeger(amount)
end

local function validReason(reason)
    return type(reason) == 'string' and reason ~= '' and #reason <= 100 and utf8.len(reason) ~= nil
end

-- Loses Bargeld in Rucksack, Dufflebag und Hosentaschen ist ein Item von rp_inventory. Es zählt beim Bezahlen mit.
local function looseCash(src)
    if not src or src == 0 or GetResourceState('rp_inventory') ~= 'started' then return 0 end
    local count = exports.rp_inventory:GetItemCount(src, 'cash')
    return type(count) == 'number' and math.tointeger(count) or 0
end

local function spendable(character, account)
    local balance = character.money[account]
    return account == 'cash' and balance + looseCash(character.source) or balance
end

-- Vor einer Abbuchung: Reicht das Portemonnaie nicht, wandert der fehlende Teil erst aus den Taschen hinein.
-- Scheitert danach die Abbuchung, liegt das Geld im Portemonnaie, verloren geht nichts.
local function fillWallet(character, account, amount)
    local missing = amount - character.money[account]
    if account ~= 'cash' or missing <= 0 then return true end
    if missing > looseCash(character.source) then return false, 'insufficient_funds' end
    return exports.rp_inventory:CollectCash(character.source, missing)
end

local function notify(character, account, delta, reason)
    local player = Players.get(character.source)
    if not player or player.character ~= character then return end
    local balance = spendable(character, account)
    TriggerEvent('rp_core:server:moneyChanged', character.source, account, balance, delta, reason)
    TriggerClientEvent('rp_core:client:moneyChanged', character.source, account, balance, delta, reason)
end

-- steps: Liste aus { character, account, delta, reason }. reason im Schritt geht vor dem gemeinsamen Grund.
local function book(steps, reason, resource)
    for _, step in ipairs(steps) do
        step.reason = step.reason or reason
        if not validReason(step.reason) then return false, 'invalid_reason' end
        local balance = step.character.money[step.account]
        if balance + step.delta < 0 then return false, 'insufficient_funds' end
        if balance + step.delta > Config.MaxMoney then return false, 'balance_limit' end
    end

    -- Feste Reihenfolge verhindert, dass sich zwei Überweisungen gegenseitig sperren.
    local ordered = { table.unpack(steps) }
    table.sort(ordered, function(a, b)
        if a.character.id ~= b.character.id then return a.character.id < b.character.id end
        return a.account < b.account
    end)

    local queries = {}
    for _, step in ipairs(ordered) do
        queries[#queries + 1] = {
            query = ('UPDATE characters SET %s = %s %s ? WHERE id = ?')
                :format(step.account, step.account, step.delta < 0 and '-' or '+'),
            values = { math.abs(step.delta), step.character.id },
        }
    end
    for _, step in ipairs(ordered) do
        queries[#queries + 1] = {
            query = ([[INSERT INTO money_log (character_id, account, delta, balance, reason, resource)
                SELECT id, ?, ?, %s, ?, ? FROM characters WHERE id = ?]]):format(step.account),
            values = { step.account, step.delta, step.reason, resource, step.character.id },
        }
    end

    for _, step in ipairs(steps) do
        local character = step.character
        character.pending = character.pending + 1
        if step.delta < 0 then
            character.money[step.account] = character.money[step.account] + step.delta
        end
    end

    local ok = DB.transaction(queries)

    for _, step in ipairs(steps) do
        local character = step.character
        local isCredit = step.delta > 0
        if ok == isCredit then -- Gutschrift nach Erfolg oder Rückgabe nach Fehler
            character.money[step.account] = character.money[step.account] + math.abs(step.delta)
        end
        character.pending = character.pending - 1
    end

    if not ok then return false, 'database_error' end
    for _, step in ipairs(steps) do notify(step.character, step.account, step.delta, step.reason) end
    return true
end

-- walletOnly: bei 'cash' ohne loses Geld in den Taschen
function Money.get(src, account, walletOnly)
    local character = Characters.getLoaded(src)
    if not character then return false, 'no_character' end
    if not ACCOUNTS[account] then return false, 'invalid_account' end
    return walletOnly and character.money[account] or spendable(character, account)
end

local function change(src, account, amount, sign, reason, resource)
    local character = Characters.getLoaded(src)
    if not character then return false, 'no_character' end
    if not ACCOUNTS[account] then return false, 'invalid_account' end
    amount = validAmount(amount)
    if not amount then return false, 'invalid_amount' end
    if not validReason(reason) then return false, 'invalid_reason' end
    if sign < 0 then
        local filled, err = fillWallet(character, account, amount)
        if not filled then return false, err end
    end
    return book({ { character = character, account = account, delta = sign * amount } }, reason, resource)
end

function Money.add(src, account, amount, reason, resource)
    return change(src, account, amount, 1, reason, resource)
end

function Money.remove(src, account, amount, reason, resource)
    return change(src, account, amount, -1, reason, resource)
end

-- Von einem Charakter zum anderen, gleiches Konto
function Money.transfer(fromSrc, toSrc, account, amount, reason, resource)
    local from, to = Characters.getLoaded(fromSrc), Characters.getLoaded(toSrc)
    if not from then return false, 'no_character' end
    if not to then return false, 'target_no_character' end
    if from == to then return false, 'same_character' end
    if not ACCOUNTS[account] then return false, 'invalid_account' end
    amount = validAmount(amount)
    if not amount then return false, 'invalid_amount' end
    if not validReason(reason) then return false, 'invalid_reason' end
    local filled, err = fillWallet(from, account, amount)
    if not filled then return false, err end
    return book({
        { character = from, account = account, delta = -amount },
        { character = to, account = account, delta = amount },
    }, reason, resource)
end

-- Einzahlen oder Abheben beim selben Charakter
function Money.move(src, fromAccount, toAccount, amount, reason, resource)
    local character = Characters.getLoaded(src)
    if not character then return false, 'no_character' end
    if not ACCOUNTS[fromAccount] or not ACCOUNTS[toAccount] or fromAccount == toAccount then
        return false, 'invalid_account'
    end
    amount = validAmount(amount)
    if not amount then return false, 'invalid_amount' end
    if not validReason(reason) then return false, 'invalid_reason' end
    local filled, err = fillWallet(character, fromAccount, amount)
    if not filled then return false, err end
    return book({
        { character = character, account = fromAccount, delta = -amount },
        { character = character, account = toAccount, delta = amount },
    }, reason, resource)
end

-- Holt Charaktere auch dann, wenn sie gerade nicht im Spiel sind, und ruft fn(charaktere nach ID) auf.
-- Die Kontosperren halten Laden, Abmelden und Löschen aller Beteiligten so lange auf,
-- sonst könnte ein gerade ladender Charakter einen alten Stand im Speicher behalten.
local function withCharacters(ids, fn)
    local marks = ('?, '):rep(#ids):sub(1, -3)
    local ok, rows = DB.query(('SELECT DISTINCT user_id FROM characters WHERE id IN (%s) ORDER BY user_id'):format(marks), ids)
    if not ok then return false, 'database_error' end

    local function run()
        local okRows, list = DB.query(('SELECT id, cash, bank FROM characters WHERE id IN (%s) AND deleted_at IS NULL'):format(marks), ids)
        if not okRows then return false, 'database_error' end
        local found = {}
        for _, player in pairs(Players.all()) do
            if player.character then found[player.character.id] = player.character end
        end
        local characters = {}
        for _, row in ipairs(list) do
            characters[row.id] = found[row.id]
                or { id = row.id, source = 0, pending = 0, money = { cash = math.tointeger(row.cash), bank = math.tointeger(row.bank) } }
        end
        return fn(characters)
    end

    -- Immer in derselben Reihenfolge sperren, damit sich zwei Überweisungen nicht gegenseitig blockieren.
    for i = #rows, 1, -1 do
        local inner, key = run, 'user:' .. rows[i].user_id
        run = function() return Util.withLock(key, inner) end
    end
    return run()
end

-- Wie fillWallet, aber per Charakter-ID. Muss vor withCharacters laufen. Nicht im Spiel: nur das Portemonnaie zählt.
local function fillWalletById(id, account, amount)
    for _, player in pairs(Players.all()) do
        if player.character and player.character.id == id then return fillWallet(player.character, account, amount) end
    end
    return true
end

-- Zwischen zwei beliebigen Konten, auch von Charakteren, die gerade nicht im Spiel sind.
function Money.transferBetween(fromId, fromAccount, toId, toAccount, amount, reason, targetReason, resource)
    fromId, toId = math.tointeger(tonumber(fromId)), math.tointeger(tonumber(toId))
    if not fromId or not toId then return false, 'character_not_found' end
    if not ACCOUNTS[fromAccount] or not ACCOUNTS[toAccount] then return false, 'invalid_account' end
    if fromId == toId and fromAccount == toAccount then return false, 'same_character' end
    amount = validAmount(amount)
    if not amount then return false, 'invalid_amount' end
    if not validReason(reason) then return false, 'invalid_reason' end
    local filled, err = fillWalletById(fromId, fromAccount, amount)
    if not filled then return false, err end
    return withCharacters({ fromId, toId }, function(characters)
        local from, to = characters[fromId], characters[toId]
        if not from or not to then return false, 'character_not_found' end
        return book({
            { character = from, account = fromAccount, delta = -amount },
            { character = to, account = toAccount, delta = amount, reason = targetReason },
        }, reason, resource)
    end)
end

-- Gutschrift (sign 1) oder Abbuchung (sign -1) per Charakter-ID, auch wenn der Charakter nicht im Spiel ist
function Money.changeById(characterId, account, amount, sign, reason, resource)
    characterId = math.tointeger(tonumber(characterId))
    if not characterId then return false, 'character_not_found' end
    if not ACCOUNTS[account] then return false, 'invalid_account' end
    amount = validAmount(amount)
    if not amount then return false, 'invalid_amount' end
    if not validReason(reason) then return false, 'invalid_reason' end
    if sign < 0 then
        local filled, err = fillWalletById(characterId, account, amount)
        if not filled then return false, err end
    end
    return withCharacters({ characterId }, function(characters)
        local character = characters[characterId]
        if not character then return false, 'character_not_found' end
        return book({ { character = character, account = account, delta = sign * amount } }, reason, resource)
    end)
end
