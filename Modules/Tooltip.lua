local ADDON_NAME, ns = ...
local L = ns.L

-- Máximo de fuentes que listamos en el tooltip de una receta.
local MAX_SOURCE_LINES = 5

local function QualityColor(quality)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
    return c and c.hex or "|cffffffff"
end

-- Sin probabilidad (fuentes vistas por ti, ver Learn.lua): texto vacío.
-- classic: es el dato de Classic (puede ser distinto en Forever): "~" delante.
local function FormatChance(chance, classic)
    if not chance or chance <= 0 then return "" end
    local text = chance >= 1 and ("%d%%"):format(chance + 0.5) or ("%.2f%%"):format(chance)
    return classic and ("~" .. text) or text
end

---------------------------------------------------------------------------
-- Tooltip de un mob: "Suelta receta: [Fórmula: ...] 0.75%". Las recetas que
-- te faltan y las fijadas (aunque sean de otra profesión; ns.IsRecipeWanted).
---------------------------------------------------------------------------
-- npcIDs: el mob (o, si sólo se sabe su nombre, los NPCs que se llaman así).
local function AddMobLines(tooltip, npcIDs)
    if not ns.GetSetting("tooltipMobs") then return end

    local headerAdded = false
    for _, itemID in ipairs(ns.GetWantedRecipesForNpcs(npcIDs)) do
        local recipe = ns.Data.recipes[itemID]
        do
            if not headerAdded then
                tooltip:AddLine(" ")
                tooltip:AddLine(L.DROPS_RECIPE, 0.2, 0.8, 1)
                headerAdded = true
            end
            local chance, classic
            for _, id in ipairs(npcIDs) do
                local c, cl = ns.GetNpcDropChance(itemID, id)
                if c and (not chance or c > chance) then chance, classic = c, cl end
            end
            -- En rojo si todavía no tienes nivel de profesión suficiente.
            local rank = ns.playerProfessions[recipe.prof] or 0
            local skill = ns.GetRecipeSkill(recipe)
            local skillText = rank < skill and ("|cffff4040(" .. skill .. ")|r ") or ""
            -- Las fijadas llevan la estrella delante.
            local star = (ns.IsRecipePinned(itemID) and ns.PIN_ICON_TEXT) and (ns.PIN_ICON_TEXT .. " ") or ""
            tooltip:AddDoubleLine(
                "  " .. star .. QualityColor(recipe.quality) .. ns.GetRecipeName(itemID) .. "|r",
                skillText .. FormatChance(chance, classic),
                1, 1, 1, 1, 1, 1)
        end
    end
    if headerAdded then tooltip:Show() end -- recalcula el tamaño del tooltip
end

---------------------------------------------------------------------------
-- Tooltip de un objeto de receta: de dónde se consigue.
---------------------------------------------------------------------------
local function NpcName(npcID)
    local npc = ns.Data.npcs[npcID]
    return npc and npc.name or ("NPC " .. npcID)
end

-- Nombre de un contenedor (traducido si el juego ya lo tiene; si no, el de
-- los datos y se le pide al juego que lo cargue para la próxima vez).
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
function ns.GetContainerName(itemID)
    local name = GetItemInfo(itemID)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(itemID)
    end
    return name or (ns.Data.containers and ns.Data.containers[itemID]) or ("#" .. itemID)
end

-- Nombre del personaje con el color de su clase y, entre paréntesis, su
-- nivel de profesión (verde si ya puede aprenderla, rojo si no).
function ns.FormatCharRank(char, skill)
    local color = char.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[char.class]
    local hex = color and color.colorStr or "ffffffff"
    local rankColor = (char.rank or 0) >= skill and "40ff40" or "ff4040"
    return ("|c%s%s|r |cff%s(%d)|r"):format(hex, char.name, rankColor, char.rank or 0)
end

-- "Le falta a: Fulano (150), Mengano (80)"
-- Nombre con el color de su clase (sin nivel).
local function CharName(char)
    local color = char.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[char.class]
    return ("|c%s%s|r"):format(color and color.colorStr or "ffffffff", char.name)
end

-- "Le falta a: Fulano (150), Mengano (80)" y "Ya la conocen: Zutano"
local function AddCharLines(tooltip, itemID)
    local recipe = ns.GetRecipeForItem(itemID) -- también las nuevas de Forever
    if not recipe then return end
    -- Mirar si el propio tooltip dice "Ya aprendido" (y guardarlo).
    local lines, name = {}, tooltip.GetName and tooltip:GetName()
    if name then
        for i = 1, tooltip:NumLines() do
            local fs = _G[name .. "TextLeft" .. i]
            lines[#lines + 1] = fs and ns.Plain(fs:GetText())
        end
    end
    ns.CheckItemKnownByPlayer(itemID, #lines > 1 and lines or nil)
    local missing = ns.GetSetting("tooltipChars") and ns.GetCharsMissingRecipe(recipe) or {}
    local knowing = ns.GetSetting("tooltipKnownBy") and ns.GetCharsKnowingRecipe(recipe) or {}
    if #missing == 0 and #knowing == 0 then return end
    tooltip:AddLine(" ")
    if #missing > 0 then
        local skill = ns.GetRecipeSkill(recipe)
        local names = {}
        for i, c in ipairs(missing) do names[i] = ns.FormatCharRank(c, skill) end
        tooltip:AddLine(L.MISSING_FOR .. " " .. table.concat(names, ", "), 1, 0.3, 0.3, true)
    end
    if #knowing > 0 then
        local names = {}
        for i, c in ipairs(knowing) do names[i] = CharName(c) end
        tooltip:AddLine(L.KNOWN_BY .. " " .. table.concat(names, ", "), 0.25, 1, 0.25, true)
    end
    tooltip:Show()
end

local function AddItemLines(tooltip, itemID)
    if not ns.GetSetting("tooltipItems") then return end
    local recipe = itemID and ns.Data.recipes[itemID]
    if not recipe then return end
    local sources = ns.GetAvailableSources(recipe) -- sin las de la otra facción
    if #sources == 0 then return end

    tooltip:AddLine(" ")
    tooltip:AddLine(L.SOURCES, 0.2, 0.8, 1)
    local shown = 0
    for _, s in ipairs(sources) do
        if shown >= MAX_SOURCE_LINES then
            tooltip:AddLine(("  " .. L.AND_MORE):format(#sources - shown), 0.6, 0.6, 0.6)
            break
        end
        shown = shown + 1
        if s.type == "drop" then
            tooltip:AddDoubleLine("  " .. NpcName(s.npc), FormatChance(s.chance, s.classic), 1, 1, 1, 1, 1, 1)
        elseif s.type == "world" then
            tooltip:AddDoubleLine("  " .. L.WORLD_DROP:format(s.minLevel, s.maxLevel),
                FormatChance(s.chance), 1, 1, 1, 1, 1, 1)
        elseif s.type == "vendor" then
            tooltip:AddDoubleLine("  " .. L.VENDOR .. ": " .. NpcName(s.npc) .. (s.limited and (" " .. L.LIMITED) or ""),
                ns.FormatVendorCost(s) or "", 1, 1, 1, 1, 1, 1)
        elseif s.type == "quest" then
            local q = ns.Data.quests[s.quest]
            tooltip:AddLine("  " .. L.QUEST .. ": " .. (q and q.name or s.quest), 1, 1, 1)
        elseif s.type == "trainer" then
            tooltip:AddLine("  " .. L.TRAINER .. ": " .. NpcName(s.npc), 1, 1, 1)
        elseif s.type == "object" then
            local o = ns.Data.objects[s.object]
            tooltip:AddDoubleLine("  " .. L.CAT_OBJECT .. ": " .. (o and o.name or s.object),
                FormatChance(s.chance, s.classic), 1, 1, 1, 1, 1, 1)
        elseif s.type == "container" then
            tooltip:AddDoubleLine("  " .. L.CAT_CONTAINER .. ": " .. ns.GetContainerName(s.item),
                FormatChance(s.chance), 1, 1, 1, 1, 1, 1)
        end
    end
    tooltip:Show()
end

---------------------------------------------------------------------------
-- Enganchar los tooltips del juego.
---------------------------------------------------------------------------
-- GUID del mob del tooltip. Forever a veces da la unidad del tooltip como
-- valor "secreto" (p. ej. al pasar el ratón por un mob en el mundo), y
-- UnitGUID da error si se le pasa uno. Por eso, por orden:
--   1. el GUID que trae el propio tooltip (data.guid, sistema moderno);
--   2. la unidad del tooltip, sólo si no es secreta;
--   3. "mouseover".
-- Todo con ns.Plain (descarta los valores secretos) y pcall por si acaso.
local function SafeUnitGUID(unit)
    if not ns.Plain(unit) then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    return ok and ns.Plain(guid) or nil
end

local function OnUnit(tooltip, data)
    local guid = data and ns.Plain(data.guid)
    local unit
    if tooltip.GetUnit then
        local ok, _, u = pcall(tooltip.GetUnit, tooltip)
        if ok then unit = ns.Plain(u) end
    end
    if not guid and unit then guid = SafeUnitGUID(unit) end
    if not guid and UnitExists("mouseover") then guid = SafeUnitGUID("mouseover") end
    if guid then
        -- GUID visible: sólo si es un NPC (no un jugador con el mismo nombre).
        local npcID = ns.GetNpcIDFromGUID(guid)
        if npcID then AddMobLines(tooltip, { npcID }) end
    else
        -- Sin GUID (mazmorras): por el nombre del mob.
        AddMobLines(tooltip, ns.GetUnitNpcIDs(unit or "mouseover"))
    end
end

-- data: en el sistema moderno, el juego nos pasa los datos del tooltip, con
-- el ID del objeto en data.id. Así no hace falta llamar a tooltip:GetItem(),
-- que falla en algunos tooltips (p. ej. al vender o aprender muchas cosas
-- seguidas, el tooltip se rehace mientras lo consultamos).
local function OnItem(tooltip, data)
    local itemID = data and type(data.id) == "number" and data.id
    if not itemID and tooltip.GetItem then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        itemID = ok and link and tonumber(link:match("item:(%d+)"))
    end
    if itemID then
        AddCharLines(tooltip, itemID)
        AddItemLines(tooltip, itemID)
    end
end

if TooltipDataProcessor and Enum.TooltipDataType then
    -- Sistema moderno de tooltips (clientes recientes).
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
        if tooltip == GameTooltip then OnUnit(tooltip, data) end
    end)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
else
    -- Sistema clásico.
    GameTooltip:HookScript("OnTooltipSetUnit", OnUnit)
    GameTooltip:HookScript("OnTooltipSetItem", OnItem)
    ItemRefTooltip:HookScript("OnTooltipSetItem", OnItem) -- enlaces del chat
end
