local ADDON_NAME, ns = ...
local L = ns.L

-- Contenido de la pestaña "Opciones" de la ventana (/rfinder options).

-- Casillas: clave de la opción y texto. Para añadir una opción nueva basta
-- con ponerla en ns.DEFAULT_SETTINGS (Core.lua) y en esta lista.
local CHECKBOXES = {
    { key = "minimap", label = L.OPT_MINIMAP, desc = L.OPT_MINIMAP_DESC },
    { key = "nameplates", label = L.OPT_NAMEPLATES, desc = L.OPT_NAMEPLATES_DESC },
    { key = "tooltipMobs", label = L.OPT_TOOLTIP_MOBS, desc = L.OPT_TOOLTIP_MOBS_DESC },
    { key = "tooltipItems", label = L.OPT_TOOLTIP_ITEMS, desc = L.OPT_TOOLTIP_ITEMS_DESC },
    { key = "tooltipChars", label = L.OPT_TOOLTIP_CHARS, desc = L.OPT_TOOLTIP_CHARS_DESC },
    { key = "tooltipKnownBy", label = L.OPT_TOOLTIP_KNOWN_BY, desc = L.OPT_TOOLTIP_KNOWN_BY_DESC },
    { key = "shopMarks", label = L.OPT_SHOP_MARKS, desc = L.OPT_SHOP_MARKS_DESC },
    { key = "merchantChat", label = L.OPT_MERCHANT_CHAT, desc = L.OPT_MERCHANT_CHAT_DESC },
    { key = "rowTooltipShift", label = L.OPT_ROW_SHIFT, desc = L.OPT_ROW_SHIFT_DESC },
    { key = "otherFaction", label = L.OPT_OTHER_FACTION, desc = L.OPT_OTHER_FACTION_DESC },
}

-- Construye las opciones dentro de "parent" (la página de opciones).
function ns.BuildOptions(parent)
    local subtitle = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", 12, -12)
    subtitle:SetText(L.OPT_SUBTITLE)

    local checks = {}
    local previous = subtitle
    for i, opt in ipairs(CHECKBOXES) do
        local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
        cb:SetSize(26, 26) -- algo más pequeñas para que quepan todas
        cb:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", i == 1 and -2 or 0, i == 1 and -12 or -18)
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
        previous = cb
    end

    -- Al mostrarse, marcar las casillas según las opciones guardadas (así las
    -- dos copias, la del addon y la del menú del juego, siempre coinciden).
    parent:SetScript("OnShow", function()
        for _, cb in ipairs(checks) do cb:SetChecked(ns.GetSetting(cb.key)) end
    end)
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
