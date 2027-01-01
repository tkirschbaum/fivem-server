-- Alle Fahrzeuge, die man besitzen kann. Neues Modell: eine Zeile in der passenden Gruppe.
-- Gruppe: slots und weight (Gramm) = Kofferraum, tank = Liter, bike = Motorrad
Catalog = {}

local function group(settings, models)
    for model, label in pairs(models) do
        Catalog[model] = {
            model = model, label = label, type = settings.bike and 'bike' or 'automobile', class = settings.class, tank = settings.tank,
            trunk = settings.slots and { slots = settings.slots, weight = settings.weight } or nil,
        }
    end
end

group({ class = 'Kleinwagen', slots = 10, weight = 40000, tank = 45 }, {
    blista = 'Dinka Blista', issi2 = 'Weeny Issi', panto = 'Benefactor Panto', prairie = 'Bollokan Prairie', dilettante = 'Karin Dilettante', rhapsody = 'Declasse Rhapsody',
})
group({ class = 'Limousine', slots = 20, weight = 70000, tank = 60 }, {
    asea = 'Declasse Asea', asterope = 'Karin Asterope', emperor = 'Albany Emperor', fugitive = 'Cheval Fugitive', ingot = 'Vulcar Ingot', intruder = 'Karin Intruder',
    premier = 'Declasse Premier', primo = 'Albany Primo', regina = 'Dundreary Regina', schafter2 = 'Benefactor Schafter', stanier = 'Vapid Stanier', stratum = 'Zirconium Stratum',
    c63w205 = 'Mercedes-AMG C63 S', -- Modell aus rp_cars
    superd = 'Enus Super Diamond', surge = 'Cheval Surge', tailgater = 'Obey Tailgater', washington = 'Albany Washington',
})
group({ class = 'Sportwagen', slots = 10, weight = 40000, tank = 65 }, {
    banshee = 'Bravado Banshee', buffalo = 'Bravado Buffalo', carbonizzare = 'Grotti Carbonizzare', comet2 = 'Pfister Comet', coquette = 'Invetero Coquette', elegy2 = 'Annis Elegy RH8',
    feltzer2 = 'Benefactor Feltzer', futo = 'Karin Futo', jester = 'Dinka Jester', kuruma = 'Karin Kuruma', massacro = 'Dewbauchee Massacro', ninef = 'Obey 9F', penumbra = 'Maibatsu Penumbra',
    rapidgt = 'Dewbauchee Rapid GT', schwarzer = 'Benefactor Schwartzer', sultan = 'Karin Sultan',
})
group({ class = 'Muscle-Car', slots = 14, weight = 50000, tank = 70 }, {
    dominator = 'Vapid Dominator', gauntlet = 'Bravado Gauntlet', phoenix = 'Imponte Phoenix', ruiner = 'Imponte Ruiner', sabregt = 'Declasse Sabre Turbo', vigero = 'Declasse Vigero',
})
group({ class = 'Supersportwagen', slots = 6, weight = 20000, tank = 75 }, {
    adder = 'Truffade Adder', bullet = 'Vapid Bullet', cheetah = 'Grotti Cheetah', entityxf = 'Överflöd Entity XF', infernus = 'Pegassi Infernus', turismor = 'Grotti Turismo R',
    vacca = 'Pegassi Vacca', zentorno = 'Pegassi Zentorno',
})
group({ class = 'SUV', slots = 30, weight = 100000, tank = 80 }, {
    baller2 = 'Gallivanter Baller', cavalcade = 'Albany Cavalcade', dubsta = 'Benefactor Dubsta', fq2 = 'Fathom FQ 2', granger = 'Declasse Granger', gresley = 'Bravado Gresley',
    huntley = 'Enus Huntley S', landstalker = 'Dundreary Landstalker', mesa = 'Canis Mesa', patriot = 'Mammoth Patriot', radi = 'Vapid Radius', rocoto = 'Obey Rocoto',
    seminole = 'Canis Seminole', serrano = 'Benefactor Serrano',
})
group({ class = 'Pick-up', slots = 40, weight = 150000, tank = 90 }, {
    bison = 'Bravado Bison', bobcatxl = 'Vapid Bobcat XL', rebel2 = 'Karin Rebel', sadler = 'Vapid Sadler', sandking = 'Vapid Sandking XL',
})
group({ class = 'Transporter', slots = 50, weight = 200000, tank = 80 }, {
    burrito3 = 'Declasse Burrito', minivan = 'Vapid Minivan', rumpo = 'Bravado Rumpo', speedo = 'Vapid Speedo', surfer = 'BF Surfer', youga = 'Bravado Youga',
})
group({ class = 'Motorrad', bike = true, tank = 18 }, {
    akuma = 'Dinka Akuma', bagger = 'WMC Bagger', bati = 'Pegassi Bati 801', carbonrs = 'Nagasaki Carbon RS', daemon = 'WMC Daemon', double = 'Dinka Double T', faggio2 = 'Pegassi Faggio',
    hexer = 'LCC Hexer', nemesis = 'Principe Nemesis', pcj = 'Shitzu PCJ 600', ruffian = 'Pegassi Ruffian', sanchez = 'Maibatsu Sanchez', vader = 'Shitzu Vader',
})
