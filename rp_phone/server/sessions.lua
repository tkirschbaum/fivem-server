-- Ein Spieler hat sein Handy in der Hand. Jede Anfrage prüft: Handy noch da? Entsperrt?
Sessions = {}
local open = {}  -- [src] = { number, unlocked, bank }
local busy = {}

function Sessions.get(src) return open[src] end
function Sessions.set(src, session) open[src] = session end

-- Darf dieser Spieler gerade lesen, was auf dem Handy steht?
function Sessions.canRead(src, phone)
    if not phone.hasCode then return true end
    local session = open[src]
    if session and session.number == phone.number and session.unlocked then return true end
    local character = Core.GetCharacter(src)
    return Config.OwnerNeedsNoCode and character ~= false and character ~= nil and character.id == phone.characterId
end

-- level: 'none' braucht nur einen Charakter, 'open' ein geöffnetes Handy, 'unlocked' ein entsperrtes, 'bank' die PIN
-- fn(src, data, phone, session, character)
function Sessions.on(name, level, fn)
    Core.RegisterCallback('rp_phone:' .. name, function(src, data)
        if not DB.ready then return false, 'not_ready' end
        local character = Core.GetCharacter(src)
        if not character then return false, 'no_character' end
        local phone
        local session = open[src]
        if level ~= 'none' then
            if not session or not (Phones.held[src] or {})[session.number] then return false, 'no_phone' end
            local err
            phone, err = Phones.get(session.number)
            if not phone then return false, err end
            if level ~= 'open' and not session.unlocked then return false, 'locked' end
            if level == 'bank' and not session.bank then return false, 'bank_locked' end
        end
        local key = src .. ':' .. name
        if busy[key] then return false, 'busy' end
        busy[key] = true
        local result = table.pack(pcall(fn, src, type(data) == 'table' and data or {}, phone, session, character))
        busy[key] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end

function Sessions.close(src) open[src] = nil end
