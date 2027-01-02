-- Öffentliche Schnittstelle. Änderungen hier betreffen alle anderen Skripte, siehe README.md.
-- Fehler kommen immer als: false, 'fehlercode'
CoreReady = false

local function caller() return GetInvokingResource() or GetCurrentResourceName() end

exports('IsReady', function() return CoreReady end)

exports('GetPlayer', function(src)
    local player = Players.get(src)
    if not player then return false, 'player_not_loaded' end
    return {
        source = player.source,
        userId = player.userId,
        name = player.name,
        ready = player.ready == true,
        characterId = player.character and player.character.id or false,
    }
end)

exports('GetCharacter', function(src)
    local character = Characters.getLoaded(src)
    if not character then return false, 'no_character' end
    return Characters.snapshot(character)
end)

-- Server-IDs aller Spieler mit geladenem Charakter
exports('GetActiveSources', function()
    local result = {}
    for src, player in pairs(Players.all()) do
        if player.character then result[#result + 1] = src end
    end
    return result
end)

exports('GetSourceByCharacterId', function(characterId)
    for src, player in pairs(Players.all()) do
        if player.character and player.character.id == characterId then return src end
    end
    return false, 'no_character'
end)

exports('GetCharacters', function(src) return Characters.list(src) end)
exports('CreateCharacter', function(src, data) return Characters.create(src, data, caller()) end)
exports('SelectCharacter', function(src, characterId) return Characters.select(src, characterId) end)
exports('LogoutCharacter', function(src) return Characters.logout(src) end)
exports('DeleteCharacter', function(src, characterId) return Characters.delete(src, characterId) end)

exports('SetSpawned', function(src, spawned)
    local character = Characters.getLoaded(src)
    if not character then return false, 'no_character' end
    character.spawned = spawned == true
    return true
end)

-- Innenräume, die es mehrfach gibt (Wohnungen): place = Ort davor { x, y, z, heading }, nil beendet es.
-- Dieser Ort wird gespeichert, dort steht man nach dem nächsten Einloggen.
exports('SetPlace', function(src, place)
    local character = Characters.getLoaded(src)
    if not character then return false, 'no_character' end
    if place ~= nil and not (type(place) == 'table' and tonumber(place.x) and tonumber(place.y) and tonumber(place.z)) then return false, 'invalid_data' end
    character.place = place and { x = place.x + 0.0, y = place.y + 0.0, z = place.z + 0.0, heading = (tonumber(place.heading) or 0) + 0.0 } or nil
    return true
end)

-- Wo jemand auf der Karte ist. In einem Innenraum mit SetPlace der Ort davor.
exports('GetPlace', function(src)
    local character = Characters.getLoaded(src)
    if not character then return false, 'no_character' end
    if character.place then return { x = character.place.x, y = character.place.y, z = character.place.z } end
    local ped = GetPlayerPed(character.source)
    if not ped or ped == 0 then return false, 'no_character' end
    local coords = GetEntityCoords(ped)
    return { x = coords.x, y = coords.y, z = coords.z }
end)

exports('GetMoney', function(src, account, walletOnly) return Money.get(src, account, walletOnly) end)
exports('AddMoney', function(src, account, amount, reason)
    return Money.add(src, account, amount, reason, caller())
end)
exports('RemoveMoney', function(src, account, amount, reason)
    return Money.remove(src, account, amount, reason, caller())
end)
exports('TransferMoney', function(fromSrc, toSrc, account, amount, reason)
    return Money.transfer(fromSrc, toSrc, account, amount, reason, caller())
end)
exports('MoveMoney', function(src, fromAccount, toAccount, amount, reason)
    return Money.move(src, fromAccount, toAccount, amount, reason, caller())
end)
exports('TransferBetween', function(fromId, fromAccount, toId, toAccount, amount, reason, targetReason)
    return Money.transferBetween(fromId, fromAccount, toId, toAccount, amount, reason, targetReason, caller())
end)
exports('AddMoneyTo', function(characterId, account, amount, reason)
    return Money.changeById(characterId, account, amount, 1, reason, caller())
end)
exports('RemoveMoneyFrom', function(characterId, account, amount, reason)
    return Money.changeById(characterId, account, amount, -1, reason, caller())
end)

exports('GetMetadata', function(src, key)
    local character = Characters.getLoaded(src)
    if not character then return nil end
    return character.metadata[key]
end)

exports('SetMetadata', function(src, key, value)
    local character = Characters.getLoaded(src)
    if not character then return false, 'no_character' end
    if type(key) ~= 'string' or key == '' then return false, 'invalid_key' end
    if value ~= nil and not pcall(json.encode, value) then return false, 'invalid_value' end
    character.metadata[key] = value
    character.dirty = true
    TriggerEvent('rp_core:server:metadataChanged', character.source, key, value)
    TriggerClientEvent('rp_core:client:metadataChanged', character.source, key, value)
    return true
end)
