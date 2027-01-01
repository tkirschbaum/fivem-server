Config = {}

-- Reichweiten, Reihenfolge wie beim Umschalten. range ist die Einstellung für den Sprachchat:
-- Er überträgt ungefähr bis zum Dreifachen in Metern und wird bis dahin immer leiser.
Config.Modes = {
    { label = 'Flüstern', range = 1.0 }, -- etwa 3 m
    { label = 'Normal', range = 3.0 },   -- etwa 9 m
    { label = 'Rufen', range = 7.0 },    -- etwa 21 m
}
Config.DefaultMode = 2
Config.Key = 'F2'          -- umschalten, jeder Spieler kann die Taste in den FiveM-Einstellungen ändern
Config.CallVolume = 0.7    -- Lautstärke der anderen Seite am Telefon, 0.0 bis 1.0
