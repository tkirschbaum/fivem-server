-- Schwankende Ankaufspreise. Jede Ware wandert für sich in kleinen Schritten um ihren normalen Preis.
-- Der Stand übersteht einen Neustart (KVP). Alle Spieler sehen dieselben Preise.
Prices = { stamp = 0 } -- stamp ändert sich mit jeder Runde
local KEY = 'prices'
local offsets = {} -- ['händler:ware'] = Abweichung von -1 (tiefster Preis) bis 1 (höchster Preis)

local function keyOf(buyer, entry) return buyer.id .. ':' .. entry.name end

local function each(fn)
    for _, buyer in ipairs(Config.Buyers) do
        for _, entry in ipairs(buyer.goods) do fn(keyOf(buyer, entry)) end
    end
end

-- Ganzer Dollarbetrag, nie außerhalb der erlaubten Schwankung
function Prices.get(buyer, entry)
    local swing = Config.PriceSwing / 100
    local low, high = math.ceil(entry.price * (1 - swing) - 1e-9), math.floor(entry.price * (1 + swing) + 1e-9)
    local value = math.floor(entry.price * (1 + swing * (offsets[keyOf(buyer, entry)] or 0)) + 0.5)
    return math.max(1, low, math.min(high, value))
end

local function save() SetResourceKvp(KEY, json.encode({ at = os.time(), offsets = offsets })) end

local function step()
    each(function(key)
        local value = (offsets[key] or 0) + (math.random() * 2 - 1) * Config.PriceStep
        -- Am Rand prallt der Preis ab, statt dort stehen zu bleiben.
        if value > 1 then value = 2 - value elseif value < -1 then value = -2 - value end
        offsets[key] = value
    end)
    Prices.stamp = Prices.stamp + 1
    save()
end

CreateThread(function()
    local period = Config.PriceMinutes * 60
    local read, saved = pcall(json.decode, GetResourceKvpString(KEY) or '{}')
    saved = read and type(saved) == 'table' and saved or {}
    local old = type(saved.offsets) == 'table' and saved.offsets or {}
    local age = os.time() - (tonumber(saved.at) or 0)
    each(function(key)
        local value = tonumber(old[key])
        offsets[key] = value and math.max(-1, math.min(1, value)) or math.random() * 2 - 1
    end)
    Prices.stamp = os.time() -- anders als vor dem Neustart
    if age < 0 or age >= period then age = 0 step() end
    Wait((period - age) * 1000)
    while true do
        step()
        Wait(period * 1000)
    end
end)
