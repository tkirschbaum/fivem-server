-- Orte. z ist die Mitte der Figur, h die Blickrichtung. Korrigieren im Spiel mit /immobilien, das hat dann Vorrang.
-- Die Kennung (id) nie ändern: An ihr hängen Mietverträge und Käufe. Neue Häuser unten anhängen.

-- Innenräume aus GTA. ipl nur, wenn er nachgeladen werden muss.
Config.Interiors = {
    motel = { label = 'Motelzimmer', exit = { x = 151.25, y = -1007.6, z = -99.0, h = 0.0 }, stash = { x = 152.26, y = -1004.47, z = -99.0 }, wardrobe = { x = 151.8, y = -1001.1, z = -99.0 } },
    small = { label = 'Kleine Wohnung', exit = { x = 265.9, y = -1007.2, z = -101.0, h = 0.0 }, stash = { x = 261.46, y = -998.82, z = -99.01 }, wardrobe = { x = 265.92, y = -999.38, z = -99.0 } },
    medium = { label = 'Mittlere Wohnung', exit = { x = 346.52, y = -1013.0, z = -99.2, h = 0.0 }, stash = { x = 347.27, y = -999.3, z = -99.2 }, wardrobe = { x = 350.7, y = -993.8, z = -99.2 } },
    large = { label = 'Große Wohnung', ipl = 'apa_v_mp_h_01_c', exit = { x = -786.87, y = 315.76, z = 187.91, h = 0.0 }, stash = { x = -795.5, y = 326.5, z = 190.71 }, wardrobe = { x = -797.73, y = 327.91, z = 190.71 } },
    whispymound = { label = 'Villa Whispymound', exit = { x = 117.35, y = 559.51, z = 184.3, h = 0.0 }, stash = { x = 120.5, y = 549.95, z = 184.1 }, wardrobe = { x = 118.75, y = 566.57, z = 176.7 } },
    conker = { label = 'Villa North Conker', exit = { x = 373.55, y = 422.98, z = 145.91, h = 0.0 }, stash = { x = 373.02, y = 416.11, z = 145.7 }, wardrobe = { x = 377.35, y = 429.42, z = 138.3 } },
    wildoats = { label = 'Villa Wild Oats', exit = { x = -174.35, y = 497.82, z = 137.65, h = 0.0 }, stash = { x = -169.29, y = 486.49, z = 137.44 }, wardrobe = { x = -174.73, y = 493.1, z = 130.04 } },
    hillcrest1 = { label = 'Villa Hillcrest 1', exit = { x = -681.73, y = 591.99, z = 145.39, h = 0.0 }, stash = { x = -676.13, y = 588.61, z = 145.17 }, wardrobe = { x = -680.46, y = 588.6, z = 137.77 } },
    hillcrest2 = { label = 'Villa Hillcrest 2', exit = { x = -759.32, y = 618.62, z = 144.15, h = 0.0 }, stash = { x = -763.11, y = 615.91, z = 144.14 }, wardrobe = { x = -762.5, y = 618.99, z = 136.53 } },
    hillcrest3 = { label = 'Villa Hillcrest 3', exit = { x = -859.96, y = 690.88, z = 152.86, h = 0.0 }, stash = { x = -857.8, y = 682.56, z = 152.65 }, wardrobe = { x = -858.54, y = 697.51, z = 145.25 } },
}

-- Wohnanlagen: price ist die Miete je Woche, units die Zahl der Wohnungen
Config.Buildings = {
    { id = 'fantastic', label = 'Motel Fantastic Plaza', door = { x = 291.52, y = -1078.67, z = 29.41, h = 270.8 }, interior = 'motel', size = 'tiny', price = 400, units = 10 },
    { id = 'rockford', label = 'South Rockford Drive', door = { x = -667.02, y = -1105.24, z = 14.63, h = 242.3 }, interior = 'small', size = 'small', price = 600, units = 10 },
    { id = 'morningwood', label = 'Morningwood Boulevard', door = { x = -1288.52, y = -430.51, z = 35.15, h = 124.8 }, interior = 'small', size = 'small', price = 700, units = 10 },
    { id = 'integrity', label = 'Integrity Way', door = { x = 269.73, y = -640.75, z = 42.02, h = 249.1 }, interior = 'medium', size = 'medium', price = 900, units = 10 },
    { id = 'delperro', label = 'Del Perro Heights', door = { x = -1447.06, y = -537.28, z = 34.74, h = 34.4 }, interior = 'medium', size = 'medium', price = 1100, units = 10 },
    { id = 'tinsel', label = 'Tinsel Towers', door = { x = -619.29, y = 37.69, z = 43.59, h = 181.0 }, interior = 'large', size = 'large', price = 1500, units = 10 },
}

-- Häuser: jedes nur einmal, alle mit Garage
Config.Houses = {
    { id = 'grove1', label = 'Grove Street 1', door = { x = 126.73, y = -1930.0, z = 21.38 }, interior = 'small', size = 'small', price = 75000 },
    { id = 'grove2', label = 'Grove Street 2', door = { x = 85.58, y = -1959.38, z = 21.12 }, interior = 'small', size = 'small', price = 70000 },
    { id = 'paleto1', label = 'Paleto Boulevard 1', door = { x = -9.6, y = 6654.23, z = 31.69 }, interior = 'small', size = 'small', price = 85000 },
    { id = 'paleto2', label = 'Paleto Boulevard 2', door = { x = 1.69, y = 6612.6, z = 32.08 }, interior = 'small', size = 'small', price = 80000 },
    { id = 'paleto3', label = 'Paleto Boulevard 3', door = { x = -41.56, y = 6637.4, z = 31.09 }, interior = 'small', size = 'small', price = 90000 },
    { id = 'paleto4', label = 'Paleto Boulevard 4', door = { x = 35.4, y = 6663.19, z = 32.19 }, interior = 'small', size = 'small', price = 95000 },
    { id = 'grapeseed1', label = 'Grapeseed 1', door = { x = 1725.28, y = 4642.28, z = 43.88 }, interior = 'small', size = 'small', price = 65000 },
    { id = 'grapeseed2', label = 'Grapeseed 2', door = { x = 1664.02, y = 4739.68, z = 42.01 }, interior = 'small', size = 'small', price = 60000 },
    { id = 'grapeseed3', label = 'Grapeseed 3', door = { x = 1662.05, y = 4776.19, z = 42.01 }, interior = 'small', size = 'small', price = 62000 },
    { id = 'grapeseed4', label = 'Grapeseed 4', door = { x = 1683.07, y = 4689.6, z = 43.07 }, interior = 'medium', size = 'medium', price = 120000 },
    { id = 'mirror1', label = 'Mirror Park 1', door = { x = 1221.39, y = -669.18, z = 63.49 }, interior = 'medium', size = 'medium', price = 190000 },
    { id = 'mirror2', label = 'Mirror Park 2', door = { x = 1264.72, y = -702.79, z = 64.91 }, interior = 'medium', size = 'medium', price = 180000 },
    { id = 'mirror3', label = 'Mirror Park 3', door = { x = 1251.7, y = -494.16, z = 69.91 }, interior = 'medium', size = 'medium', price = 210000 },
    { id = 'mirror4', label = 'Mirror Park 4', door = { x = 1265.73, y = -457.82, z = 70.52 }, interior = 'medium', size = 'medium', price = 230000 },
    { id = 'mirror5', label = 'Mirror Park 5', door = { x = 1262.4, y = -429.8, z = 70.01 }, interior = 'medium', size = 'large', price = 260000 },
    { id = 'mirror6', label = 'Mirror Park 6', door = { x = 1204.69, y = -557.74, z = 69.62 }, interior = 'medium', size = 'medium', price = 200000 },
    { id = 'mirror7', label = 'Mirror Park 7', door = { x = 1229.1, y = -725.47, z = 60.96 }, interior = 'medium', size = 'large', price = 250000 },
    { id = 'whispymound', label = 'Whispymound Drive 3677', door = { x = 119.38, y = 564.89, z = 183.96 }, interior = 'whispymound', size = 'villa', price = 850000 },
    { id = 'conker1', label = 'North Conker Avenue 2045', door = { x = 372.8, y = 428.33, z = 145.68 }, interior = 'conker', size = 'villa', price = 750000 },
    { id = 'conker2', label = 'North Conker Avenue 2044', door = { x = 346.96, y = 440.8, z = 147.7 }, interior = 'conker', size = 'villa', price = 700000 },
    { id = 'wildoats', label = 'Wild Oats Drive 3655', door = { x = -176.0, y = 502.7, z = 137.42 }, interior = 'wildoats', size = 'villa', price = 900000 },
    { id = 'hillcrest1', label = 'Hillcrest Avenue 2862', door = { x = -686.55, y = 596.58, z = 143.64 }, interior = 'hillcrest1', size = 'villa', price = 600000 },
    { id = 'hillcrest2', label = 'Hillcrest Avenue 2868', door = { x = -752.82, y = 620.49, z = 142.59 }, interior = 'hillcrest2', size = 'villa', price = 650000 },
    { id = 'hillcrest3', label = 'Hillcrest Avenue 2874', door = { x = -853.35, y = 696.68, z = 148.78 }, interior = 'hillcrest3', size = 'villa', price = 1000000 },
    { id = 'madwayne', label = 'Mad Wayne Thunder Drive 2113', door = { x = -1294.43, y = 454.96, z = 97.46 }, interior = 'whispymound', size = 'villa', price = 1200000 },
}
