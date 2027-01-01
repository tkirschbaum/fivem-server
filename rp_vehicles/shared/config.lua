Config = {}

-- Abschlepphof
Config.TowAfterMinutes = 120    -- so lange darf ein Fahrzeug stehen, ohne dass jemand darin sitzt
Config.WreckMinutes = 5         -- zerstörte Fahrzeuge werden schneller geholt
Config.CallTowAfterMinutes = 10 -- ab dann kann der Besitzer sein Fahrzeug selbst abschleppen lassen
Config.ImpoundFee = 250
Config.WreckFee = 500

-- Schlüssel
Config.SpareKeyPrice = 100
Config.NewLockPrice = 500       -- alte Schlüssel passen danach nicht mehr

-- Tank
Config.FuelPrice = 2            -- Dollar je Liter
Config.RangeKm = 60             -- so weit reicht ein voller Tank
Config.IdleHours = 3            -- so lange läuft der Motor im Stand

Config.StationReach = 40.0      -- so nah muss das Fahrzeug an der Tankstelle stehen

-- Garagen: pos = hier öffnet man das Menü, spots = hier stehen Fahrzeuge beim Ausparken.
-- Sind alle spots belegt, sucht das Skript einen freien Platz auf der Straße daneben.
Config.Garages = {
    { label = 'Garage Legion Square', pos = { x = 213.2, y = -796.05, z = 30.86 }, spots = {
        { x = 222.02, y = -804.19, z = 30.26, h = 248.2 }, { x = 223.93, y = -799.11, z = 30.25, h = 248.5 }, { x = 226.46, y = -794.33, z = 30.24, h = 248.3 },
        { x = 232.33, y = -807.97, z = 30.02, h = 69.2 }, { x = 234.42, y = -802.76, z = 30.04, h = 67.2 },
    } },
    { label = 'Garage Flughafen', pos = { x = -773.12, y = -2033.04, z = 8.88 }, spots = { { x = -779.77, y = -2040.18, z = 8.47, h = 315.3 } } },
    { label = 'Garage Motel', pos = { x = 274.29, y = -334.15, z = 44.92 }, spots = { { x = 265.96, y = -332.3, z = 44.51, h = 250.7 } } },
    { label = 'Garage Strand', pos = { x = -1185.32, y = -1500.64, z = 4.38 }, spots = { { x = -1188.14, y = -1487.95, z = 3.97, h = 124.1 } } },
    { label = 'Garage Spanish Avenue', pos = { x = -1160.86, y = -741.41, z = 19.63 }, spots = { { x = -1145.2, y = -745.42, z = 19.26, h = 108.2 } } },
    { label = 'Garage Vinewood', pos = { x = 364.37, y = 297.83, z = 103.49 }, spots = { { x = 375.09, y = 294.66, z = 102.86, h = 164.0 } } },
    { label = 'Garage Casino', pos = { x = 883.96, y = -4.71, z = 78.76 }, spots = { { x = 895.39, y = -4.75, z = 78.35, h = 146.9 } } },
    { label = 'Garage Hafen', pos = { x = 165.75, y = -3227.2, z = 5.89 }, spots = { { x = 168.34, y = -3236.1, z = 5.43, h = 272.1 } } },
    { label = 'Garage Sandy Shores', pos = { x = 1737.03, y = 3718.88, z = 34.05 }, spots = { { x = 1725.4, y = 3716.78, z = 34.15, h = 20.5 } } },
    { label = 'Garage Route 68', pos = { x = 1137.77, y = 2663.54, z = 37.9 }, spots = { { x = 1127.7, y = 2647.84, z = 37.58, h = 1.4 } } },
    { label = 'Garage Grapeseed', pos = { x = 2552.68, y = 4671.8, z = 33.95 }, spots = { { x = 2550.17, y = 4681.96, z = 33.81, h = 17.1 } } },
    { label = 'Garage Paleto Bay', pos = { x = 76.88, y = 6397.3, z = 31.23 }, spots = { { x = 62.15, y = 6403.41, z = 30.81, h = 211.4 } } },
}

Config.Impound = { label = 'Abschlepphof', pos = { x = 401.76, y = -1632.57, z = 29.29 }, spots = { { x = 396.55, y = -1643.93, z = 28.88, h = 321.9 } } }

Config.Stations = {
    { x = 49.4, y = 2778.8, z = 58.0 }, { x = 263.9, y = 2606.5, z = 45.0 }, { x = 1040.0, y = 2671.1, z = 39.6 },
    { x = 1207.3, y = 2660.2, z = 37.9 }, { x = 2539.7, y = 2594.2, z = 37.9 }, { x = 2679.9, y = 3263.9, z = 55.2 },
    { x = 2005.1, y = 3773.9, z = 32.4 }, { x = 1687.2, y = 4929.4, z = 42.1 }, { x = 1701.3, y = 6416.0, z = 32.8 },
    { x = 179.9, y = 6602.8, z = 31.9 }, { x = -94.5, y = 6419.6, z = 31.5 }, { x = -2555.0, y = 2334.4, z = 33.1 },
    { x = -1800.4, y = 803.7, z = 138.7 }, { x = -1437.6, y = -276.7, z = 46.2 }, { x = -2096.2, y = -320.3, z = 13.2 },
    { x = -724.6, y = -935.2, z = 19.2 }, { x = -526.0, y = -1211.0, z = 18.2 }, { x = -70.2, y = -1761.8, z = 29.5 },
    { x = 265.6, y = -1261.3, z = 29.3 }, { x = 819.7, y = -1028.8, z = 26.4 }, { x = 1209.0, y = -1402.6, z = 35.2 },
    { x = 1181.4, y = -330.8, z = 69.3 }, { x = 620.8, y = 269.1, z = 103.1 }, { x = 2581.3, y = 362.0, z = 108.5 },
    { x = 176.6, y = -1562.0, z = 29.3 }, { x = -319.3, y = -1471.7, z = 30.5 }, { x = 1784.3, y = 3330.6, z = 41.3 },
}
