AddEventHandler('playerConnecting', function(_, _, deferrals)
    local src = source
    deferrals.defer()
    Wait(0)
    if not CoreReady then
        return deferrals.done('Der Server startet noch oder die Datenbank ist nicht erreichbar. Bitte versuche es gleich erneut.')
    end
    local license = GetPlayerIdentifierByType(src, 'license')
    if not license then
        return deferrals.done('Deine Rockstar-Lizenz konnte nicht gelesen werden. Bitte starte FiveM neu.')
    end
    if Players.findByLicense(license) then
        return deferrals.done('Du bist mit diesem Konto noch auf dem Server. Bitte warte kurz und versuche es erneut.')
    end
    deferrals.done()
end)

AddEventHandler('playerJoining', function()
    local src = source
    if CoreReady then Players.load(src) end
end)

AddEventHandler('playerDropped', function()
    Players.drop(source)
end)

-- Der Client meldet einmal, dass seine Skripte laufen.
RegisterNetEvent('rp_core:server:clientReady', function()
    local src = source
    local deadline = GetGameTimer() + 30000
    while not Players.get(src) do
        if GetGameTimer() > deadline or not GetPlayerName(src) then return end
        Wait(100)
    end
    local player = Players.get(src)
    if player.ready then return end
    player.ready = true
    TriggerEvent('rp_core:server:playerReady', src)
end)

CreateThread(function()
    if GetConvar('onesync', 'off') == 'off' then
        Util.warn('OneSync ist aus. Positionen können so nicht gespeichert werden (in txAdmin einschalten).')
    end

    local attempt = 0
    while not RunMigrations() do
        attempt = attempt + 1
        Util.error('Datenbank nicht bereit (Versuch %d). Bitte datenbank.cfg und MariaDB prüfen.', attempt)
        Wait(math.min(5000 * attempt, 60000))
    end

    CoreReady = true
    Util.info('^2Bereit.^7')
    TriggerEvent('rp_core:server:ready')

    -- Nach einem Neustart nur dieses Skripts sind schon Spieler da.
    for _, src in ipairs(GetPlayers()) do Players.load(src) end
end)

CreateThread(function()
    while true do
        Wait(Config.PositionUpdateSeconds * 1000)
        for _, player in pairs(Players.all()) do
            if player.character then Characters.updatePosition(player.character) end
        end
    end
end)

CreateThread(function()
    while true do
        Wait(Config.AutosaveMinutes * 60000)
        Characters.saveAll()
    end
end)

AddEventHandler('txAdmin:events:serverShuttingDown', function() Characters.saveAll() end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, player in pairs(Players.all()) do
        local character = player.character
        if character then
            -- Sofort absenden, denn nach dem Stopp läuft hier nichts mehr weiter.
            Citizen.CreateThreadNow(function()
                Characters.updatePosition(character)
                Characters.save(character)
            end)
        end
    end
end)
