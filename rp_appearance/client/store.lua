-- Aussehen der eigenen Charaktere, einmal vom Server geladen
Store = {}
local looks       -- [characterId] = look, nil = noch nicht geladen
local loading = false
local version = 0 -- eine ältere Antwort darf eine neuere nicht überschreiben

function Store.load()
    if looks or loading then return end
    loading = true
    version = version + 1
    local current = version
    CreateThread(function()
        local rows, err = Core.Await('rp_appearance:load')
        if current ~= version then return end
        loading = false
        if not rows then
            print('^1[rp_appearance] Aussehen nicht geladen: ' .. tostring(err) .. '^7')
            return
        end
        looks = {}
        for _, row in ipairs(rows) do looks[row.id] = row.look end
    end)
end

function Store.isLoading() return loading end

-- nil = unbekannt, false = noch keins gespeichert
function Store.get(id)
    if not looks then return nil end
    return looks[id] or false
end

function Store.set(id, look)
    if looks then looks[id] = look end
end

-- Neue Auswahl, neuer Stand
RegisterNetEvent('rp_characters:client:open', function()
    looks, loading = nil, false
    Store.load()
end)

-- rp_characters hat die Figur gesetzt und vorher auf das Laden gewartet (Prepare).
AddEventHandler('rp_characters:client:modelApplied', function(ped, data)
    local look = data.id and Store.get(data.id)
    if look then Ped.apply(ped, look) else Ped.clear(ped) end
end)

exports('Prepare', Store.load)
exports('IsLoading', Store.isLoading)
-- true, false oder nil (nicht geladen)
exports('HasAppearance', function(id)
    local look = Store.get(id)
    if look == nil then return nil end
    return look ~= false
end)
exports('GetBody', function(id)
    local look = Store.get(id)
    return look and look.body or nil
end)
