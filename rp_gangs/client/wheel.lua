-- Kategorie "Fraktion" im Rad (Alt)
local function register()
    exports.rp_wheel:Register('faction', {
        label = 'Fraktion', icon = 'shield', order = 50,
        entries = function(context)
            local faction = State.faction
            if not faction and not State.admin then return false end
            local list = { { id = 'tablet', label = 'Tablet', icon = 'computer' } }
            if faction then
                local off
                if not faction.invite then off = 'Das darf dein Rang nicht' elseif not context.person then off = 'Niemand steht neben dir' end
                list[2] = { id = 'invite', label = 'Aufnehmen', icon = 'give', off = off }
            end
            return list
        end,
        select = function(id, context)
            if id == 'tablet' then return Tablet.open(State.faction and 'dashboard' or 'admin') end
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
