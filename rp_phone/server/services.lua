-- Dienste: kurze Nummern für Taxi, Notruf, Werkstatt. Andere Skripte melden sie an, siehe README.md
Services = { list = {} } -- [Nummer] = { label, resource, messages, agents = { src, ... } }

function Services.public()
    local result = {}
    for number, service in pairs(Services.list) do
        result[#result + 1] = { number = number, name = service.label, messages = service.messages, calls = service.calls }
    end
    table.sort(result, function(a, b) return a.number < b.number end)
    return result
end

exports('RegisterService', function(number, options)
    number = DB.int(number)
    if not number or number < 1 or number > 9999 or type(options) ~= 'table' or type(options.label) ~= 'string' then return false, 'invalid_data' end
    local owner = GetInvokingResource()
    if Services.list[number] and Services.list[number].resource ~= owner then return false, 'number_taken' end
    Services.list[number] = { label = options.label, resource = owner, messages = options.messages ~= false, calls = options.calls ~= false, agents = {} }
    return true
end)

-- Bei wem es klingelt, wenn jemand den Dienst anruft
exports('SetServiceAgents', function(number, players)
    local service = Services.list[DB.int(number)]
    if not service then return false, 'number_unknown' end
    service.agents = {}
    for _, src in ipairs(players or {}) do service.agents[#service.agents + 1] = tonumber(src) end
    return true
end)

AddEventHandler('onResourceStop', function(resource)
    local gone = {}
    for number, service in pairs(Services.list) do if service.resource == resource then gone[#gone + 1] = number end end
    for _, number in ipairs(gone) do Services.list[number] = nil end
end)
