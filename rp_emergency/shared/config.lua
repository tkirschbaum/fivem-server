Config = {}

-- Beide Berufe. locker = Umkleide, armory = Waffenkammer, desk = Dienstwagen ausleihen (fehlt eins davon, gibt es alles am Spind),
-- room = Räume, die man durch eine Tür betritt (fehlt der Innenraum im Spiel, gelten die Orte aus outside),
-- office = Chefbüro (rp_jobs), garage = hier gibt man den Dienstwagen ab, spots = hier steht ein neuer. Ausrüstung mit loan gehört dem Staat und geht bei Dienstende zurück.
Config.Departments = {
    police = {
        label = 'Polizei',
        service = { number = 911, label = 'Polizei' },
        accepted = 'Eine Streife ist unterwegs.',
        blip = { sprite = 60, colour = 29, label = 'Polizeiwache' },
        account = true, -- Firmenkasse, hier landen die Bußgelder
        bill = { item = 'police_ticket', prefix = 'SZ', word = 'Strafzettel', max = 25000, iban = 10000911, name = 'Polizei Los Santos' }, -- iban muss unter 20000000 liegen
        payouts = { 'Geiselnahme', 'Sondereinsatz' }, -- nur dafür gibt es Geld aus der Kasse, immer mit Begründung. Auszahlen darf der ranghöchste Polizist im Dienst.
        locker = { x = 452.6, y = -992.8, z = 30.69 },
        armoryLabel = 'Waffenkammer',
        armory = { x = 451.7, y = -980.1, z = 30.69 },
        desk = { x = 454.6, y = -1017.4, z = 28.4 },
        office = { x = 448.4, y = -973.2, z = 30.69 },
        garage = { x = 446.0, y = -1020.5, z = 28.4, radius = 16.0 },
        spots = {
            { x = 438.4, y = -1018.3, z = 27.7, h = 90.0 }, { x = 441.0, y = -1024.2, z = 28.3, h = 90.0 },
            { x = 453.5, y = -1022.2, z = 28.0, h = 90.0 }, { x = 450.9, y = -1016.5, z = 28.1, h = 90.0 },
        },
        plate = 'LSPD',
        store = { label = 'Asservatenkammer', slots = 100, maxWeight = 1000000 },
        -- wage je Stunde im Dienst, zahlt der Staat
        grades = {
            { label = 'Anwärter', wage = 2400 },
            { label = 'Officer', wage = 2800 },
            { label = 'Sergeant', wage = 3200, rights = { 'license' } },
            { label = 'Lieutenant', wage = 3600, rights = { 'license', 'hire' } },
            { label = 'Chief', wage = 4000, rights = { 'license', 'hire', 'funds' } },
        },
        equipment = {
            { item = 'handcuffs', count = 1, loan = true }, { item = 'weapon_stungun', count = 1, loan = true }, { item = 'weapon_flashlight', count = 1, loan = true },
            { item = 'weapon_combatpistol', count = 1, loan = true }, { item = 'ammo_9mm', count = 60 }, { item = 'vest', count = 1, loan = true }, { item = 'weapon_belt', count = 1 },
            { item = 'bandage', count = 3 }, { item = 'weapon_pumpshotgun', count = 1, loan = true, rank = 3 }, { item = 'ammo_shotgun', count = 24, rank = 3 },
            { item = 'weapon_carbinerifle', count = 1, loan = true, rank = 4 }, { item = 'ammo_rifle', count = 60, rank = 4 },
        },
        vehicles = {
            { model = 'police', label = 'Streifenwagen', rank = 1 }, { model = 'policet', label = 'Gefangenentransporter', rank = 1 },
            { model = 'policeb', label = 'Motorrad', rank = 2, type = 'bike' }, { model = 'police2', label = 'Streifenwagen Buffalo', rank = 2 },
            { model = 'police3', label = 'Interceptor', rank = 3 }, { model = 'police4', label = 'Zivilwagen', rank = 4 },
        },
        -- Nummer des Kleidungsteils in GTA: { Komponente, Form, Farbe }
        uniform = {
            male = { { 11, 55, 0 }, { 8, 58, 0 }, { 3, 41, 0 }, { 4, 25, 0 }, { 6, 25, 0 } },
            female = { { 11, 48, 0 }, { 8, 35, 0 }, { 3, 44, 0 }, { 4, 34, 0 }, { 6, 27, 0 } },
        },
    },
    medic = {
        label = 'Rettungsdienst',
        account = true, -- hier landen bezahlte Rechnungen
        payouts = { 'Medizinisches Material', 'Sondereinsatz' },
        bill = { item = 'medical_bill', prefix = 'RE', word = 'Rechnung', max = 5000, iban = 10000912, name = 'Krankenhaus Los Santos' },
        service = { number = 912, label = 'Rettungsdienst' },
        accepted = 'Ein Rettungswagen ist unterwegs.',
        blip = { sprite = 61, colour = 1, label = 'Krankenhaus' },
        room = {
            ipl = 'Coroner_Int_on', -- Innenraum aus dem Spiel selbst
            door = { x = 298.6, y = -584.4, z = 43.26, h = 70.0 },
            inside = { x = 272.8, y = -1358.8, z = 24.54, h = 140.0 },
            outside = { locker = { x = 298.6, y = -584.4, z = 43.26 }, armory = { x = 301.8, y = -585.6, z = 43.26 } },
        },
        armoryLabel = 'Materialraum',
        locker = { x = 270.5, y = -1363.0, z = 24.54 },
        armory = { x = 275.4, y = -1361.1, z = 24.54 },
        desk = { x = 299.3, y = -577.8, z = 43.2 },
        office = { x = 296.5, y = -579.5, z = 43.2 },
        garage = { x = 294.58, y = -574.76, z = 43.18, radius = 12.0 },
        spots = { { x = 294.58, y = -574.76, z = 43.18, h = 35.8 } },
        plate = 'LSMD',
        grades = {
            { label = 'Azubi', wage = 2400 },
            { label = 'Sanitäter', wage = 2800 },
            { label = 'Notfallsanitäter', wage = 3200 },
            { label = 'Notarzt', wage = 3600, rights = { 'hire' } },
            { label = 'Chefarzt', wage = 4000, rights = { 'hire', 'funds' } },
        },
        equipment = {
            { item = 'medkit', count = 4, loan = true }, { item = 'bandage', count = 10 }, { item = 'forceps', count = 1, loan = true }, { item = 'suture_kit', count = 5, loan = true },
            { item = 'splint', count = 5, loan = true }, { item = 'burn_gel', count = 5, loan = true }, { item = 'painkillers', count = 5, loan = true }, { item = 'weapon_flashlight', count = 1, loan = true },
        },
        vehicles = { { model = 'ambulance', label = 'Rettungswagen', rank = 1 } },
        uniform = {
            male = { { 11, 250, 0 }, { 8, 129, 0 }, { 3, 85, 0 }, { 4, 96, 0 }, { 6, 54, 0 }, { 7, 127, 0 }, { 10, 58, 0 } },
            female = { { 11, 258, 0 }, { 8, 159, 0 }, { 3, 109, 0 }, { 4, 99, 0 }, { 6, 55, 0 }, { 7, 97, 0 }, { 10, 66, 0 } },
        },
    },
}

Config.Reach = 3.5              -- so nah muss man an einer Person stehen
Config.RestockMinutes = 5       -- so oft gibt es dasselbe Stück Ausrüstung
Config.VehicleIdleMinutes = 60  -- danach verschwindet ein herrenloser Dienstwagen

-- Der Strafkatalog steht in shared/laws.lua.

-- Rechnungen des Rettungsdienstes: Vorschläge, der Medic darf den Betrag ändern
Config.Treatments = {
    { label = 'Erste Hilfe', fine = 150 }, { label = 'Wiederbelebung', fine = 600 }, { label = 'Schusswunde behandelt', fine = 800 }, { label = 'Schnittwunde genäht', fine = 300 },
    { label = 'Knochenbruch geschient', fine = 500 }, { label = 'Verbrennung versorgt', fine = 250 }, { label = 'Transport ins Krankenhaus', fine = 200 },
}
Config.TicketMaxDays = 14       -- längste Zahlungsfrist in echten Tagen, auch für Rechnungen
Config.MaxJailMinutes = 60      -- echte Minuten, zählen nur im Spiel
Config.ImpoundFees = { 250, 500, 1000 }

-- Karte im Polizeicomputer: die sechs Kacheln der Spielkarte, left und top = Ecke links oben in der Welt
Config.Map = { left = -4140.0, top = 8400.0, tile = 4500.0, columns = 2, rows = 3, dict = 'minimap_%d_%d' } -- Zeile, Spalte

-- Digitale Schilder über der Autobahn. x, y = ungefährer Ort, das Spiel sucht dort die nächste Autobahnspur in Richtung h (0 Norden, 90 Westen).
-- Je Ort zwei Schilder: eins in Richtung h (names[1]) und eins für die Gegenrichtung (names[2]).
Config.Signs = {
    distance = 300.0,           -- ab hier wird ein Schild gezeichnet
    places = {
        { id = 'senora_mitte', label = 'Senora Fwy, Sandy Shores', x = 2871.8, y = 3540.6, z = 53.1, h = 326.0, names = { 'Richtung Norden', 'Richtung Süden' } },
        { id = 'senora_nord', label = 'Senora Fwy, Paleto Bay', x = 1701.0, y = 6395.0, z = 32.0, h = 245.0, names = { 'Richtung Osten', 'Richtung Westen' } },
        { id = 'palomino', label = 'Palomino Fwy, Tataviam', x = 2442.2, y = -134.6, z = 88.8, h = 344.0, names = { 'Richtung Norden', 'Richtung Süden' } },
        { id = 'palomino_sued', label = 'Palomino Fwy, El Burro Heights', x = 1584.9, y = -993.5, z = 59.4, h = 280.0, names = { 'Richtung Osten', 'Richtung Westen' } },
        { id = 'ls_fwy', label = 'Los Santos Fwy, Vinewood', x = 981.0, y = 407.4, z = 92.2, h = 324.0, names = { 'Richtung Norden', 'Richtung Süden' } },
        { id = 'olympic', label = 'Olympic Fwy, Innenstadt', x = 250.0, y = -510.0, z = 34.0, h = 270.0, names = { 'Richtung Osten', 'Richtung Westen' } },
        { id = 'del_perro', label = 'Del Perro Fwy, Del Perro', x = -1250.0, y = -640.0, z = 26.0, h = 270.0, names = { 'Richtung Osten', 'Richtung Westen' } },
        { id = 'la_puerta', label = 'La Puerta Fwy, La Puerta', x = -430.0, y = -1300.0, z = 30.0, h = 0.0, names = { 'Richtung Norden', 'Richtung Süden' } },
    },
    symbols = { none = true, warn = true, closed = true, ['30'] = true, ['60'] = true, ['80'] = true, ['100'] = true },
    lines = 3, letters = 18,    -- so viel passt auf ein Schild
}
Config.PanicSeconds = 180       -- so lange sehen die Kollegen den Standort nach dem Panikknopf

Config.Jail = {
    reach = 60.0,               -- so nah muss man an der Wache sein, um jemanden einzusperren
    radius = 3.2,               -- weiter kommt man in der Zelle nicht
    doorReach = 1.8,            -- so nah an der Zellentür kann die Polizei auf- und abschließen
    cells = { -- door = Mitte der Gittertür
        { x = 459.7, y = -994.3, z = 24.91, h = 270.0, door = { x = 461.81, y = -993.76, z = 25.06 } },
        { x = 459.7, y = -998.0, z = 24.91, h = 270.0, door = { x = 461.81, y = -998.31, z = 25.06 } },
        { x = 459.7, y = -1001.6, z = 24.91, h = 270.0, door = { x = 461.81, y = -1001.95, z = 25.06 } },
    },
    release = { x = 428.2, y = -981.0, z = 30.71, h = 90.0 },
}

-- Bewusstlos: Sekunden, bis man selbst im Krankenhaus aufwachen kann
Config.Down = {
    withMedics = 300,
    alone = 20,                 -- niemand vom Rettungsdienst da
    reviveHealth = 150,         -- 101 bis 200
    reviveSeconds = 8,
    healSeconds = 5,
}
