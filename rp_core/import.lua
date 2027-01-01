-- Einbinden mit: shared_script '@rp_core/import.lua'
-- Core.<Name>(...)                   ruft den gleichnamigen Export von rp_core auf
-- Core.RegisterCallback(name, fn)    Server: fn(source, ...) beantwortet eine Anfrage
-- Core.Await(name, ...)              Client: fragt den Server und wartet auf die Antwort
Core = {}

local REQUEST, RESPONSE = 'rp_core:cb:request:', 'rp_core:cb:response'

if IsDuplicityVersion() then
    function Core.RegisterCallback(name, fn)
        RegisterNetEvent(REQUEST .. name, function(id, ...)
            local src = source
            if type(id) ~= 'string' or #id > 100 then return end
            local result = table.pack(pcall(fn, src, ...))
            if not result[1] then
                print(('^1Fehler im Callback %s: %s^7'):format(name, tostring(result[2])))
                return TriggerClientEvent(RESPONSE, src, id, false, 'internal_error')
            end
            TriggerClientEvent(RESPONSE, src, id, table.unpack(result, 2, result.n))
        end)
    end
else
    local waiting, counter = {}, 0
    local PREFIX = GetCurrentResourceName() .. ':'

    RegisterNetEvent(RESPONSE, function(id, ...)
        local p = waiting[id]
        if not p then return end -- Antwort für ein anderes Skript
        waiting[id] = nil
        p:resolve(table.pack(...))
    end)

    function Core.Await(name, ...)
        counter = counter + 1
        local id = PREFIX .. counter
        local p = promise.new()
        waiting[id] = p
        SetTimeout(15000, function()
            if waiting[id] then
                waiting[id] = nil
                p:resolve({ false, 'timeout', n = 2 })
            end
        end)
        TriggerServerEvent(REQUEST .. name, id, ...)
        local result = Citizen.Await(p)
        return table.unpack(result, 1, result.n)
    end
end

setmetatable(Core, {
    __index = function(self, name)
        local fn = function(...) return exports.rp_core[name](nil, ...) end
        rawset(self, name, fn)
        return fn
    end,
})
