-- Lager und Lagerbuch. Cheftisch und Kontrollzentrum öffnen das Tablet, siehe tablet.lua.

function Factions.atDesk(src, faction)
    if not faction.places.desk then return false, 'no_desk' end
    if not Near(src, faction.places.desk, Config.Reach + 1.0) then return false, 'not_at_desk' end
    return true
end

Do.read('member', 'stash', function(src, id, faction, member)
    local place = faction.places.stash
    if not Near(src, place) then return false, 'too_far' end
    if not Factions.has(faction, member, 'stash') then return false, 'no_right' end
    local ok, err = exports.rp_inventory:OpenStash(src, Factions.stashId(faction), {
        label = 'Lager: ' .. faction.name, slots = Config.Stash.slots, maxWeight = Config.Stash.maxWeight, coords = place, reach = 3.5,
        deny = not Factions.has(faction, member, 'cash') and Config.Money or nil,
    })
    if not ok then return false, err end
    -- Beim Öffnen kann gewartet worden sein: Ist das Recht inzwischen weg?
    if Factions.of(id) ~= faction or not Factions.has(faction, member, 'stash') then
        exports.rp_inventory:CloseInventory(src)
        return false, 'no_right'
    end
    return true
end)

AddEventHandler('rp_inventory:server:stashChanged', function(src, stashId, changes)
    local faction = Factions.list[math.tointeger(tonumber(tostring(stashId):match('^fraktion:(%d+):lager$')))]
    if not faction then return end
    local _, name = CharacterId(src)
    for item, amount in pairs(changes) do Factions.log(faction, 'stash', name, nil, item, amount) end
end)
