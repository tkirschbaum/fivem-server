-- Laden beim Spawn, Speichern beim Abmelden, Tod
local loaded = {} -- [characterId] = root, bis alles gespeichert ist

local function newDocument(character)
    return { name = character.name, birthdate = character.birthdate, gender = character.gender, number = ('LS%06d'):format(character.id) }
end

local function build(src, character, data)
    local root = {
        kind = 'player', key = 'char:' .. character.id, characterId = character.id, src = src, pending = 0,
        equip = Storage.unpack(data and data.equip), pockets = Storage.unpack(data and data.pockets), keys = Storage.unpack(data and data.keys), quick = {},
        clothed = data and data.clothed or false,
    }
    for _, entry in ipairs(data and data.quick or {}) do root.quick[math.tointeger(entry.slot)] = { id = entry.id, name = entry.name } end
    return root
end

local function load(src, character)
    local deadline = GetGameTimer() + 30000
    while loaded[character.id] or not Storage.ready do -- vorheriges Abmelden speichert noch
        if GetGameTimer() > deadline then return false end
        Wait(50)
    end
    local ok, data = Storage.load('char:' .. character.id)
    if not ok then return false end
    local root = build(src, character, data)
    Clothes.load(root)

    -- In der Wartezeit kann der Spieler gegangen sein.
    local current = Core.GetCharacter(src)
    if not current or current.id ~= character.id or loaded[character.id] or Inv.players[src] then return false end

    if not Inv.wallet(root) then
        local wallet = Inv.newItem('wallet')
        wallet.items[1] = Inv.newItem('id_card', 1, newDocument(character))
        local slot = 1
        while root.pockets[slot] do slot = slot + 1 end
        root.pockets[slot] = wallet
    end
    if not data then
        for _, entry in ipairs(Config.StartItems) do
            local given, err = Inv.insert(root, Inv.make(entry[1], entry[2]))
            if not given then print(('^3[rp_inventory] Startitem %s passt nicht: %s^7'):format(entry[1], err)) end
        end
    end

    loaded[character.id] = root
    Inv.players[src] = root
    Inv.changed(root)
    Needs.atLeast(src, 0)
    Drops.sendAll(src)
    TriggerClientEvent('rp_inventory:client:loaded', src)
    TriggerEvent('rp_inventory:server:loaded', src)
    return true
end

local function unload(src)
    local root = Inv.players[src]
    Inv.players[src], Inv.open[src], Inv.restrained[src] = nil, nil, nil
    Weapons.forget(src)
    Use.forget(src)
    if not root then return end
    CreateThread(function()
        while root.pending > 0 do Wait(50) end
        Storage.touch(root)
        while not Storage.isClean(root) do Wait(50) end
        loaded[root.characterId] = nil
    end)
end

local function start(src, character)
    CreateThread(function()
        if not load(src, character) and Core.GetCharacter(src) then
            print(('^1[rp_inventory] Inventar von Charakter %d konnte nicht geladen werden.^7'):format(character.id))
            Inv.notice(src, 'load_failed')
        end
    end)
end

AddEventHandler('rp_characters:server:spawned', start)
AddEventHandler('rp_core:server:characterUnloaded', function(src)
    if Inv.players[src] and GetPlayerName(src) then Player(src).state:set('rpBackpack', false, true) end
    unload(src)
end)

-- Aufgewacht im Krankenhaus: Persönliches bleibt, der Rest liegt am Ort des Todes.
AddEventHandler('rp_characters:server:respawned', function(src, coords)
    local root = Inv.players[src]
    if not root then return end
    Weapons.set(src, nil)
    Use.forget(src)
    if Config.LoseItemsOnDeath then
        local lost = {}
        for _, slot in ipairs({ 'bag', 'belt', 'vest' }) do
            lost[#lost + 1] = root.equip[slot]
            root.equip[slot] = nil
        end
        for _, item in pairs(root.pockets) do if not Inv.def(item.name).personal then lost[#lost + 1] = item end end
        for slot, item in pairs(root.pockets) do if not Inv.def(item.name).personal then root.pockets[slot] = nil end end
        if #lost > 0 then
            Drops.add({ x = coords.x, y = coords.y, z = coords.z - 1.0, bucket = GetPlayerRoutingBucket(src) }, lost)
            Inv.notice(src, 'lost_items')
        end
    end
    root.vestId = nil -- die Wiederbelebung setzt die Rüstung zurück
    Inv.changed(root)
    Needs.atLeast(src, 50)
end)

-- Bargeld im Portemonnaie hat sich geändert (Kauf, Überweisung)
AddEventHandler('rp_core:server:moneyChanged', function(src, account)
    if account == 'cash' then Inv.push(src) end
end)

CreateThread(function()
    while true do
        Wait(30000)
        for _, root in pairs(Inv.players) do
            if root.later then
                root.later = nil
                Storage.touch(root)
            end
        end
    end
end)

-- Nur dieses Skript wurde neu gestartet: Wer schon spielt, bekommt sein Inventar zurück.
CreateThread(function()
    while not Storage.ready do Wait(200) end
    for _, src in ipairs(Core.GetActiveSources()) do
        local character = Core.GetCharacter(src)
        if character and not Inv.players[src] and GetPlayerRoutingBucket(src) == 0 then start(src, character) end
    end
end)
