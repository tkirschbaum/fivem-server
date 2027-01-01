-- Das Rad fragt nur. Ob jemand etwas darf, prüft immer das Skript, zu dem die Aktion gehört.
Core.RegisterCallback('rp_wheel:papers', function(src)
    local held = {}
    for _, paper in ipairs(Config.Papers) do held[paper.item] = (exports.rp_inventory:GetItemCount(src, paper.item) or 0) > 0 end
    return held
end)

local last = {}
Core.RegisterCallback('rp_wheel:show', function(src, name)
    local known = false
    for _, paper in ipairs(Config.Papers) do known = known or paper.item == name end
    if not known then return false, 'invalid_data' end
    if last[src] and GetGameTimer() - last[src] < 2000 then return false, 'busy' end
    last[src] = GetGameTimer()
    return exports.rp_inventory:ShowDocument(src, name)
end)
AddEventHandler('playerDropped', function() last[source] = nil end)
