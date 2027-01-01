Config = {}

Config.MaxWeight = 70000    -- Gramm, zählt alles am Körper
Config.PocketSlots = 6      -- Hosentaschen
Config.KeySlots = 10        -- Schlüsselbund, wächst von selbst um 10 Plätze, wenn er voll ist
Config.HandItems = 1        -- so viele große Dinge (Pakete) trägt man in den Händen, belegt einen Platz in den Hosentaschen
Config.PocketHandguns = 1   -- so viele Handfeuerwaffen passen in die Hosentaschen
Config.QuickSlots = 6       -- Schnellzugriff, Tasten 1 bis 6

-- Ein neuer Charakter kommt damit an. Portemonnaie, Ausweis und Kleidung bekommt jeder von selbst.
Config.StartItems = {
    { 'backpack', 1 },
    { 'phone', 1 },
    { 'water', 2 },
    { 'sandwich', 2 },
}

-- Abgelegtes am Boden
Config.DropMinutes = 30     -- danach verschwindet es
Config.DropModel = 'prop_med_bag_01b'

-- Tod: Wer im Krankenhaus aufwacht, behält Persönliches (personal = true in items.lua),
-- das Portemonnaie samt Inhalt und die Kleidung. Der Rest bleibt am Ort des Todes liegen.
Config.LoseItemsOnDeath = true

-- Hunger und Durst: Minuten von ganz satt bis ganz leer
Config.HungerMinutes = 150
Config.ThirstMinutes = 110
Config.StarvingDamage = 5   -- Lebenspunkte je Minute bei leerem Balken, tötet nicht
