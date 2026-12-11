local ADDON_NAME, ns = ...
local L = ns.L

-- Botón redondo en el borde del minimapa:
--   clic izquierdo: abrir/cerrar la ventana
--   clic derecho:   opciones
--   arrastrar:      moverlo alrededor del minimapa (la posición se guarda)

local ICON = "Interface\\Icons\\INV_Scroll_03"

local button

-- Coloca el botón en el borde del minimapa según un ángulo (en grados).
local function UpdatePosition()
    local angle = math.rad(ns.GetSetting("minimapAngle") or 220)
    local radius = Minimap:GetWidth() / 2 + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- Mientras se arrastra: calcular el ángulo entre el centro del minimapa y el ratón.
local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local angle = math.deg(math.atan2(py / scale - my, px / scale - mx))
    RecipeFinderDB.settings.minimapAngle = angle
    UpdatePosition()
end

-- Muestra u oculta el "!" (se llama al cambiar tus niveles de profesión).
function ns.UpdateMinimapAlert()
    if not button then return end
    local on = ns.AnyLearnableRank and ns.AnyLearnableRank()
    button.alert:SetShown(on)
    if on then
        if not button.alert.anim:IsPlaying() then button.alert.anim:Play() end
    else
        button.alert.anim:Stop()
    end
end

-- Tooltip del botón (y del menú de addons del minimapa; drag: si dice que
-- se puede arrastrar, sólo en el botón).
local function ShowTooltip(owner, drag)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("RecipeFinder")
    GameTooltip:AddLine(L.MINIMAP_LEFT, 1, 1, 1)
    GameTooltip:AddLine(L.MINIMAP_RIGHT, 1, 1, 1)
    if drag then GameTooltip:AddLine(L.MINIMAP_DRAG, 0.6, 0.6, 0.6) end
    -- Las profesiones que pueden subir de rango (lo que avisa el "!").
    local first = true
    for prof in pairs(ns.professionSkills) do
        local index = ns.GetLearnableRank(prof)
        if index then
            if first then GameTooltip:AddLine(" "); first = false end
            local r = ns.PROFESSION_RANKS[index]
            GameTooltip:AddLine("|T" .. ns.GetProfessionIcon(prof) .. ":14:14|t "
                .. L.RANK_UP:format(L["RANK_" .. r.key], ns.GetProfessionName(prof),
                    ns.PROFESSION_RANKS[index - 1].cap, r.cap), 0.3, 1, 0.3, true)
        end
    end
    GameTooltip:Show()
end

-- En el menú "Addons" del minimapa (AddonCompartmentFrame, el del número de
-- addons arriba a la derecha): clic izquierdo, la ventana; derecho, las
-- opciones. Sale siempre, aunque el botón del minimapa esté oculto.
local function RegisterCompartment()
    if not (AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon) then return end
    AddonCompartmentFrame:RegisterAddon({
        text = "RecipeFinder",
        icon = "Interface\\Icons\\INV_Scroll_03",
        notCheckable = true,
        func = function(_, inputData)
            local mouseButton = type(inputData) == "table" and inputData.buttonName or inputData
            if mouseButton == "RightButton" then
                ns.OpenOptions()
            else
                ns.ToggleBrowser()
            end
        end,
        funcOnEnter = function(owner) ShowTooltip(owner, false) end,
        funcOnLeave = function() GameTooltip:Hide() end,
    })
end

local function CreateButton()
    button = CreateFrame("Button", "RecipeFinderMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    -- Las tres texturas clásicas de los botones del minimapa: fondo, icono y borde.
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- recorta el marco del icono
    icon:SetPoint("TOPLEFT", 7, -6)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    -- Aviso: un "!" amarillo que late arriba a la derecha cuando alguna
    -- profesión puede aprender ya su siguiente rango (ns.UpdateMinimapAlert).
    local alert = CreateFrame("Frame", nil, button)
    alert:SetSize(16, 16)
    alert:SetPoint("CENTER", button, "TOPRIGHT", -7, -7)
    alert:SetFrameLevel(button:GetFrameLevel() + 2)
    local mark = alert:CreateTexture(nil, "OVERLAY")
    mark:SetAllPoints()
    mark:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
    alert.anim = alert:CreateAnimationGroup()
    alert.anim:SetLooping("BOUNCE")
    local fade = alert.anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.35)
    fade:SetDuration(0.8)
    alert:Hide()
    button.alert = alert

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            ns.OpenOptions()
        else
            ns.ToggleBrowser()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", OnDragUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    button:SetScript("OnEnter", function(self) ShowTooltip(self, true) end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    UpdatePosition()
end

-- Crear el botón al entrar al juego (cuando ya están cargadas las opciones).
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
    CreateButton()
    pcall(RegisterCompartment)
    button:SetShown(ns.GetSetting("minimap"))
    ns.UpdateMinimapAlert()
end)

ns.OnSettingChanged("minimap", function(value)
    if button then button:SetShown(value) end
end)
