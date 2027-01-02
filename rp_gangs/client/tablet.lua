-- Das Tablet: Die Figur hält es dabei in der Hand.
Tablet = {}
local DICT, CLIP, MODEL = 'amb@code_human_in_bus_passenger_idles@female@tablet@base', 'base', `prop_cs_tablet`
local isOpen, prop, asking = false, nil, false

local function waitFor(loaded, name)
    local deadline = GetGameTimer() + 2000
    while not loaded(name) and GetGameTimer() < deadline do Wait(0) end
    return loaded(name)
end

local function hold()
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then return end
    RequestAnimDict(DICT)
    RequestModel(MODEL)
    if not waitFor(HasAnimDictLoaded, DICT) or not waitFor(HasModelLoaded, MODEL) or not isOpen or prop then return end
    TaskPlayAnim(ped, DICT, CLIP, 4.0, -4.0, -1, 49, 0.0, false, false, false)
    local pos = GetEntityCoords(ped)
    prop = CreateObject(MODEL, pos.x, pos.y, pos.z, true, true, false)
    AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, 60309), 0.03, 0.002, 0.0, 10.0, 160.0, 0.0, true, false, false, false, 2, true)
    SetModelAsNoLongerNeeded(MODEL)
end

-- Die Bilder der Spielkarte, damit das Fenster sie zeigen kann
local function tiles()
    local map, list = Config.Map, {}
    for row = 0, map.rows - 1 do
        for column = 0, map.columns - 1 do
            local dict = map.dict:format(row, column)
            RequestStreamedTextureDict(dict, false)
            list[#list + 1] = { row = row, column = column, url = ('https://nui-img/%s/%s'):format(dict, dict) }
        end
    end
    return { left = map.left, top = map.top, tile = map.tile, columns = map.columns, rows = map.rows, tiles = list }
end

-- page: Seite, mit der es aufgeht
function Tablet.open(page)
    if asking or IsOpen() then return end
    asking = true
    local data, err = Core.Await('rp_gangs:tablet')
    asking = false
    if not data then return Notice(err) end
    if not Show('tablet', { page = page, map = tiles(), view = data }) then return end
    isOpen = true
    CreateThread(hold)
end

function Tablet.closed()
    if not isOpen then return end
    isOpen = false
    if prop then DeleteEntity(prop) prop = nil end
    StopAnimTask(PlayerPedId(), DICT, CLIP, 2.0)
    for row = 0, Config.Map.rows - 1 do for column = 0, Config.Map.columns - 1 do SetStreamedTextureDictAsNoLongerNeeded(Config.Map.dict:format(row, column)) end end
end

RegisterNetEvent('rp_gangs:client:open', Tablet.open)
