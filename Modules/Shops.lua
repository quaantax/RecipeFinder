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
local function SetMark(button, itemID, merchantIndex)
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
        mark:SetSize(20, 20)
        mark:SetPoint("TOPLEFT", -6, 6)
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
-- Casa de subastas (ventana clásica: Blizzard_AuctionUI, se carga al abrirla)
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

events:SetScript("OnEvent", function(_, event, name)
    if event == "MERCHANT_SHOW" then
        -- Un instante después: al abrir, algunos objetos aún no están en caché.
        C_Timer.After(0.3, function()
            UpdateMerchant()
            AnnounceMerchant()
        end)
    elseif event == "ADDON_LOADED" and name == "Blizzard_AuctionUI" then
        HookAuctions()
    end
end)
