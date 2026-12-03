local ADDON_NAME, ns = ...

-- Icono de pergamino junto a la placa de nombre de los enemigos que sueltan
-- recetas que te faltan. Se activa/desactiva con la opción "nameplates".
--
-- Cómo funciona: el juego avisa con NAME_PLATE_UNIT_ADDED cada vez que
-- aparece una placa (unit = "nameplate1", "nameplate2"...) y con
-- NAME_PLATE_UNIT_REMOVED cuando desaparece. Las placas se reutilizan, así
-- que hay que actualizar el icono cada vez.

local ICON = "Interface\\Icons\\INV_Scroll_03"
local ICON_SIZE = 18

local icons = {} -- placa -> textura del icono

local function GetIcon(plate)
    local icon = icons[plate]
    if not icon then
        -- Lo colgamos de la placa base (no de su contenido), así funciona
        -- también con addons que cambian las placas (Plater, etc.).
        icon = plate:CreateTexture(nil, "OVERLAY")
        icon:SetSize(ICON_SIZE, ICON_SIZE)
        icon:SetPoint("RIGHT", plate, "LEFT", 0, 0)
        icon:SetTexture(ICON)
        icons[plate] = icon
    end
    return icon
end

local function UpdatePlate(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate then return end

    local show = false
    if ns.GetSetting("nameplates") and UnitCanAttack("player", unit) then
        local npcID = ns.GetNpcIDFromGUID(UnitGUID(unit))
        show = npcID ~= nil and #ns.GetWantedRecipesForNpc(npcID) > 0
    end

    if show then
        GetIcon(plate):Show()
    elseif icons[plate] then
        icons[plate]:Hide()
    end
end

local function UpdateAllPlates()
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit then
            pcall(UpdatePlate, unit)
        elseif icons[plate] then
            icons[plate]:Hide()
        end
    end
end

if not C_NamePlate then return end -- cliente sin placas de nombre

local frame = CreateFrame("Frame")
frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
frame:SetScript("OnEvent", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" then
        -- pcall: algunas placas (p. ej. aliados en mazmorras) son "prohibidas"
        -- y no se pueden modificar; en ese caso simplemente no hacemos nada.
        pcall(UpdatePlate, unit)
    else
        local plate = C_NamePlate.GetNamePlateForUnit(unit)
        if plate and icons[plate] then icons[plate]:Hide() end
    end
end)

ns.OnSettingChanged("nameplates", UpdateAllPlates)
