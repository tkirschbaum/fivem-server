-- Bank-App. Es gilt das Konto des Besitzers der Nummer und die PIN seiner Bankkarte.
-- Wer ein fremdes Handy, dessen Code und die PIN hat, kommt also an das Geld.
local int = DB.int

local function overview(phone) return exports.rp_bank:GetOverview(phone.characterId, Config.HistoryCount) end

Sessions.on('bankLogin', 'unlocked', function(src, data, phone, session)
    local ok, err = exports.rp_bank:CheckPin(phone.characterId, data.pin)
    if not ok then return false, err end
    if Sessions.get(src) ~= session then return false, 'locked' end
    session.bank = true
    return overview(phone)
end)

Sessions.on('bankOverview', 'bank', function(_, _, phone) return overview(phone) end)

Sessions.on('bankRecipient', 'bank', function(_, data, phone)
    local account, err = exports.rp_bank:FindAccount(int(data.number))
    if not account then return false, err end
    if account.characterId == phone.characterId then return false, 'same_character' end
    return { name = account.name, number = account.number }
end)

Sessions.on('bankTransfer', 'bank', function(_, data, phone)
    local ok, err = exports.rp_bank:Transfer(phone.characterId, int(data.number), int(data.amount), data.purpose)
    if not ok then return false, err end
    return overview(phone) or true
end)

Sessions.on('bankLogout', 'open', function(_, _, _, session) session.bank = nil return true end)

-- Geld ist angekommen: kurzer Hinweis auf dem eigenen Handy
AddEventHandler('rp_core:server:moneyChanged', function(src, account, _, delta, reason)
    if account ~= 'bank' or (int(delta) or 0) <= 0 or type(reason) ~= 'string' or not reason:find('^Überweisung von ') then return end
    CreateThread(function()
        local character = Core.GetCharacter(src)
        for number in pairs(Phones.held[src] or {}) do
            local phone = Phones.get(number)
            if phone and character and phone.characterId == character.id then
                TriggerClientEvent('rp_phone:client:notify', src, { phone = number, app = 'bank', settings = phone.settings, title = 'Bank', money = int(delta) })
                return
            end
        end
    end)
end)
