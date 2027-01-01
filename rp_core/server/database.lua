-- Einzige Stelle, die den Datenbanktreiber kennt.
-- Jede Funktion wartet auf das Ergebnis und liefert: ok, ergebnis
DB = {}

local RESOURCE = GetCurrentResourceName()

local function run(method, query, params)
    local p = promise.new()
    local called, callError = pcall(function()
        exports.oxmysql[method](nil, query, params or {}, function(result, err)
            if err then p:reject(err) else p:resolve(result) end
        end, RESOURCE, true)
    end)
    if not called then
        Util.error('Datenbanktreiber nicht erreichbar: %s', tostring(callError))
        return false
    end
    local ok, result = pcall(Citizen.Await, p)
    if not ok then
        Util.error('Datenbankfehler: %s', tostring(result))
        return false
    end
    return true, result
end

function DB.query(sql, params) return run('query', sql, params) end   -- Liste von Zeilen
function DB.single(sql, params) return run('single', sql, params) end -- eine Zeile oder nil
function DB.scalar(sql, params) return run('scalar', sql, params) end -- ein Wert oder nil
function DB.update(sql, params) return run('update', sql, params) end -- Anzahl geänderter Zeilen

-- queries: Liste aus { query = sql, values = {...} }. Alles oder nichts.
function DB.transaction(queries)
    local ok, committed = run('transaction', queries)
    return ok and committed == true
end
