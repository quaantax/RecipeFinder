local ADDON_NAME, ns = ...
local L = ns.L

-- Contenido de la pestaña "Opciones" de la ventana (/rfinder options).

-- Grupos plegables de casillas: clave de la opción y texto. Para añadir una
-- opción nueva basta con ponerla en ns.DEFAULT_SETTINGS (Core.lua) y en el
-- grupo que toque. El grupo "about" es la versión, los errores y el crédito.
local GROUPS = {
    { key = "general", title = L.OPT_GROUP_GENERAL, options = {
        { key = "minimap", label = L.OPT_MINIMAP, desc = L.OPT_MINIMAP_DESC },
        { key = "otherFaction", label = L.OPT_OTHER_FACTION, desc = L.OPT_OTHER_FACTION_DESC },
        { key = "rankAlert", label = L.OPT_RANK_ALERT, desc = L.OPT_RANK_ALERT_DESC },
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
        { key = "dungeonChat", label = L.OPT_DUNGEON_CHAT, desc = L.OPT_DUNGEON_CHAT_DESC },
        { key = "nameplates", label = L.OPT_NAMEPLATES, desc = L.OPT_NAMEPLATES_DESC, preview = "nameplate" },
    } },
    { key = "about", title = L.OPT_GROUP_ABOUT },
}
local DEFAULT_OPEN = { general = true } -- grupos abiertos la primera vez

local CHECK_ROW = 44 -- casilla (26) + descripción debajo

-- Ejemplos que van debajo de algunas opciones (opt.preview): función que los
-- crea dentro de "parent" y su alto.
local PREVIEW_HEIGHT = { nameplate = 34 }
local PREVIEWS = {}

-- Una placa de enemigo de ejemplo con el icono de profesión a la izquierda
-- de la barra, como en el juego (ver Modules/Nameplates.lua).
function PREVIEWS.nameplate(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(170, PREVIEW_HEIGHT.nameplate)
    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetSize(120, 10)
    bar:SetPoint("BOTTOMLEFT", 26, 6)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.85, 0.05, 0.05)
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(70)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", -1, 1)
    bg:SetPoint("BOTTOMRIGHT", 1, -1)
    bg:SetColorTexture(0, 0, 0, 0.85)
    local name = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    name:SetPoint("BOTTOM", bar, "TOP", 0, 3)
    name:SetText(_G.ENEMY or "Enemy")
    local icon = f:CreateTexture(nil, "OVERLAY")
    icon:SetSize(14, 14)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetPoint("RIGHT", bar, "LEFT", -5, 0)
    icon:SetTexture(ns.GetProfessionIcon("tailoring"))
    return f
end
local BuildAbout -- más abajo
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
    local checks, groups = {}, {}
    local Layout
    -- Al cambiar el ancho, los textos largos cambian de alto: recolocar.
    scroll:SetScript("OnSizeChanged", function(self, width)
        child:SetWidth(width)
        if Layout then Layout() end
    end)

    for _, group in ipairs(GROUPS) do
        local header = CreateGroupHeader(child, group.title)
        header:SetScript("OnClick", function()
            local open = OpenGroups()
            open[group.key] = not open[group.key] or nil
            Layout()
        end)
        local body = CreateFrame("Frame", nil, child)
        if group.options then
            local rowY = 4
            for _, opt in ipairs(group.options) do
                local cb = CreateFrame("CheckButton", nil, body, "UICheckButtonTemplate")
                cb:SetSize(26, 26)
                cb:SetPoint("TOPLEFT", 6, -rowY)
                rowY = rowY + CHECK_ROW
                cb:SetScript("OnClick", function(self)
                    ns.SetSetting(opt.key, self:GetChecked() and true or false)
                    if self.preview then self.preview:SetAlpha(self:GetChecked() and 1 or 0.4) end
                end)
                local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
                label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
                label:SetText(opt.label)
                local desc = cb:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
                desc:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
                desc:SetText(opt.desc)
                cb.key = opt.key
                if opt.preview then
                    -- Debajo de la descripción; se atenúa con la opción apagada.
                    local p = PREVIEWS[opt.preview](body)
                    p:SetPoint("TOPLEFT", 36, -(rowY - 6))
                    rowY = rowY + PREVIEW_HEIGHT[opt.preview]
                    cb.preview = p
                end
                checks[#checks + 1] = cb
            end
            body.height = rowY + 4
        else
            body.measure = BuildAbout(body)
            body.height = 300 -- provisional: se mide en Layout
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
                if g.body.measure then g.body.height = g.body.measure() + 8 end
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
        for _, cb in ipairs(checks) do
            cb:SetChecked(ns.GetSetting(cb.key))
            if cb.preview then cb.preview:SetAlpha(cb:GetChecked() and 1 or 0.4) end
        end
        Layout()
        C_Timer.After(0, Layout) -- otra vez cuando el juego ya ha maquetado los textos
    end)
end

-- Caja de texto de sólo lectura con un enlace, para copiarlo (el juego no
-- abre webs): al hacer clic se selecciona todo; si lo cambian, se repone.
local function UrlBox(parent, url, width)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetAutoFocus(false)
    box:SetText(url)
    box:SetCursorPosition(0)
    box:SetScript("OnTextChanged", function(self, user)
        if user then self:SetText(url); self:HighlightText() end
    end)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return box
end

-- Grupo "Acerca de": versión, dónde avisar de errores y el crédito de los
-- datos (lo exige ForeverDB). Devuelve la altura que ocupa.
BuildAbout = function(parent)
    local version = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    version:SetPoint("TOPLEFT", 10, -8)
    version:SetText(ADDON_NAME .. " " .. ns.GetVersion())

    -- El mismo aviso que sale la primera vez (Welcome.lua): los datos
    -- pueden estar mal y cómo avisar.
    local warning = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    warning:SetPoint("TOPLEFT", version, "BOTTOMLEFT", 0, -8)
    warning:SetPoint("RIGHT", parent, "RIGHT", -10, 0)
    warning:SetJustifyH("LEFT")
    warning:SetSpacing(2)
    warning:SetText(L.WELCOME_TEXT)

    local bug = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    bug:SetPoint("TOPLEFT", warning, "BOTTOMLEFT", 0, -14)
    bug:SetText(L.REPORT_BUG)
    local bugUrl = UrlBox(parent, ns.ISSUES_URL, 300)
    bugUrl:SetPoint("LEFT", bug, "RIGHT", 12, 0)
    local bugDesc = parent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    bugDesc:SetPoint("TOPLEFT", bug, "BOTTOMLEFT", 0, -6)
    bugDesc:SetPoint("RIGHT", parent, "RIGHT", -10, 0) -- texto largo: en varias líneas
    bugDesc:SetJustifyH("LEFT")
    bugDesc:SetText(L.REPORT_BUG_DESC)

    local credit = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    credit:SetPoint("TOPLEFT", bugDesc, "BOTTOMLEFT", 0, -14)
    credit:SetText(L.DATA_CREDIT)
    local url = UrlBox(parent, "https://foreverdb.net", 170)
    url:SetPoint("LEFT", credit, "RIGHT", 12, 0)
    local creditDesc = parent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    creditDesc:SetPoint("TOPLEFT", credit, "BOTTOMLEFT", 0, -6)
    creditDesc:SetText(L.DATA_CREDIT_DESC .. " " .. L.DATA_CREDIT_COPY)
    -- Alto: los textos largos ocupan más o menos líneas según el ancho, así
    -- que se mide al colocar los grupos (ver Layout).
    return function()
        return 8 + 16 + 8 + warning:GetStringHeight() + 14 + 20 + 6 + bugDesc:GetStringHeight()
            + 14 + 20 + 6 + 14
    end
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
