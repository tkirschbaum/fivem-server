-- Labore, Händler und Geldwäsche. Die Räume unter der Karte bringt GTA Online mit.
Config.Lab = {
    slots = 4,                  -- so viele Ansätze laufen zugleich
    stash = { slots = 40, maxWeight = 200000 },
    pins = 3,                   -- Treffer beim Ansetzen: je Treffer mehr Ware
    workSeconds = 2,            -- schneller schafft es niemand ehrlich
    maxSeconds = 90,
    tries = 3,                  -- falsche Codes, danach ist das Tastenfeld gesperrt
    blockMinutes = 15,
    bucketMax = 999,            -- Dimensionen 1 bis 999 gehören den Laboren, Wohnungen liegen darüber
}
Config.Hack = {
    item = 'hack_device',
    online = 2,                 -- so viele Besitzer müssen im Spiel sein
    guardMinutes = 120,         -- so lange ist nach einem Hack Ruhe
    breakChance = 0.5,          -- so oft geht das Gerät kaputt, wenn es nicht klappt
    rounds = 5, seconds = 6,    -- Runden und Zeit je Runde
    minSeconds = 3,
}

-- rack: Die Arbeit läuft in Schritten mit Minispielen (shared/drugs.lua), dazwischen liegt die Ware so lange im Gestell.
--       old ist, was vor 1.5.0 im Labor fertig wurde.
-- needs: Rohstoffe je Ansatz. minutes: echte Minuten. gives/amount: Ware bei perfekter Arbeit
-- Die Stellen im Raum (Ausgang, Ansetzen, Abholen, Lager) kann ein Admin im Tablet unter „Orte“ versetzen.
Config.Kinds = {
    weed = {
        price = 8000, free = true, -- leere Halle: hier stehen Töpfe aus rp_weed, kein Ansetzen und Abholen
        ipl = 'bkr_biker_interior_placement_interior_3_biker_dlc_int_ware02_milo', center = { x = 1051.49, y = -3196.53, z = -39.15 },
        spots = { exit = { 1066.0, -3183.4, -39.16, 90.0 }, stash = { 1044.5, -3194.9, -38.16, 0.0 } },
    },
    meth = {
        price = 20000, start = 'Kochen', take = 'Zerschlagen und abpacken', old = 'meth_bag',
        rack = { label = 'Kühlgestell', slots = 12, minutes = 20, item = 'meth_tray' },
        ipl = 'bkr_biker_interior_placement_interior_2_biker_dlc_int_ware01_milo', center = { x = 1009.5, y = -3196.6, z = -39.0 },
        spots = { exit = { 997.0, -3200.7, -36.39, 270.0 }, start = { 1005.8, -3200.3, -38.52, 180.0 }, take = { 1012.1, -3194.9, -38.99, 0.0 }, rack = { 1015.0, -3194.9, -38.99, 0.0 }, stash = { 1003.5, -3196.0, -38.99, 90.0 } },
    },
    coke = {
        price = 25000, start = 'Blätter verarbeiten', take = 'Pressen und verpacken', old = 'coke_brick',
        rack = { label = 'Trockengestell', slots = 12, minutes = 30, item = 'coke_powder', back = 'drying_tray' },
        ipl = 'bkr_biker_interior_placement_interior_4_biker_dlc_int_ware03_milo', center = { x = 1093.6, y = -3196.6, z = -39.0 },
        spots = { exit = { 1088.7, -3187.6, -38.99, 180.0 }, start = { 1092.9, -3194.9, -38.99, 180.0 }, take = { 1101.2, -3198.8, -38.99, 270.0 }, rack = { 1096.3, -3194.9, -38.99, 180.0 }, stash = { 1088.5, -3198.0, -38.99, 90.0 } },
    },
    money = {
        price = 18000, needs = { { 'counterfeit_paper', 3 }, { 'counterfeit_ink', 1 } }, minutes = 45, gives = 'counterfeit_money', amount = 5,
        start = 'Drucken', take = 'Trocknen und schneiden',
        ipl = 'bkr_biker_interior_placement_interior_5_biker_dlc_int_ware04_milo', center = { x = 1121.9, y = -3195.34, z = -40.4 },
        spots = { exit = { 1138.0, -3199.1, -39.67, 0.0 }, start = { 1134.0, -3197.3, -39.67, 90.0 }, take = { 1122.3, -3194.9, -40.4, 0.0 }, stash = { 1117.0, -3196.5, -40.4, 90.0 } },
    },
    papers = {
        price = 22000, needs = { { 'card_blanks', 2 }, { 'counterfeit_ink', 1 } }, minutes = 60, gives = 'fake_passport', amount = 2,
        start = 'Vorlagen bedrucken', take = 'Zuschneiden und binden',
        ipl = 'bkr_biker_interior_placement_interior_6_biker_dlc_int_ware05_milo', center = { x = 1165.0, y = -3196.6, z = -39.01 },
        spots = { exit = { 1173.6, -3196.6, -39.01, 90.0 }, start = { 1169.0, -3196.4, -39.01, 90.0 }, take = { 1161.0, -3198.5, -39.01, 180.0 }, stash = { 1158.5, -3194.0, -39.01, 0.0 } },
    },
}

-- Eingänge der Gebiete aus shared/areas.lua, nach Namen. Neue Gebiete bekommen ihren Eingang im Tablet.
Config.Doors = {
    ['Grove Street'] = { 118.06, -1943.96, 20.43, 230.0 }, ['Rancho'] = { 427.36, -1842.04, 28.46, 130.0 }, ['El Burro Heights'] = { 1245.4, -1626.89, 53.28, 210.0 },
    ['Little Seoul'] = { -543.5, -886.2, 25.2, 180.0 }, ['La Mesa'] = { 768.5, -985.0, 26.2, 90.0 }, ['Downtown Vinewood'] = { 334.0, 147.0, 103.3, 160.0 },
    ['Vespucci Beach'] = { -1155.2, -1519.2, 4.3, 30.0 }, ['Terminal'] = { 1166.0, -3114.8, 5.8, 90.0 }, ['Chumash'] = { -3178.8, 1102.2, 20.8, 330.0 },
    ['Sandy Shores'] = { 1966.5, 3839.5, 32.0, 30.0 }, ['Grapeseed'] = { 1705.8, 4804.0, 41.8, 90.0 }, ['Paleto Bay'] = { -360.0, 6174.2, 31.4, 310.0 },
}

-- Händler. sells: Einkauf für Spieler, buys: nehmen sie gegen Schwarzgeld, wash: tauscht Schwarzgeld in Bargeld
Config.Traders = {
    supplier = {
        label = 'Schwarzhändler', ped = 'g_m_m_chigoon_01', spot = { 999.2, -2251.2, 30.5, 175.0 },
        sells = { { 'weed_seed', 40 }, { 'chemicals', 150 }, { 'counterfeit_paper', 40 }, { 'counterfeit_ink', 120 }, { 'card_blanks', 90 }, { 'hack_device', 2500 } },
        hint = 'Kokablätter? Habe ich nicht. Die wachsen am Nordufer vom Alamo-See.',
    },
    drugs = { label = 'Drogenabnehmer', ped = 'g_m_y_lost_01', spot = { -14.5, 3346.5, 40.4, 49.0 }, buys = { { 'weed_bag', 90 }, { 'meth_bag', 230 }, { 'coke_brick', 950 } } },
    fakes = { label = 'Hehler', ped = 'g_m_m_armboss_01', spot = { 110.5, -2713.8, 6.0, 135.0 }, buys = { { 'counterfeit_money', 250 }, { 'fake_passport', 850 } } },
    wash = { label = 'Geldwäscher', ped = 's_m_m_movprem_01', spot = { 330.5, -658.5, 29.3, 250.0 }, wash = { cut = 0.3, daily = 30000, min = 100 } },
}
Config.Market = {
    drop = 0.004,               -- so viel sinkt der Preis je verkauftem Stück
    lowest = 0.6,               -- tiefer als auf diesen Anteil fällt er nicht
    recover = 15,               -- so viele Stück vergisst der Markt je Stunde
    maxCount = 50,              -- höchstens so viel auf einmal
    tipChance = 0.1,            -- so oft bekommt die Polizei nach einem Verkauf einen Hinweis
    tipMinutes = 10,            -- Abstand zwischen zwei Hinweisen
}

Config.LabLabel = {}
for _, lab in ipairs(Config.Labs) do Config.LabLabel[lab.id] = lab.label end
