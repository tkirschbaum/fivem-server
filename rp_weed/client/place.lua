-- Topf aufstellen: Er folgt dem Blick, E stellt ihn ab, X beendet es.
Place = {}
local ghost, spot, sending

local function aim()
    local ped, rotation, from = PlayerPedId(), GetGameplayCamRot(2), GetGameplayCamCoord()
    local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
    local direction = vector3(-math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))
    local to = from + direction * 12.0
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1 | 16 | 256, ped, 7)
    local _, hit, at, normal = GetShapeTestResult(ray)
    if hit ~= 1 and hit ~= true then return nil end
    if normal.z < 0.6 or #(at - GetEntityCoords(ped)) > Config.PlaceReach then return at, false end -- nur auf den Boden und nur in der Nähe
    return at, true
end

function Place.stop()
    if ghost and DoesEntityExist(ghost) then DeleteEntity(ghost) end
    ghost, spot = nil, nil
    if State.mode == 'place' then State.mode = nil end
end

function Place.put()
    if sending then return end
    if not spot then return NoticeCode('too_far') end
    sending = true
    local ok, left = Core.Await('rp_weed:place', spot.x, spot.y, spot.z, GetEntityHeading(PlayerPedId()))
    sending = false
    if not ok then
        NoticeCode(left)
        if left == 'no_pot' then State.mode = nil end
    elseif left < 1 then
        State.mode = nil
    end
end

function Place.start()
    local model = Pots.emptyModel()
    local at = GetEntityCoords(PlayerPedId())
    State.mode = 'place'
    ghost = Pots.object(model, at.x, at.y, at.z, 0.0)
    if not ghost then
        State.mode = nil
        return NoticeCode('internal_error')
    end
    SetEntityCollision(ghost, false, false)
    SetEntityAlpha(ghost, 160, false)
    local low = GetModelDimensions(model)
    while State.mode == 'place' and ghost do
        Wait(0)
        if not IsAble() then break end
        local hit, good = aim()
        spot = good and hit or nil
        SetEntityVisible(ghost, hit ~= nil, false)
        if hit then SetEntityCoordsNoOffset(ghost, hit.x, hit.y, hit.z - low.z, false, false, false) end
        SetEntityAlpha(ghost, good and 200 or 80, false)
        Hint({ key = good and KeyName('pflanze', 'E'), text = good and 'Abstellen' or nil, status = not good and 'Ziel auf den Boden vor dir' or nil, cancel = KeyName('pflanze_abbrechen', 'X') })
    end
    Place.stop()
    Hint(nil)
end
