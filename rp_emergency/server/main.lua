-- Anmelden der Berufe, Kommen und Gehen der Spieler
local function register()
    for name, dept in pairs(Config.Departments) do
        local ok, err = exports.rp_jobs:RegisterJob(name, {
            label = dept.label, kind = 'hired', account = dept.account == true, payouts = dept.payouts, salary = true, service = dept.service, office = dept.office, grades = dept.grades,
        })
        if not ok then print(('^1[rp_emergency] %s nicht angemeldet: %s^7'):format(dept.label, tostring(err))) end
    end
end

register()
AddEventHandler('onResourceStart', function(resource) if resource == 'rp_jobs' then register() end end)

local function arrive(src, characterId)
    while not DB.ready do Wait(200) end
    if CharacterId(src) ~= characterId then return end
    Jail.resume(src, characterId)
    Records.retry(src)
end

CreateThread(function()
    DB.start()
    print('^5[rp_emergency]^7 ^2Bereit.^7')
    while true do
        Wait(10 * 60000)
        for _, src in ipairs(Core.GetActiveSources()) do Records.retry(src) end -- offene Bußgelder
    end
end)

-- Der Client ist da und steht in der Welt, auch nach einem Neustart nur dieses Skripts.
local arrived = {} -- [src] = charakterId
RegisterNetEvent('rp_emergency:server:hello', function()
    local src = source
    local id = CharacterId(src)
    if not id or arrived[src] == id or GetPlayerRoutingBucket(src) ~= 0 then return end
    arrived[src] = id
    arrive(src, id)
end)

AddEventHandler('rp_core:server:characterUnloaded', function(src)
    arrived[src] = nil
    Jail.leave(src)
    if GetPlayerName(src) then Police.release(src) end
    Police.forget(src)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src in pairs(Police.cuffed) do pcall(function() exports.rp_inventory:SetRestrained(src, false) end) end
end)
