-- Fenster des Händlers
Sale = {}
local open

function Sale.close()
    if not open then return end
    open, State.open = nil, nil
    SetNuiFocus(false, false)
    TriggerScreenblurFadeOut(200)
    Send('sale', false)
end

function Sale.open(buyer)
    if State.open then return end
    State.open = 'sale'
    CreateThread(function()
        local data, err = Core.Await('rp_gathering:offer', buyer.id)
        State.open = nil
        if not data then return NotifyCode(err) end
        if not IsFree() then return end
        open, State.open = buyer, 'sale'
        SetNuiFocus(true, true)
        TriggerScreenblurFadeIn(200)
        Send('sale', data)
        while open == buyer do
            Wait(300)
            local ped = PlayerPedId()
            if open == buyer and (IsEntityDead(ped) or #(GetEntityCoords(ped) - vector3(buyer.x, buyer.y, buyer.z)) > Config.Reach + 1.0) then Sale.close() end
        end
    end)
end

RegisterNUICallback('closeSale', function(_, cb)
    cb({ ok = true })
    Sale.close()
end)

RegisterNUICallback('sell', function(data, cb)
    if not open then return cb({ ok = false, error = 'too_far' }) end
    local result, err, offer = Core.Await('rp_gathering:sell', open.id, data.names, data.stamp)
    cb({ ok = result ~= false and result ~= nil, error = not result and err or nil, data = result or nil, offer = offer })
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and open then
        SetNuiFocus(false, false)
        TriggerScreenblurFadeOut(0)
    end
end)
