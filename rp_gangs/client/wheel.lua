-- Kategorie "Fraktion" im Rad (Alt)
local function register()
    exports.rp_wheel:Register('faction', {
        label = 'Fraktion', icon = 'shield', order = 50,
        entries = function(context)
            local faction = State.faction
            if not faction and not State.admin then return false end
            local list = {}
            if faction then
                local off
                if not faction.invite then off = 'Das darf dein Rang nicht' elseif not context.person then off = 'Niemand steht neben dir' end
                list[1] = { id = 'invite', label = 'Aufnehmen', icon = 'give', off = off }
                if faction.war then list[2] = { id = 'take', label = 'Gebiet einnehmen', icon = 'pin' } end
            end
            if State.admin then list[#list + 1] = { id = 'admin', label = 'Verwaltung', icon = 'computer' } end
            return list
        end,
        select = function(id, context)
            if id == 'admin' then return Panel.open('admin') end
            if id == 'take' then
                local taken, problem = Core.Await('rp_gangs:take')
                if not taken then Notice(problem) end
                return
            end
            local ok, err = Core.Await('rp_gangs:invite', context.person)
            if ok then Notice('Du hast gefragt. Die Person muss noch zustimmen.', false) else Notice(err) end
        end,
    })
end
AddEventHandler('rp_wheel:client:ready', register)
CreateThread(function()
    Wait(1000)
    if GetResourceState('rp_wheel') == 'started' then register() end
end)
