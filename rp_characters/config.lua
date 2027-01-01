-- Höchstzahl der Charaktere, Alter und Startgeld stehen in rp_core/shared/config.lua.

-- Hier kommt ein neuer Charakter an (Flughafen Los Santos)
Config.NewSpawn = { x = -1037.87, y = -2737.98, z = 20.17, heading = 328.0 }

-- Hier steht der Charakter während der Auswahl
Config.Scene = {
    position = { x = -1037.87, y = -2737.98, z = 20.17, heading = 328.0 },
    hour = 10, -- Uhrzeit in der Auswahl, damit es dort immer hell ist
}

-- Körper je Geschlecht. Bei "divers" wählt der Spieler ihn in rp_appearance selbst.
Config.Models = {
    male = 'mp_m_freemode_01',
    female = 'mp_f_freemode_01',
    diverse = 'mp_m_freemode_01',
}

-- Einfacher Tod, wenn rp_emergency (Medic) nicht läuft: nach der Wartezeit geht es am nächsten Krankenhaus weiter
Config.RespawnSeconds = 10
Config.Hospitals = {
    { x = 298.6, y = -584.4, z = 43.26, heading = 70.0 },    -- Pillbox Hill
    { x = 1839.6, y = 3672.9, z = 34.28, heading = 210.0 },  -- Sandy Shores
    { x = -247.8, y = 6331.5, z = 32.43, heading = 225.0 },  -- Paleto Bay
}
