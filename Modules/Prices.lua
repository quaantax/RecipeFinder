local ADDON_NAME, ns = ...

-- Precios de la casa de subastas, de TradeSkillMaster o de Auctionator (el
-- que esté instalado; con los dos, el que elijas en la pestaña de la
-- Autoridad Comercial). RecipeFinder no escanea la casa de subastas: usa
-- los datos que ya tiene ese addon.

local P = {}
ns.Prices = P

local CALLER = "RecipeFinder"

-- Fuentes, en el orden en que se eligen si no has escogido ninguna.
P.SOURCES = {
    {
        key = "auctionator", name = "Auctionator",
        available = function()
            return Auctionator and Auctionator.API and Auctionator.API.v1
                and Auctionator.API.v1.GetAuctionPriceByItemID and true or false
        end,
        -- Precio del último escaneo (el más bajo que vio).
        get = function(itemID)
            return Auctionator.API.v1.GetAuctionPriceByItemID(CALLER, itemID)
        end,
    },
    {
        key = "tsm", name = "TradeSkillMaster",
        available = function()
            return TSM_API and TSM_API.GetCustomPriceValue and true or false
        end,
        -- Valor de mercado (DBMarket); si no lo tiene, la compra más barata
        -- de tu último escaneo (DBMinBuyout).
        get = function(itemID)
            return TSM_API.GetCustomPriceValue("first(DBMarket, DBMinBuyout)", "i:" .. itemID)
        end,
    },
}

local function Find(key)
    for _, s in ipairs(P.SOURCES) do
        if s.key == key then return s end
    end
end

-- Las fuentes instaladas.
function P.Available()
    local list = {}
    for _, s in ipairs(P.SOURCES) do
        local ok, yes = pcall(s.available)
        if ok and yes then list[#list + 1] = s end
    end
    return list
end

-- La fuente en uso: la elegida si está instalada; si no, la primera que haya.
function P.Current()
    local list = P.Available()
    local chosen = RecipeFinderDB and RecipeFinderDB.settings and RecipeFinderDB.settings.priceSource
    for _, s in ipairs(list) do
        if s.key == chosen then return s end
    end
    return list[1]
end

function P.SetSource(key)
    if not Find(key) then return end
    RecipeFinderDB.settings = RecipeFinderDB.settings or {}
    RecipeFinderDB.settings.priceSource = key
end

-- Precio de un objeto en cobre, o nil si la fuente no lo tiene.
function P.Get(itemID)
    local s = P.Current()
    if not s or not itemID then return nil end
    local ok, value = pcall(s.get, itemID)
    if ok and type(value) == "number" and value > 0 then return value end
    return nil
end

-- Dinero con los iconos de oro, plata y cobre (sin el cobre si hay oro).
function P.Format(copper)
    if not copper then return "?" end
    copper = math.floor(copper + 0.5)
    if copper >= 10000 then copper = copper - copper % 100 end
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then return C_CurrencyInfo.GetCoinTextureString(copper) end
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end
