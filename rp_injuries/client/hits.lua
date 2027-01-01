-- Eigene Treffer erkennen: Sinkt das Leben, wird aus der letzten Ursache und dem getroffenen Knochen eine Meldung an den Server.
local BONES = {
    [31086] = 'head', [39317] = 'head', [12844] = 'head',
    [64729] = 'arm_l', [45509] = 'arm_l', [61163] = 'arm_l', [18905] = 'arm_l', [10706] = 'arm_r', [40269] = 'arm_r', [28252] = 'arm_r', [57005] = 'arm_r',
    [58271] = 'leg_l', [63931] = 'leg_l', [14201] = 'leg_l', [2108] = 'leg_l', [51826] = 'leg_r', [36864] = 'leg_r', [52301] = 'leg_r', [20781] = 'leg_r',
}
local BLADES, CARS = {}, {}
for _, name in ipairs({ 'weapon_knife', 'weapon_dagger', 'weapon_bottle', 'weapon_hatchet', 'weapon_machete', 'weapon_switchblade', 'weapon_battleaxe', 'weapon_stone_hatchet', 'weapon_bleeding', 'weapon_animal', 'weapon_cougar', 'weapon_barbed_wire' }) do BLADES[joaat(name) & 0xFFFFFFFF] = true end
for _, name in ipairs({ 'weapon_run_over_by_car', 'weapon_rammed_by_car', 'weapon_hit_by_water_cannon' }) do CARS[joaat(name) & 0xFFFFFFFF] = true end
local TYPES = { [2] = 'blunt', [3] = 'bullet', [5] = 'fire', [6] = 'fire', [8] = 'fall' } -- GetWeaponDamageType

local hit = { at = -1000 } -- { cause, at }
AddEventHandler('gameEventTriggered', function(name, args)
    if name ~= 'CEventNetworkEntityDamage' or args[1] ~= PlayerPedId() then return end
    -- Je nach Spielversion steht die Waffe an einer anderen Stelle.
    for _, index in ipairs({ 7, 5, 6 }) do
        local weapon = math.tointeger(args[index])
        if weapon and (weapon > 1 or weapon < 0) then
            local cause = BLADES[weapon & 0xFFFFFFFF] and 'blade' or CARS[weapon & 0xFFFFFFFF] and 'vehicle' or TYPES[GetWeaponDamageType(weapon)]
            if cause then
                hit = { cause = cause, at = GetGameTimer() }
                return
            end
        end
    end
end)

local Hits = { fellAt = -5000, last = nil, ped = nil }
-- Leben, das dieses Skript selbst abzieht, ist kein Treffer.
function IgnoreHealth(value) Hits.last = value end

-- Hohe Stürze laufen ohne die Sturzbewegung des Spiels, deshalb zählt auch das Tempo nach unten.
local function falling(ped)
    if IsPedInAnyVehicle(ped, false) or IsEntityInWater(ped) then return false end
    return IsPedFalling(ped) or GetEntityVelocity(ped).z < -5.0
end

local function causeOf(ped, loss)
    if hit.at > loss.at - 500 then return hit.cause end
    if loss.at - Hits.fellAt < 2500 then return 'fall' end
    if IsEntityOnFire(ped) then return 'fire' end
    if IsPedInAnyVehicle(ped, false) or HasEntityBeenDamagedByAnyVehicle(ped) then return 'vehicle' end
    -- Ursache unbekannt: ein kräftiger Schlag. Hunger und Ertrinken ziehen wenig oder unter Wasser ab.
    if loss.lost >= 8 and not IsPedSwimmingUnderWater(ped) then return 'blunt' end
end

-- Das Spiel nennt die Ursache manchmal erst kurz nach dem Lebensverlust. Deshalb sammeln und dann entscheiden.
local SETTLE = 250
local loss -- { at, lost }

CreateThread(function()
    while true do
        local ped, now = PlayerPedId(), GetGameTimer()
        local health = GetEntityHealth(ped)
        if falling(ped) then Hits.fellAt = now end
        if not IsPlaying() or ped ~= Hits.ped or not Hits.last then
            Hits.ped, loss = ped, nil
        elseif health < Hits.last and Hits.last > 100 then
            local lost = math.floor(math.min(Hits.last, 200) - math.max(health, 100))
            if lost > 0 then loss = { at = loss and loss.at or now, lost = (loss and loss.lost or 0) + lost } end
        end
        Hits.last = health
        if loss and now - loss.at >= SETTLE then
            local cause = causeOf(ped, loss)
            if cause then
                local found, bone = GetPedLastDamageBone(ped)
                TriggerServerEvent('rp_injuries:server:hit', cause, found and BONES[bone] or 'torso', loss.lost)
                ClearEntityLastDamageEntity(ped)
            end
            loss, hit = nil, { at = -1000 }
        end
        Wait(IsPlaying() and 50 or 1000)
    end
end)
