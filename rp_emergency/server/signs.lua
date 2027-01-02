-- Digitale Schilder über der Autobahn. Was darauf steht, sehen alle Spieler über GlobalState.rpSigns.
local SIGNS = {} -- [id] = true, zum Beispiel 'olympic:1'
local board = {} -- [id] = { symbol, text, by }
for _, place in ipairs(Config.Signs.places) do SIGNS[place.id .. ':1'], SIGNS[place.id .. ':2'] = true, true end

local function publish() GlobalState.rpSigns = board end
publish()

-- Höchstens so viele Zeilen und Zeichen, wie auf das Schild passen
local function lettering(text)
    local lines = {}
    for line in (tostring(text or ''):gsub('\r', '') .. '\n'):gmatch('(.-)\n') do
        line = Trim(line:gsub('%c', ' '), Config.Signs.letters)
        if line ~= '' and #lines < Config.Signs.lines then lines[#lines + 1] = line end
    end
    return table.concat(lines, '\n')
end

Do.on('police', 'mdt:signs', function() return { board = board } end)

-- data = { ids = { 'olympic:1' }, symbol, text }. Ohne Zeichen und Text geht das Schild aus.
Do.on('police', 'mdt:sign:set', function(src, _, _, data)
    data = type(data) == 'table' and data or {}
    local symbol, text, ids = tostring(data.symbol or 'none'), lettering(data.text), {}
    if not Config.Signs.symbols[symbol] then return false, 'invalid_data' end
    for _, id in ipairs(type(data.ids) == 'table' and data.ids or {}) do if SIGNS[id] then ids[#ids + 1] = id end end
    if #ids == 0 then return false, 'invalid_data' end
    local entry = (symbol ~= 'none' or text ~= '') and { symbol = symbol, text = text, by = Core.GetCharacter(src).name } or nil
    for _, id in ipairs(ids) do board[id] = entry end
    publish()
    return { board = board }
end)

-- Sitzt ein Schild schlecht: /schild olympic:1 setzt es dorthin, wo man steht, quer zur Blickrichtung. /schild olympic:1 weg nimmt das zurück.
local places = {}
RegisterCommand('schild', function(src, args)
    local id = args[1]
    if src == 0 or not DB.ready then return end
    if not SIGNS[id] then return Notice(src, 'Diese Schilder gibt es nicht. Beispiel: /schild ' .. Config.Signs.places[1].id .. ':1', true) end
    if args[2] == 'weg' then
        DB.run('update', 'DELETE FROM police_signs WHERE id = ?', { id })
        places[id] = nil
    else
        local coords, ped = Position(src)
        if not coords then return end
        local place = { x = coords.x, y = coords.y, z = coords.z - 1.0, h = GetEntityHeading(ped) }
        if not DB.run('query', 'REPLACE INTO police_signs (id, x, y, z, h) VALUES (?, ?, ?, ?, ?)', { id, place.x, place.y, place.z, place.h }) then return end
        places[id] = place
    end
    GlobalState.rpSignPlaces = places
    Notice(src, args[2] == 'weg' and 'Das Schild steht wieder am alten Platz.' or 'Das Schild steht jetzt hier.')
end, true)

CreateThread(function()
    while not DB.ready do Wait(500) end
    local ok, rows = DB.run('query', 'SELECT id, x, y, z, h FROM police_signs')
    for _, row in ipairs(ok and rows or {}) do places[row.id] = { x = row.x, y = row.y, z = row.z, h = row.h } end
    GlobalState.rpSignPlaces = places
end)
