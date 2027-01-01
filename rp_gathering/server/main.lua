-- Gemeinsame Prüfungen. Der Client meldet nur, was er tun will; Ort, Werkzeug, Zeit, Fund und Preis bestimmt der Server.
local busy = {}

function IsNear(src, point)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetEntityHealth(ped) <= 0 or GetPlayerRoutingBucket(src) ~= 0 then return false end
    if GetVehiclePedIsIn(ped, false) ~= 0 then return false end
    local c = GetEntityCoords(ped)
    return math.sqrt((c.x - point.x) ^ 2 + (c.y - point.y) ^ 2) <= Config.Reach + 2.0 and math.abs(c.z - point.z) <= 5.0
end

function Notice(src, text, isError)
    TriggerClientEvent('rp_inventory:client:notice', src, { text = text, error = isError == true })
end

-- fn(src, charakter, ...). Je Spieler läuft immer nur eine Anfrage.
function Callback(name, fn)
    Core.RegisterCallback('rp_gathering:' .. name, function(src, ...)
        if busy[src] then return false, 'busy' end
        local character = Core.GetCharacter(src)
        if not character then return false, 'no_character' end
        busy[src] = true
        local result = table.pack(pcall(fn, src, character, ...))
        busy[src] = nil
        if not result[1] then error(result[2], 0) end
        return table.unpack(result, 2, result.n)
    end)
end

AddEventHandler('playerDropped', function() busy[source] = nil end)

-- Gibt Items. Was nicht passt, liegt neben dem Spieler.
function Give(src, name, count)
    if exports.rp_inventory:AddItem(src, name, count) then return true end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local c = GetEntityCoords(ped)
    return exports.rp_inventory:CreateDrop({ x = c.x, y = c.y, z = c.z - 1.0 }, { { name, count } })
end
