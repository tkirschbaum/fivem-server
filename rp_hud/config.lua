Config = {}

-- Ab diesem Wert (Prozent) wird ein Balken rot
Config.Critical = 20

-- Werte aus den Metadaten des Charakters. Ein Balken erscheint, sobald der Server den Wert setzt:
-- Core.SetMetadata(src, 'hunger', 80)
Config.Needs = { 'hunger', 'thirst' }

-- Tempolimits in km/h
Config.Limits = {
    freeway = 130,
    cityFreeway = 100, -- Autobahn innerhalb von Los Santos
    country = 100,
    track = 50, -- Feldwege
    town = 50,
}

-- Orte außerhalb von Los Santos, in denen das Stadtlimit gilt (Gebietskürzel von GTA)
Config.Towns = { SANDY = true, PALETO = true, GRAPES = true, HARMO = true }

-- Ausnahmen für einzelne Straßen, Name wie im HUD: ['Vinewood Blvd'] = 30
Config.StreetLimits = {}
