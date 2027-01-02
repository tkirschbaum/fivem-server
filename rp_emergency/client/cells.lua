-- Zellentüren: auf und zu, wie es der Server in GlobalState.rpCells vorgibt
Cells = {}
local MODEL = `v_ilev_ph_cellgate`
local applied = {} -- [zelle] = zuletzt gesetzter Stand

local function hash(index) return joaat('rp_emergency_cell_' .. index) end
local function point(cell) return vector3(cell.door.x, cell.door.y, cell.door.z) end
function Cells.isLocked(index)
    local state = GlobalState.rpCells
    return state ~= nil and state[index] == true
end

-- Die Zellentür direkt vor mir
function Cells.near(own)
    local best, gap = nil, Config.Jail.doorReach
    for index, cell in ipairs(Config.Jail.cells) do
        local distance = #(own - point(cell))
        if distance < gap then best, gap = index, distance end
    end
    return best
end

function Cells.label(index) return ('Zelle %d %s'):format(index, Cells.isLocked(index) and 'aufschließen' or 'abschließen') end
function Cells.toggle(index)
    local value = not Cells.isLocked(index)
    local ok, err = Core.Await('rp_emergency:cell', index, value)
    if not ok then return Notice(err) end
    Notice(('Zelle %d ist %s.'):format(index, value and 'abgeschlossen' or 'offen'), false)
end

-- Die Tür muss geladen sein, damit sie sich mit ihrer genauen Position anmelden lässt.
local function register(index, cell)
    if IsDoorRegisteredWithSystem(hash(index)) then return true end
    local door = GetClosestObjectOfType(cell.door.x, cell.door.y, cell.door.z, 1.2, MODEL, false, false, false)
    if door == 0 then return false end
    local pos = GetEntityCoords(door)
    AddDoorToSystem(hash(index), MODEL, pos.x, pos.y, pos.z, false, false, false)
    applied[index] = nil
    return true
end

CreateThread(function()
    while true do
        local own, close = GetEntityCoords(PlayerPedId()), false
        for index, cell in ipairs(Config.Jail.cells) do
            if #(own - point(cell)) < 40.0 then
                close = true
                if register(index, cell) then
                    local value = Cells.isLocked(index)
                    if applied[index] ~= value or DoorSystemGetDoorState(hash(index)) ~= (value and 1 or 0) then
                        applied[index] = value
                        if value then DoorSystemSetOpenRatio(hash(index), 0.0, false, true) end -- erst zuziehen, dann abschließen
                        DoorSystemSetDoorState(hash(index), value and 1 or 0, false, true)
                    end
                end
            end
        end
        Wait(close and 300 or 1500)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for index in ipairs(Config.Jail.cells) do
        if IsDoorRegisteredWithSystem(hash(index)) then
            DoorSystemSetDoorState(hash(index), 0, false, true)
            RemoveDoorFromSystem(hash(index))
        end
    end
end)
