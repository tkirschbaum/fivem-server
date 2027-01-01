-- Paketbote
local work -- Stand der Tour vom Server
local hasParcel = false
RegisterNetEvent('rp_jobs:client:carry', function(kind) hasParcel = kind == 'parcel' Panel.update() end)

local function take()
    local ok, err = Core.Await('rp_jobs:parcel:take')
    if not ok then return Notice(err) end
    PlaySoundFrontend(-1, 'PICK_UP', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
end

local function deliver()
    local stop = work and work.target
    TaskTurnPedToFaceCoord(PlayerPedId(), stop.x, stop.y, stop.z, 500)
    Wait(400)
    local ok, err = Core.Await('rp_jobs:parcel:deliver')
    if not ok then return Notice(err) end
    Work.play('mp_common', 'givetake1_a', 1200, 48)
    PlaySoundFrontend(-1, 'Bus_Schedule_Pickup', 'DLC_PRISON_BREAK_HEIST_SOUNDS', true)
end

Activity.parcel = {
    changed = function(shift, before)
        local old = before and before.work
        work = shift.work
        if not old or old.index ~= work.index or old.phase ~= work.phase then
            Work.route(work.target, work.phase == 'return' and 'Depot' or 'Lieferadresse')
        end
    end,
    stop = function()
        work = nil
        Work.clearRoute()
    end,
    panel = function(shift)
        local data = shift.work
        if data.phase == 'return' then return { task = 'Zurück zum Depot', detail = 'Alle Pakete sind zugestellt. Dort bekommst du deinen Lohn.', step = data.total, total = data.total } end
        return { task = Panel.street(data.target), detail = hasParcel and 'Bring das Paket zur Haustür.' or 'Fahr hin und hol hinten das Paket heraus.', step = data.index - 1, total = data.total }
    end,
    context = function(_, own, vehicle)
        if vehicle ~= 0 or not work or work.phase ~= 'stops' then return end
        local target = vector3(work.target.x, work.target.y, work.target.z)
        if hasParcel then
            if #(own - target) < 2.5 then return { text = 'Paket zustellen', run = deliver } end
            return
        end
        local van = Work.vehicle()
        if van ~= 0 and #(GetEntityCoords(van) - target) < 140.0 and #(own.xy - Work.rear(van).xy) < 1.8 then return { text = 'Paket herausnehmen', run = take } end
    end,
    draw = function()
        if not work or work.phase ~= 'stops' then return false end
        local own = GetEntityCoords(PlayerPedId())
        if #(own - vector3(work.target.x, work.target.y, work.target.z)) > 80.0 then return false end
        Work.marker(work.target)
        return true
    end,
}
