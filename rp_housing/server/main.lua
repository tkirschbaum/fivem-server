CreateThread(function()
    DB.start()
    while GetResourceState('rp_vehicles') ~= 'started' or GetResourceState('rp_inventory') ~= 'started' do Wait(200) end
    while not Homes.load() do Wait(5000) end
    DB.ready = true
    print('^5[rp_housing]^7 ^2Bereit.^7')
    for _, src in ipairs(Core.GetActiveSources()) do Homes.hello(src) end
    while true do
        Wait(60000)
        Do.alone(Deals.settle)
        Do.alone(Deals.rents)
        Do.alone(Deals.cleanup)
    end
end)

AddEventHandler('rp_characters:server:spawned', function(src) Homes.hello(src) end)
RegisterNetEvent('rp_housing:server:hello', function() Homes.hello(source) end)
-- Die Garagen an den Häusern kennt rp_vehicles nur, bis es neu startet.
AddEventHandler('onResourceStart', function(resource)
    if resource ~= 'rp_vehicles' or not DB.ready then return end
    Wait(1000)
    for _, home in ipairs(Homes.order) do Homes.garage(home) end
end)

RegisterCommand(Config.Command, function(src)
    if src == 0 then return print('[rp_housing] Diesen Befehl gibt es nur im Spiel.') end
    TriggerClientEvent('rp_housing:client:admin', src)
end, true)
