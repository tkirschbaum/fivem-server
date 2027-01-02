-- Computer von Polizei und Rettungsdienst öffnen. Zu Fuß hält die Figur dabei ein Tablet.
Mdt = {}
local DICT, CLIP, MODEL = 'amb@code_human_in_bus_passenger_idles@female@tablet@base', 'base', `prop_cs_tablet`
local isOpen, tablet = false, nil

local function hold()
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) or not Police.loadAnim(DICT) then return end
    RequestModel(MODEL)
    local deadline = GetGameTimer() + 2000
    while not HasModelLoaded(MODEL) and GetGameTimer() < deadline do Wait(0) end
    if not isOpen then return end
    TaskPlayAnim(ped, DICT, CLIP, 4.0, -4.0, -1, 49, 0.0, false, false, false)
    if HasModelLoaded(MODEL) then
        local pos = GetEntityCoords(ped)
        tablet = CreateObject(MODEL, pos.x, pos.y, pos.z, true, true, false)
        AttachEntityToEntity(tablet, ped, GetPedBoneIndex(ped, 60309), 0.03, 0.002, 0.0, 10.0, 160.0, 0.0, true, false, false, false, 2, true)
        SetModelAsNoLongerNeeded(MODEL)
    end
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

function Mdt.open()
    if not Show('mdt', { map = tiles(), job = State.job.name, offences = State.job.name == 'medic' and Config.Treatments or Config.Offences, maxDays = Config.TicketMaxDays, maxFine = Dept().bill.max, signs = Config.Signs }, true) then return end
    isOpen = true
    CreateThread(hold)
end

function Mdt.closed()
    if not isOpen then return end
    isOpen = false
    if tablet then DeleteEntity(tablet) tablet = nil end
    StopAnimTask(PlayerPedId(), DICT, CLIP, 2.0)
    for row = 0, Config.Map.rows - 1 do for column = 0, Config.Map.columns - 1 do SetStreamedTextureDictAsNoLongerNeeded(Config.Map.dict:format(row, column)) end end
end
