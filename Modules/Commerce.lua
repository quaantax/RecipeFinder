local ADDON_NAME, ns = ...

-- Autoridad Comercial de Azeroth (Alianza) y Durotar Supply and Logistics
-- (Horda): la reputación de las cajas de suministros (Waylaid Supplies) y
-- el Merchant's Favor, con el que se compran recetas en su campamento.
-- Aquí, los datos de la guía; la pantalla está en Modules/Browser.lua
-- (pestaña de arriba). Las recetas salen de los datos (ns.Data.recipes:
-- vendedor que cobra en Merchant's Favor).
--
-- Campamentos y NPC: guía de wowforever.be (9 de diciembre de 2026),
-- contrastada con las posiciones de ForeverDB de los vendedores (/vendors).
-- Los recibos (Dianne Softstep, Kurvelk Shadowhoof): ForeverDB, 11-12-2026.

local C = {}
ns.Commerce = C

C.CURRENCY = 3402 -- Merchant's Favor

-- Por bando: facción del juego (ID; si no lo encuentra, se busca por el
-- nombre en inglés en tu lista de reputaciones) y campamento.
C.SIDES = {
    Alliance = { faction = 2586, factionName = "Azeroth Commerce Authority", map = 1433, x = 10.5, y = 72.7 },
    Horde = { faction = 2587, factionName = "Durotar Supply and Logistics", map = 1413, x = 50.0, y = 29.2 },
}

-- NPC del campamento que no son vendedores de recetas. role: la clave del
-- texto (L.COMMERCE_ROLE_<role>). Sin coordenadas: el centro del campamento.
C.CAMP_NPCS = {
    { role = "CRATES", Alliance = { "Marcy Baker", 9.6, 71.0 }, Horde = { "Dokimi", 50.0, 29.2 } },
    { role = "RECEIPTS", Alliance = { "Dianne Softstep", 9.2, 76.6 }, Horde = { "Kurvelk Shadowhoof", 49.9, 30.1 } },
    { role = "OFFICER", Alliance = { "Tamelyn Aldridge", 10.6, 71.4 }, Horde = { "Gishah", 49.4, 29.4 } },
    { role = "KODO", Alliance = { "Huey Sunnydale", 8.5, 72.0 }, Horde = { "Okamache", 49.6, 28.8 } },
}

function C.GetSide()
    local side = UnitFactionGroup and UnitFactionGroup("player")
    return C.SIDES[side] and side or "Alliance"
end

-- Lugares para el mapa y los puntos de ruta (Modules/Location.lua, tipo
-- "camp"): { name, spawns = {}, zspawns = { uiMapID, x, y } }, por clave
-- "<bando>:<rol>".
ns.commerceCamp = {}
-- El campamento en sí ("<bando>:CAMP"), para el enlace de la tarjeta.
for side, s in pairs(C.SIDES) do
    ns.commerceCamp[side .. ":CAMP"] = { name = s.factionName, spawns = {}, zspawns = { s.map, s.x, s.y } }
end
for _, n in ipairs(C.CAMP_NPCS) do
    for side, s in pairs(C.SIDES) do
        local who = n[side]
        ns.commerceCamp[side .. ":" .. n.role] = {
            name = who[1], spawns = {}, zspawns = { s.map, who[2] or s.x, who[3] or s.y },
        }
    end
end

-- Tu reputación: nombre de la facción, estado (1-8), valor dentro del
-- estado y tamaño del estado. nil si el personaje no la tiene aún.
function C.GetStanding()
    local s = C.SIDES[C.GetSide()]
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local d = C_Reputation.GetFactionDataByID(s.faction)
        if d and d.name then
            local low, high = d.currentReactionThreshold or 0, d.nextReactionThreshold or 0
            return d.name, d.reaction, (d.currentStanding or 0) - low, high - low
        end
    end
    if GetFactionInfoByID then
        local name, _, standing, low, high, value = GetFactionInfoByID(s.faction)
        if name then return name, standing, (value or 0) - (low or 0), (high or 0) - (low or 0) end
    end
    -- Por el nombre (sólo en inglés), en tu lista de reputaciones.
    if GetNumFactions and GetFactionInfo then
        for i = 1, GetNumFactions() do
            local name, _, standing, low, high, value = GetFactionInfo(i)
            if name == s.factionName then return name, standing, value - low, high - low end
        end
    end
    return nil
end

-- Merchant's Favor que tienes, su nombre y su icono.
function C.GetFavor()
    local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(C.CURRENCY)
    if not info then return nil end
    return info.quantity or 0, info.name, info.iconFileID
end

-- Lo que cuesta en Favor esta fuente de vendedor (o nil si no cobra en Favor).
local function FavorCost(source)
    local costs = source.costs
    if source.type ~= "vendor" or not costs then return nil end
    for i = 1, #costs, 3 do
        if costs[i] == "currency" and costs[i + 1] == C.CURRENCY then return costs[i + 2] end
    end
    return nil
end

-- Recetas de una profesión que se compran con Favor en tu bando:
-- { { itemID, recipe, cost, npc }, ... } por nivel y nombre.
function C.GetRecipes(prof)
    local side = C.GetSide() == "Horde" and "H" or "A"
    local list = {}
    for itemID, recipe in pairs(ns.Data.recipes) do
        if recipe.prof == prof then
            for _, source in ipairs(recipe.sources or {}) do
                local cost = FavorCost(source)
                local npc = cost and ns.Data.npcs[source.npc]
                if cost and (not npc or not npc.faction or npc.faction == side) then
                    list[#list + 1] = { itemID = itemID, recipe = recipe, cost = cost, npc = source.npc }
                    break
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if (a.recipe.skill or 0) ~= (b.recipe.skill or 0) then return (a.recipe.skill or 0) < (b.recipe.skill or 0) end
        return ns.GetRecipeName(a.itemID) < ns.GetRecipeName(b.itemID)
    end)
    return list
end

-- Cajas de suministros (Data/Crates.lua) -------------------------------------

-- Favor por caja de calidad común, por nivel (1 aprendiz ... 4 artesano).
-- ForeverDB aún no lo tiene: son los de las guías de jugadores (timesaver.gg,
-- conquestcapped.com, diciembre de 2026), que no coinciden del todo. Cuando
-- entregas una caja, el addon apunta lo que te ha dado (C.LearnedFavor) y
-- usa eso en vez de esto.
C.FAVOR_ESTIMATE = { 5, 10, 15, 20, 30 }

-- Favor apuntado de las cajas selladas que has entregado:
-- RecipeFinderDB.crateFavor[itemID de la caja sellada] = el menor visto (la
-- ventaja Performance Bonus a veces lo duplica, y la primera caja da 50 más).
local function LearnedTable()
    RecipeFinderDB.crateFavor = RecipeFinderDB.crateFavor or {}
    return RecipeFinderDB.crateFavor
end

-- Favor de una caja de ese nivel y si es un dato apuntado (true) o estimado.
-- Se usa la sellada común de ese nivel; si no se ha entregado ninguna, la
-- menor de las otras calidades de ese nivel; si no, la estimación.
function C.CrateFavor(tier)
    local learned = RecipeFinderDB and LearnedTable() or {}
    local best, bestQuality
    for itemID, s in pairs(ns.Data.sealedCrates or {}) do
        local v = learned[itemID]
        if v and s.tier == tier and (not bestQuality or s.quality < bestQuality) then
            best, bestQuality = v, s.quality
        end
    end
    if best then return best, true end
    return C.FAVOR_ESTIMATE[tier], false
end

-- Aprender el Favor: cuando sube el Favor y a la vez (5 segundos) desaparece
-- una caja sellada de tus bolsas, eso es lo que da esa caja.
do
    local counts, removed, gained = {}, nil, nil
    local function Count(itemID)
        if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(itemID) or 0 end
        return GetItemCount and GetItemCount(itemID) or 0
    end
    local function Match()
        if not (removed and gained) then return end
        if math.abs(removed.time - gained.time) <= 5 and removed.n == 1 then
            local t = LearnedTable()
            local old = t[removed.id]
            if not old or gained.amount < old then t[removed.id] = gained.amount end
            if ns.RefreshBrowser then ns.RefreshBrowser() end
        end
        removed, gained = nil, nil
    end
    local function Snapshot()
        local lost, lostID = 0, nil
        for itemID in pairs(ns.Data.sealedCrates or {}) do
            local n = Count(itemID)
            if counts[itemID] and n < counts[itemID] then
                lost, lostID = lost + (counts[itemID] - n), itemID
            end
            counts[itemID] = n
        end
        if lost > 0 then
            removed = { id = lostID, n = lost, time = GetTime() }
            Match()
        end
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:RegisterEvent("BAG_UPDATE_DELAYED")
    ev:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    ev:SetScript("OnEvent", function(_, event, currency, _, change)
        if event == "CURRENCY_DISPLAY_UPDATE" then
            if currency == C.CURRENCY and change and change > 0 then
                gained = { amount = change, time = GetTime() }
                Snapshot()
                Match()
            end
        else
            Snapshot()
        end
    end)
end

-- Lotes de una caja con su precio, del más barato al más caro (los que no
-- tienen precio, al final): { { item, count, unit, total }, ... }.
function C.CrateBundles(crateID)
    local crate = ns.Data.crates[crateID]
    local list = {}
    for i = 1, #crate.bundles, 2 do
        local item, count = crate.bundles[i], crate.bundles[i + 1]
        local unit = ns.Prices and ns.Prices.Get(item)
        list[#list + 1] = { item = item, count = count, unit = unit, total = unit and unit * count }
    end
    table.sort(list, function(a, b)
        if (a.total ~= nil) ~= (b.total ~= nil) then return a.total ~= nil end
        if a.total and a.total ~= b.total then return a.total < b.total end
        return a.item < b.item
    end)
    return list
end

-- Todas las cajas, de la más rentable (menos oro por punto de Favor) a la
-- menos; las que no tienen precio, al final por nivel. cost: el lote más
-- barato y, si no llevas la caja en las bolsas, lo que cuesta la caja vacía
-- (cratePrice; nil si la fuente no la tiene, y entonces sólo cuenta el lote).
-- { { crateID, crate, bundles, best, cratePrice, cost, favor, learned, ratio, have }, ... }
function C.GetCrates()
    local list = {}
    for crateID, crate in pairs(ns.Data.crates or {}) do
        local bundles = C.CrateBundles(crateID)
        local best = bundles[1] and bundles[1].total and bundles[1] or nil
        local favor, learned = C.CrateFavor(crate.tier)
        local have = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(crateID))
            or (GetItemCount and GetItemCount(crateID)) or 0
        local cratePrice = ns.Prices and ns.Prices.Get(crateID)
        local cost = best and (best.total + ((have == 0 and cratePrice) or 0)) or nil
        list[#list + 1] = {
            crateID = crateID, crate = crate, bundles = bundles, best = best, favor = favor,
            cratePrice = cratePrice, cost = cost,
            learned = learned, ratio = cost and favor and cost / favor or nil, have = have,
        }
    end
    table.sort(list, function(a, b)
        if (a.ratio ~= nil) ~= (b.ratio ~= nil) then return a.ratio ~= nil end
        if a.ratio and a.ratio ~= b.ratio then return a.ratio < b.ratio end
        if a.crate.tier ~= b.crate.tier then return a.crate.tier < b.crate.tier end
        return a.crateID < b.crateID
    end)
    return list
end

-- Reputación que pide una receta ----------------------------------------------
-- ForeverDB no la tiene (en su página de Merchant's Favor sale vacía), pero
-- el juego la pone en el tooltip de la receta ("Requiere <facción> -
-- Amistoso"). C.RecipeRepRank(itemID): el nivel (4 neutral ... 8 exaltado),
-- 0 si no pide reputación o nil si el objeto aún no ha llegado del servidor
-- (se pide; al llegar, la pantalla se redibuja).
local repCache = {}
local reqPattern
local function ReqPattern()
    if reqPattern == nil then
        local fmt = ITEM_REQ_REPUTATION -- "Requires %s - %s"
        if fmt then
            local p = fmt:gsub("[%%%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
            p = p:gsub("%%%%s", "(.+)")
            reqPattern = "^" .. p .. "$"
        else
            reqPattern = false
        end
    end
    return reqPattern
end
local function StandingRank(name)
    for i = 1, 8 do
        if name == _G["FACTION_STANDING_LABEL" .. i] or name == _G["FACTION_STANDING_LABEL" .. i .. "_FEMALE"] then
            return i
        end
    end
end
local scanTip
local function TooltipLines(itemID)
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local data = C_TooltipInfo.GetItemByID(itemID)
        if not (data and data.lines) then return nil end
        local lines = {}
        for _, line in ipairs(data.lines) do lines[#lines + 1] = line.leftText end
        return lines
    end
    -- Sin C_TooltipInfo: un tooltip oculto.
    scanTip = scanTip or CreateFrame("GameTooltip", "RecipeFinderScanTooltip", nil, "GameTooltipTemplate")
    scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTip:ClearLines()
    scanTip:SetItemByID(itemID)
    local lines = {}
    for i = 1, scanTip:NumLines() do
        local fs = _G["RecipeFinderScanTooltipTextLeft" .. i]
        lines[#lines + 1] = fs and fs:GetText()
    end
    return lines
end
function C.RecipeRepRank(itemID)
    if repCache[itemID] ~= nil then return repCache[itemID] end
    if C_Item and C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
        if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
        return nil
    end
    local lines = TooltipLines(itemID)
    if not lines or #lines == 0 then return nil end
    local pattern = ReqPattern()
    local rank = 0
    if pattern then
        for _, text in ipairs(lines) do
            local _, standing = (text or ""):match(pattern)
            if standing then
                rank = StandingRank(standing)
                if not rank then return nil end -- (nombre de nivel que no reconocemos)
                break
            end
        end
    end
    repCache[itemID] = rank
    return rank
end
