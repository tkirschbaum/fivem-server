-- Anfragen aus Filiale und Automat. Kontostand, Limit und Karte prüft immer der Server.
local busy = {}
local sessions = {} -- [src] = { card, itemId, characterId, coords }: am Automaten angemeldet

local function distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

local function position(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetEntityHealth(ped) <= 0 or GetPlayerRoutingBucket(src) ~= 0 then return nil end
    if GetVehiclePedIsIn(ped, false) ~= 0 then return nil end
    return GetEntityCoords(ped)
end

local function branchNear(coords)
    for _, branch in ipairs(Config.Branches) do if distance(coords, branch) <= 4.0 then return branch end end
end

local function callback(name, atBranch, fn)
    Core.RegisterCallback('rp_bank:' .. name, function(src, ...)
        if not Accounts.ready then return false, 'not_ready' end
        if busy[src] then return false, 'busy' end
        local character = Core.GetCharacter(src)
        if not character then return false, 'no_character' end
        local coords = position(src)
        local branch = coords and branchNear(coords)
        if not coords or atBranch and not branch then return false, 'too_far' end
        busy[src] = true
        local result = table.pack(pcall(fn, src, character, atBranch and branch or coords, ...))
        busy[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end

local function forget(src) sessions[src] = nil end
AddEventHandler('rp_core:server:characterUnloaded', forget)
AddEventHandler('playerDropped', function() forget(source) busy[source] = nil end)

local function cardsOf(src)
    local result = {}
    for _, item in ipairs(exports.rp_inventory:GetItems(src, 'bank_card') or {}) do
        result[#result + 1] = { id = item.id, card = item.meta.card, name = item.meta.name, number = item.meta.account }
    end
    return result
end

local function holds(src, card)
    for _, item in ipairs(cardsOf(src)) do if item.card == card then return true end end
    return false
end

-- Filiale -------------------------------------------------------------------------

local function overview(src, character, branch)
    local account, err = Accounts.get(character.id)
    if not account then return false, err end
    local history, reason = Accounts.history(character.id, Config.HistoryCount)
    if not history then return false, reason end
    return {
        label = branch.label, name = character.name, number = account.number,
        bank = Core.GetMoney(src, 'bank'), cash = Core.GetMoney(src, 'cash'), history = history,
        card = {
            exists = account.card ~= nil, blocked = account.failed >= Config.PinAttempts,
            held = account.card ~= nil and holds(src, account.card), price = account.cards > 0 and Config.CardPrice or 0,
        },
    }
end

callback('open', true, overview)

-- Nach jeder Aktion kommt der neue Stand gleich mit. Die Buchung zählt auch, wenn der sich nicht laden lässt.
local function action(name, fn)
    callback(name, true, function(src, character, branch, ...)
        local ok, err = fn(src, character, ...)
        if not ok then return false, err end
        return true, overview(src, character, branch) or nil
    end)
end

local function amountOf(value) return math.tointeger(tonumber(value)) end

action('withdraw', function(src, _, amount) return Core.MoveMoney(src, 'bank', 'cash', amountOf(amount), 'Abhebung in der Filiale') end)
action('deposit', function(src, _, amount) return Core.MoveMoney(src, 'cash', 'bank', amountOf(amount), 'Einzahlung in der Filiale') end)
action('transfer', function(_, character, number, amount, purpose) return Accounts.transfer(character.id, number, amount, purpose) end)

callback('recipient', true, function(_, character, _, number)
    local account, err = Accounts.byNumber(number)
    if not account then return false, err end
    if account.characterId == character.id then return false, 'same_character' end
    return { name = account.name, number = account.number }
end)

action('pin', function(_, character, pin)
    return Accounts.lock(character.id, function()
        local account, err = Accounts.get(character.id)
        if not account then return false, err end
        if not account.card then return false, 'no_card' end
        return Accounts.setPin(character.id, pin)
    end)
end)

local function newCardNumber()
    local parts = {}
    for i = 1, 4 do parts[i] = ('%04x'):format(math.random(0, 0xffff)) end
    return ('%x-%s'):format(os.time(), table.concat(parts))
end

action('card', function(src, character, pin)
    if not Accounts.validPin(pin) then return false, 'invalid_pin' end
    return Accounts.lock(character.id, function()
        local account, err = Accounts.get(character.id)
        if not account then return false, err end
        local price = account.cards > 0 and Config.CardPrice or 0
        if (Core.GetMoney(src, 'bank') or 0) < price then return false, 'insufficient_funds' end

        -- Alte eigene Karten geben den Platz frei, sie gelten gleich nicht mehr.
        for _, item in ipairs(cardsOf(src)) do
            if item.number == account.number then exports.rp_inventory:RemoveItemById(src, item.id) end
        end
        local fits, why = exports.rp_inventory:CanCarry(src, 'bank_card', 1)
        if not fits then return false, why end

        local card = newCardNumber()
        local ok, reason = Accounts.setPin(character.id, pin)
        if ok then ok, reason = Accounts.setCard(character.id, card, account.cards + 1) end
        if not ok then return false, reason end

        -- Erst die Karte, dann das Geld: Bricht es dazwischen ab, hat niemand umsonst bezahlt.
        ok, reason = exports.rp_inventory:AddItem(src, 'bank_card', 1, { card = card, account = account.number, name = account.name })
        if ok and price > 0 then ok, reason = Core.RemoveMoney(src, 'bank', price, 'Neue Bankkarte') end
        if ok then return true end
        Accounts.setCard(character.id, '', account.cards)
        for _, item in ipairs(cardsOf(src)) do
            if item.card == card then exports.rp_inventory:RemoveItemById(src, item.id) end
        end
        return false, reason
    end)
end)

-- Zahlen mit Karte in Läden -----------------------------------------------------------
-- Es zahlt immer der Besitzer der Karte, auch wenn er nicht im Spiel ist.

function CardList(src)
    local list = {}
    for i, item in ipairs(cardsOf(src)) do list[i] = { id = item.id, name = item.name, number = item.number } end
    return list
end

-- Liefert true und die Charakter-ID, von deren Konto gebucht wurde.
function PayByCard(src, itemId, pin, amount, reason)
    amount = amountOf(amount)
    if not amount or amount <= 0 then return false, 'invalid_amount' end
    local card
    for _, item in ipairs(cardsOf(src)) do if item.id == itemId then card = item.card end end
    if not card then return false, 'no_card' end
    local account, err = Accounts.byCard(card)
    if not account then return false, err end
    return Accounts.lock(account.characterId, function()
        local fresh, why = Accounts.byCard(card) -- in der Wartezeit kann sie gesperrt worden sein
        if not fresh then return false, why end
        if fresh.failed >= Config.PinAttempts then return false, 'card_blocked' end
        if amount > Config.ContactlessLimit then
            if pin == nil then return false, 'pin_required' end
            local ok, wrong = Accounts.checkPin(fresh, pin)
            if not ok then return false, wrong end
        end
        local ok, failed = Core.RemoveMoneyFrom(fresh.characterId, 'bank', amount, reason)
        if not ok then return false, failed end
        return true, fresh.characterId
    end)
end

-- Automat ---------------------------------------------------------------------------
-- Automaten gehören zur Karte des Spiels, der Server kennt ihre Orte nicht. Er prüft Karte, PIN und Limit.

callback('atm', false, function(src)
    forget(src)
    local list = CardList(src)
    if #list == 0 then return false, 'no_card' end
    return list
end)

local function atmState(characterId)
    local account, err = Accounts.get(characterId)
    if not account then return false, err end
    local left, reason = Accounts.atmLeft(characterId)
    if not left then return false, reason end
    return { name = account.name, number = account.number, bank = account.balance, left = left, limit = Config.AtmDailyLimit }
end

callback('login', false, function(src, _, coords, itemId, pin)
    forget(src)
    local card
    for _, item in ipairs(cardsOf(src)) do if item.id == itemId then card = item.card end end
    if not card then return false, 'no_card' end
    local account, err = Accounts.byCard(card)
    if not account then return false, err end
    local ok, reason = Accounts.lock(account.characterId, function()
        local fresh, why = Accounts.byCard(card) -- in der Wartezeit kann sie gesperrt worden sein
        if not fresh then return false, why end
        return Accounts.checkPin(fresh, pin)
    end)
    if not ok then return false, reason end
    local state, failed = atmState(account.characterId)
    if not state then return false, failed end
    sessions[src] = { card = card, characterId = account.characterId, coords = coords }
    return state
end)

callback('atmWithdraw', false, function(src, character, coords, amount)
    local session = sessions[src]
    if not session or distance(coords, session.coords) > 3.0 then return false, 'logged_out' end
    amount = amountOf(amount)
    if not amount or amount <= 0 then return false, 'invalid_amount' end
    local ok, err = Accounts.lock(session.characterId, function()
        if not holds(src, session.card) then return false, 'no_card' end
        local account, reason = Accounts.byCard(session.card)
        if not account then return false, reason end
        if account.failed >= Config.PinAttempts then return false, 'card_blocked' end
        local left, why = Accounts.atmLeft(session.characterId)
        if not left then return false, why end
        if amount > left then return false, 'over_limit' end
        return Core.TransferBetween(session.characterId, 'bank', character.id, 'cash', amount, Accounts.ATM_REASON)
    end)
    if not ok then return false, err end
    return true, atmState(session.characterId) or nil
end)

RegisterNetEvent('rp_bank:server:atmClosed', function() forget(source) end)
