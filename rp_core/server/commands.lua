-- Admin-Befehle für Konsole und Chat (nur mit ACE-Recht "command.<name>").
local function reply(src, msg)
    if src == 0 then return Util.info('%s', msg) end
    TriggerClientEvent('chat:addMessage', src, { color = { 90, 170, 255 }, args = { 'Core', msg } })
end

local function report(src, ok, err, success)
    if ok then reply(src, success) else reply(src, 'Fehler: ' .. tostring(err)) end
end

RegisterCommand('corestatus', function(src)
    local players, characters = 0, 0
    for _, player in pairs(Players.all()) do
        players = players + 1
        if player.character then characters = characters + 1 end
    end
    reply(src, ('Bereit: %s, Spieler: %d, aktive Charaktere: %d'):format(CoreReady and 'ja' or 'nein', players, characters))
end, true)

RegisterCommand('corechar', function(src, args)
    local target, action = tonumber(args[1]), args[2]
    if not target or not action then
        return reply(src, 'corechar <SpielerID> list | create <Vorname> <Nachname> <JJJJ-MM-TT> <male/female/diverse> | select <CharID> | logout')
    end
    if action == 'list' then
        local rows, err = Characters.list(target)
        if not rows then return report(src, false, err) end
        if #rows == 0 then return reply(src, 'Keine Charaktere vorhanden.') end
        for _, row in ipairs(rows) do
            reply(src, ('#%d %s %s, bar %d $, Bank %d $'):format(row.id, row.firstname, row.lastname, row.cash, row.bank))
        end
    elseif action == 'create' then
        local id, err = Characters.create(target, {
            firstname = args[3], lastname = args[4], birthdate = args[5], gender = args[6],
        }, GetCurrentResourceName())
        report(src, id, err, ('Charakter #%s erstellt.'):format(tostring(id)))
    elseif action == 'select' then
        local ok, err = Characters.select(target, args[3])
        report(src, ok, err, 'Charakter geladen.')
    elseif action == 'logout' then
        local ok, err = Characters.logout(target)
        report(src, ok, err, 'Charakter abgemeldet.')
    else
        reply(src, 'Unbekannte Aktion: ' .. action)
    end
end, true)

RegisterCommand('coremoney', function(src, args)
    local target, action, account, amount = tonumber(args[1]), args[2], args[3], tonumber(args[4])
    if not target or (action ~= 'add' and action ~= 'remove') then
        return reply(src, 'coremoney <SpielerID> <add/remove> <cash/bank> <Betrag>')
    end
    local ok, err = Money[action](target, account, amount, 'Admin-Befehl', GetCurrentResourceName())
    report(src, ok, err, ok and ('Neuer Stand (%s): %d $'):format(account, Money.get(target, account) or 0))
end, true)
