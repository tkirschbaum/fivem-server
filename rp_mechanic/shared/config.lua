Config = {}

Config.Job = 'mechanic'
Config.Label = 'Werkstatt'
Config.Service = { number = 4242, label = 'Werkstatt' } -- Rufnummer im Handy

Config.Grades = { -- wage je Stunde im Dienst, dazu kommt die Provision
    { label = 'Aushilfe', wage = 1600 },
    { label = 'Geselle', wage = 2000 },
    { label = 'Meister', wage = 2400 },
    { label = 'Werkstattleiter', wage = 2800, rights = { 'hire' } },
    { label = 'Chef', wage = 3200, rights = { 'hire', 'funds' } },
}

-- Was der Kunde zahlt: ein Teil geht in die Firmenkasse, ein Teil an den Mechaniker, der Rest sind Teile.
-- Zusammen unter 1 lassen, sonst entsteht Geld aus dem Nichts. Ohne Mechaniker im Dienst geht alles für Teile weg.
Config.CompanyShare = 0.4
Config.Commission = 0.1

-- Orte. Berechnet aus den Dateien des Gebäudes (gnd_mechanics).
Config.Blip = { x = -667.7, y = -2386.5, z = 13.9, sprite = 446, colour = 5 }
Config.Locker = { x = -630.38, y = -2392.1, z = 13.94 }  -- Umkleide: Dienst und Firmenwagen
Config.Office = { x = -639.99, y = -2384.93, z = 13.94 } -- Chefbüro am Schreibtisch
Config.Bays = { -- die acht Hebebühnen
    { x = -662.65, y = -2389.05, z = 13.4 }, { x = -655.06, y = -2393.44, z = 13.4 }, { x = -647.48, y = -2397.81, z = 13.4 }, { x = -639.99, y = -2402.14, z = 13.4 },
    { x = -669.85, y = -2401.52, z = 13.4 }, { x = -662.26, y = -2405.91, z = 13.4 }, { x = -654.68, y = -2410.28, z = 13.4 }, { x = -647.19, y = -2414.61, z = 13.4 },
}
Config.BayReach = 3.5     -- so nah muss die Mitte des Fahrzeugs am Arbeitsplatz sein
Config.VehicleReach = 7.0 -- so nah steht man am Fahrzeug
Config.CustomerReach = 15.0

-- Firmenwagen. Neben einem davon kann ein Mechaniker auch unterwegs reparieren.
Config.Vehicles = {
    { model = 'burrito3', label = 'Werkstattwagen', rank = 1 },
    { model = 'towtruck2', label = 'Kleiner Abschleppwagen', rank = 1 },
    { model = 'towtruck', label = 'Abschleppwagen', rank = 2 },
}
Config.Garage = { x = -673.3, y = -2383.3, z = 13.9, radius = 12.0 } -- hier gibt man sie ab
Config.Spots = { { x = -673.31, y = -2383.25, z = 13.9, h = 330.0 }, { x = -680.16, y = -2395.11, z = 13.9, h = 330.0 } }
Config.VehicleIdleMinutes = 45
Config.RoadsideReach = 20.0

Config.OfferSeconds = 60
Config.WorkSeconds = { base = 6, each = 2, most = 20 }

-- Preise -----------------------------------------------------------------------------------------

-- Alle Preise mal dieser Zahl, je nach Klasse in rp_vehicles
Config.Factors = {
    Kleinwagen = 0.6, Limousine = 0.8, ['Muscle-Car'] = 1.0, Sportwagen = 1.4, Supersportwagen = 3.0,
    SUV = 1.0, ['Pick-up'] = 0.9, Transporter = 0.8, Motorrad = 0.6,
}

-- Schäden: voller Betrag bei Totalschaden, sonst anteilig
Config.Repair = { engine = 900, body = 600, tank = 200, tyre = 60, door = 120, window = 50, least = 50, roadside = 100 }

-- Teile mit Stufen. mod = Art im Spiel, prices = Preis je Stufe (Stufe 1 zuerst)
Config.Performance = {
    { mod = 11, label = 'Motor', prices = { 1500, 3000, 5000, 8000, 12000 } },
    { mod = 13, label = 'Getriebe', prices = { 1200, 2400, 4000, 6000 } },
    { mod = 12, label = 'Bremsen', prices = { 800, 1600, 2800, 4500 } },
    { mod = 15, label = 'Fahrwerk', prices = { 500, 900, 1400, 2000, 2800 } },
    { mod = 16, label = 'Panzerung', prices = { 1500, 3000, 4500, 6000, 8000 } },
}
Config.TurboPrice = 6000

-- Anbauteile und Innenraum: ein Preis je Teil
Config.Parts = {
    { mod = 1, label = 'Frontstoßstange', price = 600, group = 'body' }, { mod = 2, label = 'Heckstoßstange', price = 600, group = 'body' },
    { mod = 3, label = 'Seitenschweller', price = 450, group = 'body' }, { mod = 0, label = 'Spoiler', price = 700, group = 'body' },
    { mod = 7, label = 'Motorhaube', price = 800, group = 'body' }, { mod = 6, label = 'Kühlergrill', price = 300, group = 'body' },
    { mod = 4, label = 'Auspuff', price = 500, group = 'body' }, { mod = 8, label = 'Kotflügel links', price = 350, group = 'body' },
    { mod = 9, label = 'Kotflügel rechts', price = 350, group = 'body' }, { mod = 10, label = 'Dach', price = 500, group = 'body' },
    { mod = 5, label = 'Rahmen und Käfig', price = 600, group = 'body' }, { mod = 42, label = 'Radläufe', price = 400, group = 'body' },
    { mod = 44, label = 'Zierleisten außen', price = 300, group = 'body' }, { mod = 43, label = 'Antenne', price = 100, group = 'body' },
    { mod = 45, label = 'Tankdeckel', price = 150, group = 'body' }, { mod = 46, label = 'Fensterteile', price = 250, group = 'body' },
    { mod = 25, label = 'Kennzeichenhalter', price = 100, group = 'body' }, { mod = 26, label = 'Zierkennzeichen', price = 100, group = 'body' },
    { mod = 48, label = 'Folierung', price = 900, group = 'paint' },
    { mod = 27, label = 'Verkleidung', price = 300, group = 'inside' }, { mod = 28, label = 'Armaturenfigur', price = 80, group = 'inside' },
    { mod = 29, label = 'Armaturenbrett', price = 350, group = 'inside' }, { mod = 30, label = 'Anzeigen', price = 250, group = 'inside' },
    { mod = 31, label = 'Türlautsprecher', price = 200, group = 'inside' }, { mod = 32, label = 'Sitze', price = 600, group = 'inside' },
    { mod = 33, label = 'Lenkrad', price = 250, group = 'inside' }, { mod = 34, label = 'Schalthebel', price = 120, group = 'inside' },
    { mod = 35, label = 'Plaketten', price = 80, group = 'inside' }, { mod = 36, label = 'Musikanlage', price = 500, group = 'inside' },
    { mod = 37, label = 'Kofferraumausbau', price = 400, group = 'inside' }, { mod = 39, label = 'Motorblock', price = 500, group = 'inside' },
    { mod = 40, label = 'Luftfilter', price = 250, group = 'inside' }, { mod = 41, label = 'Domstreben', price = 300, group = 'inside' },
    { mod = 14, label = 'Hupe', price = 150, group = 'inside' },
}

Config.Prices = { paint = 500, pearl = 300, wheelColor = 200, wheels = 900, customTyres = 250, tyreSmoke = 300, windowTint = 300, xenon = 400, xenonColor = 200, neon = 900, plateStyle = 100, livery = 900, interiorColor = 250, dashColor = 150 }

-- Lackart: Farbnummer im Spiel, die den Glanz vorgibt. Der Farbton kommt frei dazu, nur Chrom hat keinen.
Config.Finishes = { { id = 0, label = 'Metallic' }, { id = 12, label = 'Matt' }, { id = 117, label = 'Gebürstet' }, { id = 120, label = 'Chrom', plain = true } }

Config.WheelTypes = { [0] = 'Sport', 'Muscle', 'Lowrider', 'SUV', 'Gelände', 'Tuner', 'Motorrad', 'Edel', 'Klassik', 'Exklusiv', 'Rennsport', 'Straße', 'Rennstrecke' }
Config.Tints = { { id = 0, label = 'Keine' }, { id = 3, label = 'Leicht' }, { id = 2, label = 'Dunkel' }, { id = 1, label = 'Schwarz' } }
Config.Plates = { { id = 0, label = 'Blau auf Weiß' }, { id = 3, label = 'Blau auf Weiß 2' }, { id = 4, label = 'Blau auf Weiß 3' }, { id = 1, label = 'Gelb auf Schwarz' }, { id = 2, label = 'Gelb auf Blau' }, { id = 5, label = 'Yankton' } }
Config.Xenon = { { id = -1, label = 'Standard' }, { id = 0, label = 'Weiß' }, { id = 1, label = 'Blau' }, { id = 2, label = 'Hellblau' }, { id = 3, label = 'Mint' }, { id = 4, label = 'Limette' }, { id = 5, label = 'Gelb' }, { id = 6, label = 'Gold' }, { id = 7, label = 'Orange' }, { id = 8, label = 'Rot' }, { id = 9, label = 'Hellrosa' }, { id = 10, label = 'Pink' }, { id = 11, label = 'Lila' }, { id = 12, label = 'Schwarzlicht' } }

-- Farben des Spiels für Perleffekt, Felgen und Innenraum. rgb dient auch als Auswahl für den Lack.
Config.Colours = {
    { id = 0, label = 'Schwarz', rgb = { 13, 17, 22 } }, { id = 1, label = 'Graphit', rgb = { 28, 29, 33 } }, { id = 3, label = 'Dunkelsilber', rgb = { 69, 75, 79 } }, { id = 4, label = 'Silber', rgb = { 153, 157, 160 } },
    { id = 111, label = 'Weiß', rgb = { 255, 255, 246 } }, { id = 27, label = 'Rot', rgb = { 192, 14, 26 } }, { id = 34, label = 'Weinrot', rgb = { 73, 17, 29 } }, { id = 36, label = 'Orangerot', rgb = { 212, 74, 23 } },
    { id = 38, label = 'Orange', rgb = { 247, 134, 22 } }, { id = 88, label = 'Gelb', rgb = { 255, 207, 32 } }, { id = 92, label = 'Limette', rgb = { 152, 210, 35 } }, { id = 53, label = 'Grün', rgb = { 21, 92, 45 } },
    { id = 50, label = 'Renngrün', rgb = { 18, 46, 43 } }, { id = 54, label = 'Petrol', rgb = { 27, 103, 112 } }, { id = 74, label = 'Hellblau', rgb = { 110, 163, 198 } }, { id = 70, label = 'Blau', rgb = { 11, 156, 241 } },
    { id = 64, label = 'Mittelblau', rgb = { 71, 87, 143 } }, { id = 61, label = 'Nachtblau', rgb = { 34, 46, 70 } }, { id = 145, label = 'Lila', rgb = { 98, 18, 118 } }, { id = 135, label = 'Pink', rgb = { 242, 31, 153 } },
    { id = 37, label = 'Gold', rgb = { 194, 148, 79 } }, { id = 90, label = 'Bronze', rgb = { 145, 101, 50 } }, { id = 99, label = 'Beige', rgb = { 191, 174, 123 } }, { id = 156, label = 'Alufelge', rgb = { 176, 181, 185 } },
}
