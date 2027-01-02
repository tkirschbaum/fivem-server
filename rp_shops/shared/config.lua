Config = {}

Config.Reach = 3.0          -- so nah muss man am Verkäufer stehen (über die Theke hinweg)
Config.MaxPerProduct = 50   -- so oft passt eine Ware in den Warenkorb

-- Ladenarten. goods: Reihenfolge wie im Laden. Name und Bild kommen aus rp_inventory.
-- pack     so viele Stück enthält eine Packung
-- license  nur mit eigenem Waffenschein
-- sells = 'license'  stellt den Waffenschein aus. Kommt er später von der Polizei, die Zeile löschen.
Config.Types = {
    market = {
        label = 'Supermarkt', blip = { sprite = 52, colour = 2 }, ped = 'mp_m_shopkeep_01',
        goods = {
            { name = 'water', price = 5 },
            { name = 'ecola', price = 4 },
            { name = 'sandwich', price = 8 },
            { name = 'snack', price = 3 },
            { name = 'cigarettes', price = 12 },
            { name = 'papers', price = 2 },
            { name = 'lighter', price = 3 },
            { name = 'phone', price = 250 },
        },
    },
    pharmacy = {
        label = 'Apotheke', blip = { sprite = 51, colour = 1 }, ped = 's_m_m_scientist_01',
        goods = {
            { name = 'bandage', price = 15 },
            { name = 'medkit', price = 120 },
            { name = 'painkillers', price = 20 },
            { name = 'water', price = 5 },
        },
    },
    hardware = {
        label = 'Baumarkt', blip = { sprite = 402, colour = 5 }, ped = 'mp_m_waremech_01',
        goods = {
            { name = 'pickaxe', price = 120 },
            { name = 'bucket', price = 25 },
            { name = 'plant_pot', price = 12 },
            { name = 'soil', price = 6 },
            { name = 'watering_can', price = 25 },
            { name = 'scissors', price = 15 },
            { name = 'zip_bag', price = 1 },
            { name = 'drying_tray', price = 20 },
            { name = 'tape', price = 4 },
            { name = 'mallet', price = 30 },
            { name = 'gas_mask', price = 180 },
            { name = 'ducttape', price = 8 },
            { name = 'lockpick', price = 75 },
            { name = 'weapon_flashlight', price = 40 },
            { name = 'lighter', price = 3 },
            { name = 'backpack', price = 150 },
            { name = 'dufflebag', price = 300 },
        },
    },
    weapons = {
        label = 'Waffenladen', blip = { sprite = 110, colour = 6 }, ped = 's_m_y_ammucity_01',
        goods = {
            { name = 'weapon_license', price = 2500, sells = 'license' },
            { name = 'weapon_pistol', price = 3500, license = true },
            { name = 'weapon_combatpistol', price = 4800, license = true },
            { name = 'weapon_pumpshotgun', price = 9500, license = true },
            { name = 'ammo_9mm', price = 30, pack = 12, license = true },
            { name = 'ammo_shotgun', price = 40, pack = 8, license = true },
            { name = 'vest', price = 1200, license = true },
            { name = 'weapon_belt', price = 250 },
            { name = 'weapon_knife', price = 120 },
            { name = 'weapon_bat', price = 80 },
            { name = 'weapon_flashlight', price = 40 },
        },
    },
    -- Läden mit Anprobe im Editor von rp_appearance. Anprobieren ist kostenlos, bezahlt wird nur, was sich ändert.
    clothes = {
        label = 'Kleidung', blip = { sprite = 73, colour = 47 }, ped = 's_f_y_shop_low', studio = 'clothes',
        note = 'Deine alten Sachen kommen in die Tasche.', thanks = 'Bezahlt. Deine alten Sachen sind im Inventar.',
        prices = { top = 120, undershirt = 30, legs = 90, shoes = 110, hat = 40, glasses = 60, ears = 80, watch = 250, bracelet = 90 },
    },
    barber = {
        label = 'Friseur', blip = { sprite = 71, colour = 51 }, ped = 's_f_m_fembarber', studio = 'hair',
        note = 'Haare, Farbe, Bart und Augenbrauen.', thanks = 'Bezahlt. Steht dir gut.',
        prices = { hair = 45, color = 35, beard = 20, eyebrows = 15 },
    },
}

-- Logo im Ladenfenster je Name: web/logos/<wert>.webp
Config.Logos = {
    ['24/7 Supermarkt'] = '247', ['LTD Tankstelle'] = 'ltd', ['Robs Getränkemarkt'] = 'rob', ['Apotheke'] = 'apotheke',
    ['Baumarkt'] = 'baumarkt', ['YouTool Baumarkt'] = 'youtool', ['Ammu-Nation'] = 'ammu',
}

-- Name der Filiale, nach dem Ende der Laden-id
Config.Branches = {
    strawberry = 'Strawberry', vinewood = 'Vinewood', banham = 'Banham Canyon', chumash = 'Chumash', tataviam = 'Tataviam', senora = 'Grand Senora',
    harmony = 'Harmony', sandy = 'Sandy Shores', chiliad = 'Mount Chiliad', davis = 'Davis', little_seoul = 'Little Seoul', richman = 'Richman Glen',
    mirror_park = 'Mirror Park', grapeseed = 'Grapeseed', vespucci = 'Vespucci', morningwood = 'Morningwood', route68 = 'Route 68', murrieta = 'Murrieta Heights',
    mission_row = 'Mission Row', hawick = 'Hawick', paleto = 'Paleto Bay', pillbox = 'Pillbox Hill', cypress = 'Cypress Flats', la_mesa = 'La Mesa',
}

-- Läden: hier steht der Verkäufer, h ist seine Blickrichtung. ped: eigenes Modell statt dem der Ladenart. Die id nie ändern, daran hängen die Verkäufe.
Config.Shops = {
    { id = 'market_strawberry', type = 'market', label = '24/7 Supermarkt', x = 24.47, y = -1346.62, z = 29.5, h = 271.66 },
    { id = 'market_vinewood', type = 'market', label = '24/7 Supermarkt', x = 372.66, y = 326.98, z = 103.57, h = 253.73 },
    { id = 'market_banham', type = 'market', label = '24/7 Supermarkt', x = -3039.54, y = 584.38, z = 7.91, h = 17.27 },
    { id = 'market_chumash', type = 'market', label = '24/7 Supermarkt', x = -3242.97, y = 1000.01, z = 12.83, h = 357.57 },
    { id = 'market_tataviam', type = 'market', label = '24/7 Supermarkt', x = 2556.66, y = 380.84, z = 108.62, h = 356.67 },
    { id = 'market_senora', type = 'market', label = '24/7 Supermarkt', x = 2677.47, y = 3279.76, z = 55.24, h = 335.08 },
    { id = 'market_harmony', type = 'market', label = '24/7 Supermarkt', x = 549.13, y = 2670.85, z = 42.16, h = 99.39 },
    { id = 'market_sandy', type = 'market', label = '24/7 Supermarkt', x = 1959.82, y = 3740.48, z = 32.34, h = 301.57 },
    { id = 'market_chiliad', type = 'market', label = '24/7 Supermarkt', x = 1728.07, y = 6415.63, z = 35.04, h = 242.95 },
    { id = 'ltd_davis', type = 'market', label = 'LTD Tankstelle', x = -47.02, y = -1758.23, z = 29.42, h = 45.05 },
    { id = 'ltd_little_seoul', type = 'market', label = 'LTD Tankstelle', x = -706.06, y = -913.97, z = 19.22, h = 88.04 },
    { id = 'ltd_richman', type = 'market', label = 'LTD Tankstelle', x = -1820.02, y = 794.03, z = 138.09, h = 135.45 },
    { id = 'ltd_mirror_park', type = 'market', label = 'LTD Tankstelle', x = 1164.71, y = -322.94, z = 69.21, h = 101.72 },
    { id = 'ltd_grapeseed', type = 'market', label = 'LTD Tankstelle', x = 1697.87, y = 4922.96, z = 42.06, h = 324.71 },
    { id = 'rob_vespucci', type = 'market', label = 'Robs Getränkemarkt', x = -1221.58, y = -908.15, z = 12.33, h = 35.49 },
    { id = 'rob_morningwood', type = 'market', label = 'Robs Getränkemarkt', x = -1486.59, y = -377.68, z = 40.16, h = 139.51 },
    { id = 'rob_banham', type = 'market', label = 'Robs Getränkemarkt', x = -2966.39, y = 391.42, z = 15.04, h = 87.48 },
    { id = 'rob_route68', type = 'market', label = 'Robs Getränkemarkt', x = 1165.17, y = 2710.88, z = 38.16, h = 179.43 },
    { id = 'rob_murrieta', type = 'market', label = 'Robs Getränkemarkt', x = 1134.2, y = -982.91, z = 46.42, h = 277.24 },

    { id = 'pharmacy_mission_row', type = 'pharmacy', label = 'Apotheke', x = 326.46, y = -1074.5, z = 29.47, h = 0.0 },
    { id = 'pharmacy_hawick', type = 'pharmacy', label = 'Apotheke', x = 114.39, y = -4.85, z = 67.82, h = 204.1 },
    { id = 'pharmacy_harmony', type = 'pharmacy', label = 'Apotheke', x = 591.12, y = 2744.87, z = 42.04, h = 183.51 },
    { id = 'pharmacy_sandy', type = 'pharmacy', label = 'Apotheke', x = 1690.07, y = 3581.68, z = 35.62, h = 212.6 },
    { id = 'pharmacy_paleto', type = 'pharmacy', label = 'Apotheke', x = -172.73, y = 6381.34, z = 31.48, h = 228.06 },

    { id = 'hardware_davis', type = 'hardware', label = 'Baumarkt', x = 45.68, y = -1749.04, z = 29.61, h = 53.13 },
    { id = 'hardware_senora', type = 'hardware', label = 'YouTool Baumarkt', x = 2747.71, y = 3472.85, z = 55.67, h = 255.08 },
    { id = 'hardware_paleto', type = 'hardware', label = 'Baumarkt', x = -421.83, y = 6136.13, z = 31.88, h = 228.2 },

    { id = 'ammu_pillbox', type = 'weapons', label = 'Ammu-Nation', x = 23.0, y = -1105.67, z = 29.8, h = 162.91 },
    { id = 'ammu_little_seoul', type = 'weapons', label = 'Ammu-Nation', x = -661.96, y = -933.53, z = 21.83, h = 177.05 },
    { id = 'ammu_cypress', type = 'weapons', label = 'Ammu-Nation', x = 809.68, y = -2159.13, z = 29.62, h = 1.43 },
    { id = 'ammu_hawick', type = 'weapons', label = 'Ammu-Nation', x = 253.63, y = -51.02, z = 69.94, h = 72.91 },
    { id = 'ammu_la_mesa', type = 'weapons', label = 'Ammu-Nation', x = 841.92, y = -1035.32, z = 28.19, h = 1.56 },
    { id = 'ammu_morningwood', type = 'weapons', label = 'Ammu-Nation', x = -1304.19, y = -395.12, z = 36.7, h = 75.03 },
    { id = 'ammu_tataviam', type = 'weapons', label = 'Ammu-Nation', x = 2567.48, y = 292.59, z = 108.73, h = 349.68 },
    { id = 'ammu_chumash', type = 'weapons', label = 'Ammu-Nation', x = -3173.31, y = 1088.85, z = 20.84, h = 244.18 },
    { id = 'ammu_route68', type = 'weapons', label = 'Ammu-Nation', x = -1118.59, y = 2700.05, z = 18.55, h = 221.89 },
    { id = 'ammu_sandy', type = 'weapons', label = 'Ammu-Nation', x = 1692.67, y = 3761.38, z = 34.71, h = 227.65 },
    { id = 'ammu_paleto', type = 'weapons', label = 'Ammu-Nation', x = -331.23, y = 6085.37, z = 31.45, h = 228.02 },

    { id = 'clothes_grapeseed', type = 'clothes', label = 'Discount Store', x = 1693.2, y = 4828.11, z = 42.07, h = 188.66 },
    { id = 'clothes_textile', type = 'clothes', label = 'Binco', x = 425.91, y = -801.03, z = 29.49, h = 177.79 },
    { id = 'clothes_strawberry', type = 'clothes', label = 'Discount Store', x = 75.39, y = -1398.28, z = 29.38, h = 6.73 },
    { id = 'clothes_vespucci', type = 'clothes', label = 'Binco', x = -827.39, y = -1075.93, z = 11.33, h = 294.31 },
    { id = 'clothes_paleto', type = 'clothes', label = 'Discount Store', x = 9.22, y = 6515.74, z = 31.88, h = 131.27 },
    { id = 'clothes_route68', type = 'clothes', label = 'Discount Store', x = 1191.61, y = 2710.91, z = 38.22, h = 269.96 },
    { id = 'clothes_zancudo', type = 'clothes', label = 'Discount Store', x = -1105.52, y = 2707.79, z = 19.11, h = 317.19 },
    { id = 'clothes_del_perro', type = 'clothes', label = 'Suburban', x = -1192.61, y = -768.4, z = 17.32, h = 216.6, ped = 's_f_y_shop_mid' },
    { id = 'clothes_harmony', type = 'clothes', label = 'Suburban', x = 615.35, y = 2762.72, z = 42.09, h = 170.51, ped = 's_f_y_shop_mid' },
    { id = 'clothes_chumash', type = 'clothes', label = 'Suburban', x = -3171.32, y = 1043.56, z = 20.86, h = 334.3, ped = 's_f_y_shop_mid' },
    { id = 'clothes_hawick', type = 'clothes', label = 'Suburban', x = 124.82, y = -224.36, z = 54.56, h = 335.41, ped = 's_f_y_shop_mid' },
    { id = 'clothes_rockford', type = 'clothes', label = 'Ponsonbys', x = -705.5, y = -149.22, z = 37.42, h = 122.0, ped = 's_f_m_shop_high' },
    { id = 'clothes_burton', type = 'clothes', label = 'Ponsonbys', x = -168.73, y = -301.41, z = 39.73, h = 238.67, ped = 's_f_m_shop_high' },
    { id = 'clothes_morningwood', type = 'clothes', label = 'Ponsonbys', x = -1445.86, y = -240.78, z = 49.82, h = 36.17, ped = 's_f_m_shop_high' },

    { id = 'barber_rockford', type = 'barber', label = 'Bob Mulét', x = -814.22, y = -183.7, z = 37.57, h = 116.91 },
    { id = 'barber_davis', type = 'barber', label = 'Herr Kutz', x = 136.78, y = -1708.4, z = 29.29, h = 144.19 },
    { id = 'barber_vespucci', type = 'barber', label = 'Beachcombover', x = -1282.57, y = -1116.84, z = 6.99, h = 89.25 },
    { id = 'barber_sandy', type = 'barber', label = 'O\'Sheas', x = 1931.41, y = 3729.73, z = 32.84, h = 212.08 },
    { id = 'barber_mirror_park', type = 'barber', label = 'Herr Kutz', x = 1212.8, y = -472.9, z = 66.21, h = 60.94 },
    { id = 'barber_hawick', type = 'barber', label = 'Hair on Hawick', x = -32.9, y = -152.3, z = 57.08, h = 335.22 },
    { id = 'barber_paleto', type = 'barber', label = 'Herr Kutz', x = -278.1, y = 6228.5, z = 31.7, h = 49.32 },
}
