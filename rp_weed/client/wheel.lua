-- Kategorie "Pflanze" im Rad (Alt), solange man vor einem Topf steht
local police = false
RegisterNetEvent('rp_jobs:client:job', function(job) police = job ~= nil and job.name == Config.Police and job.duty == true end)
RegisterNetEvent('rp_weed:client:police', function(duty) police = duty == true end)

local function register()
    exports.rp_wheel:Register('weed', {
        label = 'Pflanze', icon = 'drop', order = 60,
        entries = function()
            local now = Pots.near()
            if not now or State.mode then return false end
            local list = {}
            if now.state == 'empty' then list[1] = { id = 'take', label = 'Topf mitnehmen', icon = 'give' }
            else list[1] = { id = 'clear', label = 'Herausreißen', icon = 'close' } end
            if police then list[2] = { id = 'seize', label = 'Beschlagnahmen', icon = 'shield' } end
            return list
        end,
        select = function(id) Pots.run(id) end,
    })
end
AddEventHandler('rp_wheel:client:ready', register)
CreateThread(function()
    Wait(1000)
    if GetResourceState('rp_wheel') == 'started' then register() end
end)
