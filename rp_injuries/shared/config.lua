Config = {}

Config.Reach = 3.0          -- so nah muss man zum Untersuchen und Behandeln stehen

Config.Parts = { head = 'Kopf', torso = 'Oberkörper', arm_l = 'Linker Arm', arm_r = 'Rechter Arm', leg_l = 'Linkes Bein', leg_r = 'Rechtes Bein' }

-- Behandlungen. medic: nur Rettungsdienst im Dienst | keep: wird nicht verbraucht | game: Geschicklichkeit (web/games.js)
-- seconds: so lange dauert es mindestens, schneller gemeldete Ergebnisse gelten nicht
Config.Steps = {
    bandage = { item = 'bandage', label = 'Verband anlegen', need = 'Blutung stoppen', seconds = 2, game = 'bandage' },
    forceps = { item = 'forceps', label = 'Kugel entfernen', need = 'Kugel steckt noch', seconds = 2, medic = true, keep = true, game = 'forceps' },
    suture = { item = 'suture_kit', label = 'Wunde nähen', need = 'Muss genäht werden', seconds = 2, game = 'suture', medic = true },
    splint = { item = 'splint', label = 'Schiene anlegen', need = 'Muss geschient werden', seconds = 2, game = 'splint', medic = true },
    gel = { item = 'burn_gel', label = 'Brandsalbe auftragen', need = 'Muss gekühlt werden', seconds = 1, game = 'gel', medic = true },
    pills = { item = 'painkillers', label = 'Schmerztablette geben', need = 'Braucht Ruhe und ein Schmerzmittel', seconds = 3 },
}

Config.GameSeconds = 90    -- danach gilt eine angefangene Behandlung nicht mehr
Config.SlipDamage = 3      -- so viel Leben kostet jedes Abrutschen den Patienten, tödlich ist es nie

-- level: wie stark man es spürt, 1 oder 2. Nach dem ersten Schritt von zweien bleibt es, geschient oder beruhigt ist es 1.
-- steps: nacheinander | bleed: verliert so viel Leben je 10 Sekunden, bis der erste Schritt erledigt ist
-- rest: Sekunden, die es nach der Behandlung noch dauert | self: heilt nach so vielen Sekunden auch allein
Config.Kinds = {
    gunshot = { label = 'Schusswunde', many = '%d Schusswunden', steps = { 'bandage', 'forceps', 'suture' }, bleed = 3, level = 2 },
    cut = { label = 'Schnittwunde', many = '%d Schnittwunden', steps = { 'bandage', 'suture' }, bleed = 2, level = 2 },
    fracture = { label = 'Knochenbruch', steps = { 'splint' }, rest = 600, level = 2 },
    burn = { label = 'Verbrennung', steps = { 'gel' }, level = 1 },
    concussion = { label = 'Gehirnerschütterung', steps = { 'pills' }, rest = 180, self = 1200, level = 2 },
    bruise = { label = 'Prellung', steps = { 'pills' }, self = 180, level = 1 },
}
Config.BleedMax = 7         -- mehr Leben je 10 Sekunden verliert niemand
Config.PainSeconds = 300    -- so lange spürt man nach einer Schmerztablette nichts

-- Verlorenes Leben (von 100), ab dem ein Stoß einen Bruch oder eine Gehirnerschütterung gibt
Config.Hard = { blunt = 22, fall = 15, vehicle = 18 }
Config.Light = 5            -- darunter passiert nichts

-- Aufnahme im Krankenhaus: behandelt alles, aber nur, wenn kein Rettungsdienst im Dienst ist.
Config.Reception = {
    price = 400, seconds = 10, reach = 1.7, -- die Tür zur Umkleide ist gleich daneben
   
    places = { { x = 295.6, y = -583.0, z = 43.2 }, { x = 1839.6, y = 3672.9, z = 34.28 }, { x = -247.8, y = 6331.5, z = 32.43 } },
}
