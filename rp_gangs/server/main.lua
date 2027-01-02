CreateThread(function()
    DB.start()
    while not Factions.load() do Wait(5000) end
    while not Areas.load() do Wait(5000) end
    while not Labs.load() do Wait(5000) end
    while not War.load() do Wait(5000) end
    DB.ready = true
    print('^5[rp_gangs]^7 ^2Bereit.^7')
    for _, src in ipairs(Core.GetActiveSources()) do Factions.hello(src) end
end)

AddEventHandler('rp_characters:server:spawned', function(src) Factions.hello(src) end)
RegisterNetEvent('rp_gangs:server:hello', function() Factions.hello(source) end)

AddEventHandler('rp_core:server:characterUnloaded', function(_, characterId)
    if DB.ready and Factions.of(characterId) then DB.run('update', 'UPDATE faction_members SET seen_at = NOW() WHERE character_id = ?', { characterId }) end
end)

RegisterCommand(Config.Command, function(src)
    if src == 0 then return print('[rp_gangs] Diesen Befehl gibt es nur im Spiel.') end
    TriggerClientEvent('rp_gangs:client:open', src, 'admin')
end, true)

-- Für andere Skripte: Fraktion eines Spielers oder false
exports('GetFaction', function(src)
    local id = CharacterId(src)
    local faction = id and Factions.of(id)
    if not faction then return false end
    local rank = Factions.rankOf(faction, faction.members[id])
    return { id = faction.id, name = faction.name, color = faction.color, rank = rank.label, boss = rank.boss }
end)
