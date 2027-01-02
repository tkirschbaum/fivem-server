-- Gemeinsames: Hinweis zur Taste, Meldungen, Handgriffe
State = { playing = false, mode = nil } -- mode: 'place' oder 'work', solange etwas läuft
local uiReady, shown = false, nil
local WORK = { dict = 'amb@world_human_gardener_plant@male@base', clip = 'base' }

local MESSAGES = {
    busy = 'Einen Moment noch.', timeout = 'Der Server antwortet nicht. Versuche es gleich noch einmal.', not_ready = 'Einen Moment noch.',
    too_far = 'Das geht hier gerade nicht.', not_here = 'Hier kannst du nichts aufstellen.', too_close = 'Da steht schon ein Topf.', changed = 'Da war jemand schneller.',
    no_pot = 'Du hast keinen Topf mehr.', no_soil = 'Dir fehlt Blumenerde. Die gibt es im Baumarkt.', no_seed = 'Dir fehlen Hanfsamen.',
    no_scissors = 'Dafür brauchst du eine Schere. Die gibt es im Baumarkt.', soil_lost = 'Die Erde liegt auf dem Boden. Der Samen ist noch da.',
    water_lost = 'Das Wasser ging daneben.', bud_lost = 'Eine Blüte ist dabei kaputtgegangen.',
    no_can = 'Dafür brauchst du eine Gießkanne.', can_empty = 'Deine Gießkanne ist leer. Fülle sie, indem du sie im Inventar benutzt.', can_full = 'Die Gießkanne ist schon voll.',
    no_water = 'Dafür brauchst du eine Flasche Wasser, einen Hahn in einem Gebäude oder ein Gewässer.', wet = 'Die Erde ist noch feucht.',
    no_buds = 'Für ein Tütchen brauchst du zwei Blüten.', no_bags = 'Du hast keine Tütchen mehr. Die gibt es im Baumarkt.', no_right = 'Das darfst du nicht.',
    too_heavy = 'Das wird dir zu schwer.', full = 'Dafür ist kein Platz in deinen Taschen.', no_space = 'Dafür ist kein Platz in deinen Taschen.',
    too_big_pockets = 'Das passt nur in einen Rucksack oder eine Dufflebag.', no_bag = 'Das passt nur in einen Rucksack oder eine Dufflebag.',
}
function Notice(text, isError) TriggerEvent('rp_inventory:client:notice', { text = text, error = isError == true }) end
function NoticeCode(code) Notice(MESSAGES[code] or 'Das hat nicht geklappt. Versuche es gleich noch einmal.', true) end

function Load(request, loaded, name)
    request(name)
    local deadline = GetGameTimer() + 3000
    while not loaded(name) and GetGameTimer() < deadline do Wait(0) end
    return loaded(name)
end

-- Kann der Spieler gerade etwas tun?
function IsAble()
    local ped = PlayerPedId()
    return State.playing and uiReady and not IsEntityDead(ped) and not IsNuiFocused() and not IsPauseMenuActive()
        and not IsPedInAnyVehicle(ped, true) and not IsPedRagdoll(ped) and not IsPedFalling(ped) and not IsPedSwimming(ped)
end

-- hint = { text, status, keys } oder nil
function Hint(hint)
    local id = hint and table.concat({ hint.text or '', hint.status or '', hint.cancel or '' }, '|')
    if id == shown then return end
    shown = id
    SendNUIMessage({ action = 'hint', data = hint or false })
end

-- Hände an die Arbeit. Ohne Sekunden, bis Hands.off kommt.
Hands = {}
function Hands.on()
    if Load(RequestAnimDict, HasAnimDictLoaded, WORK.dict) then TaskPlayAnim(PlayerPedId(), WORK.dict, WORK.clip, 4.0, -4.0, -1, 1, 0.0, false, false, false) end
end
function Hands.off() StopAnimTask(PlayerPedId(), WORK.dict, WORK.clip, 3.0) end
function Work(seconds)
    Hands.on()
    local ends = GetGameTimer() + seconds * 1000
    while GetGameTimer() < ends and State.mode and not IsEntityDead(PlayerPedId()) do Wait(50) end
    Hands.off()
end
-- Minispiel aus rp_minigames, Ergebnis siehe dort. false: abgebrochen
function Play(title, steps)
    Hint(nil)
    Hands.on()
    local result = exports.rp_minigames:Play({ title = title, steps = steps })
    Hands.off()
    return result
end

function KeyName(command, fallback)
    local text = GetControlInstructionalButton(0, joaat(command) | 0x80000000, true) or ''
    return text:match('^t_(.+)') or fallback
end

local function start()
    State.playing = true
    TriggerServerEvent('rp_weed:server:hello')
end
RegisterNUICallback('ready', function(_, cb) uiReady = true cb({ ok = true }) end)
AddEventHandler('rp_characters:client:spawned', start)
RegisterNetEvent('rp_core:client:characterUnloaded', function()
    State.playing, State.mode = false, nil
    Pots.clear()
    Hint(nil)
end)
CreateThread(function()
    if Core.IsCharacterLoaded() and not DoesCamExist(GetRenderingCam()) then start() end
end)

-- E tut das Naheliegende: abstellen, einpflanzen, gießen, ernten.
RegisterCommand('pflanze', function()
    if not IsAble() then return end
    if State.mode == 'place' then return Place.put() end
    if not State.mode then Pots.act() end
end, false)
RegisterKeyMapping('pflanze', 'Pflanzen: einpflanzen, gießen, ernten', 'keyboard', 'E')
RegisterCommand('pflanze_abbrechen', function() if State.mode == 'place' then State.mode = nil end end, false)
RegisterKeyMapping('pflanze_abbrechen', 'Pflanzen: abbrechen', 'keyboard', 'X')

-- Benutzt aus dem Inventar
local function fill(id)
    local ok, level = Core.Await('rp_weed:fill', id, IsEntityInWater(PlayerPedId()) and true or false)
    if ok then Notice(('Die Gießkanne reicht jetzt für %d Pflanzen.'):format(level)) else NoticeCode(level) end
end
local function pack()
    State.mode = 'work'
    local ok, max = Core.Await('rp_weed:pack')
    if ok then
        local game = Play('Blüten abpacken', { { game = 'bag', count = max, per = Config.PerBag } })
        local done = game and game.count or 0
        if done > 0 then
            local packed, count = Core.Await('rp_weed:packed', done)
            if packed then Notice(count == 1 and 'Ein Tütchen abgepackt.' or ('%d Tütchen abgepackt.'):format(count)) else NoticeCode(count) end
        end
    else
        NoticeCode(max)
    end
    if State.mode == 'work' then State.mode = nil end
end
RegisterNetEvent('rp_weed:client:use', function(use, id)
    local limit = GetGameTimer() + 1500
    while IsNuiFocused() and GetGameTimer() < limit do Wait(50) end -- das Inventar geht gerade zu
    if State.mode or not IsAble() and use ~= 'fill' then return NoticeCode('too_far') end
    if use == 'fill' then fill(id) elseif use == 'pack' then pack() elseif use == 'place' then Place.start() end
end)
