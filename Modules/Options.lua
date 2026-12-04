local ADDON_NAME, ns = ...
local L = ns.L

-- Contenido de la pestaña "Opciones" de la ventana (/rfinder options).

-- Grupos plegables de casillas: clave de la opción y texto. Para añadir una
-- opción nueva basta con ponerla en ns.DEFAULT_SETTINGS (Core.lua) y en el
-- grupo que toque. El grupo "data" es el crédito de los datos.
local GROUPS = {
    { key = "general", title = L.OPT_GROUP_GENERAL, options = {
        { key = "minimap", label = L.OPT_MINIMAP, desc = L.OPT_MINIMAP_DESC },
        { key = "otherFaction", label = L.OPT_OTHER_FACTION, desc = L.OPT_OTHER_FACTION_DESC },
    } },
    { key = "tooltips", title = L.OPT_GROUP_TOOLTIPS, options = {
        { key = "tooltipMobs", label = L.OPT_TOOLTIP_MOBS, desc = L.OPT_TOOLTIP_MOBS_DESC },
        { key = "tooltipItems", label = L.OPT_TOOLTIP_ITEMS, desc = L.OPT_TOOLTIP_ITEMS_DESC },
        { key = "tooltipChars", label = L.OPT_TOOLTIP_CHARS, desc = L.OPT_TOOLTIP_CHARS_DESC },
        { key = "tooltipKnownBy", label = L.OPT_TOOLTIP_KNOWN_BY, desc = L.OPT_TOOLTIP_KNOWN_BY_DESC },
        { key = "rowTooltipShift", label = L.OPT_ROW_SHIFT, desc = L.OPT_ROW_SHIFT_DESC },
    } },
    { key = "shops", title = L.OPT_GROUP_SHOPS, options = {
        { key = "shopMarks", label = L.OPT_SHOP_MARKS, desc = L.OPT_SHOP_MARKS_DESC },
        { key = "merchantChat", label = L.OPT_MERCHANT_CHAT, desc = L.OPT_MERCHANT_CHAT_DESC },
        { key = "nameplates", label = L.OPT_NAMEPLATES, desc = L.OPT_NAMEPLATES_DESC },
    } },
    { key = "data", title = L.OPT_GROUP_DATA },
}
local DEFAULT_OPEN = { general = true } -- grupos abiertos la primera vez

local CHECK_ROW = 44 -- casilla (26) + descripción debajo
local BuildCredit -- más abajo
local HEADER_HEIGHT = 24

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) and true or false
end

-- Grupos abiertos (compartido por las dos copias de la página). Los datos
-- guardados aún no existen al cargar el archivo: se mira al mostrarla.
local function OpenGroups()
    if not RecipeFinderDB then return DEFAULT_OPEN end
    if not RecipeFinderDB.optionsOpen then
        RecipeFinderDB.optionsOpen = CopyTable and CopyTable(DEFAULT_OPEN) or { general = true }
    end
    return RecipeFinderDB.optionsOpen
end

-- Cabecera de grupo: la misma barra que las secciones del detalle (las de
-- la ventana de profesiones) o, si el cliente no la tiene, una azul.
local function CreateGroupHeader(parent, title)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(HEADER_HEIGHT)
    if HasAtlas("common-button-list-collapseExpand") and HasAtlas("common-button-list-minus") then
        local bg = b:CreateTexture(nil, "ARTWORK")
        bg:SetAllPoints()
        bg:SetAtlas("common-button-list-collapseExpand")
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetAtlas("common-button-list-collapseExpand")
        hl:SetAlpha(0.4)
        hl:SetBlendMode("ADD")
        local slot = CreateFrame("Frame", nil, b)
        slot:SetSize(20, 20)
        slot:SetPoint("RIGHT", -6, 0)
        local minus = b:CreateTexture(nil, "OVERLAY")
        minus:SetAtlas("common-button-list-minus", true)
        minus:SetPoint("CENTER", slot)
        local vertical = b:CreateTexture(nil, "OVERLAY") -- con el "-" forma el "+"
        vertical:SetAtlas("common-button-list-minus", true)
        vertical:SetPoint("CENTER", slot)
        vertical:SetRotation(math.pi / 2)
        b.SetOpen = function(_, open) vertical:SetShown(not open) end
        b.label = b:CreateFontString(nil, "OVERLAY", _G.Game15Font_Shadow and "Game15Font_Shadow" or "GameFontNormalLarge")
        b.label:SetTextColor(1, 0.82, 0)
        b.label:SetPoint("LEFT", 10, 0)
    else
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.12, 0.18, 0.28, 0.7)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.4, 0.6, 1, 0.2)
        local toggle = b:CreateTexture(nil, "ARTWORK")
        toggle:SetSize(14, 14)
        toggle:SetPoint("LEFT", 4, 0)
        b.SetOpen = function(_, open)
            toggle:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
        end
        b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.label:SetPoint("LEFT", toggle, "RIGHT", 6, 0)
    end
    b.label:SetText(title)
    return b
end

-- Construye las opciones dentro de "parent" (la página de opciones): grupos
-- plegables dentro de un marco con scroll, para que quepan siempre.
function ns.BuildOptions(parent)
    local subtitle = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", 12, -12)
    subtitle:SetText(L.OPT_SUBTITLE)

    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", -4, -10)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4) -- la barra de scroll va a la derecha
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(1, 1)
    scroll:SetScrollChild(child)
    scroll:SetScript("OnSizeChanged", function(self, width) child:SetWidth(width) end)

    local checks, groups = {}, {}
    local Layout

    for _, group in ipairs(GROUPS) do
        local header = CreateGroupHeader(child, group.title)
        header:SetScript("OnClick", function()
            local open = OpenGroups()
            open[group.key] = not open[group.key] or nil
            Layout()
        end)
        local body = CreateFrame("Frame", nil, child)
        if group.options then
            for i, opt in ipairs(group.options) do
                local cb = CreateFrame("CheckButton", nil, body, "UICheckButtonTemplate")
                cb:SetSize(26, 26)
                cb:SetPoint("TOPLEFT", 6, -4 - (i - 1) * CHECK_ROW)
                cb:SetScript("OnClick", function(self)
                    ns.SetSetting(opt.key, self:GetChecked() and true or false)
                end)
                local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
                label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
                label:SetText(opt.label)
                local desc = cb:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
                desc:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
                desc:SetText(opt.desc)
                cb.key = opt.key
                checks[#checks + 1] = cb
            end
            body.height = #group.options * CHECK_ROW + 8
        else
            body.height = BuildCredit(body) + 8
        end
        groups[#groups + 1] = { key = group.key, header = header, body = body }
    end

    -- Coloca los grupos uno debajo de otro; los cerrados sólo con su cabecera.
    Layout = function()
        local open, y = OpenGroups(), 0
        if scroll:GetWidth() > 0 then child:SetWidth(scroll:GetWidth()) end
        for _, g in ipairs(groups) do
            local isOpen = open[g.key] and true or false
            g.header:ClearAllPoints()
            g.header:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
            g.header:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, -y)
            g.header:SetOpen(isOpen)
            y = y + HEADER_HEIGHT + 4
            g.body:ClearAllPoints()
            g.body:SetShown(isOpen)
            if isOpen then
                g.body:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
                g.body:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, -y)
                g.body:SetHeight(g.body.height)
                y = y + g.body.height
            end
        end
        child:SetHeight(math.max(y, 1))
    end
    Layout()

    -- Al mostrarse, marcar las casillas según las opciones guardadas (así las
    -- dos copias, la del addon y la del menú del juego, siempre coinciden).
    parent:SetScript("OnShow", function()
        for _, cb in ipairs(checks) do cb:SetChecked(ns.GetSetting(cb.key)) end
        Layout()
    end)
end

-- Crédito de los datos (lo exige ForeverDB) con el enlace en una caja de
-- texto para copiarlo (el juego no abre webs). Devuelve la altura que ocupa.
BuildCredit = function(parent)
    local credit = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    credit:SetPoint("TOPLEFT", 10, -8)
    credit:SetText(L.DATA_CREDIT)
    local url = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    url:SetSize(170, 20)
    url:SetPoint("LEFT", credit, "RIGHT", 12, 0)
    url:SetAutoFocus(false)
    url:SetText("https://foreverdb.net")
    url:SetCursorPosition(0)
    -- Sólo lectura: si lo cambian, se vuelve a poner.
    url:SetScript("OnTextChanged", function(self, user)
        if user then self:SetText("https://foreverdb.net"); self:HighlightText() end
    end)
    url:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    url:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local creditDesc = parent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    creditDesc:SetPoint("TOPLEFT", credit, "BOTTOMLEFT", 0, -6)
    creditDesc:SetText(L.DATA_CREDIT_DESC .. " " .. L.DATA_CREDIT_COPY)
    return 8 + 20 + 6 + 14
end

---------------------------------------------------------------------------
-- La misma página también en el menú del juego (Opciones > AddOns).
-- Los clientes nuevos usan "Settings"; los antiguos, InterfaceOptions.
---------------------------------------------------------------------------
local panel = CreateFrame("Frame")
panel.name = ADDON_NAME

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText(ADDON_NAME)

local content = CreateFrame("Frame", nil, panel)
content:SetPoint("TOPLEFT", 4, -36)
content:SetPoint("BOTTOMRIGHT")
ns.BuildOptions(content)

if Settings and Settings.RegisterCanvasLayoutCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, ADDON_NAME)
    Settings.RegisterAddOnCategory(category)
elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
end
