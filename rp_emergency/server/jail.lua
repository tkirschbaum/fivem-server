-- Gefängnis. Die Zeit zählt nur im Spiel und steht in der Datenbank.
Jail = { all = {} } -- [src] = { characterId, seconds, reason, cell, saved }
local STEP = 5

function Jail.of(src) return Jail.all[src] end

local function save(entry) return DB.run('update', 'UPDATE police_jail SET seconds = ? WHERE character_id = ?', { math.max(1, entry.seconds), entry.characterId }) end
local function send(src, entry) TriggerClientEvent('rp_emergency:client:jail', src, { cell = Config.Jail.cells[entry.cell], seconds = entry.seconds, reason = entry.reason }) end

-- Wer schon in einer Zelle steht, bleibt dort. Sonst die leerste.
local function freeCell()
    local used, best = {}, 1
    for _, entry in pairs(Jail.all) do used[entry.cell] = (used[entry.cell] or 0) + 1 end
    for index in ipairs(Config.Jail.cells) do if (used[index] or 0) < (used[best] or 0) then best = index end end
    return best
end

local function enter(src, characterId, seconds, reason)
    Jail.all[src] = { characterId = characterId, seconds = seconds, reason = reason, cell = Cells.at(src) or freeCell(), saved = seconds }
    Cells.set(Jail.all[src].cell, true)
    send(src, Jail.all[src])
end

function Jail.start(src, minutes, reason)
    local characterId = CharacterId(src)
    local ok = characterId and DB.run('query', 'INSERT INTO police_jail (character_id, seconds, reason) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE seconds = VALUES(seconds), reason = VALUES(reason)', { characterId, minutes * 60, reason })
    if not ok then return false, 'database_error' end
    if CharacterId(src) == characterId then enter(src, characterId, minutes * 60, reason) end
    return true
end

function Jail.finish(src)
    local entry = Jail.all[src]
    if not entry then return false, 'not_jailed' end
    Jail.all[src] = nil
    Cells.release(entry.cell)
    TriggerClientEvent('rp_emergency:client:jail', src, false)
    DB.run('update', 'DELETE FROM police_jail WHERE character_id = ?', { entry.characterId })
    Notice(src, 'Du bist wieder frei.')
    return true
end

-- Nach dem Spawn: Wer noch Zeit offen hat, sitzt weiter.
function Jail.resume(src, characterId)
    local ok, row = DB.run('single', 'SELECT seconds, reason FROM police_jail WHERE character_id = ?', { characterId })
    if ok and row and CharacterId(src) == characterId and not Jail.all[src] then enter(src, characterId, tonumber(row.seconds), row.reason) end
end

function Jail.leave(src)
    local entry = Jail.all[src]
    if not entry then return end
    Jail.all[src] = nil
    Cells.release(entry.cell)
    CreateThread(function() save(entry) end)
end

CreateThread(function()
    while true do
        Wait(STEP * 1000)
        local done = {}
        for src, entry in pairs(Jail.all) do
            entry.seconds = entry.seconds - STEP
            if entry.seconds <= 0 then
                done[#done + 1] = src
            else
                -- Ausgebüxt oder im Krankenhaus aufgewacht: zurück in die Zelle
                if not IsDown(src) and not Near(src, Config.Jail.cells[entry.cell], Config.Jail.radius + 12.0) then send(src, entry) end
                if entry.saved - entry.seconds >= 60 then
                    entry.saved = entry.seconds
                    CreateThread(function() save(entry) end)
                end
            end
        end
        for _, src in ipairs(done) do Jail.finish(src) end
    end
end)
