local ADDON_NAME, ns = ...
local L = ns.L

-- Avisos en el vendedor y en la casa de subastas: una marca "!" sobre las
-- recetas que te faltan a ti (amarilla) o sólo a otro de tus personajes
-- (azul), y un resumen en el chat al abrir el vendedor.

local MARK_TEXTURE = "Interface\\GossipFrame\\AvailableQuestIcon"

local function ItemIDFromLink(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- Marca sobre el botón de un objeto (se crea la primera vez).
-- merchantIndex: su posición en la lista del vendedor. Con ella leemos el
-- tooltip de ese hueco, que es el que dice "Ya aprendido" si ya la sabes.
-- inside: la marca va dentro del botón, a la izquierda (filas de la casa de
-- subastas moderna, que recortan lo que se sale de la lista).
local function SetMark(button, itemID, merchantIndex, inside)
    if not button then return end
    local mark = button.RecipeFinderMark
    local recipe = ns.GetSetting("shopMarks") and ns.GetRecipeForItem(itemID)
    if recipe then ns.CheckItemKnownByPlayer(itemID, merchantIndex and ns.GetMerchantItemLines(merchantIndex)) end
    -- Si este personaje ya la sabe, sin marca (aunque le falte a otro: eso
    -- sigue saliendo en el tooltip y en el aviso del chat).
    if recipe and ns.IsRecipeKnown(recipe) then recipe = nil end
    local chars = recipe and ns.GetCharsMissingRecipe(recipe)
    if not chars or #chars == 0 then
        if mark then mark:Hide() end
        return
    end
    if not mark then
        mark = button:CreateTexture(nil, "OVERLAY", nil, 7)
        mark:SetTexture(MARK_TEXTURE)
        if inside then
            mark:SetSize(16, 16)
            mark:SetPoint("LEFT", 0, 0)
        else
            mark:SetSize(20, 20)
            mark:SetPoint("TOPLEFT", -6, 6)
        end
        button.RecipeFinderMark = mark
    end
    if chars[1].isPlayer then
        mark:SetDesaturated(false)
        mark:SetVertexColor(1, 1, 1)
    else
        mark:SetDesaturated(true)
        mark:SetVertexColor(0.3, 0.6, 1)
    end
    mark:Show()
end

---------------------------------------------------------------------------
-- Vendedor
---------------------------------------------------------------------------
local function UpdateMerchant()
    local perPage = MERCHANT_ITEMS_PER_PAGE or 10
    local page = MerchantFrame and MerchantFrame.page or 1
    local buyback = MerchantFrame and MerchantFrame.selectedTab == 2
    for i = 1, perPage do
        local button = _G["MerchantItem" .. i .. "ItemButton"]
        local itemID, index
        if not buyback then
            index = (page - 1) * perPage + i
            itemID = ItemIDFromLink(GetMerchantItemLink(index))
        end
        SetMark(button, itemID, index)
    end
end

-- Resumen en el chat: "Este vendedor tiene 2 recetas que os faltan:"
local function AnnounceMerchant()
    if not ns.GetSetting("merchantChat") then return end
    local lines = {}
    for i = 1, GetMerchantNumItems() do
        local link = GetMerchantItemLink(i)
        local itemID = ItemIDFromLink(link)
        local recipe = ns.GetRecipeForItem(itemID)
        if recipe then ns.CheckItemKnownByPlayer(itemID, ns.GetMerchantItemLines(i)) end
        local chars = recipe and ns.GetCharsMissingRecipe(recipe)
        if chars and #chars > 0 then
            local skill = ns.GetRecipeSkill(recipe)
            local names = {}
            for k, c in ipairs(chars) do names[k] = ns.FormatCharRank(c, skill) end
            local numAvailable = ns.GetMerchantStock(i)
            local stock = (numAvailable and numAvailable >= 0) and (" |cffffd100[" .. L.LIMITED_STOCK:format(numAvailable) .. "]|r") or ""
            lines[#lines + 1] = "  " .. link .. stock .. " - " .. table.concat(names, ", ")
        end
    end
    if #lines == 0 then return end
    ns.Print(L.MERCHANT_HAS:format(#lines))
    for _, line in ipairs(lines) do DEFAULT_CHAT_FRAME:AddMessage(line) end
end

if MerchantFrame_UpdateMerchantInfo then
    hooksecurefunc("MerchantFrame_UpdateMerchantInfo", UpdateMerchant)
end
if MerchantFrame_UpdateBuybackInfo then
    hooksecurefunc("MerchantFrame_UpdateBuybackInfo", UpdateMerchant)
end

local events = CreateFrame("Frame")
events:RegisterEvent("MERCHANT_SHOW")
events:RegisterEvent("ADDON_LOADED")

---------------------------------------------------------------------------
-- Casa de subastas clásica (Blizzard_AuctionUI, se carga al abrirla). En
-- Forever no se usa (tiene la moderna, más abajo); se deja para otros clientes.
---------------------------------------------------------------------------
local function UpdateAuctions()
    local offset = BrowseScrollFrame and FauxScrollFrame_GetOffset(BrowseScrollFrame) or 0
    for i = 1, NUM_BROWSE_TO_DISPLAY or 8 do
        local button = _G["BrowseButton" .. i .. "Item"]
        SetMark(button, ItemIDFromLink(GetAuctionItemLink("list", offset + i)))
    end
end

local auctionHooked = false
local function HookAuctions()
    if auctionHooked or not AuctionFrameBrowse_Update then return end
    hooksecurefunc("AuctionFrameBrowse_Update", UpdateAuctions)
    auctionHooked = true
end
HookAuctions() -- por si ya estaba cargada

---------------------------------------------------------------------------
-- Casa de subastas moderna (Blizzard_AuctionHouseUI, la que usa Forever):
-- la lista de resultados de "Comprar" es un ScrollBox. Sus filas se reciclan
-- al hacer scroll, así que actualizamos todas las visibles cada vez que la
-- lista se rehace o cambia el tramo que se ve. Cada fila trae sus datos
-- (GetElementData) con el objeto en itemKey.itemID.
---------------------------------------------------------------------------
-- Objeto de una fila. Los datos del resultado (con itemKey) van en
-- row.rowData; el ScrollBox a veces sólo guarda el número de fila
-- (GetElementData), así que eso es el último recurso.
local function RowItemID(row)
    local data = row.rowData
    if type(data) ~= "table" and row.GetElementData then
        local ok, d = pcall(row.GetElementData, row)
        if ok and type(d) == "table" then data = d end
    end
    return type(data) == "table" and data.itemKey and data.itemKey.itemID or nil
end

local function GetBrowseList()
    return AuctionHouseFrame and AuctionHouseFrame.BrowseResultsFrame
        and AuctionHouseFrame.BrowseResultsFrame.ItemList
end

-- Recorre las filas visibles. pcall: si la lista aún no está montada (p. ej.
-- TSM carga la casa de subastas al entrar, antes de abrirla), ForEachFrame
-- da error; entonces no hay nada que marcar.
local function ForEachRow(scrollBox, fn)
    if not (scrollBox and scrollBox.ForEachFrame) then return end
    pcall(scrollBox.ForEachFrame, scrollBox, fn)
end

local function UpdateModernAuctions()
    local list = GetBrowseList()
    ForEachRow(list and list.ScrollBox, function(row)
        SetMark(row, RowItemID(row), nil, true)
    end)
end

-- /rfinder auction: qué ve el addon en la lista de resultados.
function ns.DebugAuctions()
    local list = GetBrowseList()
    if not list then ns.Print("Auction house: browse list not found (open the auction house first)") return end
    local scrollBox = list.ScrollBox
    ns.Print(("Auction house: ScrollBox %s, ForEachFrame %s, RefreshScrollFrame %s"):format(
        tostring(scrollBox ~= nil), tostring(scrollBox and scrollBox.ForEachFrame ~= nil),
        tostring(list.RefreshScrollFrame ~= nil)))
    if not (scrollBox and scrollBox.ForEachFrame) then return end
    local n = 0
    ForEachRow(scrollBox, function(row)
        n = n + 1
        if n <= 5 then
            local itemID = RowItemID(row)
            local recipe = itemID and ns.GetRecipeForItem(itemID)
            ns.Print(("  row %d: rowData %s, item %s, recipe %s, known %s"):format(n, type(row.rowData),
                tostring(itemID), tostring(recipe ~= nil), tostring(recipe and ns.IsRecipeKnown(recipe))))
        end
    end)
    ns.Print("  rows: " .. n)
end

local modernHooked = false
local function HookModernAuctions()
    if modernHooked then return end
    local list = AuctionHouseFrame and AuctionHouseFrame.BrowseResultsFrame
        and AuctionHouseFrame.BrowseResultsFrame.ItemList
    if not list then return end
    modernHooked = true
    if list.RefreshScrollFrame then hooksecurefunc(list, "RefreshScrollFrame", UpdateModernAuctions) end
    local scrollBox = list.ScrollBox
    -- Cada vez que una fila se rellena con un resultado (también al hacer
    -- scroll). Sin recorrer las filas que ya hay (último argumento false): al
    -- cargarse la casa de subastas la lista aún no está montada.
    if scrollBox and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        pcall(ScrollUtil.AddInitializedFrameCallback, scrollBox, function(_, row)
            SetMark(row, RowItemID(row), nil, true)
        end, events, false)
    end
    if scrollBox and scrollBox.RegisterCallback and ScrollBoxListMixin and ScrollBoxListMixin.Event then
        scrollBox:RegisterCallback(ScrollBoxListMixin.Event.OnDataRangeChanged, UpdateModernAuctions, events)
    end
end
HookModernAuctions() -- por si ya estaba cargada

events:SetScript("OnEvent", function(_, event, name)
    if event == "MERCHANT_SHOW" then
        -- Un instante después: al abrir, algunos objetos aún no están en caché.
        C_Timer.After(0.3, function()
            UpdateMerchant()
            AnnounceMerchant()
        end)
    elseif event == "ADDON_LOADED" and name == "Blizzard_AuctionUI" then
        HookAuctions()
    elseif event == "ADDON_LOADED" and name == "Blizzard_AuctionHouseUI" then
        HookModernAuctions()
    end
end)
