-- Kokafeld: Sträucher aufstellen, solange jemand in der Nähe ist, und pflücken
Field = {}
local C = Config.Field
local WORK = { dict = 'amb@world_human_gardener_plant@male@base', clip = 'base' }
local bushes = {} -- [strauch] = { object, pos }
local grows = {}  -- [strauch] = Spielzeit, ab der er wieder da ist
local known = false

local function remove(bush)
    if bushes[bush] then DeleteEntity(bushes[bush].object) bushes[bush] = nil end
end
function Field.clear()
    for bush in pairs(bushes) do remove(bush) end
    known, grows = false, {}
end

local function model()
    for _, name in ipairs(C.models) do
        local hash = joaat(name)
        if IsModelInCdimage(hash) then
            RequestModel(hash)
            local limit = GetGameTimer() + 3000
            while not HasModelLoaded(hash) and GetGameTimer() < limit do Wait(50) end
            if HasModelLoaded(hash) then return hash end
        end
    end
end

local function place(bush, hash)
    local x, y = C.spot(bush)
    local found, z = GetGroundZFor_3dCoord(x, y, C.z + 30.0, false)
    if not found then return end -- Gelände noch nicht geladen, gleich noch einmal
    local object = CreateObject(hash, x, y, z, false, false, false)
    SetEntityHeading(object, bush * 47.0 % 360.0)
    PlaceObjectOnGroundProperly(object)
    SetEntityCollision(object, false, false)
    FreezeEntityPosition(object, true)
    bushes[bush] = { object = object, pos = { x = x, y = y, z = z + 1.0 } }
end

local function load()
    local list = Core.Await('rp_gangs:field')
    if not list then return end
    grows, known = {}, true
    for _, entry in ipairs(list) do grows[entry[1]] = GetGameTimer() + entry[2] * 1000 end
end

CreateThread(function()
    while true do
        Wait(1000)
        local at = GetEntityCoords(PlayerPedId())
        if not IsPlaying() or Labs.inside() or #(at - vector3(C.x, C.y, C.z)) > C.show then
            if known or next(bushes) then Field.clear() end
        else
            if not known then load() end
            local hash
            for bush = 1, known and C.count or 0 do
                local full = not grows[bush] or GetGameTimer() >= grows[bush]
                if not full then remove(bush)
                elseif not bushes[bush] then
                    hash = hash or model()
                    if not hash then break end
                    place(bush, hash)
                end
            end
            if hash then SetModelAsNoLongerNeeded(hash) end
        end
    end
end)

RegisterNetEvent('rp_gangs:client:field', function(bush, seconds)
    if not known then return end
    grows[bush] = GetGameTimer() + seconds * 1000
    remove(bush)
end)

local function pick(bush)
    local leaves, err = Core.Await('rp_gangs:field:begin', bush)
    if not leaves then return Notice(err) end
    local result = Drugs.play({ title = 'Kokablätter pflücken', steps = { { game = 'pick', count = leaves } } }, WORK)
    if not result then return end
    local count, problem = Core.Await('rp_gangs:field:done', result.count or 0)
    if not count then return Notice(problem) end
    Notice(count == 0 and 'Alle Blätter zerrissen.' or count == 1 and 'Ein Blatt gepflückt.' or ('%d Blätter gepflückt.'):format(count), count == 0)
end

-- für places.lua: alles, was gerade mit E geht
function Field.targets(try)
    for bush, entry in pairs(bushes) do try(entry.pos, false, 'Kokablätter pflücken', function() pick(bush) end) end
end
