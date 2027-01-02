-- Digitale Schilder über der Autobahn. Eine kleine Seite (web/sign.html) zeichnet den Text, das Spiel legt ihn auf eine Tafel in der Welt.
local WIDTH, HEIGHT, CLEAR = 10.0, 3.125, 6.3 -- Tafel in Metern, freie Höhe darunter
local PIXELS_X, PIXELS_Y = 1024, 320
local HIGHWAY = 64
local PAGE = ('https://cfx-nui-%s/web/sign.html'):format(GetCurrentResourceName())
local TXD = 'rp_emergency_signs'

local signs, screens, txd = {}, {}, nil
for _, place in ipairs(Config.Signs.places) do
    for side = 1, 2 do signs[#signs + 1] = { id = place.id .. ':' .. side, x = place.x, y = place.y, z = place.z, h = (place.h + (side == 2 and 180.0 or 0.0)) % 360.0 } end
end

local function angle(a, b) return math.abs((a - b + 180.0) % 360.0 - 180.0) end

-- Eckpunkte einer Tafel. right = Richtung nach rechts aus Sicht der Fahrer
local function build(pos, heading, half)
    local rad = math.rad(heading)
    local right, forward = { x = math.cos(rad), y = math.sin(rad) }, { x = -math.sin(rad), y = math.cos(rad) }
    local function point(side, height, depth) return { x = pos.x + right.x * side + forward.x * depth, y = pos.y + right.y * side + forward.y * depth, z = pos.z + height } end
    return { point = point, half = half, centre = vector3(pos.x, pos.y, pos.z + CLEAR + HEIGHT / 2) }
end

-- Sucht die nächste Autobahnspur, die ungefähr in die gewünschte Richtung führt.
local function locate(sign)
    local fixed = (GlobalState.rpSignPlaces or {})[sign.id]
    if fixed then return build(fixed, fixed.h, 8.0), fixed end
    for index = 1, 150 do
        local found, pos, heading, lanes = GetNthClosestVehicleNodeWithHeading(sign.x, sign.y, sign.z, index, 1, 3.0, 0)
        if not found then return nil end
        if angle(heading, sign.h) < 60.0 then
            local known, _, flags = GetVehicleNodeProperties(pos.x, pos.y, pos.z)
            if known and flags and flags & HIGHWAY ~= 0 then
                return build(pos, heading, math.max(7.0, math.min(13.0, (tonumber(lanes) or 3) * 2.75 + 1.5)))
            end
        end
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

local function quad(a, b, c, d, shade) -- von beiden Seiten sichtbar
    DrawPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, shade, shade, shade, 255)
    DrawPoly(a.x, a.y, a.z, c.x, c.y, c.z, d.x, d.y, d.z, shade, shade, shade, 255)
    DrawPoly(c.x, c.y, c.z, b.x, b.y, b.z, a.x, a.y, a.z, shade, shade, shade, 255)
    DrawPoly(d.x, d.y, d.z, c.x, c.y, c.z, a.x, a.y, a.z, shade, shade, shade, 255)
end
local function box(at, s1, s2, z1, z2, d1, d2, shade)
    local a, b, c, d = at(s1, z1, d1), at(s2, z1, d1), at(s2, z2, d1), at(s1, z2, d1)
    local e, f, g, h = at(s1, z1, d2), at(s2, z1, d2), at(s2, z2, d2), at(s1, z2, d2)
    quad(a, b, c, d, shade) quad(e, f, g, h, shade)
    quad(a, e, h, d, shade + 6) quad(b, f, g, c, shade + 6)
    quad(d, c, g, h, shade + 10) quad(a, b, f, e, shade - 6)
end

local function draw(sign)
    local at, half, top = sign.built.point, sign.built.half, CLEAR + HEIGHT
    box(at, -half - 0.2, -half + 0.2, -1.5, top, 0.2, 0.6, 48)
    box(at, half - 0.2, half + 0.2, -1.5, top, 0.2, 0.6, 48)
    box(at, -half, half, top - 1.0, top - 0.6, 0.25, 0.55, 54)
    box(at, -WIDTH / 2 - 0.15, WIDTH / 2 + 0.15, CLEAR - 0.15, top + 0.15, 0.0, 0.3, 18)
    if not sign.screen then return end
    local a, b, c, d = at(WIDTH / 2, CLEAR, -0.03), at(WIDTH / 2, top, -0.03), at(-WIDTH / 2, top, -0.03), at(-WIDTH / 2, CLEAR, -0.03)
    DrawTexturedPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, 255, 255, 255, 255, TXD, sign.screen.name, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0)
    DrawTexturedPoly(a.x, a.y, a.z, c.x, c.y, c.z, d.x, d.y, d.z, 255, 255, 255, 255, TXD, sign.screen.name, 1.0, 1.0, 1.0, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0)
end

local visible = {}
CreateThread(function()
    while true do
        local me, near = GetEntityCoords(PlayerPedId()), {}
        for _, sign in ipairs(signs) do
            local rough = #(me - vector3(sign.x, sign.y, sign.z))
            local moved = (GlobalState.rpSignPlaces or {})[sign.id]
            if moved then rough = #(me - vector3(moved.x, moved.y, moved.z)) end
            if sign.moved ~= (moved and moved.x or nil) then sign.built, sign.moved = nil, moved and moved.x or nil end
            if not sign.built and rough < 400.0 and GetGameTimer() >= (sign.retry or 0) then
                sign.built, sign.retry = locate(sign), GetGameTimer() + 10000
            end
            if sign.built then
                sign.distance = #(me - sign.built.centre)
                if sign.distance < Config.Signs.distance then near[#near + 1] = sign end
            end
        end
        table.sort(near, function(a, b) return a.distance < b.distance end)
        -- Die Bildschirme bekommen die nächsten Schilder mit Text, auf deren Vorderseite man schaut.
        local board, used, wanted = GlobalState.rpSigns or {}, {}, {}
        for _, sign in ipairs(near) do
            sign.screen = nil
            local front, back = sign.built.point(0, 0, -5.0), sign.built.point(0, 0, 5.0)
            local facing = #(me - vector3(front.x, front.y, front.z)) < #(me - vector3(back.x, back.y, back.z))
            if board[sign.id] and facing and #wanted < 2 then wanted[#wanted + 1], used[sign.id] = sign, true end
        end
        for _, sign in ipairs(wanted) do
            local screen = screenFor(sign, used)
            if screen then
                feed(screen, board[sign.id])
                sign.screen = screen
            end
        end
        visible = near
        Wait(#near > 0 and 500 or 1500)
    end
end)
CreateThread(function()
    while true do
        if #visible == 0 then Wait(500) else
            for _, sign in ipairs(visible) do if sign.built then draw(sign) end end
            Wait(0)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, screen in ipairs(screens) do DestroyDui(screen.dui) end
end)
