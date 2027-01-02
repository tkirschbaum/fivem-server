-- Orte. z ist die Mitte der Figur, h die Blickrichtung. Korrigieren im Spiel mit /immobilien, das hat dann Vorrang.
-- Die Kennung (id) nie ändern: An ihr hängen Mietverträge und Käufe. Neue Häuser unten anhängen.

-- Innenräume aus GTA. ipl nur, wenn er nachgeladen werden muss. Ausgang: direkt an der Wohnungstür.
-- Punkte aus GTA Online und verbreiteten Wohnungsskripten zusammengetragen, Quellen im Pull Request.
Config.Interiors = {
    motel = { label = 'Motelzimmer', exit = { x = 151.48, y = -1007.59, z = -99.00, h = 0.0 }, stash = { x = 151.62, y = -1003.27, z = -99.00 }, wardrobe = { x = 151.80, y = -1001.20, z = -99.00 } },
    small = { label = 'Kleine Wohnung', exit = { x = 265.31, y = -1002.80, z = -99.01, h = 0.0 }, stash = { x = 265.92, y = -999.38, z = -99.01 }, wardrobe = { x = 260.12, y = -1004.17, z = -99.01 } },
    medium = { label = 'Mittlere Wohnung', exit = { x = 346.57, y = -1002.00, z = -99.20, h = 0.0 }, stash = { x = 351.96, y = -998.81, z = -99.20 }, wardrobe = { x = 350.84, y = -993.64, z = -99.20 } },
    large = { label = 'Große Wohnung', ipl = 'apa_v_mp_h_01_c', exit = { x = -781.91, y = 318.16, z = 187.91, h = 0.0 }, stash = { x = -795.74, y = 326.76, z = 187.31 }, wardrobe = { x = -796.89, y = 328.29, z = 190.71 } },
    whispymound = { label = 'Villa Whispymound', exit = { x = 117.24, y = 560.09, z = 184.30, h = 185.6 }, stash = { x = 118.75, y = 566.57, z = 176.70 }, wardrobe = { x = 122.03, y = 548.91, z = 180.49 } },
    conker = { label = 'Villa North Conker 2045', exit = { x = 373.75, y = 423.83, z = 145.91, h = 171.7 }, stash = { x = 377.35, y = 429.42, z = 138.30 }, wardrobe = { x = 374.42, y = 411.80, z = 142.10 } },
    conker2 = { label = 'Villa North Conker 2044', exit = { x = 342.13, y = 437.89, z = 149.38, h = 127.6 }, stash = { x = 337.73, y = 436.99, z = 141.77 }, wardrobe = { x = 334.39, y = 428.50, z = 145.57 } },
    wildoats = { label = 'Villa Wild Oats', exit = { x = -174.31, y = 497.83, z = 137.65, h = 200.0 }, stash = { x = -174.73, y = 493.10, z = 130.04 }, wardrobe = { x = -167.39, y = 487.81, z = 133.84 } },
    hillcrest1 = { label = 'Villa Hillcrest 2862', exit = { x = -682.48, y = 592.66, z = 145.38, h = 218.6 }, stash = { x = -680.46, y = 588.60, z = 137.77 }, wardrobe = { x = -671.64, y = 587.36, z = 141.57 } },
    hillcrest2 = { label = 'Villa Hillcrest 2868', exit = { x = -758.23, y = 619.07, z = 144.14, h = 119.4 }, stash = { x = -762.50, y = 618.99, z = 136.53 }, wardrobe = { x = -767.44, y = 611.08, z = 140.33 } },
    hillcrest3 = { label = 'Villa Hillcrest 2874', exit = { x = -859.92, y = 691.51, z = 152.86, h = 189.4 }, stash = { x = -858.54, y = 697.51, z = 145.25 }, wardrobe = { x = -855.35, y = 680.10, z = 149.05 } },
    madwayne = { label = 'Villa Mad Wayne Thunder', exit = { x = -1289.92, y = 449.82, z = 97.90, h = 184.6 }, stash = { x = -1287.31, y = 455.90, z = 90.29 }, wardrobe = { x = -1286.11, y = 438.16, z = 94.09 } },
}

-- Wohnanlagen: price ist die Miete je Woche, units die Zahl der Wohnungen
Config.Buildings = {
    { id = 'fantastic', label = 'Motel Fantastic Plaza', door = { x = 291.52, y = -1078.67, z = 29.41, h = 270.8 }, interior = 'motel', size = 'tiny', price = 400, units = 10 },
    { id = 'rockford', label = 'South Rockford Drive', door = { x = -667.02, y = -1105.24, z = 14.63, h = 242.3 }, interior = 'small', size = 'small', price = 600, units = 10 },
    { id = 'morningwood', label = 'Morningwood Boulevard', door = { x = -1288.52, y = -430.51, z = 35.15, h = 124.8 }, interior = 'small', size = 'small', price = 700, units = 10 },
    { id = 'integrity', label = 'Integrity Way', door = { x = -48.77, y = -589.66, z = 37.95, h = 69.1 }, interior = 'medium', size = 'medium', price = 900, units = 10 },
    { id = 'delperro', label = 'Del Perro Heights', door = { x = -1441.34, y = -544.16, z = 34.74, h = 208.4 }, interior = 'medium', size = 'medium', price = 1100, units = 10 },
    { id = 'tinsel', label = 'Tinsel Towers', door = { x = -614.35, y = 36.95, z = 43.57, h = 177.5 }, interior = 'large', size = 'large', price = 1500, units = 10 },
}

-- Häuser: jedes nur einmal, alle mit Garage
Config.Houses = {
    { id = 'grove1', label = 'Grove Street 1', door = { x = 126.73, y = -1930.00, z = 21.38, h = 208.2 }, interior = 'small', size = 'small', price = 75000 },
    { id = 'grove2', label = 'Grove Street 2', door = { x = 85.58, y = -1959.38, z = 21.12, h = 231.1 }, interior = 'small', size = 'small', price = 70000 },
    { id = 'paleto1', label = 'Paleto Boulevard 1', door = { x = -9.63, y = 6654.21, z = 31.70, h = 203.8 }, interior = 'small', size = 'small', price = 85000 },
    { id = 'paleto2', label = 'Paleto Boulevard 2', door = { x = 1.71, y = 6612.50, z = 32.08, h = 32.6 }, interior = 'small', size = 'small', price = 80000 },
    { id = 'paleto3', label = 'Paleto Boulevard 3', door = { x = -41.64, y = 6637.32, z = 31.08, h = 219.7 }, interior = 'small', size = 'small', price = 90000 },
    { id = 'paleto4', label = 'Paleto Boulevard 4', door = { x = 35.30, y = 6663.19, z = 32.18, h = 163.0 }, interior = 'small', size = 'small', price = 95000 },
    { id = 'grapeseed1', label = 'Grapeseed 1', door = { x = 1725.48, y = 4642.35, z = 43.87, h = 117.6 }, interior = 'small', size = 'small', price = 65000 },
    { id = 'grapeseed2', label = 'Grapeseed 2', door = { x = 1664.11, y = 4739.61, z = 42.01, h = 290.6 }, interior = 'small', size = 'small', price = 60000 },
    { id = 'grapeseed3', label = 'Grapeseed 3', door = { x = 1662.26, y = 4776.05, z = 42.00, h = 273.5 }, interior = 'small', size = 'small', price = 62000 },
    { id = 'grapeseed4', label = 'Grapeseed 4', door = { x = 1683.36, y = 4689.61, z = 43.06, h = 267.9 }, interior = 'medium', size = 'medium', price = 120000 },
    { id = 'mirror1', label = 'Mirror Park 1', door = { x = 1221.45, y = -669.26, z = 63.49, h = 15.6 }, interior = 'medium', size = 'medium', price = 190000 },
    { id = 'mirror2', label = 'Mirror Park 2', door = { x = 1264.72, y = -702.79, z = 64.91, h = 61.3 }, interior = 'medium', size = 'medium', price = 180000 },
    { id = 'mirror3', label = 'Mirror Park 3', door = { x = 1251.70, y = -494.16, z = 69.91, h = 78.1 }, interior = 'medium', size = 'medium', price = 210000 },
    { id = 'mirror4', label = 'Mirror Park 4', door = { x = 1265.73, y = -457.82, z = 70.52, h = 97.8 }, interior = 'medium', size = 'medium', price = 230000 },
    { id = 'mirror5', label = 'Mirror Park 5', door = { x = 1262.40, y = -429.80, z = 70.01, h = 111.8 }, interior = 'medium', size = 'large', price = 260000 },
    { id = 'mirror6', label = 'Mirror Park 6', door = { x = 1204.88, y = -557.74, z = 69.60, h = 89.3 }, interior = 'medium', size = 'medium', price = 200000 },
    { id = 'mirror7', label = 'Mirror Park 7', door = { x = 1229.59, y = -725.46, z = 60.94, h = 86.5 }, interior = 'medium', size = 'large', price = 250000 },
    { id = 'whispymound', label = 'Whispymound Drive 3677', door = { x = 118.24, y = 564.32, z = 183.96, h = 0.4 }, interior = 'whispymound', size = 'villa', price = 850000 },
    { id = 'conker1', label = 'North Conker Avenue 2045', door = { x = 372.32, y = 427.90, z = 145.68, h = 351.5 }, interior = 'conker', size = 'villa', price = 750000 },
    { id = 'conker2', label = 'North Conker Avenue 2044', door = { x = 346.22, y = 441.90, z = 147.70, h = 314.7 }, interior = 'conker2', size = 'villa', price = 700000 },
    { id = 'wildoats', label = 'Wild Oats Drive 3655', door = { x = -176.13, y = 501.82, z = 137.42, h = 18.0 }, interior = 'wildoats', size = 'villa', price = 900000 },
    { id = 'hillcrest1', label = 'Hillcrest Avenue 2862', door = { x = -687.40, y = 595.66, z = 143.64, h = 31.5 }, interior = 'hillcrest1', size = 'villa', price = 600000 },
    { id = 'hillcrest2', label = 'Hillcrest Avenue 2868', door = { x = -753.12, y = 622.26, z = 142.52, h = 282.0 }, interior = 'hillcrest2', size = 'villa', price = 650000 },
    { id = 'hillcrest3', label = 'Hillcrest Avenue 2874', door = { x = -854.37, y = 695.41, z = 148.79, h = 2.3 }, interior = 'hillcrest3', size = 'villa', price = 1000000 },
    { id = 'madwayne', label = 'Mad Wayne Thunder Drive 2113', door = { x = -1295.32, y = 454.92, z = 97.50, h = 2.3 }, interior = 'madwayne', size = 'villa', price = 1200000 },
}
