Config = {}

Config.Reach = 2.8      -- so nah muss man am Felsen oder am Händler stehen

-- Fundtabellen. chance: je höher, desto häufiger (hier zusammen 100, also Prozent)
Config.Loot = {
    ore = {
        { name = 'coal', chance = 32 },
        { name = 'iron_ore', chance = 26 },
        { name = 'copper_ore', chance = 20.5 },
        { name = 'silver_ore', chance = 13 },
        { name = 'gold_ore', chance = 6 },
        { name = 'raw_emerald', chance = 2 },
        { name = 'raw_diamond', chance = 0.5 },
    },
}

-- Arten von Arbeit. Ablauf: Auf dem Felsen erscheinen nacheinander Punkte, um jeden zieht sich ein Ring zusammen.
-- Man klickt den Punkt an, wenn der Ring ihn erreicht.
-- hits      Anzahl der Punkte
-- ring      so lange braucht ein Ring, Zufall zwischen min und max (ms)
-- pause     Zeit bis zum nächsten Punkt (ms)
-- good, perfect   erlaubte Abweichung in beide Richtungen (ms)
-- finds     Anteil der möglichen Punktzahl (perfekt 2, gut 1, daneben 0) -> so viele Funde, von oben nach unten
Config.Work = {
    rock = {
        text = 'Fels abbauen', nothing = 'Nur Schutt. Triff die Punkte genauer.',
        hits = 8, ring = { 850, 1300 }, pause = 500, good = 220, perfect = 80,
        finds = { { 1.0, 3 }, { 0.5, 2 }, { 0.2, 1 } },
        tool = { model = 'prop_tool_pickaxe', offset = { 0.09, 0.03, -0.02 }, rotation = { -78.0, 13.0, 28.0 } },
        container = { model = 'prop_bucket_01a' },
        anim = { dict = 'melee@hatchet@streamed_core', name = 'plyr_rear_takedown_b', impact = 450 },
        effect = 'ent_dst_rocks',
    },
}

-- Orte zum Abbauen
-- needs     Items, die man dabeihaben muss. Sie werden nicht verbraucht.
-- rest      Minuten, bis derselbe Felsen für dieselbe Person wieder da ist
-- models    Das Spiel nimmt daraus die Felsen, die der Größe size am nächsten kommen (Meter)
Config.Places = {
    {
        id = 'quarry', label = 'Steinbruch', blip = { sprite = 527, colour = 5 }, center = { x = 2955.0, y = 2738.0, z = 45.0 },
        work = 'rock', loot = 'ore', rest = 3,
        needs = {
            { name = 'pickaxe', text = 'Du brauchst eine Spitzhacke. Die gibt es im Baumarkt.' },
            { name = 'bucket', text = 'Du brauchst einen Kübel für die Erze. Den gibt es im Baumarkt.' },
        },
        size = { width = 1.8, height = 1.3 },
        models = {
            'prop_rock_1_a', 'prop_rock_1_b', 'prop_rock_1_c', 'prop_rock_1_d', 'prop_rock_1_e', 'prop_rock_1_f', 'prop_rock_1_g', 'prop_rock_1_h', 'prop_rock_1_i',
            'prop_rock_2_a', 'prop_rock_2_c', 'prop_rock_2_d', 'prop_rock_2_f', 'prop_rock_2_g',
            'prop_rock_3_a', 'prop_rock_3_b', 'prop_rock_3_c', 'prop_rock_3_d', 'prop_rock_3_e', 'prop_rock_3_f', 'prop_rock_4_a', 'prop_rock_4_b', 'prop_rock_4_c', 'prop_rock_4_d', 'prop_rock_4_e',
        },
        -- Ein Felsen je Punkt. Die Höhe sucht sich das Spiel am Boden. Reihenfolge nicht wichtig.
        points = {
            { x = 3001.79, y = 2791.01, z = 44.82 }, { x = 3005.44, y = 2773.78, z = 44.14 }, { x = 3004.01, y = 2763.27, z = 43.56 },
            { x = 2994.92, y = 2750.43, z = 44.04 }, { x = 2982.64, y = 2750.89, z = 42.99 }, { x = 2977.45, y = 2741.62, z = 44.62 },
            { x = 2958.21, y = 2725.44, z = 50.16 }, { x = 2946.3, y = 2725.36, z = 47.94 }, { x = 2906.33, y = 2736.05, z = 44.85 },
            { x = 2907.61, y = 2719.61, z = 45.57 }, { x = 2909.66, y = 2707.41, z = 45.23 }, { x = 2925.69, y = 2703.33, z = 46.02 },
            { x = 2930.71, y = 2693.23, z = 46.62 }, { x = 2917.4, y = 2688.04, z = 46.38 },
        },
    },
}

-- Schwankende Ankaufspreise
Config.PriceSwing = 30      -- höchstens so viel Prozent über oder unter dem normalen Preis
Config.PriceMinutes = 30    -- so oft ändern sich die Preise
Config.PriceStep = 0.5      -- größte Änderung auf einmal, als Anteil der Schwankung (0.5 = 15 Prozentpunkte bei 30)

-- Ankauf. Bezahlt wird bar. price: normaler Preis. h: Blickrichtung des Händlers
Config.Buyers = {
    {
        id = 'foundry', label = 'Erzankauf', subtitle = 'Barzahlung. Neue Preise jede halbe Stunde.', blip = { sprite = 436, colour = 5 }, ped = 's_m_y_construct_02',
        x = 1074.89, y = -1988.19, z = 30.89, h = 235.07,
        goods = {
            { name = 'coal', price = 4 },
            { name = 'iron_ore', price = 7 },
            { name = 'copper_ore', price = 10 },
            { name = 'silver_ore', price = 18 },
            { name = 'gold_ore', price = 35 },
            { name = 'raw_emerald', price = 75 },
            { name = 'raw_diamond', price = 250 },
        },
    },
}
