-- Lesekopie des eigenen Charakters für HUD und andere Client-Skripte.
-- Der Server vertraut diesen Daten nie.
local character = nil

RegisterNetEvent('rp_core:client:characterLoaded', function(data) character = data end)
RegisterNetEvent('rp_core:client:characterUnloaded', function() character = nil end)

RegisterNetEvent('rp_core:client:moneyChanged', function(account, balance)
    if character then character.money[account] = balance end
end)

RegisterNetEvent('rp_core:client:metadataChanged', function(key, value)
    if character then character.metadata[key] = value end
end)

exports('IsCharacterLoaded', function() return character ~= nil end)
exports('GetCharacter', function() return character or false end)

CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(100) end
    TriggerServerEvent('rp_core:server:clientReady')
end)
