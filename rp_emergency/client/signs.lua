-- Digitale Schilder über der Autobahn. Eine kleine Seite (web/sign.html) zeichnet den Text, das Spiel legt ihn auf eine Tafel in der Welt.
local WIDTH, HEIGHT, CLEAR = 10.0, 3.125, 6.3 -- Tafel in Metern, freie Höhe darunter
local PIXELS_X, PIXELS_Y = 1024, 320
local HIGHWAY = 64
local POST, BEAM, BOARD = `rp_sign_post`, `rp_sign_beam`, `rp_sign_board`
local MODELS = { POST, BEAM, BOARD }
local PAGE = ('https://cfx-nui-%s/web/sign.html'):format(GetCurrentResourceName())
local TXD = 'rp_emergency_signs'

local signs, screens, txd = {}, {}, nil
for _, place in ipairs(Config.Signs.places) do
    for side = 1, 2 do signs[#signs + 1] = { id = place.id .. ':' .. side, x = place.x, y = place.y, z = place.z, h = (place.h + (side == 2 and 180.0 or 0.0)) % 360.0 } end
end

local function angle(a, b) return math.abs((a - b + 180.0) % 360.0 - 180.0) end

-- left und right: Abstand der Masten von der Mitte der Fahrbahn. Die Tafel hängt in der Mitte zwischen ihnen.
local function build(pos, heading, left, right)
    local short = (WIDTH + 1.2 - left - right) / 2
    if short > 0 then left, right = left + short, right + short end
    local rad, mid = math.rad(heading), (right - left) / 2
    local r, f = { x = math.cos(rad), y = math.sin(rad) }, { x = -math.sin(rad), y = math.cos(rad) }
    local function point(side, height, depth) return vector3(pos.x + r.x * (side + mid) + f.x * depth, pos.y + r.y * (side + mid) + f.y * depth, pos.z + height) end
    return { point = point, pos = pos, heading = heading, half = (left + right) / 2, centre = point(0, CLEAR + HEIGHT / 2, 0) }
end

-- Sucht die nächste Autobahnspur, die ungefähr in die gewünschte Richtung führt.
local function locate(sign)
    local fixed = (GlobalState.rpSignPlaces or {})[sign.id]
    if fixed then return build(fixed, fixed.h, 8.0, 8.0) end
    for index = 1, 150 do
        local found, pos, heading, lanes = GetNthClosestVehicleNodeWithHeading(sign.x, sign.y, sign.z, index, 1, 3.0, 0)
        if not found then return nil end
        if angle(heading, sign.h) < 60.0 then
            local known, _, flags = GetVehicleNodeProperties(pos.x, pos.y, pos.z)
            if known and flags and flags & HIGHWAY ~= 0 then
                local half = math.max(7.0, math.min(13.0, (tonumber(lanes) or 3) * 2.75 + 1.5))
                return build(pos, heading, half, half)
            end
        end
    end
end

-- Masten, Traverse und Tafel sind eigene Modelle aus stream/ mit fester Kollision.
local function remove(sign)
    for _, object in ipairs(sign.objects or {}) do DeleteEntity(object) end
    sign.objects = nil
end
local function place(sign)
    for _, model in ipairs(MODELS) do
        if not IsModelInCdimage(model) then return end
        RequestModel(model)
        if not HasModelLoaded(model) then return end
    end
    sign.objects = {}
    local at, half, heading, top = sign.built.point, sign.built.half, sign.built.heading, CLEAR + HEIGHT / 2
    local function add(model, pos, turn)
        local object = CreateObjectNoOffset(model, pos.x, pos.y, pos.z, false, false, false)
        if object == 0 then return end
        SetEntityHeading(object, (heading + (turn or 0.0)) % 360.0)
        FreezeEntityPosition(object, true)
        SetEntityLodDist(object, 400)
        sign.objects[#sign.objects + 1] = object
    end
    add(POST, at(-half, 0.0, 0.95)) add(POST, at(half, 0.0, 0.95))
    add(BEAM, at(-half, top, 0.95)) add(BEAM, at(half, top, 0.95), 180.0)
    add(BOARD, at(0.0, CLEAR, 0.0))
end

-- Die Masten gehören in die Leitplanke, nicht auf die Spur. Das geht erst, wenn das Spiel die Umgebung geladen hat.
local function probe(from, to)
    local _, hit, coords, normal = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1, 0, 7))
    if hit == 1 or hit == true then return #(from - coords), normal end
end
local function fit(sign)
    local pos, heading, half = sign.built.pos, sign.built.heading, sign.built.half
    RequestCollisionAtCoord(pos.x, pos.y, pos.z)
    if not probe(vector3(pos.x, pos.y, pos.z + 3.0), vector3(pos.x, pos.y, pos.z - 5.0)) then return end
    sign.fitted = true
    local rad, sides = math.rad(heading), {}
    for i, way in ipairs { -1.0, 1.0 } do
        local z, far = pos.z + 0.95, 0.95 -- auf Höhe der Masten, also ein Stück hinter der Tafel
        local from = vector3(pos.x - math.sin(rad) * far, pos.y + math.cos(rad) * far, z - 0.4)
        local away, normal = probe(from, vector3(from.x + math.cos(rad) * way * 13.0, from.y + math.sin(rad) * way * 13.0, from.z))
        sides[i] = away and away > 2.5 and math.abs(normal.z) < 0.7 and away + 0.5 or nil
    end
    if sides[1] or sides[2] then
        remove(sign)
        sign.built = build(pos, heading, sides[1] or half, sides[2] or half)
    end
end

-- Zwei Bildschirme reichen: mehr Schilder sieht man nie gleichzeitig von vorn.
local function screenFor(sign, used)
    for _, screen in ipairs(screens) do if screen.sign == sign.id then return screen end end
    for _, screen in ipairs(screens) do
        if not used[screen.sign] then screen.sign, screen.sent = sign.id, nil return screen end
    end
    if #screens >= 2 then return nil end
    txd = txd or CreateRuntimeTxd(TXD)
    local dui = CreateDui(PAGE, PIXELS_X, PIXELS_Y)
    if not dui then return nil end
    local screen = { dui = dui, name = 'board' .. (#screens + 1), sign = sign.id, born = GetGameTimer() }
    CreateRuntimeTextureFromDuiHandle(txd, screen.name, GetDuiHandle(dui))
    screens[#screens + 1] = screen
    return screen
end

-- Kurz nach dem Erstellen hört die Seite noch nicht zu, deshalb wird der Text regelmäßig wiederholt.
local function feed(screen, entry)
    local key = entry.symbol .. '|' .. entry.text
    if screen.sent == key and GetGameTimer() < screen.nextAt then return end
    screen.sent, screen.nextAt = key, GetGameTimer() + 1000
    SendDuiMessage(screen.dui, json.encode({ action = 'sign', data = { symbol = entry.symbol, text = entry.text } }))
end

-- Nur die leuchtende Schrift wird in jedem Bild gezeichnet.
local function draw(sign)
    local at, top = sign.built.point, CLEAR + HEIGHT
    local a, b, c, d = at(WIDTH / 2, CLEAR, -0.06), at(WIDTH / 2, top, -0.06), at(-WIDTH / 2, top, -0.06), at(-WIDTH / 2, CLEAR, -0.06)
    DrawTexturedPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, 255, 255, 255, 255, TXD, sign.screen.name, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0)
    DrawTexturedPoly(a.x, a.y, a.z, c.x, c.y, c.z, d.x, d.y, d.z, 255, 255, 255, 255, TXD, sign.screen.name, 1.0, 1.0, 1.0, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0)
end

local visible = {} -- Schilder, auf denen gerade etwas leuchtet
CreateThread(function()
    while true do
        local me, near = GetEntityCoords(PlayerPedId()), {}
        for _, sign in ipairs(signs) do
            local rough = #(me - vector3(sign.x, sign.y, sign.z))
            local moved = (GlobalState.rpSignPlaces or {})[sign.id]
            if moved then rough = #(me - vector3(moved.x, moved.y, moved.z)) end
            if sign.moved ~= moved and (not sign.moved or not moved or sign.moved.x ~= moved.x or sign.moved.y ~= moved.y or sign.moved.h ~= moved.h) then
                remove(sign)
                sign.built, sign.fitted, sign.retry, sign.moved = nil, nil, nil, moved
            end
            if not sign.built and rough < 400.0 and GetGameTimer() >= (sign.retry or 0) then
                sign.built, sign.retry = locate(sign), GetGameTimer() + 10000
            end
            sign.screen = nil
            if sign.built then
                sign.distance = #(me - sign.built.centre)
                if sign.distance < Config.Signs.distance then
                    near[#near + 1] = sign
                    if not sign.fitted then fit(sign) end
                    if not sign.objects then place(sign) end
                elseif sign.objects then remove(sign) end
            end
        end
        table.sort(near, function(a, b) return a.distance < b.distance end)
        -- Die Bildschirme bekommen die nächsten Schilder mit Text, auf deren Vorderseite man schaut.
        local board, used, wanted = GlobalState.rpSigns or {}, {}, {}
        for _, sign in ipairs(near) do
            local facing = #(me - sign.built.point(0, 0, -5.0)) < #(me - sign.built.point(0, 0, 5.0))
            if board[sign.id] and facing and #wanted < 2 then wanted[#wanted + 1], used[sign.id] = sign, true end
        end
        local lit = {}
        for _, sign in ipairs(wanted) do
            local screen = screenFor(sign, used)
            if screen then
                feed(screen, board[sign.id])
                sign.screen, lit[#lit + 1] = screen, sign
            end
        end
        visible = lit
        Wait(#near > 0 and 500 or 1500)
    end
end)
CreateThread(function()
    while true do
        if #visible == 0 then Wait(500) else
            for _, sign in ipairs(visible) do if sign.built and sign.screen then draw(sign) end end
            Wait(0)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, screen in ipairs(screens) do DestroyDui(screen.dui) end
    for _, sign in ipairs(signs) do remove(sign) end
end)
