-- Für andere Skripte (Online-Banking, Rechnungen, Löhne), siehe README.md. Alles wartet auf die Datenbank.
-- Fehler kommen als false, 'fehlercode'.
local function ready(fn)
    return function(...)
        if not Accounts.ready then return false, 'not_ready' end
        return fn(...)
    end
end

local function public(account, err)
    if not account then return false, err end
    return { characterId = account.characterId, number = account.number, name = account.name }
end

exports('GetAccount', ready(function(characterId) return public(Accounts.get(characterId)) end))
exports('FindAccount', ready(function(number) return public(Accounts.byNumber(number)) end))
exports('Transfer', ready(function(characterId, number, amount, purpose) return Accounts.transfer(characterId, number, amount, purpose) end))
-- Konto für eine Behörde oder Firma: receive({ characterId, name, number, amount, purpose }) muss true liefern, sonst geht das Geld zurück.
exports('RegisterCompanyAccount', function(number, name, receive) return Accounts.registerCompany(number, name, receive, GetInvokingResource()) end)
-- Kontostand und letzte Buchungen, auch wenn der Besitzer nicht im Spiel ist
exports('GetOverview', ready(function(characterId, count)
    local account, err = Accounts.get(characterId)
    if not account then return false, err end
    local history, reason = Accounts.history(characterId, math.tointeger(tonumber(count)) or Config.HistoryCount)
    if not history then return false, reason end
    return { name = account.name, number = account.number, balance = account.balance, history = history }
end))
-- PIN der gültigen Bankkarte prüfen. Zählt Fehlversuche wie am Automaten.
exports('CheckPin', ready(function(characterId, pin)
    return Accounts.lock(characterId, function()
        local account, err = Accounts.get(characterId)
        if not account then return false, err end
        if not account.card then return false, 'no_card' end
        return Accounts.checkPin(account, pin)
    end)
end))
exports('GetHistory', ready(function(characterId, count) return Accounts.history(characterId, math.tointeger(tonumber(count)) or Config.HistoryCount) end))

-- Karten, die der Spieler bei sich hat: { id, name, number }. Wartet nicht.
exports('GetCards', function(src) return CardList(src) end)
exports('GetContactlessLimit', function() return Config.ContactlessLimit end)
exports('PayByCard', ready(PayByCard))
