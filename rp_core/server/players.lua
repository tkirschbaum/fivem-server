-- Verbundene Spieler (Konten). Der Server ist die einzige Quelle der Wahrheit.
Players = {}
local list = {} -- [source] = { source, license, userId, name, loaded, ready, character }

function Players.get(src)
    local player = list[tonumber(src)]
    return player and player.loaded and player or nil
end

function Players.all() return list end

function Players.isOnline(player) return list[player.source] == player end

function Players.findByLicense(license, exceptSource)
    for src, player in pairs(list) do
        if src ~= exceptSource and player.license == license then return player end
    end
end

function Players.load(src)
    src = tonumber(src)
    if not src or list[src] then return end

    local license = GetPlayerIdentifierByType(src, 'license')
    if not license then
        DropPlayer(src, 'Deine Rockstar-Lizenz konnte nicht gelesen werden. Bitte starte FiveM neu.')
        return
    end
    if Players.findByLicense(license, src) then
        DropPlayer(src, 'Du bist mit diesem Konto bereits auf dem Server.')
        return
    end

    local player = { source = src, license = license, name = Util.cleanPlayerName(GetPlayerName(src)) }
    list[src] = player

    local ok = DB.update([[INSERT INTO users (license, name) VALUES (?, ?)
        ON DUPLICATE KEY UPDATE name = VALUES(name), last_seen = CURRENT_TIMESTAMP]], { license, player.name })
    local userId
    if ok then ok, userId = DB.scalar('SELECT id FROM users WHERE license = ?', { license }) end

    if not Players.isOnline(player) then return end -- während des Ladens gegangen
    if not ok or not userId then
        list[src] = nil
        DropPlayer(src, 'Deine Spielerdaten konnten nicht geladen werden. Bitte verbinde dich erneut.')
        return
    end

    player.userId = userId
    player.loaded = true
    Util.debug('Spieler %s geladen (Konto %d).', player.name, userId)
    TriggerEvent('rp_core:server:playerLoaded', src)
end

function Players.drop(src)
    src = tonumber(src)
    local player = list[src]
    if not player then return end
    if player.character then Characters.updatePosition(player.character) end
    list[src] = nil
    if player.userId then
        Util.withLock('user:' .. player.userId, function() Characters.unload(player, 'dropped') end)
    end
end
