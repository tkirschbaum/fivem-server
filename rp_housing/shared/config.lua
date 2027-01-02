Config = {}

Config.Command = 'immobilien' -- Verwaltung im Spiel, nur für Admins (ACE command.immobilien)
Config.Reach = 2.5            -- Meter zu Tür, Lager, Schrank

-- Dimensionen: eine je Wohnung oder Haus. 1 bis 999 gehören rp_gangs, ab 10000 Charakterauswahl und Probefahrt.
Config.FirstBucket = 1000
Config.VisitBucket = 7000
Config.VisitMinutes = 3

Config.MaxFlats = 1        -- gemietete Wohnungen je Charakter
Config.MaxHouses = 2       -- eigene Häuser je Charakter
Config.MaxMembers = 4      -- Mitbewohner je Wohnung oder Haus
Config.RentDays = 7        -- so oft wird die Miete abgebucht (echte Tage)
Config.EvictDays = 7       -- so lange darf sie offen sein, danach Rauswurf
Config.OldStuffDays = 30   -- so lange liegen die Sachen danach noch bereit
Config.SellBack = 0.5      -- Anteil des Preises bei Rückgabe an den Staat
Config.MaxPrice = 10000000 -- höchster Preis beim Verkauf an Spieler
Config.OfferSeconds = 60
Config.BellSeconds = 30

Config.KeyPrice = 100
Config.LockPrice = 500

-- Platz je Größe. maxWeight in Gramm
Config.Sizes = {
    tiny = { label = 'Einfach', stash = { slots = 20, maxWeight = 40000 }, safe = { slots = 5, maxWeight = 5000 }, outfits = 3 },
    small = { label = 'Klein', stash = { slots = 30, maxWeight = 80000 }, safe = { slots = 8, maxWeight = 10000 }, outfits = 5 },
    medium = { label = 'Mittel', stash = { slots = 45, maxWeight = 150000 }, safe = { slots = 10, maxWeight = 15000 }, outfits = 8 },
    large = { label = 'Groß', stash = { slots = 60, maxWeight = 250000 }, safe = { slots = 15, maxWeight = 25000 }, outfits = 12 },
    villa = { label = 'Villa', stash = { slots = 80, maxWeight = 400000 }, safe = { slots = 20, maxWeight = 40000 }, outfits = 20 },
}

-- Einbruch. Der Dietrich ist derselbe wie bei den Spinden (rp_gangs).
Config.Break = {
    item = 'lockpick',
    breakChance = 0.5,
    pins = 5,
    minSeconds = 4,
    maxSeconds = 90,
    openMinutes = 15,  -- so lange steht die Tür offen
    protectHours = 24, -- danach kann dort so lange niemand einbrechen
}

-- Alarmanlage mit Kamera über der Haustür, nur für Häuser ab minPrice
Config.Alarm = { price = 15000, minPrice = 250000, cameraSeconds = 60 }

-- Ränge aus rp_emergency: 3 Sergeant, 5 Chief
Config.Police = { job = 'police', searchGrade = 3, sealGrade = 5, openMinutes = 15 }
Config.Medic = 'medic'

Config.GarageReach = 25.0 -- so nah an der Haustür lässt sich einparken
