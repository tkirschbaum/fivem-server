Config = {}

-- Rang bei den freien Jobs: steigt mit der Arbeitszeit. wage = Dollar je Stunde Arbeit, hours = ab so vielen Stunden.
-- Bezahlt wird die Zeit, die eine Aufgabe braucht, nicht die Zeit, die jemand herumsteht.
Config.Ranks = {
    { label = 'Einstieg', wage = 2000, hours = 0 },
    { label = 'Geübt', wage = 2300, hours = 3 },
    { label = 'Erfahren', wage = 2650, hours = 8 },
    { label = 'Profi', wage = 3050, hours = 16 },
    { label = 'Spitze', wage = 3500, hours = 30 },
}

Config.Deposit = 250            -- Kaution für das Arbeitsfahrzeug
Config.IdleMinutes = 45         -- so lange darf das Arbeitsfahrzeug leer herumstehen, dann ist es samt Kaution weg

-- Höchstens so viel mehr als die wirklich vergangene Zeit wird bezahlt. Bremst Teleport- und Tempo-Cheats.
Config.MaxPace = 1.5
Config.PaceBuffer = 120         -- Sekunden Vorsprung am Anfang
Config.PaceMax = 2400           -- mehr als so viele Sekunden sammeln sich nicht an (eine lange Fracht dauert fast eine halbe Stunde)

-- Wie lange eine Strecke dauert: Luftlinie mal Umweg, geteilt durch das Tempo des Jobs
Config.Detour = 1.35

-- Gruppe: speedup = so viel schneller geht die Handarbeit, bonus = so viel mehr lohnt sich die Stunde
Config.MaxGroup = 4
Config.GroupBonus = { 1.0, 1.08, 1.12, 1.15 }
Config.GroupReach = 120.0       -- wer weiter weg ist, bekommt für diesen Halt nichts
Config.GroupIdleStops = 2       -- wer so viele Halte nicht mitgeholfen hat, bekommt nichts mehr

-- Gehalt für Berufe mit salary = true (z. B. Polizei): alle so viele Minuten im Dienst
Config.SalaryMinutes = 10
Config.AfkMinutes = 5           -- wer sich so lange nicht bewegt, sammelt keine Dienstzeit

Config.JobCenter = { label = 'Jobcenter', pos = { x = -265.0, y = -963.6, z = 31.2 } }

-- Freie Jobs. speed = Meter je Sekunde im Schnitt, handling = Sekunden Handarbeit je Paket oder Sack
Config.Jobs = {
    parcel = {
        label = 'Paketbote', plate = 'POST',
        description = 'Belade deinen Transporter und bring Pakete an die Haustür. Allein oder mit Kollegen.',
        vehicle = { model = 'boxville2', label = 'Posttransporter', tank = 90 },
        depot = { label = 'GoPostal', pos = { x = 78.9, y = 112.5, z = 81.17 }, spots = { { x = 69.16, y = 127.46, z = 79.2, h = 160.0 } } },
        blip = { sprite = 478, colour = 5 },
        speed = 12.0, handling = 38, speedup = { 1.0, 1.25, 1.4, 1.5 }, group = true,
        stops = 8,              -- Adressen je Tour
        pool = 16,              -- daraus gewählt, alle in derselben Gegend
    },
    trash = {
        label = 'Müllabfuhr', plate = 'MUELL',
        description = 'Fahr deine Straßen ab und wirf die Säcke in den Müllwagen. Zu zweit geht es am schnellsten.',
        vehicle = { model = 'trash', label = 'Müllwagen', tank = 120 },
        depot = { label = 'Müllabfuhr', pos = { x = -322.24, y = -1546.02, z = 31.02 }, spots = { { x = -333.84, y = -1527.28, z = 27.58, h = 2.0 }, { x = -327.55, y = -1527.69, z = 27.55, h = 359.4 } } },
        blip = { sprite = 318, colour = 2 },
        speed = 11.0, handling = 24, speedup = { 1.0, 1.7, 2.2, 2.5 }, group = true,
        stops = 6, pool = 10,
        bags = 5,               -- Säcke je Halt
        perBin = 3,             -- so viele Säcke stecken höchstens in einer Tonne
        radius = 70.0,          -- so weit um den Punkt herum zählen Tonnen
    },
    taxi = {
        label = 'Taxi', plate = 'TAXI',
        description = 'Fahr Fahrgäste durch die Stadt. Andere Spieler rufen dich über das Handy.',
        vehicle = { model = 'taxi', label = 'Taxi', tank = 70 },
        depot = { label = 'Downtown Cab Co.', pos = { x = 894.88, y = -179.22, z = 74.7 }, spots = {
            { x = 899.08, y = -180.44, z = 73.91, h = 238.8 }, { x = 897.13, y = -183.39, z = 73.85, h = 238.5 }, { x = 908.74, y = -183.22, z = 74.25, h = 57.2 },
            { x = 906.91, y = -186.05, z = 74.12, h = 58.3 }, { x = 904.92, y = -188.75, z = 73.92, h = 60.6 }, { x = 903.49, y = -191.72, z = 73.89, h = 60.5 },
        } },
        blip = { sprite = 198, colour = 5 },
        speed = 15.0, handling = 40, group = false,
        service = { number = 8294, label = 'Taxi' }, -- 8294 = TAXI auf der Tastatur
        pickup = { 150, 1800 }, -- Entfernung zum Fahrgast in Metern
        ride = { 700, 4500 },   -- Länge der Fahrt in Metern (Luftlinie)
        wageShare = 0.9,        -- der Rest kommt über das Trinkgeld
        tip = { 0.05, 0.20 },   -- Anteil des Fahrpreises, je nach Fahrweise
        meter = { base = 10, perKm = 40 }, -- Preis für Fahrten mit Spielern
        reach = 25.0,
        callMinutes = 5,        -- so lange wartet ein Ruf auf einen Fahrer
    },
    truck = {
        label = 'Trucker', plate = 'TRUCK',
        description = 'Such dir eine Fracht aus, kupple den Auflieger an und stell ihn am Ziel sauber an die Rampe. Mit jedem Rang kommen schwierigere Frachten und bessere Zugmaschinen dazu.',
        vehicles = { -- die erste ist für alle, rank = ab diesem Rang. pull: so viel mal Kraft mit Auflieger, ohne zählt nur die Hälfte des Zuschlags
            { model = 'phantom', label = 'Phantom', tank = 450, rank = 1, pull = 1.6, text = 'Zieht kräftig und liegt ruhig' },
            { model = 'packer', label = 'Packer', tank = 450, rank = 2, pull = 1.7, text = 'Schneller auf der Autobahn' },
            { model = 'hauler2', label = 'Hauler Custom', tank = 500, rank = 3, pull = 1.4, text = 'Starker Motor, auch am Berg' },
            { model = 'phantom3', label = 'Phantom Custom', tank = 500, rank = 5, pull = 1.7, text = 'Die stärkste Maschine im Fuhrpark' },
        },
        depot = { label = 'Spedition am Hafen', pos = { x = 153.68, y = -3211.88, z = 5.91 }, spots = { { x = 141.12, y = -3204.31, z = 6.4, h = 267.5 } } },
        blip = { sprite = 477, colour = 5 },
        group = false,
        speed = 16.0,           -- Meter je Sekunde auf der Straße, so lange dauert eine Strecke
        detour = 1.48,          -- Anfahrt: Luftlinie mal so viel. Zwischen den Orten zählen die echten Straßen (haulage.lua)
        handling = 150,         -- Sekunden fürs An- und Abkuppeln und Rangieren
        road = { 1800, 14000 }, -- Länge einer Fracht in Metern
        offers = 6, boardMinutes = 10, -- so viele Frachten zur Auswahl, so lange bleiben sie stehen
        spawnReach = 110.0,     -- so nah muss der Truck höchstens sein, damit der Server den Auflieger hinstellt
        placeReach = 45.0,      -- erst hier prüft das Spiel, ob am Abholort und am Ziel genug Platz ist
        placeShift = 25.0,      -- so weit darf der Platz dafür höchstens wandern
        hookReach = 18.0,       -- angekuppelt: Abstand der Mittelpunkte
        park = { reach = 2.2, angle = 9.0, yard = 30.0 }, -- Rampe: Meter und Grad. yard: so nah gilt es als „auf dem Hof“
        parkBonus = 0.05,       -- so viel vom Lohn gibt es nur an der Rampe
        intact = 95, ruined = 20, -- Prozent: ab intact voller Lohn, bis ruined ist die Ladung verloren
        latePay = 0.7,          -- Eilfracht zu spät
        speedWear = 1.0,        -- Gefahrgut zu schnell: Prozent alle 2 Sekunden
        supply = { percent = 20, minutes = 60 }, -- belieferte Läden und Tankstellen sind so lange billiger

        -- Frachten. rank: ab diesem Rang. factor: Lohn im Vergleich zum Rang. wear: wie empfindlich (1 = normal)
        -- limit: Höchsttempo. express: Zeit im Verhältnis zur üblichen Fahrzeit. power: so viel Kraft bleibt der Zugmaschine
        -- lift: Höhe des Modells über dem Boden. size: Breite und Länge. supply: Ladenarten aus rp_shops oder 'stations'
        -- goods: ein Name passt auf jede Strecke; { 'Name', from = { ... }, to = { ... } } nur auf Strecken zwischen diesen Orten.
        freights = {
            { id = 'groceries', label = 'Lebensmittel', model = 'trailers2', rank = 1, factor = 1.0, wear = 0.8, lift = 2.9, size = { 2.96, 12.7 }, supply = { market = true },
                goods = { { 'Getränke', from = { 'terminal', 'dock', 'cypress' } }, { 'Tiefkühlware', from = { 'terminal', 'dock', 'cypress' } }, { 'Konserven', from = { 'terminal', 'dock', 'cypress' } }, { 'Mehl', from = { 'grain' } } },
                from = { 'terminal', 'dock', 'cypress', 'grain' }, to = { 'mesa_halls', 'harmony', 'chiliad', 'grapeseed', 'sandy_station', 'senora' } },
            { id = 'building', label = 'Baumaterial', model = 'trailers', rank = 1, factor = 1.0, wear = 0.6, lift = 2.9, size = { 2.96, 12.5 }, supply = { hardware = true },
                goods = { { 'Zement', to = { 'downtown', 'seoul', 'route68' } }, { 'Dämmstoffe', to = { 'downtown', 'seoul', 'route68' } }, 'Fliesen', { 'Werkzeug', to = { 'youtool', 'megamall', 'paleto' } } },
                from = { 'elysian', 'terminal', 'cypress' }, to = { 'downtown', 'seoul', 'route68', 'youtool', 'megamall', 'paleto' } },
            { id = 'logs', label = 'Holz', model = 'trailerlogs', rank = 1, factor = 1.0, wear = 0.6, lift = 2.9, size = { 2.9, 12.7 },
                goods = { { 'Baumstämme', from = { 'logyard' } }, { 'Edelholzstämme', from = { 'dock', 'elysian' }, to = { 'sawmill' } } },
                from = { 'logyard', 'dock', 'elysian' }, to = { 'route68', 'youtool', 'dock', 'elysian', 'sawmill' } },
            { id = 'express', label = 'Eilfracht', model = 'trailers3', rank = 2, factor = 1.07, wear = 0.8, express = 1.1, lift = 3.2, size = { 2.96, 12.4 },
                goods = { { 'Expresspakete', to = { 'mesa_halls', 'harmony', 'paleto', 'grapeseed', 'humane' } }, { 'Zeitungen', to = { 'mesa_halls', 'harmony', 'paleto', 'grapeseed' } }, { 'Ersatzteile', to = { 'power', 'quarry', 'sawmill', 'foundry' } } },
                from = { 'airport', 'cypress' }, to = { 'mesa_halls', 'harmony', 'paleto', 'grapeseed', 'humane', 'power', 'quarry', 'sawmill', 'foundry' } },
            { id = 'fragile', label = 'Empfindliche Ware', model = 'trailers4', rank = 2, factor = 1.07, wear = 2.0, lift = 2.9, size = { 2.96, 12.5 }, supply = { pharmacy = true },
                goods = { { 'Medikamente', to = { 'mesa_halls', 'harmony', 'sandy_pharmacy', 'paleto' } }, { 'Laborgeräte', from = { 'airport', 'terminal' }, to = { 'humane' } } },
                from = { 'airport', 'terminal', 'humane' }, to = { 'mesa_halls', 'harmony', 'sandy_pharmacy', 'paleto', 'humane' } },
            { id = 'ore', label = 'Erz und Schrott', model = 'docktrailer', rank = 2, factor = 1.03, wear = 0.5, power = 0.85, lift = 1.3, size = { 3.04, 15.1 },
                goods = { { 'Eisenerz', from = { 'quarry' } }, { 'Kupfererz', from = { 'quarry' } }, { 'Altmetall', from = { 'scrap' } } },
                from = { 'quarry', 'scrap' }, to = { 'foundry', 'dock' } },
            { id = 'fuel', label = 'Kraftstoff', model = 'tanker', rank = 3, factor = 1.1, wear = 1.3, limit = 80, lift = 2.8, size = { 2.9, 12.2 }, supply = 'stations',
                goods = { 'Benzin', 'Diesel' },
                from = { 'tankfarm', 'burro' }, to = { 'delperro_station', 'davis_station', 'burro_station', 'rex', 'senora', 'sandy_station', 'grapeseed', 'chiliad', 'paleto_station' } },
            { id = 'chemicals', label = 'Chemikalien', model = 'tanker2', rank = 3, factor = 1.1, wear = 1.6, limit = 80, lift = 2.8, size = { 2.9, 12.2 },
                goods = { { 'Flüssiggas', from = { 'tankfarm' }, to = { 'power', 'foundry' } }, { 'Säure', from = { 'terminal', 'humane' }, to = { 'foundry', 'humane' } }, { 'Lösungsmittel', from = { 'terminal', 'tankfarm' }, to = { 'humane' } } },
                from = { 'tankfarm', 'terminal', 'humane' }, to = { 'power', 'foundry', 'humane' } },
            { id = 'cars', label = 'Neuwagen', model = 'tr4', rank = 4, factor = 1.12, wear = 2.0, lift = 1.3, size = { 3.03, 15.8 },
                goods = { 'Neuwagen' },
                from = { 'terminal', 'dock', 'elysian' }, to = { 'dealer' } },
            { id = 'yacht', label = 'Yacht', model = 'tr3', rank = 4, factor = 1.12, wear = 1.6, power = 0.8, lift = 1.3, size = { 4.7, 16.6 },
                goods = { 'Segelyacht' },
                from = { 'terminal', 'dock', 'elysian', 'marina', 'galilee' }, to = { 'marina', 'galilee' } },
            { id = 'heavy', label = 'Schwertransport', model = 'armytrailer2', rank = 5, factor = 1.15, wear = 1.2, limit = 80, power = 0.65, lift = 2.9, size = { 4.36, 13.3 },
                goods = { 'Tunnelbohrer' },
                from = { 'terminal', 'dock', 'elysian' }, to = { 'quarry', 'burro' } },
        },
    },
}
