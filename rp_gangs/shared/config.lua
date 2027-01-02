Config = {}

Config.Command = 'fraktionen'   -- öffnet die Verwaltung auf dem Tablet, nur mit dem Recht command.fraktionen

Config.MaxMembers = 30
Config.MaxRanks = 8
Config.Reach = 2.5              -- so nah muss man an einem Ort stehen
Config.PersonReach = 3.0        -- so nah muss jemand beim Aufnehmen stehen
Config.OfferSeconds = 60        -- so lange gilt eine Einladung
Config.LogDays = 30             -- danach verschwinden Einträge aus Lagerbuch und Aktivitäten

Config.Stash = { slots = 80, maxWeight = 500000 }   -- Gewicht in Gramm
Config.Money = { 'cash', 'dirty_money' } -- diese Items zählen als Geld im Lager

-- Persönliche Spinde
Config.Locker = {
    slots = 20, maxWeight = 50000,
    item = 'lockpick',          -- damit bricht man sie auf
    breakChance = 0.5,          -- so oft bricht der Dietrich, wenn man abrutscht
    pins = 4,                   -- Stifte im Schloss
    minSeconds = 3,             -- schneller schafft es niemand ehrlich
    maxSeconds = 90,
    repair = 150,               -- neues Schloss, bar
}

-- Orte jeder Fraktion, der Admin legt sie im Spiel fest
Config.Places = {
    { kind = 'stash', label = 'Lager' },
    { kind = 'desk', label = 'Cheftisch' },
    { kind = 'lockers', label = 'Spinde' },
    { kind = 'control', label = 'Kontrollzentrum' },
}

-- Rechte, die der Chef je Rang vergibt. Der Chef selbst darf immer alles.
Config.Rights = {
    { id = 'stash', label = 'Lager öffnen' },
    { id = 'cash', label = 'Finanzen sehen und Geld aus dem Lager nehmen' },
    { id = 'logs', label = 'Lagerbuch lesen' },
    { id = 'invite', label = 'Leute aufnehmen' },
    { id = 'members', label = 'Ränge vergeben und Leute rauswerfen' },
    { id = 'war', label = 'Gebiete angreifen und einnehmen' },
}

-- Ränge einer neuen Fraktion, von unten nach oben. Der oberste ist der Chef.
Config.Ranks = {
    { label = 'Anwärter', rights = {} },
    { label = 'Mitglied', rights = { 'stash' } },
    { label = 'Vertrauter', rights = { 'stash', 'logs', 'invite' } },
    { label = 'Rechte Hand', rights = { 'stash', 'cash', 'logs', 'invite', 'members', 'war' } },
    { label = 'Chef', rights = {} },
}

Config.Colors = {
    { id = 'green', label = 'Grün', hex = '#3fa34d' },
    { id = 'purple', label = 'Lila', hex = '#8e4ec6' },
    { id = 'yellow', label = 'Gelb', hex = '#e0b62f' },
    { id = 'red', label = 'Rot', hex = '#d64545' },
    { id = 'blue', label = 'Blau', hex = '#3f7fe0' },
    { id = 'orange', label = 'Orange', hex = '#e07b2f' },
    { id = 'pink', label = 'Pink', hex = '#e05aa5' },
    { id = 'turquoise', label = 'Türkis', hex = '#2fb5ac' },
    { id = 'white', label = 'Weiß', hex = '#d9dde4' },
    { id = 'brown', label = 'Braun', hex = '#9a6a3f' },
}

-- Gebiete. Uhrzeiten nach der Uhr des Servers, volle Stunden.
Config.War = {
    announce = { 14, 18 },      -- in dieser Zeit kündigt man Angriffe an
    fight = { 18, 23 },         -- in dieser Zeit wird gekämpft
    step = 30,                  -- Abstand der wählbaren Uhrzeiten, Minuten
    prepare = 60,               -- so viel Zeit haben die Besitzer mindestens, Minuten
    minutes = 15,               -- so lange dauert ein Kampf
    attackers = 3,              -- so viele müssen zugleich im Gebiet sein, damit es zählt
    maxAreas = 5,               -- höchstens so viele Gebiete je Fraktion
    protectDays = 2,            -- Ruhe nach einem Kampf
    idleDays = 3,               -- ohne Mitglied im Gebiet wird es nach so vielen Tagen frei
    presence = 5,               -- so viele Minuten am Tag muss jemand da sein, dann kommt das Geld
    item = 'dirty_money',       -- damit zahlt ein Gebiet
}
Config.Labs = {
    { id = 'weed', label = 'Weed' },
    { id = 'meth', label = 'Meth' },
    { id = 'coke', label = 'Koks' },
    { id = 'money', label = 'Falschgeld' },
    { id = 'papers', label = 'Gefälschte Dokumente' },
}

-- Handy-App für Mitglieder: wer ist da, Gruppenchat unter Decknamen
Config.Chat = {
    length = 300,               -- Zeichen je Nachricht
    shown = 60,                 -- so viele alte Nachrichten zeigt die App, gespeichert bleiben sie Config.LogDays Tage
    pause = 700,                -- Abstand zwischen zwei Nachrichten, Millisekunden
    names = { 'Wolf', 'Falke', 'Rabe', 'Luchs', 'Viper', 'Fuchs', 'Kojote', 'Puma', 'Hai', 'Skorpion', 'Marder', 'Adler' }, -- dazu eine Zahl
}

-- Kacheln der Spielkarte
Config.Map = { left = -4140.0, top = 8400.0, tile = 4500.0, columns = 2, rows = 3, dict = 'minimap_%d_%d' } -- Zeile, Spalte
