local ADDON_NAME, ns = ...
local L = ns.L

-- Aviso de la primera vez: los datos vienen de varias fuentes (algunos de
-- Classic) y pueden estar mal; si encuentras algo, abre un issue en GitHub.
-- Sale una sola vez por cuenta (RecipeFinderDB.welcomeShown), unos segundos
-- después de entrar. /rfinder welcome lo vuelve a mostrar.

local WIDTH = 440
local window

local function CreateWindow()
    local f = CreateFrame("Frame", "RecipeFinderWelcome", UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, 10) -- la altura se ajusta al texto (ver ns.ShowWelcome)
    f:SetPoint("CENTER", 0, 80)
    f:SetFrameStrata("DIALOG")
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    f:SetBackdropColor(0.05, 0.04, 0.03, 0.95)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "RecipeFinderWelcome") -- se cierra con Escape

    f.title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    f.title:SetPoint("TOP", 0, -22)
    f.title:SetText(L.WELCOME_TITLE)

    f.text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", 26, -50)
    f.text:SetWidth(WIDTH - 52)
    f.text:SetJustifyH("LEFT")
    f.text:SetSpacing(2)
    f.text:SetText(L.WELCOME_TEXT)

    -- Enlace para copiar (el juego no abre webs).
    f.url = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.url:SetSize(WIDTH - 60, 20)
    f.url:SetPoint("TOP", f.text, "BOTTOM", 0, -14)
    f.url:SetAutoFocus(false)
    f.url:SetText(ns.ISSUES_URL)
    f.url:SetCursorPosition(0)
    f.url:SetScript("OnTextChanged", function(self, user)
        if user then self:SetText(ns.ISSUES_URL); self:HighlightText() end
    end)
    f.url:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    f.url:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    f.copy = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    f.copy:SetPoint("TOP", f.url, "BOTTOM", 0, -4)
    f.copy:SetText(L.DATA_CREDIT_COPY)

    f.ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.ok:SetSize(120, 24)
    f.ok:SetPoint("BOTTOM", 0, 20)
    f.ok:SetText(L.WELCOME_OK)
    f.ok:SetScript("OnClick", function() f:Hide() end)

    -- Visto: no volver a mostrarlo (salvo con /rfinder welcome).
    f:SetScript("OnHide", function()
        if RecipeFinderDB then RecipeFinderDB.welcomeShown = true end
    end)
    return f
end

function ns.ShowWelcome()
    window = window or CreateWindow()
    -- Alto: título + texto + enlace + botón (el texto ya está maquetado).
    window:SetHeight(50 + window.text:GetStringHeight() + 14 + 20 + 4 + 14 + 20 + 24 + 20)
    window:Show()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
    if RecipeFinderDB and RecipeFinderDB.welcomeShown then return end
    -- Un poco después de entrar, cuando ya se ha cargado todo.
    C_Timer.After(5, function()
        if not (RecipeFinderDB and RecipeFinderDB.welcomeShown) then ns.ShowWelcome() end
    end)
end)
