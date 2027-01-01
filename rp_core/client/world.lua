-- Schaltet NPC-Polizei, Passanten und Verkehr der Spielwelt ab (Config.World).
-- Figuren und Fahrzeuge, die Skripte selbst erstellen, sind davon nicht betroffen.
local world = Config.World

if not world.Cops then
    CreateThread(function()
        SetCreateRandomCops(false)
        SetCreateRandomCopsNotOnScenarios(false)
        SetCreateRandomCopsOnScenarios(false)
        DistantCopCarSirens(false)
        -- Alle Einsatzkräfte des Spiels: Polizei, SWAT, Armee, Feuerwehr, Krankenwagen, Gangs
        for service = 1, 15 do EnableDispatchService(service, false) end

        -- Das Spiel setzt manches nach Tod oder Modellwechsel zurück, deshalb wiederholen
        while true do
            local player = PlayerId()
            SetMaxWantedLevel(0)
            SetDispatchCopsForPlayer(player, false)
            if GetPlayerWantedLevel(player) > 0 then ClearPlayerWantedLevel(player) end
            Wait(1000)
        end
    end)
end

if not world.Traffic then
    SetGarbageTrucks(false)
    SetRandomBoats(false)
end

if not (world.Peds and world.Traffic and world.ParkedCars) then
    CreateThread(function()
        while true do -- diese Werte gelten immer nur für ein Bild
            if not world.Peds then
                SetPedDensityMultiplierThisFrame(0.0)
                SetScenarioPedDensityMultiplierThisFrame(0.0, 0.0)
            end
            if not world.Traffic then
                SetVehicleDensityMultiplierThisFrame(0.0)
                SetRandomVehicleDensityMultiplierThisFrame(0.0)
            end
            if not world.ParkedCars then SetParkedVehicleDensityMultiplierThisFrame(0.0) end
            Wait(0)
        end
    end)
end
