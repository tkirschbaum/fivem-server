-- Welches Handy welche Nummer hat und wer es gerade bei sich trägt.
-- Zum Item gehört meta { number, device }. Nur wenn device zur Nummer passt, ist das Handy gültig:
-- Zieht die Nummer auf ein neues Handy um, bekommt sie ein neues device und das alte ist gesperrt.
Phones = {
    holders = {}, -- [Nummer] = src
    held = {},    -- [src] = { [Nummer] = Item-ID }
}
local int = DB.int
local cache = {}   -- [Nummer] = Zeile aus der Datenbank. Nur dieses Skript ändert sie.
local loading = {}

local function deviceId()
    local parts = {}
    for i = 1, 4 do parts[i] = ('%04x'):format(math.random(0, 0xffff)) end
    return ('%x-%s'):format(os.time(), table.concat(parts))
end

local DEFAULTS = { wallpaper = 1, ringtone = 1, volume = 60, silent = false, hideNumber = false, size = 100, case = 1 }

-- Liefert die Zeile oder false, 'number_unknown' / 'database_error'
function Phones.get(number)
    number = int(number)
    if not number then return false, 'number_unknown' end
    while loading[number] do Wait(10) end
    if cache[number] then return cache[number] end
    loading[number] = true
    local ok, row = DB.single([[SELECT p.number, p.device, p.character_id, p.code IS NOT NULL AS has_code, p.settings, p.seen_call,
        CONCAT(c.firstname, ' ', c.lastname) AS owner FROM phones p JOIN characters c ON c.id = p.character_id WHERE p.number = ?]], { number })
    loading[number] = nil
    if not ok then return false, 'database_error' end
    if not row then return false, 'number_unknown' end
    local settings = json.decode(row.settings or '{}') or {}
    for key, value in pairs(DEFAULTS) do if settings[key] == nil then settings[key] = value end end
    cache[number] = {
        number = number, device = row.device, characterId = int(row.character_id), owner = row.owner,
        hasCode = int(row.has_code) == 1, settings = settings, seenCall = int(row.seen_call) or 0, failed = 0, lockedUntil = 0,
    }
    return cache[number]
end

function Phones.ofCharacter(characterId)
    local ok, rows = DB.query('SELECT number FROM phones WHERE character_id = ? ORDER BY created_at DESC, number', { characterId })
    if not ok then return false, 'database_error' end
    local numbers = {}
    for i, row in ipairs(rows) do numbers[i] = int(row.number) end
    return numbers
end

local function itemById(src, id)
    for _, item in ipairs(exports.rp_inventory:GetItems(src, 'phone') or {}) do if item.id == id then return item end end
end

-- Neue Nummer für ein Handy, das noch keine hat
function Phones.register(src, itemId, characterId)
    local device = deviceId()
    for _ = 1, 20 do -- die Nummer kann schon vergeben sein
        local number = math.random(100000, 999999)
        local ok, added = DB.update('INSERT IGNORE INTO phones (number, device, character_id) VALUES (?, ?, ?)', { number, device, characterId })
        if not ok then return false, 'database_error' end
        if int(added) == 1 then
            local item = itemById(src, itemId)
            if not item or item.meta.number then return false, 'no_phone' end
            exports.rp_inventory:SetItemMeta(src, itemId, { number = number, device = device })
            return number
        end
    end
    return false, 'database_error'
end

-- Holt eine eigene Nummer mit allen Daten auf ein neues Handy
function Phones.takeOver(src, itemId, characterId, number)
    local phone, err = Phones.get(number)
    if not phone then return false, err end
    if phone.characterId ~= characterId then return false, 'number_unknown' end
    local device, old = deviceId(), phone.device
    if not DB.update('UPDATE phones SET device = ?, code = NULL WHERE number = ?', { device, phone.number }) then return false, 'database_error' end
    phone.device, phone.hasCode, phone.failed, phone.lockedUntil = device, false, 0, 0
    local item = itemById(src, itemId)
    if not item or item.meta.number then
        -- Das neue Handy ist weg: Das alte bleibt gültig, wenn die Datenbank mitspielt.
        if DB.update('UPDATE phones SET device = ? WHERE number = ?', { old, phone.number }) then phone.device = old end
        return false, 'no_phone'
    end
    local holder = Phones.holders[phone.number] -- vorher merken, SetItemMeta meldet sofort den neuen
    exports.rp_inventory:SetItemMeta(src, itemId, { number = phone.number, device = device })
    if holder then Phones.check(holder, true) end
    return phone.number
end

-- Nummer eines gültigen Handys, das der Spieler gerade dabeihat, das eigene zuerst, sonst false
function Phones.ofPlayer(src)
    local character = Core.GetCharacter(src)
    local found = false
    for number in pairs(Phones.held[src] or {}) do
        local phone = Phones.get(number)
        if phone and character and phone.characterId == character.id then return number end
        found = found or number
    end
    return found
end

-- Wer hat was dabei -------------------------------------------------------------

local seen, running, again = {}, {}, {}

local function scan(src, force)
    local items = exports.rp_inventory:GetItems(src, 'phone')
    local character = Core.GetCharacter(src)
    if not items or not character then return end
    table.sort(items, function(a, b) return a.id < b.id end)
    local parts = {}
    for i, item in ipairs(items) do parts[i] = item.id .. ':' .. tostring(item.meta.device) end
    local signature = table.concat(parts, ' ')
    if not force and seen[src] == signature then return end

    -- Das erste Handy eines Charakters bekommt seine Nummer von selbst.
    for _, item in ipairs(items) do
        if not item.meta.number then
            local numbers = Phones.ofCharacter(character.id)
            if not numbers then return end -- beim nächsten Mal wieder versuchen
            if #numbers == 0 then
                Phones.register(src, item.id, character.id)
                again[src] = true
            end
            break
        end
    end

    local now = {}
    for _, item in ipairs(items) do
        if item.meta.number then
            local phone, err = Phones.get(item.meta.number)
            if err == 'database_error' then return end
            if phone and phone.device == item.meta.device then now[phone.number] = item.id end
        end
    end
    local current = Core.GetCharacter(src)
    if not current or current.id ~= character.id then return end -- in der Wartezeit abgemeldet
    seen[src] = signature
    local before = Phones.held[src] or {}
    Phones.held[src] = now
    for number in pairs(before) do
        if not now[number] then
            if Phones.holders[number] == src then Phones.holders[number] = nil end
            TriggerEvent('rp_phone:internal:lost', src, number)
        end
    end
    for number in pairs(now) do
        local other = Phones.holders[number]
        Phones.holders[number] = src
        if other and other ~= src then Phones.check(other, true) end -- Handy weitergegeben
    end
end

function Phones.check(src, force)
    if running[src] then again[src] = true return end
    running[src] = true
    CreateThread(function()
        while not DB.ready do Wait(200) end
        repeat
            again[src] = nil
            local ok, err = pcall(scan, src, force)
            if not ok then print('^1[rp_phone] ' .. tostring(err) .. '^7') end
            force = false
        until not again[src]
        running[src] = nil
    end)
end

function Phones.forget(src)
    for number in pairs(Phones.held[src] or {}) do if Phones.holders[number] == src then Phones.holders[number] = nil end end
    Phones.held[src], seen[src] = nil, nil
end

-- Code und Einstellungen -----------------------------------------------------------

function Phones.validCode(code) return type(code) == 'string' and code:match('^%d%d%d%d$') ~= nil end

function Phones.checkCode(phone, code)
    if os.time() < phone.lockedUntil then return false, 'code_locked' end
    if not Phones.validCode(code) then return false, 'wrong_code' end
    -- Der Versuch zählt, bevor das Ergebnis da ist, sonst ließe sich gleichzeitig raten.
    phone.failed = phone.failed + 1
    if phone.failed >= Config.CodeAttempts then phone.failed, phone.lockedUntil = 0, os.time() + Config.CodeLockSeconds end
    local ok, right = DB.scalar("SELECT code = SHA2(CONCAT(number, ':', ?), 256) FROM phones WHERE number = ?", { code, phone.number })
    if not ok then return false, 'database_error' end
    if int(right) == 1 then
        phone.failed, phone.lockedUntil = 0, 0
        return true
    end
    return false, os.time() < phone.lockedUntil and 'code_locked' or 'wrong_code'
end

-- code = nil schaltet die Sperre ab
function Phones.setCode(phone, code)
    local ok
    if code then ok = DB.update("UPDATE phones SET code = SHA2(CONCAT(number, ':', ?), 256) WHERE number = ?", { code, phone.number })
    else ok = DB.update('UPDATE phones SET code = NULL WHERE number = ?', { phone.number }) end
    if not ok then return false, 'database_error' end
    phone.hasCode = code ~= nil
    return true
end

local RANGES = { wallpaper = { 1, 9 }, ringtone = { 1, 6 }, volume = { 0, 100 }, size = { 80, 115 }, case = { 1, 5 } }

function Phones.saveSettings(phone, changes)
    local next_ = {}
    for key, value in pairs(phone.settings) do next_[key] = value end
    for key, value in pairs(changes) do
        local range = RANGES[key]
        if range then
            value = int(value)
            if not value or value < range[1] or value > range[2] then return false, 'invalid_data' end
        elseif type(DEFAULTS[key]) ~= 'boolean' or type(value) ~= 'boolean' then
            return false, 'invalid_data'
        end
        next_[key] = value
    end
    if not DB.update('UPDATE phones SET settings = ? WHERE number = ?', { json.encode(next_), phone.number }) then return false, 'database_error' end
    phone.settings = next_
    return true
end
