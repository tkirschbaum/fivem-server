-- Kokain und Meth in Schritten: Feld, Arbeitsplätze im Labor, Kochen
Config.Quality = { { label = 'gestreckt', factor = 0.6 }, { label = 'gut', factor = 1.0 }, { label = 'rein', factor = 1.35 } }

-- at: Stelle im Labor | needs: wird verbraucht | tools: muss man dabeihaben | gives: kommt heraus
-- lost: geht verloren, wenn das Minispiel nicht klappt | seconds: schneller schafft es niemand ehrlich | own: nur Mitglieder
Config.StepOrder = { 'stir', 'spread', 'press', 'cook', 'crush', 'weigh' }
Config.Steps = {
    stir = {
        lab = 'coke', at = 'start', own = true, title = 'Blätter zu Paste verarbeiten', button = 'Verarbeiten', seconds = 5,
        needs = { { 'coca_leaves', 8 }, { 'chemicals', 1 } }, gives = { { 'coca_paste', 2 } }, lost = { { 'coca_leaves', 4 } }, games = { { game = 'stir' } },
    },
    spread = {
        lab = 'coke', at = 'rack', own = true, title = 'Paste auf ein Blech streichen', button = 'Auflegen', seconds = 3,
        needs = { { 'coca_paste', 1 }, { 'drying_tray', 1 } }, lost = { { 'coca_paste', 1 } }, games = { { game = 'spread' } },
    },
    press = {
        lab = 'coke', at = 'take', title = 'Pulver pressen und einwickeln', button = 'Pressen', seconds = 5,
        needs = { { 'coke_powder', 2 }, { 'tape', 1 } }, gives = { { 'coke_brick', 1 } }, lost = { { 'tape', 1 } },
        games = { { game = 'press', text = 'Pressen' }, { game = 'wrap', text = 'Einwickeln' } },
    },
    cook = {
        lab = 'meth', at = 'start', own = true, title = 'Meth kochen', button = 'Anfeuern', mask = true,
        needs = { { 'chemicals', 3 }, { 'drying_tray', 1 } }, games = { { game = 'cook' } },
        info = 'Dauert 5 Minuten, und du musst dabeibleiben. Je ruhiger die Temperatur, desto besser die Ware. Wird es viel zu heiß, fliegt dir alles um die Ohren.',
    },
    crush = {
        lab = 'meth', at = 'take', title = 'Platte zerschlagen', button = 'Zerschlagen', seconds = 4,
        needs = { { 'meth_tray', 1 } }, tools = { 'mallet' }, amount = 8, hits = 7, games = { { game = 'crush' } },
    },
    weigh = {
        lab = 'meth', at = 'take', title = 'Kristalle abwiegen und abpacken', button = 'Abpacken', seconds = 1.2, -- je Tütchen
        needs = { { 'meth_crystal', 1 }, { 'zip_bag', 1 } }, most = 10, games = { { game = 'weigh' } },
    },
}
Config.StepMax = 180 -- Sekunden, so lange darf ein Minispiel höchstens dauern

-- Kochen: Temperatur von 0 bis 1, Flamme 0 bis 10. Der Server rechnet.
Config.Cook = {
    seconds = 300, warm = 25,           -- Dauer, davon so lange zum Aufheizen ohne Wertung
    speed = 0.11,                       -- wie schnell der Topf der Flamme folgt
    width = 0.12, near = 0.05,          -- Breite des grünen Bereichs; knapp daneben zählt halb
    phases = { { label = 'Aufkochen', upto = 0.3, at = 0.48 }, { label = 'Reaktion', upto = 0.72, at = 0.7 }, { label = 'Eindampfen', upto = 1.0, at = 0.42 } },
    drift = 0.08,                       -- so weit wandert der Bereich dabei hin und her
    danger = 0.9, hot = 4,              -- darüber, und nach so vielen Sekunden explodiert es
    valve = { first = 40, min = 30, max = 55, seconds = 8, cost = 0.08, push = 0.1 }, -- verpasst: Güte sinkt, Temperatur springt
    good = 0.55, pure = 0.85,           -- ab diesem Anteil gut und rein
    ruined = 0.3,                       -- darunter ist der ganze Ansatz verloren
    refund = 8,                         -- wer in den ersten Sekunden abbricht, behält die Zutaten
    reach = 4.0, burn = 45,             -- so weit darf man weg; so viel Leben kostet die Explosion
}
Config.Fumes = { item = 'gas_mask', every = 5, damage = 4, floor = 115, drawable = 46 } -- ohne Maske im Dampf; floor: tiefer sinkt das Leben davon nicht (100 ist tot)

-- Kokafeld, für alle. Die Sträucher gehören niemandem und wachsen für alle gemeinsam nach.
Config.Field = {
    x = 310.9, y = 4290.9, z = 45.2, heading = 20.0,
    rows = 4, perRow = 6, gap = { 3.0, 4.0 },   -- Abstand in der Reihe und zwischen den Reihen
    models = { 'h4_prop_bush_cocaplant_01', 'prop_plant_fern_02a', 'prop_bush_med_03' }, -- das erste, das es gibt
    item = 'coca_leaves', leaves = 5, regrow = 30, -- höchstens so viele Blätter je Strauch; Minuten zum Nachwachsen
    seconds = 2, hold = 60, reach = 3.0, show = 120.0,
}
Config.Field.count = Config.Field.rows * Config.Field.perRow
function Config.Field.spot(index)
    local f = Config.Field
    local a, along, across = math.rad(f.heading), ((index - 1) % f.perRow - (f.perRow - 1) / 2) * f.gap[1], ((index - 1) // f.perRow - (f.rows - 1) / 2) * f.gap[2]
    return f.x + along * math.cos(a) - across * math.sin(a), f.y + along * math.sin(a) + across * math.cos(a)
end
