-- Achtung: Diese Datei ist auch auf dem Client lesbar. Keine Passwörter eintragen.
Config = {
    Debug = false,

    -- Charaktere
    MaxCharacters = 3,          -- Charaktere pro Spieler
    NameMinLength = 2,
    NameMaxLength = 20,
    MinAge = 18,
    MaxAge = 90,

    -- Startguthaben eines neuen Charakters (ganze Dollar)
    StartMoney = { cash = 500, bank = 5000 },

    -- Höchstbetrag pro Konto und pro Buchung
    MaxMoney = 999999999999,

    -- Speichern von Position und Metadaten. Geld wird immer sofort gespeichert.
    AutosaveMinutes = 5,
    PositionUpdateSeconds = 10,

    -- Spielwelt: false = aus, true = normal wie in GTA
    World = {
        Cops = false,           -- Fahndungssterne, NPC-Polizei und NPC-Rettungskräfte
        Peds = false,           -- Passanten und Tiere
        Traffic = false,        -- fahrende NPC-Autos und Boote
        ParkedCars = true,      -- geparkte Autos am Straßenrand
    },
}
