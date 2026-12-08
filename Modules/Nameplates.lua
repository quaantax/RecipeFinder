local ADDON_NAME, ns = ...

-- Iconos junto a la placa de nombre de los enemigos que sueltan recetas que
-- te faltan o que has fijado: uno por profesión (el icono de la profesión),
-- de derecha a izquierda, como mucho MAX_ICONS. Se activa/desactiva con la
-- opción "nameplates".
--
-- Cómo funciona: el juego avisa con NAME_PLATE_UNIT_ADDED cada vez que
-- aparece una placa (unit = "nameplate1", "nameplate2"...) y con
-- NAME_PLATE_UNIT_REMOVED cuando desaparece. Las placas se reutilizan, así
-- que hay que actualizar el icono cada vez.

local ICON_SIZE = 14
local MAX_ICONS = 3

local icons = {} -- placa -> lista de texturas (una por profesión)

local function GetIcon(plate, i)
    local list = icons[plate]
    if not list then
        list = {}
        icons[plate] = list
    end
    local icon = list[i]
    if not icon then
        -- Lo colgamos de la placa base (no de su contenido), así funciona
        -- también con addons que cambian las placas (Plater, etc.). El
        -- primero pegado a la izquierda de la placa y los demás a su izquierda.
        icon = plate:CreateTexture(nil, "OVERLAY")
        icon:SetSize(ICON_SIZE, ICON_SIZE)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- sin el borde de los iconos
        if i == 1 then
            -- (se recoloca en cada actualización, ver AnchorFirst)
            icon:SetPoint("RIGHT", plate, "LEFT", 0, 0)
        else
            icon:SetPoint("RIGHT", list[i - 1], "LEFT", -1, 0)
        end
        list[i] = icon
    end
    return icon
end

-- Icono de Questie en esta placa ("suelta un objeto de misión"), o nil.
-- Questie lo pone en un marco sin nombre, hijo de la placa, con la textura en
-- .Icon (y la vacía al quitarlo); no da API para encontrarlo. No se puede
-- medir dónde está la barra de vida (el juego no deja medir las placas:
-- "Can't measure restricted regions"), así que lo buscamos por cómo es.
local function QuestieIcon(plate)
    for _, c in ipairs({ plate:GetChildren() }) do
        if c ~= plate.UnitFrame and c:IsShown() and type(c.Icon) == "table"
            and c.Icon.GetTexture and c.Icon:GetTexture() then
            return c
        end
    end
end

-- El primer icono va a la izquierda de la barra de vida, centrado con ella.
-- Si Questie ha puesto ahí su icono, a la izquierda del suyo (y a su altura),
-- para no taparlo. Si la placa no tiene la barra del juego (addons como
-- Plater), a la izquierda de la placa.
local function AnchorFirst(plate, icon)
    local bar = plate.UnitFrame and (plate.UnitFrame.healthBar or plate.UnitFrame.HealthBarsContainer)
    icon:ClearAllPoints()
    local ok, questie = pcall(QuestieIcon, plate)
    if ok and questie then
        icon.anchor = "questie" -- para /rfinder target
        icon:SetPoint("RIGHT", questie, "LEFT", -2, 0)
    elseif bar and bar.IsShown and bar:IsShown() then
        icon.anchor = "bar"
        icon:SetPoint("RIGHT", bar, "LEFT", -5, 0) -- 5 px de separación con la barra
    else
        icon.anchor = "plate"
        icon:SetPoint("RIGHT", plate, "LEFT", 0, 0)
    end
end

local function HideIcons(plate, from)
    for i = from, #(icons[plate] or {}) do icons[plate][i]:Hide() end
end

-- Profesiones de las recetas que interesan de este mob, sin repetir y
-- ordenadas por nombre. npcIDs: ver ns.GetUnitNpcIDs.
local function WantedProfessions(npcIDs)
    local seen, profs = {}, {}
    for _, itemID in ipairs(ns.GetWantedRecipesForNpcs(npcIDs)) do
        local prof = ns.Data.recipes[itemID].prof
        if not seen[prof] then
            seen[prof] = true
            profs[#profs + 1] = prof
        end
    end
    table.sort(profs, function(a, b) return ns.GetProfessionName(a) < ns.GetProfessionName(b) end)
    return profs
end

local function UpdatePlate(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate then return end

    local profs = {}
    -- UnitCanAttack puede dar un valor secreto (mazmorras): entonces se da
    -- por atacable (sólo marcamos mobs de nuestros datos, de todas formas).
    local okAttack, canAttack = pcall(UnitCanAttack, "player", unit)
    canAttack = okAttack and canAttack
    if issecretvalue and issecretvalue(canAttack) then canAttack = true end
    if ns.GetSetting("nameplates") and canAttack then
        -- Por el GUID o, si el juego lo oculta (mazmorras), por el nombre.
        profs = WantedProfessions(ns.GetUnitNpcIDs(unit))
    end

    local n = math.min(#profs, MAX_ICONS)
    if n > 0 then
        AnchorFirst(plate, GetIcon(plate, 1))
        -- El icono de misión del juego puede salir un poco después que la
        -- placa: volver a colocarlo en cuanto esté.
        C_Timer.After(0.2, function()
            if C_NamePlate.GetNamePlateForUnit(unit) == plate and icons[plate][1]:IsShown() then
                pcall(AnchorFirst, plate, icons[plate][1])
            end
        end)
    end
    for i = 1, n do
        local icon = GetIcon(plate, i)
        icon:SetTexture(ns.GetProfessionIcon(profs[i]))
        icon:Show()
    end
    HideIcons(plate, n + 1)
end

local function UpdateAllPlates()
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit then
            pcall(UpdatePlate, unit)
        else
            HideIcons(plate, 1)
        end
    end
end

if not C_NamePlate then return end -- cliente sin placas de nombre

-- Para /rfinder target: actualiza la placa de esa unidad sin pcall y dice
-- qué ha pasado (cuántos iconos, o el error).
function ns.DebugNameplate(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate then return "no nameplate for " .. unit end
    local ok, err = pcall(UpdatePlate, unit)
    if not ok then return "error: " .. tostring(err) end
    local shown = 0
    for _, icon in ipairs(icons[plate] or {}) do
        if icon:IsShown() then shown = shown + 1 end
    end
    local first = icons[plate] and icons[plate][1]
    local where = ""
    if first and first:IsShown() then
        where = (", next to %s"):format(tostring(first.anchor))
    end
    return ("%d icon(s)%s"):format(shown, where)
end

-- Al cambiar las misiones el juego pone o quita su icono de "suelta un objeto
-- de misión" en las placas: recolocar los nuestros (agrupado: el evento salta
-- muchas veces seguidas).
local relayoutPending = false
local function RelayoutSoon()
    if relayoutPending then return end
    relayoutPending = true
    C_Timer.After(0.3, function()
        relayoutPending = false
        for plate, list in pairs(icons) do
            if list[1] and list[1]:IsShown() then pcall(AnchorFirst, plate, list[1]) end
        end
    end)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:SetScript("OnEvent", function(_, event, unit)
    if event == "QUEST_LOG_UPDATE" then
        RelayoutSoon()
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        -- pcall: algunas placas (p. ej. aliados en mazmorras) son "prohibidas"
        -- y no se pueden modificar; en ese caso simplemente no hacemos nada.
        pcall(UpdatePlate, unit)
    else
        local plate = C_NamePlate.GetNamePlateForUnit(unit)
        if plate then HideIcons(plate, 1) end
    end
end)

ns.OnSettingChanged("nameplates", UpdateAllPlates)
-- Al fijar o quitar una receta cambia qué mobs interesan.
ns.OnPinsChanged(UpdateAllPlates)
