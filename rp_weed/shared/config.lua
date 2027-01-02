Config = {
    Reach = 2.2,                -- so nah muss man am Topf stehen
    PlaceReach = 5.0,           -- so weit weg darf man ihn abstellen
    Spacing = 0.6,              -- Abstand zwischen zwei Töpfen
    WorkSeconds = 2,            -- Zeit für einen Handgriff

    Grow = { normal = 120, lab = 45 }, -- echte Minuten bis zur Ernte, läuft auch offline
    Waterings = 2,              -- so oft muss man bis zur Ernte gießen
    DryHours = 24,              -- so lange hält eine Pflanze ohne Wasser durch
    LossHours = 6,              -- je so viele Stunden ohne Wasser gibt es eine Blüte weniger
    RipeHours = 72,             -- so lange wartet eine reife Pflanze auf die Ernte
    GoneHours = 72,             -- draußen verschwinden leere Töpfe und vertrocknete Pflanzen danach

    Harvest = 4,                -- Blüten je Pflanze, wenn sie immer Wasser hatte
    PerBag = 2,                 -- Blüten je Tütchen
    Can = { full = 20, bottle = 5 }, -- so oft gießt eine volle Kanne, und so viel bringt eine Flasche Wasser

    Labs = { 1, 998 },          -- Dimensionen der Labore (rp_gangs). Darüber liegen die Wohnungen (rp_housing).
    Homes = { 1000, 6999 },
    Police = 'police',          -- dieser Beruf darf im Dienst beschlagnahmen

    -- So schnell schafft ein Minispiel niemand ehrlich (Sekunden), und so lange darf es höchstens dauern
    Game = { plant = 6, water = 3, harvest = 4, bag = 1.2, max = 180 },
    PackMax = 10,               -- so viele Tütchen am Stück

    Cell = 60.0,                -- Spieler bekommen nur die Pflanzen im eigenen und in den angrenzenden Feldern
    MaxObjects = 250,           -- so viele Töpfe zeigt ein Client höchstens zugleich
}

-- Modelle von GTA Online, von klein nach groß. empty: Topf ohne Pflanze
Config.Models = {
    empty = { 'bkr_prop_weed_bucket_open_01a', 'prop_bucket_02a' },
    stages = { 'bkr_prop_weed_01_small_01c', 'bkr_prop_weed_01_small_01b', 'bkr_prop_weed_01_small_01a', 'bkr_prop_weed_med_01b', 'bkr_prop_weed_lrg_01b' },
}
