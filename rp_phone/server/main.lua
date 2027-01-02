-- Öffnen, Entsperren, Einrichten, Einstellungen und die Schnittstelle für andere Skripte
local int = DB.int

local function content(phone)
    local contacts, a = Contacts.list(phone.number)
    if not contacts then return false, a end
    local threads, b = Messages.threads(phone.number)
    if not threads then return false, b end
    local calls, c = Calls.history(phone.number)
    if not calls then return false, c end
    return {
        number = phone.number, owner = phone.owner, hasCode = phone.hasCode, settings = phone.settings, seenCall = phone.seenCall,
        contacts = contacts, threads = threads, calls = calls, services = Services.public(),
    }
end

local function openPhone(src, phone, character)
    local unlocked = not phone.hasCode or Config.OwnerNeedsNoCode and phone.characterId == character.id
    local data, err
    if unlocked then
        data, err = content(phone)
        if not data then return false, err end
    end
    if not (Phones.held[src] or {})[phone.number] then return false, 'no_phone' end
    Sessions.set(src, { number = phone.number, unlocked = unlocked })
    if unlocked then return data end
    return { locked = true, settings = phone.settings }
end

local lastUsed = {} -- [src] = Nummer des zuletzt benutzten Handys

-- data.item: ein bestimmtes Handy aus dem Inventar, sonst das zuletzt benutzte
Sessions.on('open', 'none', function(src, data, _, _, character)
    Sessions.close(src)
    -- 1 bis 9999: Innenräume wie Wohnungen. Darüber: Charakterauswahl und Probefahrt
    if GetPlayerRoutingBucket(src) >= 10000 or GetEntityHealth(GetPlayerPed(src)) <= 0 then return false, 'not_now' end
    if exports.rp_inventory:IsRestrained(src) then return false, 'restrained' end
    local items = exports.rp_inventory:GetItems(src, 'phone')
    if not items then return false, 'not_ready' end
    if #items == 0 then return false, 'no_phone' end

    -- Reihenfolge ohne Auswahl: zuletzt benutztes, ein gültiges, ein neues, ein gesperrtes
    local held = Phones.held[src] or {}
    local chosen, best = nil, 0
    for _, item in ipairs(items) do
        local number, rank = item.meta.number, nil
        if data.item then rank = item.id == data.item and 1 or 0
        elseif number and held[number] == item.id then rank = number == lastUsed[src] and 4 or 3
        else rank = number and 1 or 2 end
        if rank > best then chosen, best = item, rank end
    end
    if not chosen then return false, 'no_phone' end

    if not chosen.meta.number then
        local numbers, err = Phones.ofCharacter(character.id)
        if not numbers then return false, err end
        return { setup = true, item = chosen.id, numbers = numbers, canAdd = #numbers < Config.MaxNumbers }
    end
    local phone, err = Phones.get(chosen.meta.number)
    if not phone then return false, err end
    if phone.device ~= chosen.meta.device then return { dead = true } end
    if held[phone.number] ~= chosen.id then
        Phones.check(src, true)
        return false, 'not_ready'
    end
    lastUsed[src] = phone.number
    return openPhone(src, phone, character)
end)

Sessions.on('setup', 'none', function(src, data, _, _, character)
    local item
    for _, entry in ipairs(exports.rp_inventory:GetItems(src, 'phone') or {}) do if entry.id == data.item then item = entry end end
    if not item or item.meta.number then return false, 'no_phone' end
    local number, err
    if data.number then
        number, err = Phones.takeOver(src, item.id, character.id, int(data.number))
    else
        local numbers, reason = Phones.ofCharacter(character.id)
        if not numbers then return false, reason end
        if #numbers >= Config.MaxNumbers then return false, 'too_many_numbers' end
        number, err = Phones.register(src, item.id, character.id)
    end
    if not number then return false, err end
    Phones.check(src, true)
    for _ = 1, 100 do
        if (Phones.held[src] or {})[number] == item.id then break end
        Wait(50)
    end
    local phone, why = Phones.get(number)
    if not phone then return false, why end
    lastUsed[src] = number
    return openPhone(src, phone, character)
end)

Sessions.on('unlock', 'open', function(src, data, phone, session)
    if not session.unlocked then
        local ok, err = Phones.checkCode(phone, data.code)
        if not ok then return false, err end
    end
    if Sessions.get(src) ~= session then return false, 'locked' end
    session.unlocked = true
    return content(phone)
end)

Sessions.on('refresh', 'unlocked', function(_, _, phone) return content(phone) end)

Sessions.on('settings', 'unlocked', function(_, data, phone) return Phones.saveSettings(phone, data) end)

Sessions.on('code', 'unlocked', function(_, data, phone, _, character)
    if phone.hasCode and phone.characterId ~= character.id then
        local ok, err = Phones.checkCode(phone, data.old)
        if not ok then return false, err end
    end
    if data.code ~= nil and data.code ~= false and not Phones.validCode(data.code) then return false, 'invalid_code' end
    return Phones.setCode(phone, data.code or nil)
end)

RegisterNetEvent('rp_phone:server:closed', function() Sessions.close(source) end)

-- Items und Spieler -----------------------------------------------------------------

AddEventHandler('rp_inventory:server:use', function(src, item)
    if item.name == 'phone' then TriggerClientEvent('rp_phone:client:open', src, item.id) end
end)
AddEventHandler('rp_inventory:server:loaded', function(src) Phones.check(src, true) end)
AddEventHandler('rp_inventory:server:changed', function(src) Phones.check(src) end)

AddEventHandler('rp_phone:internal:lost', function(src, number)
    Calls.lost(src, number)
    local session = Sessions.get(src)
    if session and session.number == number then
        Sessions.close(src)
        TriggerClientEvent('rp_phone:client:close', src)
    end
end)

local function forget(src)
    Calls.leave(src, 'unreachable')
    Sessions.close(src)
    Phones.forget(src)
    lastUsed[src] = nil
end
AddEventHandler('rp_core:server:characterUnloaded', function(src) forget(src) end)
AddEventHandler('playerDropped', function() forget(source) end)

CreateThread(function()
    DB.start()
    for _, src in ipairs(Core.GetActiveSources()) do Phones.check(src, true) end -- nur dieses Skript wurde neu gestartet
    print('[rp_phone] Bereit.')
end)

-- Für andere Skripte, siehe README.md. Fehler kommen als false, 'fehlercode'. ---------------

-- Nummer eines gültigen Handys, das der Spieler gerade dabeihat, das eigene zuerst
exports('GetNumber', function(src)
    src = tonumber(src)
    local character = Core.GetCharacter(src)
    local found = false
    for number in pairs(Phones.held[src] or {}) do
        local phone = Phones.get(number)
        if phone and character and phone.characterId == character.id then return number end
        found = found or number
    end
    return found
end)

exports('GetHolder', function(number) return Phones.holders[int(number)] or false end)

exports('SendServiceMessage', function(service, number, text)
    service = int(service)
    if not DB.ready then return false, 'not_ready' end
    if not Services.list[service] then return false, 'number_unknown' end
    return Messages.fromService(service, number, text)
end)

-- Hinweis auf dem Handy, wird nicht gespeichert
exports('Notify', function(src, data)
    src = tonumber(src)
    local number = next(Phones.held[src] or {})
    local phone = number and Phones.get(number)
    if not phone then return false, 'no_phone' end
    TriggerClientEvent('rp_phone:client:notify', src, { app = data.app, settings = phone.settings, title = tostring(data.title), text = tostring(data.text or '') })
    return true
end)
