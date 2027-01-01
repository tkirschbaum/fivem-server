-- Spielfigur: Modell setzen, sicher absetzen, einfrieren
Player = {}

function Player.freeze(frozen)
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, frozen)
    SetPlayerInvincible(PlayerId(), frozen)
    SetPlayerControl(PlayerId(), not frozen, 0)
end

-- rp_appearance darf fehlen. Dann bleibt es bei Standardgesicht und Standardkleidung.
function Player.appearance(name, ...)
    if GetResourceState('rp_appearance') ~= 'started' then return nil end
    return exports.rp_appearance[name](nil, ...)
end

-- preview = true in der Auswahl, false beim Spawn
function Player.setModel(gender, characterId, preview)
    local body = gender
    if characterId then
        -- Erst das Aussehen laden, damit die Figur nie ohne ihr Gesicht zu sehen ist.
        Player.appearance('Prepare')
        while Player.appearance('IsLoading') do Wait(50) end
        body = Player.appearance('GetBody', characterId) or gender
    end
    local model = joaat(Config.Models[body] or Config.Models.male)
    ClearPedTasksImmediately(PlayerPedId())
    if GetEntityModel(PlayerPedId()) ~= model then
        RequestModel(model)
        local deadline = GetGameTimer() + 10000
        while not HasModelLoaded(model) do
            if GetGameTimer() > deadline then return end
            Wait(0)
        end
        SetPlayerModel(PlayerId(), model)
        SetModelAsNoLongerNeeded(model)
    end

    local ped = PlayerPedId()
    SetPedDefaultComponentVariation(ped)
    local face = body == 'female' and 21 or 0 -- 0 bis 20 sind männliche Gesichter, ab 21 weibliche
    SetPedHeadBlendData(ped, face, face, 0, face, face, 0, 0.0, 0.0, 0.0, false)
    SetPedMaxHealth(ped, 200)
    SetEntityHealth(ped, 200)
    -- Hier setzt rp_appearance Gesicht, Haare und Kleidung.
    TriggerEvent('rp_characters:client:modelApplied', ped, { id = characterId, gender = gender, preview = preview })
end

-- Liegt der gespeicherte Punkt in der Luft (abgemeldet im Flugzeug), dann auf den Boden darunter.
local function groundHeight(pos)
    local found, ground = GetGroundZFor_3dCoord(pos.x, pos.y, pos.z + 0.5, false)
    if not found or pos.z - ground < 3.0 then return pos.z end
    local overWater, water = GetWaterHeight(pos.x, pos.y, pos.z)
    if overWater and water > ground then return water end
    return ground + 1.0
end

-- Setzt die Figur ab und wartet auf den Boden. Bleibt eingefroren.
function Player.place(pos)
    local x, y, z, heading = pos.x + 0.0, pos.y + 0.0, pos.z + 0.0, (pos.heading or 0) + 0.0
    ClearPedTasksImmediately(PlayerPedId())
    Player.freeze(true)
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoordsNoOffset(PlayerPedId(), x, y, z, false, false, false)
    NetworkResurrectLocalPlayer(x, y, z, heading, 0, false)
    Player.freeze(true) -- die Wiederbelebung kann die Figur austauschen

    local ped = PlayerPedId()
    local deadline = GetGameTimer() + 10000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < deadline do
        RequestCollisionAtCoord(x, y, z)
        Wait(0)
    end

    SetEntityCoordsNoOffset(ped, x, y, groundHeight({ x = x, y = y, z = z }), false, false, false)
    SetEntityHeading(ped, heading)
    ClearPedBloodDamage(ped)
end

-- Steht dort wieder auf, wo die Figur liegt. Die Schutzweste behält ihren Stand.
function Player.revive(health)
    local ped = PlayerPedId()
    local coords, heading, armour = GetEntityCoords(ped), GetEntityHeading(ped), GetPedArmour(ped)
    NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, heading, 0, false)
    ped = PlayerPedId()
    SetPedArmour(ped, armour)
    SetEntityHealth(ped, health)
    ClearPedBloodDamage(ped)
    ClearPedTasksImmediately(ped)
    SetPlayerInvincible(PlayerId(), false)
end

function Player.fadeOut()
    DoScreenFadeOut(400)
    while not IsScreenFadedOut() do Wait(0) end
end

function Player.fadeIn()
    ShutdownLoadingScreen()
    ShutdownLoadingScreenNui()
    DoScreenFadeIn(600)
end

-- Spieler können einander verletzen. GTA verbietet das von sich aus, und jede neue Figur vergisst die Erlaubnis.
CreateThread(function()
    while true do
        NetworkSetFriendlyFireOption(true)
        SetCanAttackFriendly(PlayerPedId(), true, false)
        Wait(1000)
    end
end)
