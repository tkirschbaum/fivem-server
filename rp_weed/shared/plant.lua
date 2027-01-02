-- Was aus einem Topf nach einer bestimmten Zeit geworden ist. Server und Client rechnen damit gleich.
-- pot = { planted, goal, grown, water, dry, lost, idle }, alles in Sekunden
-- goal: Zeit bis zur Ernte, grown: davon geschafft, water: so lange reicht das Wasser, dry: schon so lange trocken,
-- lost: alle trockenen Zeiten zusammen, idle: so lange schon leer, reif oder vertrocknet
Plant = {}
local HOUR = 3600

function Plant.look(pot, seconds)
    local now = { planted = pot.planted, goal = pot.goal, grown = pot.grown, water = pot.water, dry = pot.dry, lost = pot.lost, idle = pot.idle }
    if not pot.planted then
        now.idle = pot.idle + seconds
        now.state = 'empty'
        now.gone = now.idle >= Config.GoneHours * HOUR
        return now
    end
    if pot.grown < pot.goal and pot.dry < Config.DryHours * HOUR then
        local wet = math.min(seconds, pot.water, pot.goal - pot.grown)
        now.grown, now.water, seconds = pot.grown + wet, pot.water - wet, seconds - wet
        if now.grown < pot.goal then
            local dry = math.min(seconds, Config.DryHours * HOUR - pot.dry)
            now.dry, now.lost, seconds = pot.dry + dry, pot.lost + dry, seconds - dry
        end
    end
    if now.grown >= now.goal then
        now.idle = pot.idle + seconds
        now.state = now.idle < Config.RipeHours * HOUR and 'ripe' or 'dead'
        now.gone = now.idle >= (Config.RipeHours + Config.GoneHours) * HOUR
    elseif now.dry >= Config.DryHours * HOUR then
        now.idle = pot.idle + seconds
        now.state = 'dead'
        now.gone = now.idle >= Config.GoneHours * HOUR
    else
        now.state = now.water > 0 and 'growing' or 'dry'
    end
    return now
end

-- Gießen lohnt sich, sobald weniger als die Hälfte übrig ist und das Wasser nicht ohnehin bis zur Ernte reicht.
function Plant.full(pot) return math.ceil(pot.goal / Config.Waterings) end
function Plant.thirsty(now)
    return (now.state == 'dry' or now.state == 'growing') and now.water < Plant.full(now) / 2 and now.water < now.goal - now.grown
end
function Plant.yield(now) return math.max(1, Config.Harvest - math.floor(now.lost / (Config.LossHours * HOUR))) end
