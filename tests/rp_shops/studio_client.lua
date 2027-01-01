-- Editor im Ladenmodus (rp_appearance/client/editor.lua) mit nachgebauten Spielfunktionen
local nui, net, sent, server = {}, {}, {}, {}
setmetatable(_G, { __index = function(_, k) if type(k) == 'string' and k:match('^%u') then return function() return 0 end end end })
joaat = function(x) return x end exports = setmetatable({}, { __call = function() end })
GetEntityModel = function() return 'mp_m_freemode_01' end GetNumberOfPedDrawableVariations = function() return 300 end GetNumberOfPedPropDrawableVariations = function() return 20 end
GetNumberOfPedTextureVariations = function() return 5 end GetNumberOfPedPropTextureVariations = function() return 3 end
CreateThread = function(f) f() end Wait = function() end vec = nil
RegisterNetEvent = function(n, f) net[n] = f end AddEventHandler = function(n, f) net[n] = f end RegisterNUICallback = function(n, f) nui[n] = f end
SendNUIMessage = function(m) sent[#sent + 1] = m end TriggerServerEvent = function(n) server[#server + 1] = n end TriggerEvent = function(n, d) sent[#sent + 1] = { action = n, data = d } end
local looks, answer = nil, nil
Core = { GetCharacter = function() return { id = 7, gender = 'male' } end, Await = function(n, ...) if n == 'rp_appearance:load' then return looks end server[#server + 1] = { n, ... } return table.unpack(answer) end }
for _, f in ipairs { 'config', 'shared/look', 'shared/outfits', 'client/ped', 'client/store' } do dofile('../rp_appearance/' .. f .. '.lua') end
Camera = { start = function(_, indoor) sent.indoor = indoor end, stop = function() end, show = function() end }
dofile '../rp_appearance/client/editor.lua'
local n = 0 local function eq(a, b, m) n = n + 1 if a ~= b then error(m .. ': ' .. tostring(a) .. ' statt ' .. tostring(b), 2) end end
local function call(name, data) local r nui[name](data or {}, function(x) r = x end) return r end
local naked = { top = { style = 15, texture = 0 }, undershirt = { style = 15, texture = 0 }, arms = { style = 15, texture = 0 }, legs = { style = 1, texture = 3 }, shoes = { style = 1, texture = 0 } }
looks = { { id = 7, look = Look.normalize { body = 'male', clothes = naked } } } call 'ready'
local shop = { id = 'x', callback = 'rp_shops:studioBuy', prices = {}, thanks = 'Danke' }
net['rp_appearance:client:openEditor']({ 'clothes' }, shop) local p = sent[#sent].data
eq(p.look.clothes.top.style, 15, 'nackt bleibt nackt, nichts wird untergeschoben') eq(p.clothes.top.styles[1], 15, 'Getragenes in der Liste') eq(#p.clothes.undershirt.styles, 0, 'nichts darunter') eq(sent.indoor, true, 'drinnen')
for _, s in ipairs(p.clothes.legs.styles) do assert(s ~= 61) end for _, s in ipairs(p.clothes.shoes.styles) do assert(s ~= 34) end
local function style(part, v) return call('change', { path = { 'clothes', part, 'style' }, value = v }) end
local r = style('top', 3).data eq(r.undershirt.item.style, Outfits.male.tops[3][2], 'Unterhemd passt') eq(p.look.clothes.arms.style, 1, 'Arme') eq(#r.undershirt.info.styles > 3, true, 'Auswahl')
r = style('top', 15).data eq(p.look.clothes.arms.style, 15, 'Arme zurück') eq(r.undershirt.item.style, 15, 'Unterhemd zurück') eq(#r.undershirt.info.styles, 0, 'keine Auswahl')
r = style('legs', 4).data eq(r.item.texture, 0, 'neue Hose') r = style('legs', 1).data eq(r.item.texture, 3, 'alte Farbe zurück')
eq(call('save').ok, false, 'kein Gratis-Speichern')
answer = { false, 'no_space', 'top' } r = call('buy', { payment = { method = 'cash' }, total = 5 }) eq(r.error, 'no_space', 'Fehler') eq(server[#server][5], 5, 'Summe geht mit')
-- bezahlt, aber die Antwort blieb aus: Abbrechen nimmt nichts mehr weg
local bought = Look.copy(looks[1].look) bought.clothes.top.style = 3 net['rp_appearance:client:updated'](7, bought) call 'cancel' eq(Store.get(7).clothes.top.style, 3, 'bleibt') eq(exports and true, true, '')
net['rp_appearance:client:openEditor']({ 'hair' }, shop) answer = { true, bought } eq(call('buy', { payment = {}, total = 1 }).ok, true, 'Kauf') eq(sent[#sent].data.text, 'Danke', 'Hinweis') eq(call('buy').error, 'not_open', 'zu') eq(server[#server], 'rp_appearance:server:closed', 'Server weiß es')
net['rp_appearance:client:openEditor']({ 'clothes' }) eq(sent[#sent].data.shop, nil, 'normaler Editor ohne Preise') eq(sent.indoor, false, 'Kamera wie bisher')
print('OK Editor im Laden', n)
