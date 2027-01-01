-- Straße, auf der sich der Spieler gerade befindet, und ihr Tempolimit
Road = { street = nil, limit = nil }

local CITY = -289320599 & 0xFFFFFFFF -- Kartenteil Los Santos, der Rest ist Umland
local OFF_ROAD = 1

local function limitFor(street, coords)
    local limits = Config.Limits
    local inCity = GetHashOfMapAreaAtCoords(coords.x, coords.y, coords.z) & 0xFFFFFFFF == CITY
    if Config.StreetLimits[street] then return Config.StreetLimits[street] end
    if street:find('Fwy') or street:find('Freeway') then return inCity and limits.cityFreeway or limits.freeway end
    -- Der Great Ocean Hwy ist auch am Stadtrand und in Chumash eine Landstraße.
    if street:find('Hwy') or street:find('Highway') then return limits.country end
    if inCity or Config.Towns[GetNameOfZone(coords.x, coords.y, coords.z)] then return limits.town end
    local found, _, flags = GetVehicleNodeProperties(coords.x, coords.y, coords.z)
    if found and flags and flags & OFF_ROAD ~= 0 then return limits.track end
    return limits.country
end

local function read()
    local coords = GetEntityCoords(PlayerPedId())
    local street = GetStreetNameFromHashKey((GetStreetNameAtCoord(coords.x, coords.y, coords.z)))
    if not street or street == '' then return nil, nil end
    return street, limitFor(street, coords)
end

-- Unter Brücken und an Kreuzungen springt das Ergebnis kurz um.
-- Darum gilt ein neuer Wert erst, wenn er zweimal nacheinander kommt.
local lastStreet, lastLimit
function Road.update()
    local street, limit = read()
    if street == lastStreet and limit == lastLimit then Road.street, Road.limit = street, limit end
    lastStreet, lastLimit = street, limit
end
