-- Zellentüren. Der Stand steht in GlobalState.rpCells, die Türen schließt jeder Client bei sich (client/cells.lua).
Cells = {}
local locked = {} -- [zelle] = true/false
for index in ipairs(Config.Jail.cells) do locked[index] = false end

local function publish()
    local copy = {}
    for index, value in ipairs(locked) do copy[index] = value end
    GlobalState.rpCells = copy
end
publish()

function Cells.set(index, value)
    if locked[index] == value then return end
    locked[index] = value
    publish()
end

-- Zelle, in der jemand gerade steht
function Cells.at(src)
    for index, cell in ipairs(Config.Jail.cells) do if Near(src, cell, 1.9) then return index end end
end

-- Auf, sobald niemand mehr darin seine Haft absitzt
function Cells.release(index)
    for _, entry in pairs(Jail.all) do if entry.cell == index then return end end
    Cells.set(index, false)
end

Do.on('police', 'cell', function(src, _, _, index, value)
    index = math.tointeger(tonumber(index))
    local cell = index and Config.Jail.cells[index]
    if not cell or type(value) ~= 'boolean' then return false, 'invalid_data' end
    if not Near(src, cell.door, Config.Jail.doorReach + 1.0) then return false, 'too_far' end
    Cells.set(index, value)
    return true
end)

-- Ist keine Polizei mehr im Dienst, soll niemand ohne Haft eingesperrt bleiben.
CreateThread(function()
    while true do
        Wait(30000)
        if #exports.rp_jobs:GetOnDuty('police') == 0 then for index in ipairs(locked) do Cells.release(index) end end
    end
end)

AddEventHandler('onResourceStop', function(resource) if resource == GetCurrentResourceName() then GlobalState.rpCells = nil end end)
