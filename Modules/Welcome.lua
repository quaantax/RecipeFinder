local ADDON_NAME, ns = ...
local L = ns.L

-- Ventanas de aviso que salen solas al entrar:
--   * Bienvenida (la primera vez): los datos vienen de varias fuentes
--     (algunos de Classic) y pueden estar mal; si encuentras algo, abre un
--     issue en GitHub. Sale una sola vez por cuenta (RecipeFinderDB.welcomeShown).
--     /rfinder welcome la vuelve a mostrar.
--   * Novedades (al actualizar): qué hay de nuevo en esta versión. Sale una
--     vez por cuenta cuando NEWS_ID cambia (RecipeFinderDB.newsSeen).
--     /rfinder news la vuelve a mostrar. Quien instala el addon por primera
--     vez ve sólo la bienvenida (las novedades se dan por vistas).

-- Cambiar NEWS_ID (y los textos NEWS_TEXT) cuando una versión traiga algo
-- que merezca avisar. Si no cambia, no sale nada al actualizar.
local NEWS_ID = "0.3.1"

-- Sólo en la 0.3.2 (quitar este bloque al cambiar NEWS_ID en la próxima
-- versión): la 0.3.1 enseñaba sus textos en español en cualquier cliente, así
-- que quien no juega en español vio las novedades en español. A ellos se las
-- volvemos a enseñar una vez, ya en su idioma; en español no cambia nada.
do
    local locale = GetLocale()
    if locale ~= "esES" and locale ~= "esMX" then NEWS_ID = "0.3.2" end
end

local WIDTH = 440

-- Ventana con título, texto, (opcional) enlace para copiar y botón "OK".
-- name: nombre global (para cerrarla con Escape). onHide: al cerrarla.
local function CreateDialog(name, title, text, url, okText, onHide)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, 10) -- la altura se ajusta al texto (ver Fit)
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
    tinsert(UISpecialFrames, name) -- se cierra con Escape

    f.title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    f.title:SetPoint("TOP", 0, -22)
    f.title:SetText(title)

    f.text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", 26, -50)
    f.text:SetWidth(WIDTH - 52)
    f.text:SetJustifyH("LEFT")
    f.text:SetSpacing(2)
    f.text:SetText(text)

    local extra = 0 -- alto de lo que va entre el texto y el botón
    if url then
        -- Enlace para copiar (el juego no abre webs).
        f.url = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        f.url:SetSize(WIDTH - 60, 20)
        f.url:SetPoint("TOP", f.text, "BOTTOM", 0, -14)
        f.url:SetAutoFocus(false)
        f.url:SetText(url)
        f.url:SetCursorPosition(0)
        f.url:SetScript("OnTextChanged", function(self, user)
            if user then self:SetText(url); self:HighlightText() end
        end)
        f.url:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        f.url:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

        f.copy = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        f.copy:SetPoint("TOP", f.url, "BOTTOM", 0, -4)
        f.copy:SetText(L.DATA_CREDIT_COPY)
        extra = 14 + 20 + 4 + 14
    end

    f.ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.ok:SetSize(120, 24)
    f.ok:SetPoint("BOTTOM", 0, 20)
    f.ok:SetText(okText)
    f.ok:SetScript("OnClick", function() f:Hide() end)

    f:SetScript("OnHide", onHide)

    -- Alto: título + texto + enlace + botón (el texto ya está maquetado).
    function f.Fit()
        f:SetHeight(50 + f.text:GetStringHeight() + extra + 20 + 24 + 20)
    end
    return f
end

---------------------------------------------------------------------------
-- Bienvenida
---------------------------------------------------------------------------
local welcome

function ns.ShowWelcome()
    welcome = welcome or CreateDialog("RecipeFinderWelcome", L.WELCOME_TITLE, L.WELCOME_TEXT,
        ns.ISSUES_URL, L.WELCOME_OK, function()
            -- Visto: no volver a mostrarla (salvo con /rfinder welcome).
            if RecipeFinderDB then RecipeFinderDB.welcomeShown = true end
        end)
    welcome.Fit()
    welcome:Show()
end

---------------------------------------------------------------------------
-- Novedades
---------------------------------------------------------------------------
local news

function ns.ShowNews()
    news = news or CreateDialog("RecipeFinderNews", L.NEWS_TITLE:format(NEWS_ID), L.NEWS_TEXT,
        nil, L.WELCOME_OK, function()
            -- Vistas: no volver a mostrarlas hasta la próxima novedad.
            if RecipeFinderDB then RecipeFinderDB.newsSeen = NEWS_ID end
        end)
    news.Fit()
    news:Show()
end

---------------------------------------------------------------------------
-- Al entrar: la bienvenida si es la primera vez; si no, las novedades si
-- hay alguna que no hayas visto. Un poco después de entrar, cuando ya se ha
-- cargado todo.
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
    if not RecipeFinderDB then return end
    if not RecipeFinderDB.welcomeShown then
        -- Instalación nueva: todo es nuevo, así que las novedades no hacen falta.
        RecipeFinderDB.newsSeen = NEWS_ID
        C_Timer.After(5, function()
            if not RecipeFinderDB.welcomeShown then ns.ShowWelcome() end
        end)
    elseif RecipeFinderDB.newsSeen ~= NEWS_ID then
        C_Timer.After(5, function()
            if RecipeFinderDB.newsSeen ~= NEWS_ID then ns.ShowNews() end
        end)
    end
end)
