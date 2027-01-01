Config = {}

Config.Label = 'Autohaus Innenstadt'
Config.Desk = { x = -33.7, y = -1102.0, z = 26.42, h = 70.0 }       -- hier öffnet man das Menü
Config.Showroom = { x = -47.5, y = -1097.2, z = 25.9, h = 200.0 }   -- hier steht das Ausstellungsfahrzeug
Config.Delivery = {                                                 -- hier steht das gekaufte Fahrzeug
    { x = -28.6, y = -1085.6, z = 26.0, h = 330.0 },
    { x = -56.79, y = -1109.85, z = 26.43, h = 71.5 },
}

Config.TestSeconds = 90
Config.TestSpawn = { x = -56.79, y = -1109.85, z = 26.43, h = 71.5 }

-- Rückkauf: Anteil am Neupreis. Bei Totalschaden bleibt davon noch SellWorst übrig.
Config.SellShare = 0.5
Config.SellWorst = 0.4
Config.SellReach = 60.0 -- so nah muss das Fahrzeug am Autohaus stehen

-- id = Farbnummer im Spiel, hex = nur für die Anzeige im Menü
Config.Colours = {
    { id = 111, label = 'Weiß', hex = '#f5f5f0' }, { id = 4, label = 'Silber', hex = '#999da0' }, { id = 1, label = 'Graphit', hex = '#3a3d43' },
    { id = 0, label = 'Schwarz', hex = '#08090b' }, { id = 27, label = 'Rot', hex = '#c00e1a' }, { id = 34, label = 'Weinrot', hex = '#5a1524' },
    { id = 38, label = 'Orange', hex = '#f78616' }, { id = 88, label = 'Gelb', hex = '#ffcf20' }, { id = 53, label = 'Grün', hex = '#155c2d' },
    { id = 64, label = 'Blau', hex = '#47578f' }, { id = 70, label = 'Hellblau', hex = '#0b9cf1' }, { id = 135, label = 'Pink', hex = '#f21f99' },
}
