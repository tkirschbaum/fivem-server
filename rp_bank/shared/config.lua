Config = {}

Config.AtmDailyLimit = 20000    -- so viel gibt es am Automaten pro Tag und Konto
Config.CardPrice = 100          -- Ersatzkarte, die erste ist kostenlos
Config.PinAttempts = 3          -- danach ist die Karte gesperrt, bis der Besitzer in der Filiale eine PIN festlegt
Config.ContactlessLimit = 100   -- bis zu diesem Betrag zahlt die Karte im Laden ohne PIN
Config.HistoryCount = 50        -- so viele Buchungen zeigt die Filiale

-- Filialen: hier steht man am Schalter
Config.Branches = {
    { label = 'Fleeca Bank', x = 149.9, y = -1040.46, z = 29.37 },         -- Legion Square
    { label = 'Fleeca Bank', x = 314.19, y = -278.62, z = 54.17 },         -- Hawick Avenue
    { label = 'Fleeca Bank', x = -351.53, y = -49.53, z = 49.04 },         -- Burton
    { label = 'Fleeca Bank', x = -1212.98, y = -330.84, z = 37.79 },       -- Boulevard Del Perro
    { label = 'Fleeca Bank', x = -2962.58, y = 482.63, z = 15.7 },         -- Great Ocean Highway
    { label = 'Fleeca Bank', x = 1175.06, y = 2706.64, z = 38.09 },        -- Route 68
    { label = 'Pacific Standard Bank', x = 241.73, y = 220.71, z = 106.29 },
    { label = 'Blaine County Savings Bank', x = -112.2, y = 6469.3, z = 31.63 },
}

Config.AtmModels = { 'prop_atm_01', 'prop_atm_02', 'prop_atm_03', 'prop_fleeca_atm' }
