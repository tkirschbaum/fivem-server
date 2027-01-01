Util = {}

local PREFIX = '^5[rp_core]^7 '

function Util.info(msg, ...) print(PREFIX .. msg:format(...)) end
function Util.warn(msg, ...) print(PREFIX .. '^3' .. msg:format(...) .. '^7') end
function Util.error(msg, ...) print(PREFIX .. '^1' .. msg:format(...) .. '^7') end
function Util.debug(msg, ...) if Config.Debug then Util.info(msg, ...) end end

function Util.trim(s) return (s:gsub('^%s+', ''):gsub('%s+$', '')) end

-- Führt fn so aus, dass pro Schlüssel immer nur ein Ablauf gleichzeitig läuft.
local locks = {}
function Util.withLock(key, fn)
    while locks[key] do Wait(10) end
    locks[key] = true
    local result = table.pack(pcall(fn))
    locks[key] = nil
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end

-- Spielernamen können ungültiges UTF-8 enthalten, das die Datenbank ablehnt.
function Util.cleanPlayerName(name)
    name = tostring(name or 'Unbekannt')
    if not utf8.len(name) then name = name:gsub('[\128-\255]', '') end
    if utf8.len(name) > 64 then name = name:sub(1, utf8.offset(name, 65) - 1) end
    return name
end

local function isLetter(c)
    return (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
        or (c >= 0xC0 and c <= 0x24F and c ~= 0xD7 and c ~= 0xF7)
end

-- Liefert den bereinigten Namen oder nil.
function Util.validateCharacterName(name)
    if type(name) ~= 'string' or #name > 200 then return nil end
    name = Util.trim(name):gsub('%s+', ' ')
    local length = utf8.len(name)
    if not length or length < Config.NameMinLength or length > Config.NameMaxLength then return nil end
    local lastWasLetter = false
    for _, c in utf8.codes(name) do
        if isLetter(c) then
            lastWasLetter = true
        elseif (c == 32 or c == 39 or c == 45) and lastWasLetter then -- Leerzeichen ' -
            lastWasLetter = false
        else
            return nil
        end
    end
    return lastWasLetter and name or nil
end

local DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

-- Erwartet JJJJ-MM-TT und prüft Kalender und Alter.
function Util.validateBirthdate(value)
    if type(value) ~= 'string' then return nil end
    local y, m, d = value:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
    if not y then return nil end
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if m < 1 or m > 12 then return nil end
    local leap = (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
    local maxDay = (m == 2 and leap) and 29 or DAYS[m]
    if d < 1 or d > maxDay then return nil end

    local now = os.date('*t')
    local age = now.year - y
    if now.month < m or (now.month == m and now.day < d) then age = age - 1 end
    if age < Config.MinAge or age > Config.MaxAge then return nil end
    return value
end
