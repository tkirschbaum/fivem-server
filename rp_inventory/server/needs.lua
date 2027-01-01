-- Hunger und Durst: 100 = satt. rp_hud zeigt sie an, sobald sie gesetzt sind.
Needs = {}

local function clamp(value) return math.max(0, math.min(100, value)) end

function Needs.get(src, name) return tonumber(Core.GetMetadata(src, name)) or 100 end
function Needs.add(src, name, amount) Core.SetMetadata(src, name, clamp(Needs.get(src, name) + amount)) end

-- Nach dem Spawn anzeigen, nach dem Krankenhaus wieder etwas auffüllen
function Needs.atLeast(src, value)
    for _, name in ipairs({ 'hunger', 'thirst' }) do
        local current = Core.GetMetadata(src, name)
        if current == nil then Core.SetMetadata(src, name, 100) elseif current < value then Core.SetMetadata(src, name, value) end
    end
end

CreateThread(function()
    while true do
        Wait(60000)
        for src in pairs(Inv.players) do
            Needs.add(src, 'hunger', -100 / Config.HungerMinutes)
            Needs.add(src, 'thirst', -100 / Config.ThirstMinutes)
            if Needs.get(src, 'hunger') <= 0 or Needs.get(src, 'thirst') <= 0 then
                TriggerClientEvent('rp_inventory:client:starving', src, Config.StarvingDamage)
            end
        end
    end
end)
