-- Waffe in der Hand. Welche es ist und wie viel Munition sie hat, bestimmt der Server.
local held -- { id, hash, ammo, clip, reported }
local blockedBy = {} -- [skript] = true, siehe SetWeaponsBlocked
local reloading = false
local UNARMED = `WEAPON_UNARMED`

-- Waffenrad und Waffenwechsel von GTA, denn die Tasten gehören dem Schnellzugriff
local CONTROLS = { 12, 13, 14, 15, 16, 17, 37, 99, 100, 157, 158, 159, 160, 161, 162, 163, 164, 165, 261, 262 }

local function blocked() return next(blockedBy) ~= nil end

local function give()
    local ped = PlayerPedId()
    RemoveAllPedWeapons(ped, true)
    if not held then return SetCurrentPedWeapon(ped, UNARMED, true) end
    GiveWeaponToPed(ped, held.hash, 0, false, true)
    SetCurrentPedWeapon(ped, held.hash, true)
    if held.clip then
        SetPedAmmo(ped, held.hash, held.ammo)
        SetAmmoInClip(ped, held.hash, held.ammo)
    else
        SetPedInfiniteAmmo(ped, true, held.hash)
    end
end

local function report()
    if not held or not held.clip or reloading then return end
    local ped = PlayerPedId()
    if not HasPedGotWeapon(ped, held.hash, false) then return end
    local ammo = GetAmmoInPedWeapon(ped, held.hash)
    if ammo >= held.ammo then return end
    held.ammo = ammo
    TriggerServerEvent('rp_inventory:server:ammo', held.id, ammo)
end

RegisterNetEvent('rp_inventory:client:hand', function(data)
    held = data and { id = data.id, hash = joaat(data.weapon), ammo = data.ammo or 0, clip = data.clip } or nil
    reloading = false
    if held and blocked() then return TriggerServerEvent('rp_inventory:server:holster') end
    give()
end)

local function reload()
    if reloading or not held or not held.clip then return end
    local ped = PlayerPedId()
    if IsPedReloading(ped) or GetAmmoInPedWeapon(ped, held.hash) >= held.clip then return end
    report()
    reloading = true
    local id = held.id
    TriggerServerEvent('rp_inventory:server:reload', id, held.ammo)
    SetTimeout(3000, function() if held and held.id == id then reloading = false end end)
end

RegisterNetEvent('rp_inventory:client:reloaded', function(id, ammo, changed)
    if not held or held.id ~= id then return end
    if changed then
        local ped = PlayerPedId()
        held.ammo = ammo
        SetPedAmmo(ped, held.hash, ammo)
        if IsPedInAnyVehicle(ped, false) then SetAmmoInClip(ped, held.hash, ammo) else MakePedReload(ped) end
    end
    reloading = false
end)

-- Andere Skripte sperren Waffen, z. B. in einer Safezone oder in Handschellen.
exports('SetWeaponsBlocked', function(value)
    blockedBy[GetInvokingResource() or GetCurrentResourceName()] = value and true or nil
    if blocked() and held then TriggerServerEvent('rp_inventory:server:holster') end
end)
AddEventHandler('onClientResourceStop', function(resource) blockedBy[resource] = nil end)

CreateThread(function()
    SetWeaponsNoAutoswap(true)
    SetWeaponsNoAutoreload(true)
    while true do
        if Menu.isLoaded() then
            HudWeaponWheelIgnoreSelection()
            DisablePlayerVehicleRewards(PlayerId())
            for _, control in ipairs(CONTROLS) do DisableControlAction(0, control, true) end
            if blocked() then
                DisablePlayerFiring(PlayerId(), true)
                for _, control in ipairs({ 24, 25, 140, 141, 142, 257 }) do DisableControlAction(0, control, true) end
            elseif held and held.clip then
                DisableControlAction(0, 45, true)  -- Nachladen macht der Server
                DisableControlAction(0, 140, true) -- liegt auf derselben Taste
                local empty = GetAmmoInPedWeapon(PlayerPedId(), held.hash) == 0
                if IsDisabledControlJustPressed(0, 45) or empty and IsControlJustPressed(0, 24) then reload() end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

CreateThread(function()
    local wasDead = false
    while true do
        Wait(250)
        if Menu.isLoaded() then
            local ped = PlayerPedId()
            local dead = IsEntityDead(ped)
            SetPedDropsWeaponsWhenDead(ped, false)
            if dead and not wasDead and held then TriggerServerEvent('rp_inventory:server:holster') end
            wasDead = dead
            if not dead then
                report()
                local selected = GetSelectedPedWeapon(ped)
                if held and not HasPedGotWeapon(ped, held.hash, false) then
                    give() -- die Figur wurde ausgetauscht
                elseif held and selected == UNARMED and IsPedOnFoot(ped) and not IsPedClimbing(ped) and not IsPedSwimming(ped) then
                    SetCurrentPedWeapon(ped, held.hash, false) -- nach dem Aussteigen oder Schwimmen
                elseif selected ~= UNARMED and (not held or selected ~= held.hash) then
                    give() -- vom Boden aufgehoben oder aus einem Fahrzeug
                end
            end
        end
    end
end)

-- Schutzweste ----------------------------------------------------------------

local vest -- { id, value }

RegisterNetEvent('rp_inventory:client:armour', function(id, value)
    vest = id and { id = id, value = value } or nil
    SetPedArmour(PlayerPedId(), value)
end)

CreateThread(function()
    while true do
        Wait(1000)
        if vest and Menu.isLoaded() and not IsEntityDead(PlayerPedId()) then
            local value = GetPedArmour(PlayerPedId())
            if value < vest.value then
                vest.value = value
                TriggerServerEvent('rp_inventory:server:armour', vest.id, value)
            end
        end
    end
end)

RegisterNetEvent('rp_core:client:characterUnloaded', function()
    held, vest = nil, nil
    RemoveAllPedWeapons(PlayerPedId(), true)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    RemoveAllPedWeapons(PlayerPedId(), true)
    SetWeaponsNoAutoswap(false)
    SetWeaponsNoAutoreload(false)
end)
