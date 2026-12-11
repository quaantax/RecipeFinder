local ADDON_NAME, ns = ...
local L = ns.L

-- Ventana principal (/rfinder):
--   arriba:     profesión activa, buscador y filtros
--   izquierda:  lista de recetas que te faltan (panel con marco)
--   derecha:    detalle de la receta seleccionada (panel del mismo tamaño)
--   lateral:    pestañas con el icono de cada profesión y, abajo, la tuerca
--               de opciones

-- TAB_BAR: la fila de pestañas de arriba (Recetas | Instructores), bajo el
-- título; las páginas empiezan debajo de ella.
local TAB_BAR = 30
local WIDTH, HEIGHT = 780, 538 + TAB_BAR
local ROW_HEIGHT = 20
local NUM_ROWS = 19
-- Dos paneles del mismo tamaño (lista a la izquierda, detalle a la derecha),
-- cada uno con su marco.
local PANEL_X = 12                         -- margen izquierdo de la ventana
local PANEL_TOP = -94                      -- donde empiezan los paneles
local PANEL_GAP = 10                       -- separación entre los dos
local PANEL_WIDTH = (WIDTH - 2 * PANEL_X - PANEL_GAP) / 2
local COLUMNS_HEIGHT = 18                  -- cabecera "Nombre / Fuente / Nivel" de la lista
local PANEL_HEIGHT = NUM_ROWS * ROW_HEIGHT + 12 + COLUMNS_HEIGHT
local RIGHT_X = PANEL_X + PANEL_WIDTH + PANEL_GAP
-- Ancho útil de cada panel (descontando márgenes y la barra de scroll).
local CONTENT_WIDTH = PANEL_WIDTH - 6 - 30
local LIST_WIDTH = CONTENT_WIDTH + 30      -- (las filas miden LIST_WIDTH - 30)
local WORLD_PAGE = 20 -- mobs de drop mundial que se añaden con cada "mostrar más"

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

local RANK_NAMES = { [1] = L.RANK_ELITE, [2] = L.RANK_RARE_ELITE, [3] = L.RANK_BOSS, [4] = L.RANK_RARE }

-- Estado de la ventana: qué filtros hay puestos y qué está seleccionado.
local state = {
    prof = nil,         -- profesión mostrada ("enchanting"...)
    search = "",        -- texto del buscador (en minúsculas y sin tildes)
    -- Categorías visibles (el desplegable "Filtros"). Todas activas al empezar.
    filters = { loot = true, quest = true, vendor = true, trainer = true, container = true, object = true },
    selected = nil,     -- itemID de la receta seleccionada
    char = nil,         -- personaje que se ve ("Nombre-Reino"); nil = el conectado
    worldShown = 20,    -- cuántos mobs de un drop mundial se muestran
    list = {},          -- itemIDs que pasan los filtros, ya ordenados
    rows = {},          -- lo que enseña la lista: itemIDs y, si se agrupa, cabeceras
    collapsedGroups = {}, -- grupos plegados ("profesión:grupo" = true)
    pinnedView = false, -- viendo las recetas fijadas (de todas las profesiones)
    zoneView = false, -- viendo las recetas de tu zona (de todas tus profesiones)
    trainersProf = nil, -- profesión de la pantalla de instructores
    trainersRank = nil, -- rango elegido en esa pantalla (nil = tu siguiente)
    trainersRankProf = nil, -- profesión de ese rango (al cambiar, se vuelve al siguiente)
}

-- Vista de varias profesiones a la vez: las fijadas o las de tu zona.
local function MultiView() return state.pinnedView or state.zoneView end

-- Redibuja la pantalla de instructores (si está abierta). Se define al
-- crearla (BuildTrainersPage); declarada aquí para que la vea todo el archivo.
local UpdateTrainersPage

-- Personaje cuya lista se está viendo (state.char, clave "Nombre-Reino"):
-- por defecto el conectado. Sus profesiones y recetas conocidas salen de lo
-- guardado en RecipeFinderDB.
local function ViewChar() return state.char or ns.charKey end
local function ViewProfs() return ns.GetCharProfessions(ViewChar()) end
local function ViewKnown(recipe) return ns.IsRecipeKnownByChar(ViewChar(), recipe) end

local frame -- la ventana; se crea la primera vez que se abre

-- Estilo de la ventana de profesiones de Forever (ProfessionsFrame): marco de
-- metal con retrato redondo, fondo de la página, paneles con borde interior,
-- barra de nivel, buscador con lupa y cabeceras de sección como las de su
-- lista de recetas. Sólo si el cliente tiene esas plantillas y texturas; si
-- no, el aspecto clásico de antes.
local function HasTemplate(name)
    return C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo(name) and true or false
end
local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) and true or false
end
local MODERN = HasTemplate("PortraitFrameTemplate") and HasAtlas("Profession-Background-Overview")
-- Cabeceras de categoría de la lista de recetas de la profesión (sacadas con
-- /rfinder frame): fondo common-button-list-collapseExpand y -/+ a la derecha.
local RECIPE_HEADER = HasAtlas("common-button-list-collapseExpand") and HasAtlas("common-button-list-minus")

-- Tooltip propio con fondo oscuro, para los iconos de categoría y los enlaces
-- de ubicación. No tocamos el GameTooltip del juego para no oscurecer los
-- tooltips de todo lo demás. El marco del tooltip (NineSlice) es un hijo, así
-- que se dibuja ENCIMA de esta textura negra: su fondo semitransparente queda
-- sobre negro y se ve oscuro.
local tip = CreateFrame("GameTooltip", "RecipeFinderTooltip", UIParent, "GameTooltipTemplate")
tip:SetFrameStrata("TOOLTIP")
local tipBg = tip:CreateTexture(nil, "BACKGROUND", nil, -8)
tipBg:SetPoint("TOPLEFT", 3, -3)
tipBg:SetPoint("BOTTOMRIGHT", -3, 3)
tipBg:SetColorTexture(0, 0, 0, 0.95)

---------------------------------------------------------------------------
-- Categorías: de dónde sale una receta. Cada una con un icono del juego.
---------------------------------------------------------------------------
local CATEGORY_ORDER = { "loot", "object", "container", "quest", "vendor", "trainer" }
local CATEGORIES = {
    loot    = { label = L.CAT_LOOT,    icon = "Interface\\Icons\\INV_Misc_Bag_10" },
    quest   = { label = L.CAT_QUEST,   icon = "Interface\\GossipFrame\\AvailableQuestIcon" },
    vendor  = { label = L.CAT_VENDOR,  icon = "Interface\\GossipFrame\\VendorGossipIcon" },
    trainer = { label = L.CAT_TRAINER, icon = "Interface\\GossipFrame\\TrainerGossipIcon" },
    container = { label = L.CAT_CONTAINER, icon = "Interface\\Icons\\INV_Misc_Gift_01" },
    object  = { label = L.CAT_OBJECT,  icon = "Interface\\Icons\\INV_Box_01" },
}
-- Como mucho, un icono por categoría en cada fila de la lista.
local MAX_ROW_ICONS = #CATEGORY_ORDER
local CAT_ICON_SIZE = 17 -- tamaño de esos iconos (la fila mide ROW_HEIGHT = 20)
local CAT_ICON_STEP = CAT_ICON_SIZE + 2 -- de un icono al siguiente
-- El botín que se liga al recogerlo lleva su propio icono (calavera).
local BOP_ICON = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"
-- Marca verde de "ya aprendida" (la de las comprobaciones de banda).
local READY_CHECK_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"

-- Estrella de las recetas fijadas: la de favoritos de la casa de subastas
-- si el cliente la tiene; si no, la estrella de las marcas de banda.
local PIN_ATLAS = HasAtlas("auctionhouse-icon-favorite") and "auctionhouse-icon-favorite"
local PIN_ATLAS_OFF = HasAtlas("auctionhouse-icon-favorite-off") and "auctionhouse-icon-favorite-off"
local PIN_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
-- Pone la estrella en una textura: encendida (fijada) o apagada.
local function SetPinTexture(tex, on)
    if on and PIN_ATLAS then
        tex:SetAtlas(PIN_ATLAS)
        tex:SetDesaturated(false)
        tex:SetAlpha(1)
    elseif not on and PIN_ATLAS_OFF then
        tex:SetAtlas(PIN_ATLAS_OFF)
        tex:SetDesaturated(false)
        tex:SetAlpha(1)
    else
        tex:SetTexture(PIN_TEXTURE)
        tex:SetDesaturated(not on)
        tex:SetAlpha(on and 1 or 0.5)
    end
end
-- Para el tooltip de los mobs: la estrella como texto (|T...|t o |A...|a).
ns.PIN_ICON_TEXT = PIN_ATLAS and ("|A:" .. PIN_ATLAS .. ":12:12|a") or ("|T" .. PIN_TEXTURE .. ":12:12|t")

-- Tipo de fuente (drop, world, quest...) -> categoría.
local SOURCE_CATEGORY = {
    drop = "loot", world = "loot", quest = "quest", vendor = "vendor", trainer = "trainer",
    container = "container", object = "object",
}

-- Conjunto de categorías de una receta: { loot = true, vendor = true, ... }
local function GetCategories(recipe)
    local cats = {}
    for _, s in ipairs(ns.GetAvailableSources(recipe)) do
        local cat = SOURCE_CATEGORY[s.type]
        if cat then cats[cat] = true end
    end
    return cats
end

-- Una receta pasa el filtro si alguna de sus categorías está activada.
local function PassesFilters(recipe)
    local any = false
    for cat in pairs(GetCategories(recipe)) do
        any = true
        if state.filters[cat] then return true end
    end
    -- Sin fuente conocida (recetas nuevas de Forever leídas de la ventana de
    -- la profesión): sólo con todos los filtros activados.
    if not any then
        for _, cat in ipairs(CATEGORY_ORDER) do
            if not state.filters[cat] then return false end
        end
        return true
    end
    return false
end

---------------------------------------------------------------------------
-- Agrupar por pieza de equipo
---------------------------------------------------------------------------
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

-- Orden de las piezas, de la cabeza a los pies y luego armas y bolsas (el
-- mismo que la ventana de personaje). La túnica cuenta como pecho.
local SLOT_ORDER = {
    "INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_CLOAK", "INVTYPE_CHEST",
    "INVTYPE_BODY", "INVTYPE_TABARD", "INVTYPE_WRIST", "INVTYPE_HAND", "INVTYPE_WAIST",
    "INVTYPE_LEGS", "INVTYPE_FEET", "INVTYPE_FINGER", "INVTYPE_TRINKET",
    "INVTYPE_WEAPON", "INVTYPE_2HWEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND",
    "INVTYPE_SHIELD", "INVTYPE_HOLDABLE", "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT",
    "INVTYPE_THROWN", "INVTYPE_AMMO", "INVTYPE_BAG", "INVTYPE_QUIVER",
}
local SLOT_RANK = {}
for i, slot in ipairs(SLOT_ORDER) do SLOT_RANK[slot] = i end
local SLOT_ALIAS = { INVTYPE_ROBE = "INVTYPE_CHEST" }

-- Grupo de una receta: { key, label, order }. Se calcula una vez y se guarda.
--   * Si fabrica algo equipable: la pieza (Cabeza, Pecho, Dos manos...).
--   * Si fabrica otra cosa: el tipo de objeto (Poción, Comida y bebida...).
--   * Encantamientos (no fabrican objeto): lo que hay antes de " - " o ":"
--     en el nombre ("Brazales", "Capa"...).
--   * Si no se sabe: "Otros", al final.
local groupCache = {}
local function GetRecipeGroup(itemID)
    local g = groupCache[itemID]
    if g then return g end
    local recipe = ns.Data.recipes[itemID]
    local product = recipe and recipe.product or 0
    if product > 0 and GetItemInfoInstant then
        local _, itemType, itemSubType, equipLoc = GetItemInfoInstant(product)
        equipLoc = SLOT_ALIAS[equipLoc] or equipLoc
        if equipLoc and SLOT_RANK[equipLoc] and _G[equipLoc] then
            g = { key = equipLoc, label = _G[equipLoc], order = SLOT_RANK[equipLoc] }
        elseif itemSubType and itemSubType ~= "" then
            g = { key = "type:" .. itemSubType, label = itemSubType, order = 100 }
        elseif itemType and itemType ~= "" then
            g = { key = "type:" .. itemType, label = itemType, order = 100 }
        end
    elseif recipe and recipe.prof == "enchanting" then
        local short = ns.GetRecipeShortName(itemID)
        local part = short:match("^(.-)%s+%-%s+") or short:match("^(.-):")
        if part and part ~= "" then
            part = part:gsub("^%l", string.upper)
            g = { key = "ench:" .. part:lower(), label = part, order = 100 }
        end
    end
    -- Sin información (p. ej. el objeto aún no está en la caché): no se
    -- guarda, para volver a intentarlo la próxima vez.
    if not g then return { key = "other", label = L.GROUP_OTHER, order = 1000 } end
    groupCache[itemID] = g
    return g
end

-- Nombre en la lista. Agrupando por pieza, los encantamientos van sin la
-- pieza delante, que ya dice la cabecera del grupo:
--   "Arma: cruzado" -> "Cruzado" (bajo "Arma")
local function ListName(itemID)
    local short = ns.GetRecipeShortName(itemID)
    local recipe = ns.Data.recipes[itemID]
    if MultiView() or not ns.GetSetting("groupBySlot")
        or not (recipe and recipe.prof == "enchanting") then
        return short
    end
    if GetRecipeGroup(itemID).key:sub(1, 5) ~= "ench:" then return short end
    local rest = short:match("^.-%s+%-%s+(.+)$") or short:match("^.-:%s*(.+)$")
    if not rest or rest == "" then return short end
    return (rest:gsub("^%l", string.upper))
end

-- Filas de la lista a partir de state.list (ya ordenada): sin agrupar, las
-- recetas tal cual; agrupando, una cabecera por grupo con sus recetas debajo
-- (si no está plegado). Dentro de cada grupo se respeta el orden elegido.
local function BuildRows()
    wipe(state.rows)
    -- Recetas fijadas: siempre agrupadas por profesión.
    local byProf = MultiView()
    if not byProf and not ns.GetSetting("groupBySlot") then
        for i, itemID in ipairs(state.list) do state.rows[i] = itemID end
        return
    end
    local groups, order = {}, {}
    for _, itemID in ipairs(state.list) do
        local info
        if byProf then
            local prof = ns.Data.recipes[itemID].prof
            info = { key = "prof:" .. prof, label = ns.GetProfessionName(prof), order = 0 }
        else
            info = GetRecipeGroup(itemID)
        end
        local g = groups[info.key]
        if not g then
            g = { key = info.key, label = info.label, order = info.order, items = {} }
            groups[info.key] = g
            order[#order + 1] = g
        end
        g.items[#g.items + 1] = itemID
    end
    table.sort(order, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.label < b.label
    end)
    for _, g in ipairs(order) do
        local collapseKey = (byProf and (state.zoneView and "zone" or "pinned") or (state.prof or "")) .. ":" .. g.key
        local collapsed = state.collapsedGroups[collapseKey] or false
        state.rows[#state.rows + 1] = {
            header = collapseKey, label = g.label, count = #g.items, collapsed = collapsed,
        }
        if not collapsed then
            for _, itemID in ipairs(g.items) do state.rows[#state.rows + 1] = itemID end
        end
    end
end

---------------------------------------------------------------------------
-- Filtrado y ordenación
---------------------------------------------------------------------------
-- ¿La receta coincide con lo buscado? Se mira el nombre que se muestra, el
-- del objeto en el idioma del juego y el inglés de los datos: así se
-- encuentra en cualquiera de los dos idiomas, aunque el juego aún no tenga
-- el nombre traducido en caché.
local function MatchesSearch(itemID, recipe)
    local find = state.search
    if ns.SearchText(ns.GetRecipeName(itemID)):find(find, 1, true) then return true end
    if recipe.name and ns.SearchText(recipe.name):find(find, 1, true) then return true end
    local localized = itemID > 0 and GetItemInfo(itemID)
    return localized and ns.SearchText(localized):find(find, 1, true) and true or false
end

local function RebuildList()
    wipe(state.list)
    -- "Puedo aprenderla ya": sólo las que tu nivel permite. No se aplica al
    -- ver una profesión que no tienes (no saldría ninguna).
    -- Tampoco en las recetas fijadas (son de varias profesiones).
    local rank = ViewProfs()[state.prof] or 0
    local learnableOnly = ns.GetSetting("learnableOnly") and not state.other and not MultiView()
    -- "Recetas de esta zona": las que se consiguen donde estás, de todas
    -- tus profesiones (sin zona conocida no sale ninguna).
    local zone = state.zoneView and ns.GetPlayerZone()
    for itemID, recipe in pairs(ns.Data.recipes) do
        local inView
        if state.pinnedView then
            inView = ns.IsRecipePinned(itemID)
        elseif state.zoneView then
            -- De tus profesiones, o de todas con "Mostrar todas las profesiones".
            inView = (ns.GetSetting("zoneAllProfs") or ViewProfs()[recipe.prof] ~= nil)
                and zone and ns.IsRecipeInZone(itemID, zone)
        else
            inView = recipe.prof == state.prof
        end
        if inView
            and (ns.GetSetting("showKnown") or not ViewKnown(recipe))
            and (not learnableOnly or ns.GetRecipeSkill(recipe) <= rank)
            -- "Ocultar BoP": sólo viendo una profesión que no tienes (esas
            -- recetas, si te tocan, no las podrías aprender ni pasar a otro).
            and not (state.other and not MultiView() and recipe.bop and ns.GetSetting("hideBop"))
            and PassesFilters(recipe)
            and (state.search == "" or MatchesSearch(itemID, recipe))
        then
            state.list[#state.list + 1] = itemID
        end
    end
    -- Orden: la columna elegida en la cabecera (nivel, nombre o fuente),
    -- ascendente o descendente; a igualdad, por nivel y luego por nombre.
    -- Calculamos los valores una vez por receta (no en cada comparación).
    local sortBy = ns.GetSetting("sortBy") or "level"
    local asc = ns.GetSetting("sortAsc") ~= false
    local skill, name, source = {}, {}, {}
    for _, key in ipairs(state.list) do
        local recipe = ns.Data.recipes[key]
        skill[key] = ns.GetRecipeSkill(recipe)
        name[key] = ns.GetRecipeShortName(key):lower()
        -- Fuente: la primera categoría de la receta en el orden de los
        -- filtros (botín, cofre, contenedor, misión, vendedor, instructor);
        -- sin fuente conocida, al final.
        local cats, first = GetCategories(recipe), #CATEGORY_ORDER + 1
        for i, cat in ipairs(CATEGORY_ORDER) do
            if cats[cat] then first = i break end
        end
        source[key] = first
    end
    local primary = (sortBy == "name" and name) or (sortBy == "source" and source) or skill
    table.sort(state.list, function(a, b)
        if primary[a] ~= primary[b] then
            if asc then return primary[a] < primary[b] end
            return primary[a] > primary[b]
        end
        if skill[a] ~= skill[b] then return skill[a] < skill[b] end
        if name[a] ~= name[b] then return name[a] < name[b] end
        return a < b
    end)
    BuildRows()
end

---------------------------------------------------------------------------
-- Panel de detalle
---------------------------------------------------------------------------
local function ColorText(hex, text)
    return "|cff" .. hex .. text .. "|r"
end

-- Sin probabilidad (fuentes vistas por ti, ver Learn.lua): nil.
-- classic: es el dato de Classic (puede ser distinto en Forever): "~" delante.
local function FormatChance(chance, classic)
    if not chance or chance <= 0 then return nil end
    local text = chance >= 1 and ("%d%%"):format(chance + 0.5) or ("%.2f%%"):format(chance)
    return classic and ("~" .. text) or text
end

-- Explicación de dónde sale un % (al pasar el ratón por la fila).
local function ChanceOrigin(chance, classic, kills)
    if not chance or chance <= 0 then return nil end
    if classic then return L.CHANCE_CLASSIC end
    if kills and kills > 0 then return L.CHANCE_FOREVER:format(kills) end
    return L.CHANCE_FOREVERDB
end

-- Nombre del NPC y, aparte, "(nivel 28, élite)".
local function NpcParts(npcID)
    local npc = ns.Data.npcs[npcID]
    if not npc then return "NPC " .. npcID, "" end
    local extra = RANK_NAMES[npc.rank] and (", " .. RANK_NAMES[npc.rank]) or ""
    -- NPC vistos por ti sin nivel conocido: sólo el rango (si lo hay).
    if (npc.minLevel or 0) <= 0 then
        return npc.name, extra ~= "" and ("(" .. extra:sub(3) .. ")") or ""
    end
    local level = npc.minLevel == npc.maxLevel and npc.minLevel or (npc.minLevel .. "-" .. npc.maxLevel)
    return npc.name, ("(%s %s%s)"):format(L.LEVEL, level, extra)
end

-- Bloque de una fuente (una fila en el detalle):
--   name   nombre (blanco)            sub    texto gris tras el nombre
--   right  texto a la derecha (%)     kind/id  sitio en el mapa (si lo hay)
-- Si el sitio tiene posición en el mapa, la fila entera es clicable.
local function Entry(name, sub, right, kind, id)
    local e = { entry = true, name = name, sub = sub, right = right }
    if kind then
        e.kind, e.id = kind, id
        e.loc = ns.GetPlaceLocation(kind, id)
        local pos = ns.GetPlacePosition(kind, id)
        e.clickable = pos and pos.mapID and true or false
    end
    return e
end


-- Nombre de un contenedor (definido en Tooltip.lua).
local function ContainerName(itemID)
    return ns.GetContainerName(itemID)
end

-- Agrupa fuentes por nombre ("Solid Chest" puede ser 10 cofres distintos):
-- devuelve una lista { name, chance (la mayor), id (uno con posición), count }.
local function GroupByName(sources, getName, hasPosition)
    local groups, order = {}, {}
    for _, s in ipairs(sources) do
        local id = s.object or s.item
        local name = getName(id)
        local g = groups[name]
        if not g then
            g = { name = name, chance = 0, count = 0 }
            groups[name] = g
            order[#order + 1] = g
        end
        -- Para cofres contamos sitios del mundo, no variantes del cofre.
        local obj = s.object and ns.Data.objects[s.object]
        g.count = g.count + (obj and obj.spawnCount or 1)
        if (s.chance or 0) > g.chance then g.chance, g.classic = s.chance, s.classic end
        if not g.id or (hasPosition and not hasPosition(g.id) and hasPosition(id)) then g.id = id end
    end
    table.sort(order, function(a, b) return a.chance > b.chance end)
    return order
end

-- Secciones plegadas (clic en el título). Se guardan en RecipeFinderDB para
-- que sigan igual al cambiar de receta y entre sesiones.
local function CollapsedSections()
    RecipeFinderDB.collapsed = RecipeFinderDB.collapsed or {}
    return RecipeFinderDB.collapsed
end

local UpdateDetail -- se define más abajo (las cabeceras la llaman al hacer clic)

-- El detalle se construye como una lista de bloques, en orden:
--   { text = "líneas..." }                       -> un FontString
--   { header = clave, icon, title, extra, collapsed } -> un botón de cabecera
local function BuildDetailBlocks(itemID)
    local recipe = ns.Data.recipes[itemID]
    local blocks, lines = {}, {}
    local hidden = false -- ¿está plegada la sección actual?
    -- add: línea de contenido (no se muestra si la sección está plegada).
    local add = function(s) if not hidden then lines[#lines + 1] = s end end
    -- Pasa las líneas acumuladas a un bloque de texto.
    local function flush()
        if #lines > 0 then blocks[#blocks + 1] = { text = table.concat(lines, "\n") } end
        lines = {}
    end
    -- Cabecera de sección (botón con fondo; clic = plegar/desplegar).
    local function header(key, icon, title, extra)
        flush()
        hidden = CollapsedSections()[key] and true or false
        blocks[#blocks + 1] = { header = key, icon = icon, title = title, extra = extra, collapsed = hidden }
    end
    -- Fila de una fuente (ver Entry); tampoco sale si la sección está plegada.
    local function entry(e)
        if hidden then return end
        flush()
        blocks[#blocks + 1] = e
    end
    -- % en dorado (los de Classic, con "~" y un dorado más apagado).
    local function chanceText(chance, classic)
        local text = FormatChance(chance, classic)
        return text and ColorText(classic and "c9a74a" or "ffd100", text)
    end
    -- Fila con % y su explicación al pasar el ratón.
    local function chanceEntry(name, sub, chance, classic, kills, kind, id)
        local e = Entry(name, sub, chanceText(chance, classic), kind, id)
        e.chanceTip = ChanceOrigin(chance, classic, kills)
        return e
    end

    local rank = ViewProfs()[recipe.prof] or 0
    local skill = ns.GetRecipeSkill(recipe)
    local skillColor = select(4, ns.GetRecipeDifficulty(recipe, rank))
    local line = ("%s %s"):format(ns.GetProfessionName(recipe.prof), ColorText(skillColor, "(" .. skill .. ")"))
    -- Los cuatro niveles en que cambia de color, como en las webs de recetas:
    -- naranja hasta amarillo, verde y gris (ahí ya no da puntos).
    local c = recipe.colors
    if c then
        local D = ns.DIFFICULTY
        line = line .. "   " .. ColorText(D.orange[4], skill) .. " " .. ColorText(D.yellow[4], c[2])
            .. " " .. ColorText(D.green[4], c[3]) .. " " .. ColorText(D.grey[4], c[4])
    end
    add(line)
    if recipe.bop then add(ColorText("ffd100", L.BOP)) end
    if ViewKnown(recipe) then add(READY_CHECK_ICON .. " " .. ColorText("40ff40", L.ALREADY_KNOWN)) end

    local drops, trainers, containers, objects, others = {}, {}, {}, {}, {}
    for _, s in ipairs(ns.GetAvailableSources(recipe)) do
        if s.type == "drop" then drops[#drops + 1] = s
        elseif s.type == "trainer" then trainers[#trainers + 1] = s
        elseif s.type == "container" then containers[#containers + 1] = s
        elseif s.type == "object" then objects[#objects + 1] = s
        else others[#others + 1] = s end
    end

    -- Cofres y objetos del mundo, agrupados por nombre, con ubicación clicable.
    if #objects > 0 then
        header("object", CATEGORIES.object.icon, L.FOUND_IN_OBJECTS)
        local groups = GroupByName(objects,
            function(id) local o = ns.Data.objects[id]; return o and o.name or ("#" .. id) end,
            function(id) return ns.HasPlacePosition(ns.Data.objects[id]) end)
        for _, g in ipairs(groups) do
            local places = g.count > 1 and L.N_PLACES:format(g.count) or ""
            entry(chanceEntry(g.name, places, g.chance, g.classic, nil, "obj", g.id))
        end
    end

    -- Contenedores: objetos que se abren (regalos, sacos, cajas de seguridad).
    if #containers > 0 then
        header("container", CATEGORIES.container.icon, L.FOUND_IN_CONTAINERS)
        for _, g in ipairs(GroupByName(containers, ContainerName)) do
            entry(chanceEntry(g.name, "", g.chance, g.classic))
        end
    end

    -- Instructores: todos enseñan lo mismo por el mismo precio, así que
    -- ponemos el coste una vez y luego la lista con sus ubicaciones.
    if #trainers > 0 then
        local cost = (trainers[1].cost or 0) > 0 and ns.FormatMoney(trainers[1].cost) or nil
        header("trainer", CATEGORIES.trainer.icon, L.TRAINERS, cost)
        for _, s in ipairs(trainers) do
            local name, sub = NpcParts(s.npc)
            entry(Entry(name, sub, nil, "npc", s.npc))
        end
    end

    if #drops > 0 then
        header("drop", recipe.bop and BOP_ICON or CATEGORIES.loot.icon, L.DROPPED_BY)
        for _, s in ipairs(drops) do
            local name, sub = NpcParts(s.npc)
            entry(chanceEntry(name, sub, s.chance, s.classic, s.kills, "npc", s.npc))
        end
    end

    -- Vendedores y misiones: una sola cabecera por tipo, aunque haya varios.
    local lastType
    for _, s in ipairs(others) do
        if s.type == "world" then
            header("world", recipe.bop and BOP_ICON or CATEGORIES.loot.icon, L.WORLD_DROP_TITLE)
            -- mobs = 0: cualquier mob de esos niveles (ForeverDB no dice cuántos).
            if (s.mobs or 0) > 0 then
                add("  " .. L.WORLD_DROP_DETAIL:format(s.mobs, s.minLevel, s.maxLevel, FormatChance(s.chance) or "?"))
            else
                add("  " .. L.WORLD_DROP_ANY:format(s.minLevel, s.maxLevel))
            end
            -- Lista plana { npc, %, npc, %, ... }: mostramos state.worldShown mobs.
            local list = ns.Data.worldDrops and ns.Data.worldDrops[itemID] or {}
            local total = #list / 2
            for i = 1, math.min(state.worldShown, total) do
                -- % negativo: el de Classic.
                local npcID, chance = list[i * 2 - 1], list[i * 2]
                local classic = chance < 0
                local name, sub = NpcParts(npcID)
                entry(chanceEntry(name, sub, math.abs(chance), classic, nil, "npc", npcID))
            end
            if total > state.worldShown then
                add(("  |Hrfinder:more|h|cff4da6ff[%s]|r|h"):format(
                    L.SHOW_MORE:format(math.min(WORLD_PAGE, total - state.worldShown), total - state.worldShown)))
            end
        elseif s.type == "vendor" then
            if lastType ~= "vendor" then
                header("vendor", CATEGORIES.vendor.icon, L.VENDORS)
                -- Reputación que pide (en verde si ya la tienes, en rojo si no).
                local repText, hasRep = ns.GetRecipeReputation(recipe, itemID)
                if repText then add("  " .. ColorText(hasRep and "40ff40" or "ff4040", repText)) end
            end
            -- Precio a la derecha; "stock limitado" tras el nivel. Al pasar el
            -- ratón, los nombres de las monedas u objetos que pide.
            local name, sub = NpcParts(s.npc)
            if s.limited then sub = sub .. " " .. ColorText("999999", L.LIMITED) end
            local e = Entry(name, sub, ns.FormatVendorCost(s), "npc", s.npc)
            local costNames = ns.GetVendorCostNames(s)
            if #costNames > 0 then e.chanceTip = L.COST .. ": " .. table.concat(costNames, ", ") end
            entry(e)
        elseif s.type == "quest" then
            local q = ns.Data.quests[s.quest]
            if lastType ~= "quest" then header("quest", CATEGORIES.quest.icon, L.QUESTS) end
            -- La misión, y debajo quién la da (con su ubicación clicable).
            local givers = q and q.givers or {}
            local qName = ColorText("ffd100", tostring(q and q.name or s.quest))
            local qSub = ("(%s %s)"):format(L.LEVEL, q and q.level or "?")
            if #givers == 0 then
                entry(Entry(qName, qSub))
            end
            for _, giver in ipairs(givers) do
                local name, sub = NpcParts(giver)
                local e = Entry(qName, qSub, nil, "npc", giver)
                e.loc = L.QUEST_GIVER .. ": " .. name .. " - " .. (e.loc or L.UNKNOWN_LOCATION)
                entry(e)
            end
        end
        lastType = s.type
    end
    -- Sin ninguna fuente (receta nueva de Forever que sólo conocemos por la
    -- ventana de la profesión).
    if #ns.GetAvailableSources(recipe) == 0 then
        add(" ")
        add(ColorText("999999", L.UNKNOWN_SOURCE))
    end
    flush()
    return blocks
end

-- Botón de cabecera de sección. Con las texturas de la ventana de
-- profesiones, igual que sus categorías (ver /rfinder frame): barra
-- common-button-list-collapseExpand (y la misma al 40% para el brillo),
-- icono de la categoría, título dorado en Game15Font, texto opcional y el
-- -/+ a la derecha. Si no, fondo azul oscuro con [+/-] a la izquierda.
local HEADER_HEIGHT = RECIPE_HEADER and 24 or 22

-- Pone el -/+ de la cabecera según esté plegada o no. El "+" es el mismo
-- "-" con otro igual girado (así no dependemos de otra textura).
local function SetHeaderCollapsed(b, collapsed)
    if RECIPE_HEADER then
        b.toggleV:SetShown(collapsed and true or false)
    else
        b.toggle:SetTexture(collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
    end
end

local function CreateRecipeHeader(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(HEADER_HEIGHT)
    local bg = b:CreateTexture(nil, "ARTWORK")
    bg:SetAllPoints()
    bg:SetAtlas("common-button-list-collapseExpand")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetAtlas("common-button-list-collapseExpand")
    hl:SetAlpha(0.4)
    hl:SetBlendMode("ADD")
    -- -/+ centrado en un hueco de 20x20 a 6 px del borde derecho.
    local slot = CreateFrame("Frame", nil, b)
    slot:SetSize(20, 20)
    slot:SetPoint("RIGHT", -6, 0)
    b.toggle = b:CreateTexture(nil, "OVERLAY")
    b.toggle:SetAtlas("common-button-list-minus", true)
    b.toggle:SetPoint("CENTER", slot)
    b.toggleV = b:CreateTexture(nil, "OVERLAY")
    b.toggleV:SetAtlas("common-button-list-minus", true)
    b.toggleV:SetPoint("CENTER", slot)
    b.toggleV:SetRotation(math.pi / 2)
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 8, 0)
    b.label = b:CreateFontString(nil, "OVERLAY", _G.Game15Font_Shadow and "Game15Font_Shadow" or "GameFontNormalLarge")
    b.label:SetTextColor(1, 0.82, 0)
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.extra = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.extra:SetPoint("RIGHT", slot, "LEFT", -4, 0)
    return b
end

-- onToggle: qué redibujar al plegar o desplegar (por defecto, el detalle).
local function CreateSectionHeader(parent, onToggle)
    local b
    if RECIPE_HEADER then
        b = CreateRecipeHeader(parent)
        b.onToggle = onToggle
        b:SetScript("OnClick", function(self)
            local collapsed = CollapsedSections()
            collapsed[self.key] = not collapsed[self.key] or nil
            if self.onToggle then self.onToggle() else UpdateDetail(true) end
        end)
        return b
    end
    b = CreateFrame("Button", nil, parent)
    b:SetHeight(HEADER_HEIGHT)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.12, 0.18, 0.28, 0.7)
    local line = b:CreateTexture(nil, "BORDER")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(0.4, 0.6, 0.9, 0.6)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(0.4, 0.6, 1, 0.2)
    b.toggle = b:CreateTexture(nil, "ARTWORK")
    b.toggle:SetSize(14, 14)
    b.toggle:SetPoint("LEFT", 4, 0)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", b.toggle, "RIGHT", 4, 0)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.extra = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.extra:SetPoint("RIGHT", -6, 0)
    b:SetScript("OnClick", function(self)
        local collapsed = CollapsedSections()
        collapsed[self.key] = not collapsed[self.key] or nil
        if self.onToggle then self.onToggle() else UpdateDetail(true) end
    end)
    b.onToggle = onToggle
    return b
end

-- Fila de una fuente: nombre (y texto gris) a la izquierda, % a la
-- derecha y, debajo, la ubicación con un icono de mapa. Filas alternas con
-- fondo un poco más claro. Si tiene posición, clic = mapa y marcador.
local ENTRY_ONE_LINE, ENTRY_TWO_LINES = 20, 34
local function CreateEntryRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 1, 1, 0.05)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(0.3, 0.6, 1, 0.18)
    r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.right:SetPoint("TOPRIGHT", -6, -4)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.name:SetPoint("TOPLEFT", 8, -4)
    r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.pin = r:CreateTexture(nil, "ARTWORK")
    r.pin:SetSize(12, 12)
    r.pin:SetPoint("TOPLEFT", 14, -19)
    r.pin:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    r.loc = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.loc:SetPoint("LEFT", r.pin, "RIGHT", 4, 0)
    r.loc:SetPoint("RIGHT", -6, 0)
    r.loc:SetJustifyH("LEFT")
    r.loc:SetWordWrap(false)
    r:SetScript("OnClick", function(self)
        if self.clickable then ns.ShowPlaceOnMap(self.kind, self.id) end
    end)
    r:SetScript("OnEnter", function(self)
        if not (self.clickable or self.chanceTip) then return end
        tip:SetOwner(self, "ANCHOR_CURSOR")
        if self.chanceTip then
            tip:SetText(self.chanceTip, 1, 0.82, 0, 1, true)
            if self.clickable then tip:AddLine(L.CLICK_FOR_MAP, 1, 1, 1) end
        else
            tip:SetText(L.CLICK_FOR_MAP)
        end
        tip:Show()
    end)
    r:SetScript("OnLeave", function() tip:Hide() end)
    return r
end

function UpdateDetail(keepScroll)
    local d = frame.detail
    local scrollPos = d.scroll:GetVerticalScroll()
    local itemID = state.selected
    local blocks
    if not itemID or not ns.Data.recipes[itemID] then
        d.icon:Hide()
        d.pinButton:Hide()
        d.title:SetText("")
        blocks = { { text = ColorText("999999", L.SELECT_RECIPE) } }
    else
        local recipe = ns.Data.recipes[itemID]
        d.icon:SetTexture(ns.GetRecipeIcon(itemID))
        d.icon:Show()
        SetPinTexture(d.pinButton.tex, ns.IsRecipePinned(itemID))
        d.pinButton:Show()
        local color = ITEM_QUALITY_COLORS[recipe.quality]
        d.title:SetText((color and color.hex or "") .. ns.GetRecipeName(itemID) .. "|r")
        blocks = BuildDetailBlocks(itemID)
    end

    -- Colocar los bloques uno debajo de otro. Los FontString y botones se
    -- reutilizan (d.texts, d.headers) y los que sobran se ocultan.
    local width = d.child:GetWidth()
    local y, nText, nHeader, nEntry = 0, 0, 0, 0
    local stripe = 0 -- para alternar el fondo de las filas dentro de una sección
    for i, block in ipairs(blocks) do
        if block.entry then
            nEntry = nEntry + 1
            local r = d.entries[nEntry] or CreateEntryRow(d.child)
            d.entries[nEntry] = r
            stripe = stripe + 1
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r:SetWidth(width)
            local hasLoc = block.kind ~= nil
            r:SetHeight(hasLoc and ENTRY_TWO_LINES or ENTRY_ONE_LINE)
            r.bg:SetShown(stripe % 2 == 0)
            r.name:SetText(block.name .. ((block.sub or "") ~= "" and (" " .. ColorText("999999", block.sub)) or ""))
            r.right:SetText(block.right or "")
            r.pin:SetShown(hasLoc)
            r.loc:SetShown(hasLoc)
            if hasLoc then
                r.pin:SetDesaturated(not block.clickable)
                r.loc:SetText(block.clickable and ColorText("4da6ff", block.loc)
                    or ColorText("888888", block.loc or L.UNKNOWN_LOCATION))
            end
            r.kind, r.id, r.clickable, r.chanceTip = block.kind, block.id, block.clickable, block.chanceTip
            r:Show()
            y = y + r:GetHeight() + 1
        elseif block.header then
            stripe = 0
            nHeader = nHeader + 1
            local b = d.headers[nHeader] or CreateSectionHeader(d.child)
            d.headers[nHeader] = b
            if i > 1 then y = y + 8 end -- aire antes de cada sección
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 0, -y)
            b:SetWidth(width)
            b.key = block.header
            SetHeaderCollapsed(b, block.collapsed)
            b.icon:SetTexture(block.icon)
            b.label:SetText(block.title)
            b.extra:SetText(block.extra or "")
            b:Show()
            y = y + HEADER_HEIGHT + 4
        else
            nText = nText + 1
            local fs = d.texts[nText]
            if not fs then
                fs = d.child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                fs:SetJustifyH("LEFT")
                fs:SetJustifyV("TOP")
                fs:SetSpacing(3)
                d.texts[nText] = fs
            end
            if i > 1 and blocks[i - 1].entry then y = y + 4 end -- aire tras las filas
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", 0, -y)
            fs:SetWidth(width)
            fs:SetText(block.text)
            fs:Show()
            y = y + fs:GetStringHeight()
        end
    end
    for i = nText + 1, #d.texts do d.texts[i]:Hide() end
    for i = nHeader + 1, #d.headers do d.headers[i]:Hide() end
    for i = nEntry + 1, #d.entries do d.entries[i]:Hide() end

    -- La altura del contenido depende de los bloques, para que funcione el scroll.
    d.child:SetHeight(y + 10)
    d.scroll:SetVerticalScroll(keepScroll and scrollPos or 0)
end

---------------------------------------------------------------------------
-- Lista (FauxScrollFrame: sólo existen NUM_ROWS filas; al hacer scroll
-- cambiamos qué receta muestra cada una).
---------------------------------------------------------------------------

local function UpdateList()
    local scroll = frame.scroll
    FauxScrollFrame_Update(scroll, #state.rows, NUM_ROWS, ROW_HEIGHT)
    local offset = FauxScrollFrame_GetOffset(scroll)
    local rank = ViewProfs()[state.prof] or 0

    for i, row in ipairs(frame.rows) do
        local entry = state.rows[offset + i]
        local itemID = type(entry) == "number" and entry or nil
        row:SetHeaderMode(type(entry) == "table")
        if type(entry) == "table" then
            -- Cabecera de grupo: nombre, cuántas recetas tiene y -/+.
            row.itemID = nil
            row.groupKey = entry.header
            row.groupLabel:SetText(entry.label)
            row.groupCount:SetText(entry.count)
            row.SetGroupCollapsed(entry.collapsed)
            row:Show()
        elseif itemID then
            local recipe = ns.Data.recipes[itemID]
            row.itemID = itemID
            row.groupKey = nil
            row.icon:SetTexture(ns.GetRecipeIcon(itemID))
            local known = ViewKnown(recipe)
            row.icon:SetDesaturated(known)
            local skill = ns.GetRecipeSkill(recipe)
            row.pinMark:SetShown(ns.IsRecipePinned(itemID))
            -- En las fijadas, el nivel del personaje en la profesión de cada receta.
            if MultiView() then rank = ViewProfs()[recipe.prof] or 0 end
            if known then
                -- Ya aprendida: nombre en gris y una marca verde en vez del nivel.
                row.name:SetText("|cff808080" .. ListName(itemID) .. "|r")
                row.skill:SetText(READY_CHECK_ICON)
            else
                local color = ITEM_QUALITY_COLORS[recipe.quality]
                row.name:SetText((color and color.hex or "") .. ListName(itemID) .. "|r")
                row.skill:SetText(skill)
                -- Color de dificultad (rojo: aún no puedes aprenderla).
                local r, g, b = ns.GetRecipeDifficulty(recipe, rank)
                row.skill:SetTextColor(r, g, b)
            end
            -- Un icono por cada forma de conseguirla, alineados a la derecha.
            local cats = GetCategories(recipe)
            local n = 0
            for _, cat in ipairs(CATEGORY_ORDER) do
                if cats[cat] then
                    n = n + 1
                    local icon = row.catIcons[n]
                    local bop = cat == "loot" and recipe.bop
                    icon.tex:SetTexture(bop and BOP_ICON or CATEGORIES[cat].icon)
                    icon.title = bop and L.CAT_BOP or CATEGORIES[cat].label
                    icon.desc = bop and L.CAT_BOP_DESC or L["CAT_" .. cat:upper() .. "_DESC"]
                    icon:Show()
                end
            end
            for i = n + 1, #row.catIcons do row.catIcons[i]:Hide() end
            -- Colocar los iconos visibles pegados al nivel (a la derecha) y
            -- dejar que el nombre llegue hasta el primero.
            for k = 1, n do
                row.catIcons[k]:ClearAllPoints()
                row.catIcons[k]:SetPoint("RIGHT", -36 - (n - k) * CAT_ICON_STEP, 0)
            end
            row.name:SetPoint("RIGHT", -36 - n * CAT_ICON_STEP - 4, 0)
            row.selected:SetShown(itemID == state.selected)
            row:Show()
        else
            row.groupKey = nil
            row:Hide()
        end
    end
    if ns.GetSetting("showKnown") then
        local known = 0
        for _, key in ipairs(state.list) do
            if ViewKnown(ns.Data.recipes[key]) then known = known + 1 end
        end
        frame.count:SetText(L.COUNT_KNOWN:format(#state.list, known))
    else
        frame.count:SetText(L.COUNT:format(#state.list))
    end
    -- Sin recetas fijadas: cómo se fijan.
    frame.pinnedEmpty:SetShown(state.pinnedView and #state.list == 0)
    frame.zoneEmpty:SetShown(state.zoneView and #state.list == 0)
end

-- Borde dorado que late alrededor de un botón (rango nuevo disponible).
local function SetGlow(button, on)
    local g = button.rfGlow
    if not g then
        if not on then return end
        g = CreateFrame("Frame", nil, button)
        g:SetPoint("TOPLEFT", -3, 3)
        g:SetPoint("BOTTOMRIGHT", 3, -3)
        g:SetFrameLevel(button:GetFrameLevel() + 5)
        if button.rfTabGlow then
            -- Pestaña de arriba: el rectángulo salía por encima de su dibujo
            -- y pisaba la de al lado. Aquí, el brillo de las pestañas del chat
            -- cuando hay mensaje nuevo, dentro de la pestaña y en dorado.
            g:ClearAllPoints()
            g:SetAllPoints()
            local t = g:CreateTexture(nil, "OVERLAY")
            t:SetTexture("Interface\\ChatFrame\\ChatFrameTab-NewMessage")
            t:SetPoint("BOTTOMLEFT", 8, 0)
            t:SetPoint("BOTTOMRIGHT", -8, 0)
            t:SetHeight(button:GetHeight())
            t:SetVertexColor(1, 0.8, 0.2)
            t:SetBlendMode("ADD")
        else
        local function Edge(a1, a2, w, h)
            local t = g:CreateTexture(nil, "OVERLAY")
            t:SetColorTexture(1, 0.85, 0.2, 1)
            t:SetBlendMode("ADD")
            t:SetPoint(a1)
            t:SetPoint(a2)
            if w then t:SetWidth(w) else t:SetHeight(h) end
        end
        Edge("TOPLEFT", "TOPRIGHT", nil, 2)
        Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
        Edge("TOPLEFT", "BOTTOMLEFT", 2)
        Edge("TOPRIGHT", "BOTTOMRIGHT", 2)
        -- Halo suave por dentro.
        g.halo = g:CreateTexture(nil, "ARTWORK")
        g.halo:SetPoint("TOPLEFT", 2, -2)
        g.halo:SetPoint("BOTTOMRIGHT", -2, 2)
        g.halo:SetColorTexture(1, 0.8, 0.2, 0.18)
        g.halo:SetBlendMode("ADD")
        end
        g.anim = g:CreateAnimationGroup()
        g.anim:SetLooping("BOUNCE")
        local a = g.anim:CreateAnimation("Alpha")
        a:SetFromAlpha(1)
        a:SetToAlpha(0.3)
        a:SetDuration(0.8)
        button.rfGlow = g
    end
    g:SetShown(on)
    if on then
        if not g.anim:IsPlaying() then g.anim:Play() end
    else
        g.anim:Stop()
    end
end

-- El botón "Instructores" brilla si alguna profesión ya puede subir de rango.
local function UpdateTrainersGlow()
    if frame and frame.trainersButton then
        SetGlow(frame.trainersButton, ns.AnyLearnableRank())
    end
end
ns.UpdateTrainersGlow = UpdateTrainersGlow

local function Refresh()
    if not frame then return end
    RebuildList()
    UpdateList()
    UpdateDetail(true)
    UpdateTrainersGlow()
end

-- Para otros módulos (p. ej. Learn.lua al apuntar una fuente nueva).
function ns.RefreshBrowser()
    if frame and frame:IsShown() then
        Refresh()
        if UpdateTrainersPage then UpdateTrainersPage(true) end
    end
end

-- Al fijar o quitar una receta: el número del botón "Fijadas", la estrella
-- del detalle y, si se ven las fijadas, la lista.
ns.OnPinsChanged(function()
    if not frame then return end
    if frame.UpdatePinnedButton then frame.UpdatePinnedButton() end
    if frame:IsShown() then Refresh() end
end)

---------------------------------------------------------------------------
-- Botones de profesión (uno por profesión del personaje)
---------------------------------------------------------------------------
-- Pestaña lateral (como las del libro de profesiones del juego): icono de
-- 48 px con la "solapa" que sale del borde derecho de la ventana.
local function CreateSideTab(parent, icon)
    local b = CreateFrame("CheckButton", nil, parent)
    b:SetSize(48, 48)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
    -- La textura está pensada para iconos de 32: la escalamos (x1.5).
    bg:SetSize(96, 96)
    bg:SetPoint("TOPLEFT", -5, 17)
    b.iconTex = b:CreateTexture(nil, "ARTWORK")
    b.iconTex:SetAllPoints()
    if icon then b.iconTex:SetTexture(icon) end
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
    b:GetCheckedTexture():SetBlendMode("ADD")
    b:SetScript("OnLeave", function() tip:Hide() end)
    return b
end

local OTHER_ICON = "Interface\\Icons\\INV_Misc_Book_09"

local function UpdateProfessionButtons()
    local profs = {}
    for key in pairs(ViewProfs()) do profs[#profs + 1] = key end
    -- Primero las profesiones principales y después las secundarias (cocina,
    -- primeros auxilios, pesca); dentro de cada grupo, por nombre.
    local SECONDARY = { cooking = true, firstaid = true, fishing = true }
    table.sort(profs, function(a, b)
        if (SECONDARY[a] or false) ~= (SECONDARY[b] or false) then return not SECONDARY[a] end
        return ns.GetProfessionName(a) < ns.GetProfessionName(b)
    end)

    -- state.other: estás viendo una profesión que no tienes (elegida en la
    -- pestaña de "otras profesiones").
    if not state.other and not ViewProfs()[state.prof] then state.prof = profs[1] end

    -- Pestañas con el icono de cada profesión, pegadas al borde derecho de la
    -- ventana, como las del libro de hechizos / profesiones del juego.
    for i, key in ipairs(profs) do
        local b = frame.profButtons[i]
        if not b then
            b = CreateSideTab(frame)
            b:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, -40 - (i - 1) * 64)
            b:SetScript("OnClick", function(self)
                -- En la pantalla de instructores, cambia la profesión de la guía.
                local onTrainers = frame.trainersPage and frame.trainersPage:IsShown()
                state.prof = self.key
                state.other = false
                state.pinnedView = false
                state.zoneView = false
                state.selected = nil
                frame.SelectTab("recipes") -- por si estabas en opciones
                UpdateProfessionButtons()
                Refresh()
                if onTrainers then frame.OpenGuide(self.key) end
            end)
            b:SetScript("OnEnter", function(self)
                tip:SetOwner(self, "ANCHOR_RIGHT")
                tip:SetText(ns.GetProfessionName(self.key))
                tip:AddLine(tostring(ViewProfs()[self.key] or 0), 1, 1, 1)
                tip:Show()
            end)
            frame.profButtons[i] = b
        end
        b.key = key
        b.iconTex:SetTexture(ns.GetProfessionIcon(key))
        -- La activa queda iluminada (ninguna si estás en opciones).
        b:SetChecked(not state.other and not MultiView() and key == state.prof and not frame.optionsPage:IsShown())
        b:Show()
    end
    for i = #profs + 1, #frame.profButtons do frame.profButtons[i]:Hide() end

    -- Pestaña de otras profesiones: con el icono de la que estás viendo, o
    -- el del libro si no ves ninguna. Oculta si ya tienes todas.
    local other = frame.otherTab
    local anyOther = false
    for key in pairs(ns.PROFESSIONS) do
        if not ViewProfs()[key] then anyOther = true end
    end
    other:SetShown(anyOther)
    other.iconTex:SetTexture(state.other and ns.GetProfessionIcon(state.prof) or OTHER_ICON)
    other:SetChecked(state.other and not MultiView() and not frame.optionsPage:IsShown())

    -- Título arriba a la izquierda: profesión activa y tu nivel. Con el
    -- estilo de Forever, el icono va en el retrato y el nivel en la barra.
    local rank = state.prof and ViewProfs()[state.prof] or 0
    if frame.rankBar then
        frame.rankBar:SetValue(state.other and 0 or rank)
        if frame.SetPortraitToAsset then
            frame:SetPortraitToAsset(state.prof and ns.GetProfessionIcon(state.prof) or "Interface\\Icons\\INV_Scroll_03")
        end
        if state.prof and state.other then
            frame.profTitle:SetText(("%s |cff999999(%s)|r"):format(ns.GetProfessionName(state.prof), L.NOT_LEARNED))
        elseif state.prof then
            frame.profTitle:SetText(("%s %d/300"):format(ns.GetProfessionName(state.prof), rank))
        else
            frame.profTitle:SetText("")
        end
        frame.rankBar:GetParent():SetShown(state.prof ~= nil)
    elseif state.prof and state.other then
        frame.profTitle:SetText(("|T%s:20:20|t %s |cff999999(%s)|r"):format(
            ns.GetProfessionIcon(state.prof), ns.GetProfessionName(state.prof), L.NOT_LEARNED))
    elseif state.prof then
        frame.profTitle:SetText(("|T%s:20:20|t %s |cffffffff(%d)|r"):format(
            ns.GetProfessionIcon(state.prof), ns.GetProfessionName(state.prof), rank))
    else
        frame.profTitle:SetText("")
    end

    -- Viendo las fijadas o las de tu zona: el título lo dice y la barra de
    -- nivel queda vacía.
    if MultiView() then
        local zone = state.zoneView and ns.GetPlayerZone()
        local title = state.pinnedView and L.PINNED_TITLE or L.ZONE_TITLE:format(zone and zone.name or "?")
        if frame.rankBar then
            frame.rankBar:SetValue(0)
            frame.rankBar:GetParent():Show()
            frame.profTitle:SetText(title)
        else
            frame.profTitle:SetText((state.pinnedView and (ns.PIN_ICON_TEXT .. " ") or "") .. title)
        end
    end
    if frame.UpdatePinnedButton then frame.UpdatePinnedButton() end
    if frame.UpdateZoneButton then frame.UpdateZoneButton() end

    frame.empty:SetShown(#profs == 0 and not state.other and not MultiView())
    -- "Ocultar BoP" sólo en la pestaña de otras profesiones.
    if frame.ShowBopCheck then frame.ShowBopCheck(state.other and not MultiView()) end
    -- "Mostrar todas las profesiones" sólo en la vista de tu zona.
    if frame.ShowZoneAllCheck then frame.ShowZoneAllCheck(state.zoneView) end
end

---------------------------------------------------------------------------
-- Creación de la ventana
---------------------------------------------------------------------------
local function CreateRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(LIST_WIDTH - 30, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", parent.scroll, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_HEIGHT - 2, ROW_HEIGHT - 2)
    row.icon:SetPoint("LEFT", 2, 0)
    -- Estrella pequeña en la esquina del icono si la receta está fijada.
    row.pinMark = row:CreateTexture(nil, "OVERLAY")
    row.pinMark:SetSize(11, 11)
    row.pinMark:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -3, 3)
    SetPinTexture(row.pinMark, true)
    row.pinMark:Hide()

    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightLeft")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetPoint("RIGHT", -136, 0)
    row.name:SetWordWrap(false)

    row.skill = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightRight")
    row.skill:SetPoint("RIGHT", -4, 0)

    -- Iconos de categoría (uno por categoría), de derecha a izquierda delante del nivel.
    row.catIcons = {}
    -- Son marcos pequeños (no sólo texturas) para poder reaccionar al ratón y
    -- mostrar qué significa cada icono.
    for i = 1, MAX_ROW_ICONS do
        local icon = CreateFrame("Frame", nil, row)
        icon:SetSize(CAT_ICON_SIZE, CAT_ICON_SIZE)
        icon:SetPoint("RIGHT", -36 - (MAX_ROW_ICONS - i) * CAT_ICON_STEP, 0)
        icon.tex = icon:CreateTexture(nil, "ARTWORK")
        icon.tex:SetAllPoints()
        icon:EnableMouse(true)
        icon:SetScript("OnEnter", function(self)
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(self.title or "")
            if self.desc then tip:AddLine(self.desc, 1, 1, 1, true) end
            tip:Show()
        end)
        icon:SetScript("OnLeave", function() tip:Hide() end)
        -- Clic en el icono = clic en la fila (seleccionar receta; derecho: fijarla).
        icon:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" or button == "RightButton" then row:Click(button) end
        end)
        row.catIcons[i] = icon
    end

    -- Fila seleccionada y brillo al pasar el ratón: con las texturas de la
    -- lista de recetas de la profesión si las hay (sacadas con /rfinder
    -- frame: Professions_Recipe_Active, un poco más ancha que la fila y 1 px
    -- más abajo, y Professions_Recipe_Hover al 50%); si no, las de antes.
    row.selected = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    if HasAtlas("Professions_Recipe_Active") then
        row.selected:SetAtlas("Professions_Recipe_Active")
        row.selected:SetPoint("LEFT", -3, -1)
        row.selected:SetPoint("RIGHT", 4, -1)
        row.selected:SetHeight(19)
    else
        row.selected:SetAllPoints()
        row.selected:SetColorTexture(0.2, 0.6, 1, 0.25)
    end

    if HasAtlas("Professions_Recipe_Hover") then
        local hover = row:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAtlas("Professions_Recipe_Hover")
        hover:SetPoint("LEFT", -3, -1)
        hover:SetPoint("RIGHT", 4, -1)
        hover:SetHeight(21)
        hover:SetAlpha(0.5)
    else
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    end

    -- Cabecera de grupo (al agrupar por pieza de equipo): la misma fila, con
    -- el fondo de las cabeceras de la lista de recetas del juego, el nombre
    -- del grupo, cuántas recetas tiene y el -/+ para plegarlo.
    local group = CreateFrame("Frame", nil, row)
    group:SetAllPoints()
    group:Hide()
    local groupBg = group:CreateTexture(nil, "BACKGROUND")
    groupBg:SetAllPoints()
    if RECIPE_HEADER then
        groupBg:SetAtlas("common-button-list-collapseExpand")
    else
        groupBg:SetColorTexture(0.12, 0.18, 0.28, 0.7)
    end
    local toggleSlot = CreateFrame("Frame", nil, group)
    toggleSlot:SetSize(16, 16)
    toggleSlot:SetPoint("RIGHT", -4, 0)
    local toggleH = group:CreateTexture(nil, "OVERLAY")
    local toggleV = group:CreateTexture(nil, "OVERLAY")
    if RECIPE_HEADER then
        toggleH:SetAtlas("common-button-list-minus", true)
        toggleV:SetAtlas("common-button-list-minus", true)
        toggleV:SetRotation(math.pi / 2)
    else
        toggleH:SetSize(14, 14)
        toggleV:SetSize(14, 14)
    end
    toggleH:SetPoint("CENTER", toggleSlot)
    toggleV:SetPoint("CENTER", toggleSlot)
    function row.SetGroupCollapsed(collapsed)
        if RECIPE_HEADER then
            toggleV:SetShown(collapsed and true or false)
        else
            toggleH:SetTexture(collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
            toggleV:Hide()
        end
    end
    row.groupLabel = group:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.groupLabel:SetPoint("LEFT", 8, 0)
    row.groupCount = group:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.groupCount:SetPoint("RIGHT", toggleSlot, "LEFT", -6, 0)

    -- Cambia la fila entre receta y cabecera de grupo.
    function row:SetHeaderMode(isHeader)
        group:SetShown(isHeader)
        self.icon:SetShown(not isHeader)
        self.name:SetShown(not isHeader)
        self.skill:SetShown(not isHeader)
        if isHeader then
            self.selected:Hide()
            self.pinMark:Hide()
            for _, icon in ipairs(self.catIcons) do icon:Hide() end
        end
    end

    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        -- Cabecera: plegar o desplegar el grupo.
        if self.groupKey then
            state.collapsedGroups[self.groupKey] = not state.collapsedGroups[self.groupKey] or nil
            BuildRows()
            UpdateList()
            return
        end
        -- Clic derecho: fijar o quitar la receta.
        if button == "RightButton" then
            if self.itemID then ns.ToggleRecipePinned(self.itemID) end
            return
        end
        -- Mayúsculas + clic: enlazar la receta en el chat.
        if IsModifiedClick("CHATLINK") then
            local link
            if ns.IsTrainerOnly(self.itemID) then
                link = GetSpellLink and GetSpellLink(-self.itemID)
            else
                link = select(2, GetItemInfo(self.itemID))
            end
            if link then ChatEdit_InsertLink(link) end
            return
        end
        state.selected = self.itemID
        state.worldShown = WORLD_PAGE
        UpdateList()
        UpdateDetail()
    end)
    -- Al pasar el ratón, el tooltip normal del objeto (que ya incluye
    -- nuestras líneas de "se consigue en"). Con la opción "rowTooltipShift"
    -- sólo aparece mientras mantienes Mayúsculas.
    local function ShowRowTooltip(self)
        -- El tooltip va FUERA de la ventana, para no tapar el detalle: a la
        -- izquierda, o a la derecha si la ventana está pegada al borde izquierdo.
        GameTooltip:SetOwner(self, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        if (frame:GetLeft() or 0) > 350 then
            GameTooltip:SetPoint("TOPRIGHT", frame, "TOPLEFT", -4, 0)
        else
            GameTooltip:SetPoint("TOPLEFT", frame, "TOPRIGHT", 4, 0)
        end
        if ns.IsTrainerOnly(self.itemID) then
            GameTooltip:SetSpellByID(-self.itemID)
        else
            GameTooltip:SetItemByID(self.itemID)
        end
        GameTooltip:Show()
    end

    row:SetScript("OnEnter", function(self)
        if self.groupKey then return end -- cabecera de grupo: sin tooltip
        if not ns.GetSetting("rowTooltipShift") then
            ShowRowTooltip(self)
            return
        end
        -- Mientras el ratón esté encima, mirar en cada fotograma si se pulsa
        -- o suelta Mayúsculas para mostrar u ocultar el tooltip.
        local shown = false
        self:SetScript("OnUpdate", function()
            local shift = IsShiftKeyDown()
            if shift and not shown then
                ShowRowTooltip(self)
                shown = true
            elseif not shift and shown then
                GameTooltip:Hide()
                shown = false
            end
        end)
    end)
    row:SetScript("OnLeave", function(self)
        self:SetScript("OnUpdate", nil)
        GameTooltip:Hide()
    end)
    return row
end

---------------------------------------------------------------------------
-- Pantalla de instructores (botón "Instructores" o /rfinder trainers)
---------------------------------------------------------------------------
-- Como la de opciones, sustituye a la lista y el detalle: un solo panel con
-- una guía escrita de los rangos de la profesión (Aprendiz 75, Oficial 150,
-- Experto 225, Artesano 300), tu siguiente paso y, por rango, sus
-- instructores de tu facción en dos columnas (clic = mapa y marcador).
-- Arriba, un selector con todas las profesiones (también las de recolección).
-- (UpdateTrainersPage está declarada arriba, junto a state.)

local NOT_READY_ICON = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14|t"
local MAP_ICON = "|TInterface\\Icons\\INV_Misc_Map_01:14:14|t"
local SECONDARY_PROFS = { cooking = true, firstaid = true, fishing = true }

-- Imágenes de la guía (Textures/, hechas con tools/annora-map.ps1): dónde
-- está un instructor dentro de su mazmorra. w, h: tamaño del dibujo dentro
-- de la textura (tw x th).
local TRAINER_IMAGES = {
    [11073] = { file = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\AnnoraUldaman",
        w = 512, h = 210, tw = 512, th = 256 }, -- Annora, Uldaman
}

-- Profesiones del selector: primero las del personaje (de recetas y de
-- recolección) y luego el resto, cada grupo por nombre.
local function TrainerProfessionOrder()
    local mine, rest = {}, {}
    for _, list in ipairs({ ns.PROFESSIONS, ns.GATHERING }) do
        for key in pairs(list) do
            if ns.professionSkills[key] or ns.playerProfessions[key] then
                mine[#mine + 1] = key
            else
                rest[#rest + 1] = key
            end
        end
    end
    local byName = function(a, b) return ns.GetProfessionName(a) < ns.GetProfessionName(b) end
    table.sort(mine, byName)
    table.sort(rest, byName)
    return mine, rest
end

-- El instructor más cercano de la lista (en tu continente), o nil.
local function NearestTrainer(list)
    local best, bestDist
    for _, t in ipairs(list) do
        local dist = ns.GetNpcDistance and ns.GetNpcDistance(t.npc)
        if dist and (not bestDist or dist < bestDist) then best, bestDist = t.npc, dist end
    end
    return best
end

-- Bloques de la guía, en orden:
--   { track = { ... } }       línea de los cuatro rangos (pestañas)
--   { box = texto }           recuadro destacado (el rango elegido)
--   { text = texto }          párrafo
--   { header = clave, icon, title, extra, collapsed }
--   { grid = { entradas } }   instructores en dos columnas (ver Entry)
--   { map = uiMapID, x, y, npc, text }  mapa de la zona (texturas del
--                             juego) con un marcador y texto a la derecha
--
-- Arriba, la línea de rangos con tu habilidad; al hacer clic en un rango se
-- ve sólo ese (state.trainersRank; al abrir, tu siguiente rango).
local function BuildTrainerGuide(prof)
    local blocks = {}
    local hidden = false -- ¿está plegada la sección actual?
    local function text(s) if not hidden then blocks[#blocks + 1] = { text = s } end end
    local function header(key, icon, title, extra)
        hidden = CollapsedSections()[key] and true or false
        blocks[#blocks + 1] = { header = key, icon = icon, title = title, extra = extra, collapsed = hidden }
    end
    -- Instructores en dos columnas, por zona; el más cercano, marcado.
    local function grid(list)
        if hidden or #list == 0 then return end
        local near = NearestTrainer(list)
        local entries = {}
        for _, t in ipairs(list) do
            local e = Entry(ns.Data.npcs[t.npc].name, "", nil, "npc", t.npc)
            if t.npc == near then e.right = ColorText("40ff40", L.GUIDE_NEAREST_TAG) end
            -- Aviso de ese instructor (p. ej. Annora, dentro de Uldaman): una
            -- etiqueta tras el nombre y el texto entero al pasar el ratón.
            local note = ns.Data.trainerNotes and ns.Data.trainerNotes[t.npc]
            if note then
                e.sub = ColorText("ffd100", L["NOTE_" .. note .. "_SHORT"])
                e.chanceTip = L["NOTE_" .. note]
            end
            entries[#entries + 1] = e
        end
        table.sort(entries, function(a, b) return (a.loc or "~") < (b.loc or "~") end)
        blocks[#blocks + 1] = { grid = entries }
        -- Instructores dentro de una mazmorra (Annora): el mapa de la zona
        -- con la entrada marcada o, si hay, una imagen de dónde está dentro.
        for _, t in ipairs(list) do
            local npc = ns.Data.npcs[t.npc]
            local pos = npc.dungeon and ns.GetNpcPosition(t.npc)
            if pos and pos.mapID then
                local note = ns.Data.trainerNotes and ns.Data.trainerNotes[t.npc]
                local image = TRAINER_IMAGES[t.npc]
                blocks[#blocks + 1] = { map = pos.mapID, x = pos.x, y = pos.y, npc = t.npc, image = image,
                    text = ColorText("ffd100", npc.name) .. "\n"
                        .. (note and (L["NOTE_" .. note] .. "\n\n") or "")
                        .. (image and (L.GUIDE_MAP_INSIDE .. "\n\n") or "")
                        .. L.GUIDE_MAP_PIN:format(pos.name, pos.x * 100, pos.y * 100) }
            end
        end
    end

    local name = ns.GetProfessionName(prof)
    local skill = ns.professionSkills[prof]
    local level = UnitLevel("player") or 1
    local trainers = ns.GetProfessionTrainers(prof)
    local learnedIndex = skill and ns.GetRankIndex(skill.max) or 0
    local RANKS = ns.PROFESSION_RANKS
    local nextIndex = math.min(learnedIndex + 1, #RANKS)
    local learnable = ns.GetLearnableRank(prof)

    -- Rango elegido: el que se tocó o, al abrir (o al cambiar de
    -- profesión), tu siguiente rango.
    if state.trainersRankProf ~= prof then
        state.trainersRank, state.trainersRankProf = nil, prof
    end
    local selected = state.trainersRank or nextIndex
    state.trainersRank = selected

    -- ¿Tienes lo que pide un rango? (nivel y habilidad)
    local function Meets(r)
        return level >= r.level, (skill and skill.rank or 0) >= r.skill
    end

    -- Línea de rangos: nombre, tramo y estado de cada uno.
    local segs = {}
    for i, r in ipairs(RANKS) do
        local from = i == 1 and 1 or RANKS[i - 1].cap
        local status
        if i <= learnedIndex then
            status = ColorText("40ff40", L.TRAINER_RANK_LEARNED)
        elseif i == 1 or learnable == i then
            status = ColorText("40ff40", L.GUIDE_TAB_AVAILABLE)
        else
            local okLevel, okSkill = Meets(r)
            status = ColorText(i == nextIndex and "ff8040" or "888888",
                L.TRAINER_RANK_REQ:format(r.level, r.skill))
            if okLevel and okSkill then status = ColorText("888888", L.GUIDE_TAB_AFTER) end
        end
        segs[i] = { name = L["RANK_" .. r.key], range = ("%d-%d"):format(from, r.cap), status = status,
            learned = i <= learnedIndex, available = learnable == i }
    end
    blocks[#blocks + 1] = { track = { segs = segs, selected = selected,
        rank = skill and skill.rank, max = skill and skill.max, top = RANKS[#RANKS].cap } }

    -- El rango elegido: requisitos, si puedes aprenderlo y dónde.
    local r = RANKS[selected]
    local from = selected == 1 and 1 or RANKS[selected - 1].cap
    local title = ("%s (%d-%d)"):format(L["RANK_" .. r.key], from, r.cap)
    if selected == learnedIndex + 1 then title = title .. "  ·  " .. L.GUIDE_NEXT_STEP end
    local lines = { ColorText("ffd100", title) }
    local how, special = ns.GetRankSpecial(prof, selected)

    -- Instructores que lo enseñan: los de ese rango (Aprendiz: todos).
    local list, higher = {}, 0
    for _, t in ipairs(trainers) do
        -- (En Aprendiz no van los de dentro de una mazmorra, como Annora:
        -- nadie va a Uldaman a aprender Aprendiz.)
        if t.rank == selected or (selected == 1 and t.rank >= 1 and not ns.Data.npcs[t.npc].dungeon) then
            list[#list + 1] = t
        elseif t.rank > selected then
            higher = higher + 1
        end
    end
    if how then list = special end

    if selected <= learnedIndex then
        lines[#lines + 1] = READY_CHECK_ICON .. " " .. L.GUIDE_RANK_HAVE
    elseif not skill then
        lines[#lines + 1] = L.GUIDE_NOT_LEARNED:format(name)
    else
        if selected == learnedIndex + 1 then
            lines[#lines + 1] = L.GUIDE_SKILL_NOW:format(skill.rank, skill.max)
        end
        local okLevel, okSkill = Meets(r)
        lines[#lines + 1] = (okLevel and READY_CHECK_ICON or NOT_READY_ICON) .. " " .. L.GUIDE_REQ_LEVEL:format(r.level, level)
        lines[#lines + 1] = (okSkill and READY_CHECK_ICON or NOT_READY_ICON) .. " "
            .. (okSkill and L.GUIDE_REQ_SKILL:format(r.skill, skill.rank)
                or L.GUIDE_REQ_SKILL_LEFT:format(r.skill, skill.rank, r.skill - skill.rank))
        if learnable == selected then
            lines[#lines + 1] = ColorText("40ff40", L.GUIDE_READY)
        elseif selected > learnedIndex + 1 then
            lines[#lines + 1] = ColorText("999999", L.GUIDE_TAB_AFTER_LONG)
        elseif skill.rank >= skill.max then
            -- En el tope sin poder subir de rango: la habilidad no sube más.
            lines[#lines + 1] = ColorText("ff8040", L.GUIDE_STUCK)
        end
    end
    -- Dónde: libro o misión, o el instructor más cercano (también de los
    -- rangos superiores, que también lo enseñan).
    if how then lines[#lines + 1] = how end
    local able = how and special or {}
    if not how then
        for _, t in ipairs(trainers) do
            if t.rank >= selected then able[#able + 1] = t end
        end
    end
    local near = NearestTrainer(able) or (able[1] and able[1].npc)
    if near and selected > learnedIndex then
        lines[#lines + 1] = (how and L.GUIDE_NEAREST_NPC or L.GUIDE_NEAREST):format(ns.Data.npcs[near].name, ns.GetPlaceLocation("npc", near) or "?")
    end
    blocks[#blocks + 1] = { box = table.concat(lines, "\n") }

    -- Avisos y lista de instructores.
    local para
    if selected == 1 then
        para = L.GUIDE_APPRENTICE
    elseif how then
        para = nil
    elseif #list > 0 then
        para = ""
        if selected == #RANKS and #list <= 4 then para = L.GUIDE_FEW_TRAINERS .. " " end
        if higher > 0 then para = para .. L.GUIDE_RANK_HIGHER .. " " end
        para = para .. L.GUIDE_RANK_COUNT:format(#list)
    else
        para = L.TRAINERS_NEXT_RANK
    end
    if para then text(para) end
    grid(list)

    -- Misión con peces (Artesano de Pesca): una guía corta y dónde se
    -- pesca cada uno (clic = mapa y marcador).
    local spots = ns.GetRankSpots(prof, selected)
    if spots then
        header("trainerSpots", "Interface\\Icons\\Trade_Fishing", L.GUIDE_SPOTS_TITLE)
        text(L.GUIDE_SPOTS)
        if not hidden then
            local entries = {}
            for _, id in ipairs(spots) do
                local e = Entry(ns.fishSpots[id].name, "", nil, "spot", id)
                e.chanceTip = L["GUIDE_SPOT_" .. id]
                entries[#entries + 1] = e
            end
            blocks[#blocks + 1] = { grid = entries }
        end
        hidden = false
    end

    -- Instructores nuevos de Forever que no enseñan recetas: no sabemos qué
    -- rango enseñan, pero puede que te pillen más cerca.
    local icon = CATEGORIES.trainer.icon
    local unknown = {}
    for _, t in ipairs(trainers) do
        if t.rank == 0 then unknown[#unknown + 1] = t end
    end
    if #unknown > 0 then
        header("trainerRank0", icon, L.TRAINERS_UNKNOWN)
        text(L.GUIDE_UNKNOWN)
        grid(unknown)
    end
    hidden = false
    if #trainers == 0 then text(ColorText("999999", L.TRAINERS_NONE)) end

    -- Notas: de dónde sale el rango de cada instructor y, en las
    -- secundarias, que Experto y Artesano son un libro y una misión.
    if SECONDARY_PROFS[prof] then text(ColorText("999999", L.GUIDE_SECONDARY)) end
    text(ColorText("999999", L.TRAINERS_NOTE))
    return blocks
end

-- Guía de la Autoridad Comercial (Alianza) / Durotar Supply and Logistics
-- (Horda), en la misma pantalla que la de instructores (state.guideMode =
-- "commerce"). Bloques como los de BuildTrainerGuide y, además:
--   { recipes = { { itemID, recipe, cost, npc }, ... } }  filas de recetas
local function BuildCommerceGuide(prof)
    local C = ns.Commerce
    local side = C.GetSide()
    local blocks = {}
    local hidden = false
    local function text(s) if not hidden then blocks[#blocks + 1] = { text = s } end end
    local function header(key, icon, title, extra)
        hidden = CollapsedSections()[key] and true or false
        blocks[#blocks + 1] = { header = key, icon = icon, title = title, extra = extra, collapsed = hidden }
    end
    local function campName(role) return ns.commerceCamp[side .. ":" .. role].name end
    -- Un texto de varias líneas, en tarjetas separadas (una por línea).
    -- "|cffffd100Título|r: texto" pone el título en su propia línea. Si la
    -- línea nombra a un NPC del campamento, la tarjeta lleva su marcador.
    local function points(s)
        if hidden then return end
        for line in (s .. "\n"):gmatch("(.-)\n") do
            if line ~= "" then
                local title, body = line:match("^|cffffd100([^|]-)|r:%s*(.*)$")
                local p = { point = body or line, title = title }
                for _, role in ipairs({ "RECEIPTS", "CRATES" }) do
                    if line:find(campName(role), 1, true) then
                        p.pins = p.pins or {}
                        p.pins[#p.pins + 1] = { id = side .. ":" .. role, name = campName(role),
                            role = L["COMMERCE_ROLE_" .. role] }
                    end
                end
                blocks[#blocks + 1] = p
            end
        end
    end

    -- Tarjeta de arriba (ver DrawCommerceStatus): tu reputación, tu Favor
    -- y el campamento.
    local favor, favorName, favorIcon = C.GetFavor()
    local name, standing, value, size = C.GetStanding()
    blocks[#blocks + 1] = { status = {
        faction = name or L["COMMERCE_FACTION_" .. side], met = name ~= nil,
        standing = standing, value = value, size = size,
        favor = favor, favorName = favorName, favorIcon = favorIcon,
        camp = L["COMMERCE_CAMP_" .. side], campID = side .. ":CAMP",
    } }

    -- Cómo funciona.
    header("commerceHow", "Interface\\Icons\\INV_Crate_04", L.COMMERCE_HOW_TITLE)
    points(L.COMMERCE_HOW:format(campName("CRATES")))

    -- Reputación.
    header("commerceRep", "Interface\\Icons\\INV_Misc_Note_02", L.COMMERCE_REP_TITLE)
    points(L.COMMERCE_REP:format(campName("RECEIPTS"), campName("CRATES")))

    -- Cajas más rentables: lo que cuesta llenar cada una (el lote más
    -- barato, con precios de TSM o Auctionator) frente al Favor que da.
    local source = ns.Prices and ns.Prices.Current()
    header("commerceCrates", "Interface\\Icons\\INV_Misc_Coin_02", L.COMMERCE_CRATES_TITLE,
        source and L.COMMERCE_PRICES_FROM:format(source.name) or nil)
    if not hidden then
        if not source then
            text(ColorText("999999", L.COMMERCE_NO_PRICES))
        else
            blocks[#blocks + 1] = { priceBar = true }
            blocks[#blocks + 1] = { crates = C.GetCrates() }
            text(ColorText("999999", L.COMMERCE_CRATES_NOTE))
        end
    end

    -- Recetas de esta profesión que se compran con Favor.
    local list = ns.PROFESSIONS[prof] and C.GetRecipes(prof) or {}
    local missing, cost = 0, 0
    for _, e in ipairs(list) do
        if not ns.IsRecipeKnown(e.recipe) then missing, cost = missing + 1, cost + e.cost end
    end
    header("commerceRecipes", ns.GetProfessionIcon(prof), L.COMMERCE_RECIPES_TITLE:format(ns.GetProfessionName(prof)),
        #list > 0 and L.COMMERCE_RECIPES_EXTRA:format(missing, #list, cost) or nil)
    if not hidden then
        if #list == 0 then
            text(ColorText("999999", L.COMMERCE_NO_RECIPES))
        else
            text(ColorText("999999", L.COMMERCE_RECIPES_NOTE))
            -- Por la reputación que piden (del tooltip; ver C.RecipeRepRank):
            -- sin requisito, neutral ... exaltado, y al final las que aún no
            -- se han leído. Cada grupo dice si ya tienes esa reputación.
            local groups, order = {}, {}
            for _, e in ipairs(list) do
                local k = C.RecipeRepRank(e.itemID) or -1
                if not groups[k] then
                    groups[k] = {}
                    order[#order + 1] = k
                end
                table.insert(groups[k], e)
            end
            table.sort(order, function(a, b)
                if a == -1 or b == -1 then return b == -1 and a ~= -1 end
                return a < b
            end)
            for _, k in ipairs(order) do
                local label
                if k == -1 then
                    label = ColorText("999999", L.COMMERCE_REP_GROUP_UNKNOWN)
                elseif k == 0 then
                    label = ColorText("ffd100", L.COMMERCE_REP_GROUP_NONE)
                else
                    label = ColorText("ffd100", L.COMMERCE_REP_GROUP:format(_G["FACTION_STANDING_LABEL" .. k] or k)) .. "   "
                        .. (standing and standing >= k
                            and ("|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " .. ColorText("33ff33", L.COMMERCE_REP_GROUP_OK))
                            or ("|TInterface\\RaidFrame\\ReadyCheck-NotReady:14|t " .. ColorText("ff6666", L.COMMERCE_REP_GROUP_MISSING)))
                end
                text(label .. ColorText("999999", (" (%d)"):format(#groups[k])))
                blocks[#blocks + 1] = { recipes = groups[k] }
            end
        end
    end

    -- NPC del campamento: los de la guía y los vendedores de recetas de tu bando.
    header("commerceNpcs", "Interface\\Icons\\INV_Misc_Map_01", L.COMMERCE_NPCS_TITLE)
    if not hidden then
        local entries = {}
        for _, n in ipairs(C.CAMP_NPCS) do
            local e = Entry(campName(n.role), "", nil, "camp", side .. ":" .. n.role)
            e.sub = ColorText("ffd100", L["COMMERCE_ROLE_" .. n.role])
            entries[#entries + 1] = e
        end
        local seen = {}
        for _, key in ipairs({ "alchemy", "blacksmithing", "cooking", "enchanting", "engineering", "leatherworking", "tailoring" }) do
            local first = C.GetRecipes(key)[1]
            if first and first.npc and not seen[first.npc] and ns.Data.npcs[first.npc] then
                seen[first.npc] = true
                local e = Entry(ns.Data.npcs[first.npc].name, "", nil, "npc", first.npc)
                e.sub = ColorText("ffd100", ns.GetProfessionName(key))
                entries[#entries + 1] = e
            end
        end
        blocks[#blocks + 1] = { grid = entries }
    end
    hidden = false
    text(ColorText("999999", L.COMMERCE_NOTE))
    return blocks
end

-- Crea la pantalla (una vez, desde CreateBrowser). CreatePanel: la misma
-- función que hace los paneles de la lista y el detalle.
local function BuildTrainersPage(f, CreatePanel)
    local tp = CreateFrame("Frame", nil, f)
    tp:SetPoint("TOPLEFT", 0, -TAB_BAR)
    tp:SetPoint("BOTTOMRIGHT")
    tp:Hide()
    f.trainersPage = tp

    -- Título y tu nivel, a la altura de la barra de nivel de las recetas.
    tp.title = tp:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    tp.title:SetPoint("TOPLEFT", MODERN and 66 or 20, MODERN and -28 or -30)
    tp.skill = tp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tp.skill:SetPoint("TOPLEFT", tp.title, "BOTTOMLEFT", 0, -3)

    -- Panel único, a todo el ancho.
    local panel = CreatePanel(PANEL_X, false, tp)
    panel:SetWidth(WIDTH - 2 * PANEL_X)

    -- Selector de profesión: un icono por profesión, las tuyas primero (en
    -- color) y las demás en gris. A la altura del buscador de las recetas.
    tp.profIcons = {}
    local function ProfIcon(key)
        local b = tp.profIcons[key]
        if b then return b end
        b = CreateFrame("Button", nil, tp)
        b:SetSize(26, 26)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.icon:SetTexture(ns.GetProfessionIcon(key))
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        b.sel = b:CreateTexture(nil, "OVERLAY")
        b.sel:SetPoint("TOPLEFT", -3, 3)
        b.sel:SetPoint("BOTTOMRIGHT", 3, -3)
        b.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        b.sel:SetBlendMode("ADD")
        b.key = key
        b:SetScript("OnClick", function(self)
            state.trainersProf = self.key
            UpdateTrainersPage()
        end)
        b:SetScript("OnEnter", function(self)
            local s = ns.professionSkills[self.key]
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(ns.GetProfessionName(self.key))
            if s then
                tip:AddLine(("%d/%d"):format(s.rank, s.max), 1, 1, 1)
            else
                tip:AddLine(L.NOT_LEARNED, 0.6, 0.6, 0.6)
            end
            tip:Show()
        end)
        b:SetScript("OnLeave", function() tip:Hide() end)
        tp.profIcons[key] = b
        return b
    end

    -- Crédito de los datos (lo exige ForeverDB), debajo del panel.
    local credit = tp:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    credit:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", -6, -12)
    credit:SetText(L.DATA_CREDIT)

    -- Contenido con scroll.
    tp.scroll = CreateFrame("ScrollFrame", "RecipeFinderTrainersScroll", tp, "UIPanelScrollFrameTemplate")
    tp.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -10)
    tp.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 8)
    tp.child = CreateFrame("Frame", nil, tp.scroll)
    tp.child:SetSize(WIDTH - 2 * PANEL_X - 12 - 30, 10)
    tp.scroll:SetScrollChild(tp.child)
    tp.texts, tp.boxes, tp.headers, tp.entries, tp.maps, tp.rrows, tp.points, tp.crows = {}, {}, {}, {}, {}, {}, {}, {}

    -- Fila de receta (guía de la Autoridad Comercial): icono, nombre en el
    -- color de su calidad, nivel y precio. Las que ya conoces, en gris y
    -- con una marca. Ratón: el tooltip del objeto (dice la reputación que
    -- pide). Clic: la receta en la lista.
    -- Tarjeta de la Autoridad Comercial: tres columnas (reputación con su
    -- barra en el color del nivel, Favor con su icono grande, campamento
    -- con enlace al mapa). Devuelve su alto.
    local STATUS_HEIGHT = 74
    local function DrawCommerceStatus(st, y, width)
        local o = tp.status
        if not o then
            o = CreateFrame("Frame", nil, tp.child)
            o.bg = o:CreateTexture(nil, "BACKGROUND")
            o.bg:SetAllPoints()
            o.bg:SetColorTexture(1, 0.82, 0, 0.06)
            o.edge = o:CreateTexture(nil, "BORDER")
            o.edge:SetPoint("BOTTOMLEFT")
            o.edge:SetPoint("BOTTOMRIGHT")
            o.edge:SetHeight(2)
            o.edge:SetColorTexture(1, 0.82, 0, 0.6)
            local function Label(x)
                local fs = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                fs:SetPoint("TOPLEFT", x, -8)
                return fs
            end
            o.cols = {}
            for i = 1, 3 do o.cols[i] = Label(0) end
            -- Reputación.
            o.faction = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            o.bar = CreateFrame("StatusBar", nil, o)
            o.bar:SetHeight(16)
            o.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
            o.bar.bg = o.bar:CreateTexture(nil, "BACKGROUND")
            o.bar.bg:SetAllPoints()
            o.bar.bg:SetColorTexture(0, 0, 0, 0.6)
            o.bar.text = o.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            o.bar.text:SetPoint("CENTER", 0, 0)
            -- Favor.
            o.favorIcon = o:CreateTexture(nil, "ARTWORK")
            o.favorIcon:SetSize(30, 30)
            o.favor = o:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
            o.favor:SetTextColor(1, 1, 1)
            -- Campamento (botón: mapa y punto de ruta).
            o.camp = CreateFrame("Button", nil, o)
            o.camp.pin = o.camp:CreateTexture(nil, "ARTWORK")
            o.camp.pin:SetSize(16, 16)
            o.camp.pin:SetPoint("TOPLEFT")
            o.camp.pin:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
            o.camp.text = o.camp:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            o.camp.text:SetPoint("TOPLEFT", o.camp.pin, "TOPRIGHT", 6, 0)
            o.camp.text:SetJustifyH("LEFT")
            o.camp.text:SetSpacing(2)
            o.camp:SetScript("OnClick", function(self) ns.ShowPlaceOnMap("camp", self.id) end)
            o.camp:SetScript("OnEnter", function(self)
                self.text:SetTextColor(1, 1, 1)
                tip:SetOwner(self, "ANCHOR_TOP")
                tip:SetText(MAP_ICON .. " " .. L.GUIDE_MAP)
                tip:Show()
            end)
            o.camp:SetScript("OnLeave", function(self)
                self.text:SetTextColor(0.3, 0.65, 1)
                tip:Hide()
            end)
            tp.status = o
        end
        o:ClearAllPoints()
        o:SetPoint("TOPLEFT", 0, -y)
        o:SetSize(width, STATUS_HEIGHT)
        o:Show()
        local pad = 14
        local colW = (width - 2 * pad) / 3
        local x1, x2, x3 = pad, pad + colW + 10, pad + 2 * colW + 10
        o.cols[1]:SetPoint("TOPLEFT", x1, -8)
        o.cols[2]:SetPoint("TOPLEFT", x2, -8)
        o.cols[3]:SetPoint("TOPLEFT", x3, -8)
        o.cols[1]:SetText(L.COMMERCE_LBL_REP)
        o.cols[2]:SetText(st.favorName and st.favorName:upper() or L.COMMERCE_LBL_FAVOR)
        o.cols[3]:SetText(L.COMMERCE_LBL_CAMP)
        -- Reputación: nombre y barra (llena hasta tu valor, en el color del nivel).
        o.faction:ClearAllPoints()
        o.faction:SetPoint("TOPLEFT", x1, -24)
        o.faction:SetWidth(colW - 10)
        o.faction:SetJustifyH("LEFT")
        o.faction:SetText(st.faction)
        o.bar:ClearAllPoints()
        o.bar:SetPoint("TOPLEFT", x1, -44)
        o.bar:SetWidth(colW - 20)
        local label = _G["FACTION_STANDING_LABEL" .. (st.standing or 4)] or "?"
        if st.met and st.size and st.size > 0 then
            o.bar:SetMinMaxValues(0, st.size)
            o.bar:SetValue(st.value or 0)
            o.bar.text:SetText(("%s  %d / %d"):format(label, st.value or 0, st.size))
        else
            o.bar:SetMinMaxValues(0, 1)
            o.bar:SetValue(0)
            o.bar.text:SetText(st.met and label or L.COMMERCE_NOT_MET_SHORT)
        end
        local c = FACTION_BAR_COLORS and FACTION_BAR_COLORS[st.standing or 4]
        if c then o.bar:SetStatusBarColor(c.r, c.g, c.b) else o.bar:SetStatusBarColor(0.9, 0.7, 0) end
        -- Favor: icono grande y la cifra.
        o.favorIcon:ClearAllPoints()
        o.favorIcon:SetPoint("TOPLEFT", x2, -26)
        o.favorIcon:SetTexture(st.favorIcon or "Interface\\Icons\\INV_Crate_04")
        o.favor:ClearAllPoints()
        o.favor:SetPoint("LEFT", o.favorIcon, "RIGHT", 8, 0)
        o.favor:SetText(st.favor and tostring(st.favor) or "?")
        -- Campamento.
        o.camp:ClearAllPoints()
        o.camp:SetPoint("TOPLEFT", x3, -26)
        o.camp:SetSize(colW - 10, 40)
        o.camp.id = st.campID
        o.camp.text:SetWidth(colW - 32)
        o.camp.text:SetText(st.camp)
        o.camp.text:SetTextColor(0.3, 0.65, 1)
        return STATUS_HEIGHT
    end

    local RROW_HEIGHT = 22
    local function NewRecipeRow()
        local r = CreateFrame("Button", nil, tp.child)
        r:SetHeight(RROW_HEIGHT)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.bg:SetColorTexture(1, 1, 1, 0.03)
        r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("LEFT", 4, 0)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetJustifyH("LEFT")
        r.cost = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.cost:SetPoint("RIGHT", -8, 0)
        r.cost:SetJustifyH("RIGHT")
        r.cost:SetWidth(90)
        r.skill = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.skill:SetPoint("RIGHT", r.cost, "LEFT", -12, 0)
        r.skill:SetJustifyH("RIGHT")
        r.skill:SetWidth(40)
        r.name:SetPoint("RIGHT", r.skill, "LEFT", -8, 0)
        r.name:SetWordWrap(false)
        r:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L.COMMERCE_ROW_CLICK, 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:SetScript("OnClick", function(self)
            state.prof = self.prof
            state.other = not ViewProfs()[self.prof]
            state.pinnedView, state.zoneView = false, false
            state.selected = self.itemID
            f.SelectTab("recipes")
            UpdateProfessionButtons()
            Refresh()
        end)
        return r
    end

    -- Fila de una caja de suministros: icono, nombre (y si la llevas), el
    -- lote más barato y, a la derecha, lo que cuesta y el oro por Favor.
    -- Al pasar el ratón, todos sus lotes con su precio.
    local CROW_HEIGHT = 34
    local COL_COST, COL_FAVOR, COL_RATIO = 110, 70, 110
    local function ItemName(itemID, fallback)
        local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
            or (GetItemInfo and GetItemInfo(itemID))
        if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
        return name or fallback or ("item:" .. itemID)
    end
    local function ItemIcon(itemID)
        return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID))
            or (GetItemIcon and GetItemIcon(itemID)) or "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    local function NewCrateRow()
        local r = CreateFrame("Button", nil, tp.child)
        r:SetHeight(CROW_HEIGHT)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.bg:SetColorTexture(1, 1, 1, 0.03)
        r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(24, 24)
        r.icon:SetPoint("LEFT", 6, 0)
        r.ratio = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.ratio:SetPoint("RIGHT", -8, 0)
        r.ratio:SetJustifyH("RIGHT")
        r.ratio:SetWidth(COL_RATIO)
        r.favor = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.favor:SetPoint("RIGHT", r.ratio, "LEFT", -8, 0)
        r.favor:SetJustifyH("RIGHT")
        r.favor:SetWidth(COL_FAVOR)
        r.cost = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.cost:SetPoint("RIGHT", r.favor, "LEFT", -8, 0)
        r.cost:SetJustifyH("RIGHT")
        r.cost:SetWidth(COL_COST)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 1)
        r.name:SetPoint("RIGHT", r.cost, "LEFT", -8, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.bundle = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.bundle:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -1)
        r.bundle:SetPoint("RIGHT", r.cost, "LEFT", -8, 0)
        r.bundle:SetJustifyH("LEFT")
        r.bundle:SetWordWrap(false)
        r:SetScript("OnEnter", function(self)
            local e = self.entry
            if not e then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(ItemName(e.crateID, e.crate.name), 1, 1, 1)
            GameTooltip:AddLine(L.COMMERCE_CRATE_TIER:format(L["COMMERCE_TIER_" .. e.crate.tier] or e.crate.tier, e.crate.level), 0.6, 0.6, 0.6)
            GameTooltip:AddLine((e.learned and L.COMMERCE_CRATE_FAVOR_LEARNED or L.COMMERCE_CRATE_FAVOR_ESTIMATE):format(e.favor), 1, 0.82, 0)
            if e.have > 0 then GameTooltip:AddLine(L.COMMERCE_CRATE_HAVE:format(e.have), 0.2, 1, 0.2) end
            -- La caja vacía: se suma al coste sólo si no la llevas.
            GameTooltip:AddLine(" ")
            local crateText = e.cratePrice and ns.Prices.Format(e.cratePrice) or L.COMMERCE_NO_PRICE
            if e.have > 0 then
                GameTooltip:AddDoubleLine(L.COMMERCE_CRATE_EMPTY_HAVE, crateText, 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
            else
                GameTooltip:AddDoubleLine(L.COMMERCE_CRATE_EMPTY_BUY, crateText, 1, 1, 1, 1, 1, 1)
            end
            if e.best then
                GameTooltip:AddDoubleLine(L.COMMERCE_CRATE_BUNDLE_COST, ns.Prices.Format(e.best.total), 1, 1, 1, 1, 1, 1)
            end
            if e.cost then
                GameTooltip:AddDoubleLine(L.COMMERCE_CRATE_TOTAL, ns.Prices.Format(e.cost), 1, 0.82, 0, 1, 1, 1)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L.COMMERCE_CRATE_BUNDLES, 1, 0.82, 0)
            for i, b in ipairs(e.bundles) do
                local left = ("%d x |T%s:0|t %s"):format(b.count, ItemIcon(b.item), ItemName(b.item))
                local right = b.total and ns.Prices.Format(b.total) or L.COMMERCE_NO_PRICE
                if i == 1 and b.total then
                    GameTooltip:AddDoubleLine(left, right, 0.2, 1, 0.2, 1, 1, 1)
                else
                    GameTooltip:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
                end
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L.COMMERCE_CRATE_LINK, 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- Mayúsculas + clic: el enlace de la caja en el chat (como con
        -- cualquier objeto; Ctrl + clic, lo que haga el juego con él).
        r:SetScript("OnClick", function(self)
            local e = self.entry
            if not e then return end
            local link = select(2, (C_Item and C_Item.GetItemInfo or GetItemInfo)(e.crateID))
            if not link then
                if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(e.crateID) end
                return
            end
            if HandleModifiedItemClick then
                HandleModifiedItemClick(link)
            elseif IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
                ChatEdit_InsertLink(link)
            end
        end)
        return r
    end
    -- Barra encima de las cajas: de dónde salen los precios (desplegable si
    -- tienes TSM y Auctionator) y las cabeceras de las columnas.
    local function GetPriceBar()
        if tp.priceBar then return tp.priceBar end
        local o = CreateFrame("Frame", nil, tp.child)
        o:SetHeight(26)
        o.label = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        o.label:SetPoint("LEFT", 4, 0)
        o.label:SetText(L.COMMERCE_PRICE_SOURCE)
        o.single = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        o.single:SetPoint("LEFT", o.label, "RIGHT", 8, 0)
        local ok, dd = pcall(CreateFrame, "DropdownButton", nil, o, "WowStyle1DropdownTemplate")
        if ok and dd and dd.SetupMenu then
            dd:SetWidth(170)
            dd:SetPoint("LEFT", o.label, "RIGHT", 8, 0)
            dd:SetupMenu(function(_, root)
                for _, src in ipairs(ns.Prices.Available()) do
                    root:CreateRadio(src.name,
                        function() local cur = ns.Prices.Current() return cur and cur.key == src.key end,
                        function()
                            ns.Prices.SetSource(src.key)
                            UpdateTrainersPage(true)
                        end)
                end
            end)
            o.dropdown = dd
        else
            -- Sin el desplegable moderno: un botón que cambia de fuente.
            local b = CreateFrame("Button", nil, o, "UIPanelButtonTemplate")
            b:SetSize(170, 22)
            b:SetPoint("LEFT", o.label, "RIGHT", 8, 0)
            b:SetScript("OnClick", function()
                local list, cur = ns.Prices.Available(), ns.Prices.Current()
                for i, src in ipairs(list) do
                    if cur and src.key == cur.key then
                        ns.Prices.SetSource(list[i % #list + 1].key)
                        break
                    end
                end
                UpdateTrainersPage(true)
            end)
            o.button = b
        end
        -- Actualizar: vuelve a leer los precios y lo que llevas en las bolsas
        -- (para cuando estás comprando materiales y llenando cajas).
        local refresh = CreateFrame("Button", nil, o)
        refresh:SetSize(24, 24)
        refresh:SetPoint("LEFT", o.label, "RIGHT", 8 + 170 + 8, 0)
        refresh:SetNormalTexture("Interface\\Buttons\\UI-RefreshButton")
        refresh:SetPushedTexture("Interface\\Buttons\\UI-RefreshButton")
        refresh:GetPushedTexture():SetVertexColor(0.6, 0.6, 0.6)
        refresh:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        refresh:SetScript("OnClick", function() UpdateTrainersPage(true) end)
        refresh:SetScript("OnEnter", function(self)
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(L.COMMERCE_REFRESH, 1, 1, 1)
            tip:AddLine(L.COMMERCE_REFRESH_DESC, nil, nil, nil, true)
            tip:Show()
        end)
        refresh:SetScript("OnLeave", function() tip:Hide() end)
        o.refresh = refresh
        o.ratioHead = o:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        o.ratioHead:SetPoint("RIGHT", -8, 0)
        o.ratioHead:SetWidth(COL_RATIO)
        o.ratioHead:SetJustifyH("RIGHT")
        o.ratioHead:SetText(L.COMMERCE_COL_RATIO)
        o.favorHead = o:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        o.favorHead:SetPoint("RIGHT", o.ratioHead, "LEFT", -8, 0)
        o.favorHead:SetWidth(COL_FAVOR)
        o.favorHead:SetJustifyH("RIGHT")
        o.favorHead:SetText(L.COMMERCE_COL_FAVOR)
        o.costHead = o:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        o.costHead:SetPoint("RIGHT", o.favorHead, "LEFT", -8, 0)
        o.costHead:SetWidth(COL_COST)
        o.costHead:SetJustifyH("RIGHT")
        o.costHead:SetText(L.COMMERCE_COL_COST)
        tp.priceBar = o
        return o
    end
    local function DrawPriceBar(y, width)
        local o = GetPriceBar()
        o:ClearAllPoints()
        o:SetPoint("TOPLEFT", 0, -y)
        o:SetWidth(width)
        o:Show()
        local list, cur = ns.Prices.Available(), ns.Prices.Current()
        local several = #list > 1
        o.single:SetShown(not several)
        o.single:SetText(cur and cur.name or "")
        if o.dropdown then
            o.dropdown:SetShown(several)
            if several and o.dropdown.GenerateMenu then o.dropdown:GenerateMenu() end
        end
        if o.button then
            o.button:SetShown(several)
            o.button:SetText(cur and cur.name or "")
        end
        return o:GetHeight()
    end

    local function NewText()
        local fs = tp.child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
        fs:SetSpacing(3)
        return fs
    end
    local function NewBox()
        local o = CreateFrame("Frame", nil, tp.child)
        o.bg = o:CreateTexture(nil, "BACKGROUND")
        o.bg:SetAllPoints()
        o.bg:SetColorTexture(1, 0.82, 0, 0.08)
        o.edge = o:CreateTexture(nil, "BORDER")
        o.edge:SetPoint("TOPLEFT")
        o.edge:SetPoint("BOTTOMLEFT")
        o.edge:SetWidth(3)
        o.edge:SetColorTexture(1, 0.82, 0, 0.8)
        o.text = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        o.text:SetPoint("TOPLEFT", 14, -9)
        o.text:SetJustifyH("LEFT")
        o.text:SetJustifyV("TOP")
        o.text:SetSpacing(5)
        return o
    end
    -- Tarjeta de un punto de la guía (bloque point): fondo suave, borde
    -- dorado a la izquierda, título, texto y, debajo, marcadores de NPC
    -- (clic = mapa y punto de ruta).
    local POINT_PAD = 10
    local function NewPoint()
        local o = CreateFrame("Frame", nil, tp.child)
        o.bg = o:CreateTexture(nil, "BACKGROUND")
        o.bg:SetAllPoints()
        o.bg:SetColorTexture(1, 1, 1, 0.04)
        o.edge = o:CreateTexture(nil, "BORDER")
        o.edge:SetPoint("TOPLEFT")
        o.edge:SetPoint("BOTTOMLEFT")
        o.edge:SetWidth(2)
        o.edge:SetColorTexture(1, 0.82, 0, 0.6)
        o.title = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        o.title:SetJustifyH("LEFT")
        o.text = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        o.text:SetJustifyH("LEFT")
        o.text:SetJustifyV("TOP")
        o.text:SetSpacing(3)
        o.pins = {}
        return o
    end
    local function PointPin(o, i)
        if o.pins[i] then return o.pins[i] end
        local b = CreateFrame("Button", nil, o)
        b:SetHeight(18)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(16, 16)
        b.icon:SetPoint("LEFT")
        b.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
        b.text:SetTextColor(0.3, 0.65, 1)
        b.role = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        b.role:SetPoint("LEFT", b.text, "RIGHT", 5, 0)
        b:SetScript("OnClick", function(self) ns.ShowPlaceOnMap("camp", self.id) end)
        b:SetScript("OnEnter", function(self)
            self.text:SetTextColor(1, 1, 1)
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(MAP_ICON .. " " .. L.CLICK_FOR_MAP)
            tip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            self.text:SetTextColor(0.3, 0.65, 1)
            tip:Hide()
        end)
        o.pins[i] = b
        return b
    end
    local function DrawPoint(o, b, width)
        local inner = width - POINT_PAD * 2 - 4
        local h = POINT_PAD
        o.title:ClearAllPoints()
        o.text:ClearAllPoints()
        o.title:SetShown(b.title ~= nil)
        if b.title then
            o.title:SetPoint("TOPLEFT", POINT_PAD + 4, -h)
            o.title:SetWidth(inner)
            o.title:SetText(b.title)
            h = h + o.title:GetStringHeight() + 4
        end
        o.text:SetPoint("TOPLEFT", POINT_PAD + 4, -h)
        o.text:SetWidth(inner)
        o.text:SetText(b.point)
        h = h + o.text:GetStringHeight()
        local x = POINT_PAD + 4
        for i, p in ipairs(b.pins or {}) do
            if i == 1 then h = h + 8 end
            local pin = PointPin(o, i)
            pin.id = p.id
            pin.text:SetText(p.name)
            pin.role:SetText("(" .. p.role .. ")")
            pin:SetWidth(21 + pin.text:GetStringWidth() + 5 + pin.role:GetStringWidth())
            pin:ClearAllPoints()
            pin:SetPoint("TOPLEFT", x, -h)
            pin:Show()
            x = x + pin:GetWidth() + 18
        end
        if b.pins then h = h + 18 end
        for i = #(b.pins or {}) + 1, #o.pins do o.pins[i]:Hide() end
        h = h + POINT_PAD
        o:SetHeight(h)
        return h
    end
    -- Línea de rangos: cuatro pestañas (nombre, tramo, estado) sobre una
    -- barra de 0 a 300 con tu habilidad rellena y tu tope marcado.
    local TRACK_TABS, TRACK_BAR = 54, 10
    local function GetTrack()
        if tp.track then return tp.track end
        local o = CreateFrame("Frame", nil, tp.child)
        o.segs = {}
        for i = 1, #ns.PROFESSION_RANKS do
            local b = CreateFrame("Button", nil, o)
            b.bg = b:CreateTexture(nil, "BACKGROUND")
            b.bg:SetAllPoints()
            b.edge = b:CreateTexture(nil, "BORDER")
            b.edge:SetPoint("BOTTOMLEFT")
            b.edge:SetPoint("BOTTOMRIGHT")
            b.edge:SetHeight(2)
            b.edge:SetColorTexture(1, 0.82, 0, 0.9)
            b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            b.name = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            b.name:SetPoint("TOP", 0, -6)
            b.range = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.range:SetPoint("TOP", b.name, "BOTTOM", 0, -2)
            b.status = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.status:SetPoint("TOP", b.range, "BOTTOM", 0, -3)
            b.index = i
            b:SetScript("OnClick", function(self)
                state.trainersRank = self.index
                UpdateTrainersPage()
            end)
            o.segs[i] = b
        end
        o.bar = o:CreateTexture(nil, "BACKGROUND")
        o.bar:SetColorTexture(0, 0, 0, 0.6)
        o.fill = o:CreateTexture(nil, "ARTWORK")
        o.fill:SetColorTexture(1, 0.82, 0, 0.85)
        o.cap = o:CreateTexture(nil, "OVERLAY")
        o.cap:SetColorTexture(1, 0.3, 0.2, 1)
        o.ticks = {}
        for i = 1, #ns.PROFESSION_RANKS - 1 do
            o.ticks[i] = o:CreateTexture(nil, "OVERLAY")
            o.ticks[i]:SetColorTexture(0.1, 0.1, 0.1, 1)
        end
        o.you = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tp.track = o
        return o
    end
    -- Dibuja la línea de rangos; devuelve su alto.
    local function DrawTrack(t, y, width)
        local o = GetTrack()
        o:ClearAllPoints()
        o:SetPoint("TOPLEFT", 0, -y)
        o:SetSize(width, TRACK_TABS + TRACK_BAR + 26)
        o:Show()
        local n = #t.segs
        local segW = width / n
        for i, s in ipairs(t.segs) do
            local b = o.segs[i]
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", (i - 1) * segW + 1, 0)
            b:SetSize(segW - 2, TRACK_TABS)
            local sel = i == t.selected
            if sel then
                b.bg:SetColorTexture(1, 0.82, 0, 0.18)
            else
                b.bg:SetColorTexture(1, 1, 1, s.learned and 0.06 or 0.03)
            end
            b.edge:SetShown(sel)
            b.name:SetText(s.name)
            b.name:SetTextColor(sel and 1 or (s.learned and 0.9 or 0.7), sel and 0.82 or (s.learned and 0.75 or 0.7),
                sel and 0 or (s.learned and 0.3 or 0.7))
            b.range:SetText(s.range)
            b.status:SetText(s.status)
            SetGlow(b, s.available) -- (puedes aprenderlo ya)
        end
        -- Barra: 0..300, en cuatro tramos iguales de 75.
        local barY = TRACK_TABS + 6
        o.bar:ClearAllPoints()
        o.bar:SetPoint("TOPLEFT", 0, -barY)
        o.bar:SetSize(width, TRACK_BAR)
        for i, tick in ipairs(o.ticks) do
            tick:ClearAllPoints()
            tick:SetPoint("TOPLEFT", i * segW - 1, -barY)
            tick:SetSize(2, TRACK_BAR)
        end
        if t.rank then
            local fillW = math.max(1, width * math.min(t.rank, t.top) / t.top)
            o.fill:ClearAllPoints()
            o.fill:SetPoint("TOPLEFT", 0, -barY)
            o.fill:SetSize(fillW, TRACK_BAR)
            o.fill:Show()
            o.cap:ClearAllPoints()
            o.cap:SetPoint("TOPLEFT", math.min(width - 2, width * math.min(t.max, t.top) / t.top - 1), -(barY - 3))
            o.cap:SetSize(2, TRACK_BAR + 6)
            o.cap:Show()
            o.you:SetText(L.GUIDE_YOU:format(t.rank, t.max))
            local half = o.you:GetStringWidth() / 2
            local x = math.max(half, math.min(width - half, fillW))
            o.you:ClearAllPoints()
            o.you:SetPoint("TOP", o, "TOPLEFT", x, -(barY + TRACK_BAR + 4))
            o.you:Show()
        else
            o.fill:Hide()
            o.cap:Hide()
            o.you:Hide()
        end
        return TRACK_TABS + TRACK_BAR + 26
    end

    -- Mapa de una zona dibujado con las texturas del propio juego (como el
    -- mapa del mundo), con un marcador; clic = abrir el mapa con marcador.
    local MAP_WIDTH, IMAGE_WIDTH = 320, 400
    local function NewMapFigure()
        local o = CreateFrame("Button", nil, tp.child)
        o.map = CreateFrame("Frame", nil, o)
        o.map:SetPoint("TOPLEFT", 2, -2)
        if o.map.SetClipsChildren then o.map:SetClipsChildren(true) end
        o.border = o:CreateTexture(nil, "BACKGROUND")
        o.border:SetPoint("TOPLEFT", o.map, -2, 2)
        o.border:SetPoint("BOTTOMRIGHT", o.map, 2, -2)
        o.border:SetColorTexture(0.6, 0.5, 0.3, 0.9)
        o.tiles = {}
        o.pin = o.map:CreateTexture(nil, "OVERLAY")
        o.pin:SetSize(22, 22)
        o.pin:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
        o.glow = o.map:CreateTexture(nil, "OVERLAY", nil, -1)
        o.glow:SetSize(40, 40)
        o.glow:SetPoint("CENTER", o.pin)
        o.glow:SetTexture("Interface\\Cooldown\\star4")
        o.glow:SetVertexColor(1, 0.85, 0.2, 0.8)
        o.glow:SetBlendMode("ADD")
        o.text = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        o.text:SetJustifyH("LEFT")
        o.text:SetJustifyV("TOP")
        o.text:SetSpacing(3)
        o:SetScript("OnClick", function(self) if self.npc then ns.ShowNpcOnMap(self.npc) end end)
        o:SetScript("OnEnter", function(self)
            if not self.drawn then return end
            tip:SetOwner(self.map, "ANCHOR_RIGHT")
            tip:SetText(MAP_ICON .. " " .. L.GUIDE_MAP)
            tip:Show()
        end)
        o:SetScript("OnLeave", function() tip:Hide() end)
        return o
    end
    -- Dibuja el mapa (uiMapID) a este ancho; devuelve su alto o nil si el
    -- juego no da sus texturas.
    local function DrawMapArt(o, mapID, width)
        local layers = C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(mapID)
        local layer = layers and layers[1]
        local textures = layer and C_Map.GetMapArtLayerTextures and C_Map.GetMapArtLayerTextures(mapID, 1)
        if not (textures and #textures > 0 and layer.layerWidth > 0 and layer.tileWidth > 0) then return nil end
        local scale = width / layer.layerWidth
        local height = layer.layerHeight * scale
        o.map:SetSize(width, height)
        local cols = math.ceil(layer.layerWidth / layer.tileWidth)
        for i, file in ipairs(textures) do
            local t = o.tiles[i] or o.map:CreateTexture(nil, "ARTWORK")
            o.tiles[i] = t
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", col * layer.tileWidth * scale, -row * layer.tileHeight * scale)
            t:SetSize(layer.tileWidth * scale, layer.tileHeight * scale)
            t:SetTexture(file)
            t:Show()
        end
        for i = #textures + 1, #o.tiles do o.tiles[i]:Hide() end
        return height
    end

    function UpdateTrainersPage(keepScroll)
        if not tp:IsShown() then return end
        local mine, rest = TrainerProfessionOrder()
        local prof = state.trainersProf
        if not (prof and (ns.PROFESSIONS[prof] or ns.GATHERING[prof])) then prof = mine[1] or rest[1] end
        state.trainersProf = prof

        -- Cabecera. (En la guía de la Autoridad Comercial, su nombre y, debajo,
        -- la profesión de las recetas.)
        local commerce = state.guideMode == "commerce"
        if tp.guideButton then tp.guideButton:SetShown(commerce) end
        if not commerce and tp.tour then tp.tour:Hide() end
        local s = ns.professionSkills[prof]
        tp.title:SetText((MODERN and "" or ("|T" .. ns.GetProfessionIcon(prof) .. ":20:20|t "))
            .. (commerce and L["COMMERCE_FACTION_" .. ns.Commerce.GetSide()]
                or L.TRAINERS_TITLE:format(ns.GetProfessionName(prof))))
        if commerce then
            tp.skill:SetText(s and ("%s: %d/%d"):format(ns.GetProfessionName(prof), s.rank, s.max)
                or (ns.GetProfessionName(prof) .. ": " .. ColorText("999999", L.NOT_LEARNED)))
        elseif s then
            local current = ns.PROFESSION_RANKS[ns.GetRankIndex(s.max)]
            tp.skill:SetText(L.TRAINERS_YOUR_SKILL:format(s.rank, s.max, current and L["RANK_" .. current.key] or "?"))
        else
            tp.skill:SetText(ColorText("999999", L.NOT_LEARNED))
        end
        if MODERN and f.SetPortraitToAsset then
            local favorIcon = commerce and select(3, ns.Commerce.GetFavor())
            f:SetPortraitToAsset(favorIcon or ns.GetProfessionIcon(prof))
        end

        -- Selector.
        local x = 22
        local function place(key, owned)
            local b = ProfIcon(key)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", x, -62)
            b.icon:SetDesaturated(not owned)
            b.icon:SetAlpha(owned and 1 or 0.6)
            SetGlow(b, not commerce and ns.GetLearnableRank(key) ~= nil) -- (puede subir de rango)
            b.sel:SetShown(key == prof)
            b:Show()
            x = x + 30
        end
        for _, key in ipairs(mine) do place(key, true) end
        if #mine > 0 then x = x + 12 end
        for _, key in ipairs(rest) do place(key, false) end
        -- Las pestañas de la derecha: encendida la de esta profesión.
        for _, b in ipairs(f.profButtons) do b:SetChecked(b.key == prof) end
        if f.otherTab then f.otherTab:SetChecked(false) end

        -- Contenido.
        local scrollPos = tp.scroll:GetVerticalScroll()
        local blocks = commerce and BuildCommerceGuide(prof) or BuildTrainerGuide(prof)
        local width = tp.child:GetWidth()
        local y = 0
        local used = { texts = 0, boxes = 0, headers = 0, entries = 0, maps = 0, rrows = 0, points = 0, crows = 0 }
        local function take(pool, create)
            used[pool] = used[pool] + 1
            local o = tp[pool][used[pool]] or create()
            tp[pool][used[pool]] = o
            o:ClearAllPoints()
            o:Show()
            return o
        end
        local trackShown, statusShown, priceBarShown = false, false, false
        for i, b in ipairs(blocks) do
            if b.track then
                y = y + DrawTrack(b.track, y, width) + 8
                trackShown = true
            elseif b.header then
                if i > 1 then y = y + 10 end
                local h = take("headers", function() return CreateSectionHeader(tp.child, function() UpdateTrainersPage(true) end) end)
                h:SetPoint("TOPLEFT", 0, -y)
                h:SetWidth(width)
                h.key = b.header
                SetHeaderCollapsed(h, b.collapsed)
                h.icon:SetTexture(b.icon)
                h.label:SetText(b.title)
                h.extra:SetText(b.extra or "")
                y = y + HEADER_HEIGHT + 6
            elseif b.grid then
                local gap = 8
                local colWidth = (width - gap) / 2
                for k, e in ipairs(b.grid) do
                    local r = take("entries", function() return CreateEntryRow(tp.child) end)
                    local col, row = (k - 1) % 2, math.floor((k - 1) / 2)
                    r:SetPoint("TOPLEFT", col * (colWidth + gap), -(y + row * (ENTRY_TWO_LINES + 2)))
                    r:SetSize(colWidth, ENTRY_TWO_LINES)
                    r.bg:SetShown(row % 2 == 0)
                    r.name:SetText(e.name .. ((e.sub or "") ~= "" and (" " .. e.sub) or ""))
                    r.right:SetText(e.right or "")
                    r.pin:Show()
                    r.loc:Show()
                    r.pin:SetDesaturated(not e.clickable)
                    r.loc:SetText(e.clickable and ColorText("4da6ff", e.loc)
                        or ColorText("888888", e.loc or L.UNKNOWN_LOCATION))
                    r.kind, r.id, r.clickable, r.chanceTip = e.kind, e.id, e.clickable, e.chanceTip
                end
                y = y + math.ceil(#b.grid / 2) * (ENTRY_TWO_LINES + 2) + 6
            elseif b.map then
                local o = take("maps", NewMapFigure)
                o:SetPoint("TOPLEFT", 0, -y)
                o:SetWidth(width)
                o.npc = b.npc
                local mapHeight
                local mapWidth = b.image and IMAGE_WIDTH or MAP_WIDTH
                if b.image then
                    -- Imagen propia (ya lleva sus marcas): en vez del mapa.
                    local img = b.image
                    mapHeight = mapWidth * img.h / img.w
                    o.map:SetSize(mapWidth, mapHeight)
                    o.photo = o.photo or o.map:CreateTexture(nil, "ARTWORK")
                    o.photo:SetAllPoints()
                    o.photo:SetTexture(img.file)
                    o.photo:SetTexCoord(0, img.w / img.tw, 0, img.h / img.th)
                    o.photo:Show()
                    for _, t in ipairs(o.tiles) do t:Hide() end
                else
                    if o.photo then o.photo:Hide() end
                    mapHeight = DrawMapArt(o, b.map, mapWidth)
                end
                o.drawn = mapHeight and true or false
                o.map:SetShown(o.drawn)
                o.border:SetShown(o.drawn)
                o.pin:SetShown(o.drawn and not b.image)
                o.glow:SetShown(o.drawn and not b.image)
                o.text:ClearAllPoints()
                if o.drawn then
                    o.pin:ClearAllPoints()
                    o.pin:SetPoint("CENTER", o.map, "TOPLEFT", b.x * mapWidth, -b.y * mapHeight)
                    o.text:SetPoint("TOPLEFT", o.map, "TOPRIGHT", 16, 0)
                    o.text:SetWidth(width - mapWidth - 22)
                else
                    -- Sin texturas del mapa: sólo el texto (clic = mapa).
                    o.text:SetPoint("TOPLEFT", 4, 0)
                    o.text:SetWidth(width - 8)
                end
                o.text:SetText(b.text)
                local h = math.max(mapHeight and (mapHeight + 4) or 0, o.text:GetStringHeight())
                o:SetHeight(h)
                y = y + h + 12
            elseif b.status then
                y = y + DrawCommerceStatus(b.status, y, width) + 12
                statusShown = true
            elseif b.recipes then
                for k, e in ipairs(b.recipes) do
                    local r = take("rrows", NewRecipeRow)
                    r:SetPoint("TOPLEFT", 0, -y)
                    r:SetWidth(width)
                    r.bg:SetShown(k % 2 == 1)
                    r.itemID, r.prof = e.itemID, e.recipe.prof
                    local known = ns.IsRecipeKnown(e.recipe)
                    r.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.itemID))
                        or (GetItemIcon and GetItemIcon(e.itemID)) or "Interface\\Icons\\INV_Misc_QuestionMark")
                    r.icon:SetDesaturated(known)
                    local color = ITEM_QUALITY_COLORS[e.recipe.quality]
                    local label = ListName(e.itemID)
                    if known then
                        label = ColorText("808080", label) .. " |TInterface\\RaidFrame\\ReadyCheck-Ready:14|t"
                    elseif color then
                        label = color.hex .. label .. "|r"
                    end
                    r.name:SetText(label)
                    r.skill:SetText(ColorText(known and "808080" or "ffd100", tostring(e.recipe.skill or "?")))
                    local favorIcon = select(3, ns.Commerce.GetFavor())
                    r.cost:SetText(ColorText(known and "808080" or "ffffff", ("%d"):format(e.cost))
                        .. (favorIcon and (" |T" .. favorIcon .. ":0|t") or ""))
                    y = y + RROW_HEIGHT
                end
                y = y + 8
            elseif b.priceBar then
                y = y + DrawPriceBar(y, width) + 2
                priceBarShown = true
            elseif b.crates then
                for k, e in ipairs(b.crates) do
                    local r = take("crows", NewCrateRow)
                    r:SetPoint("TOPLEFT", 0, -y)
                    r:SetWidth(width)
                    r.bg:SetShown(k % 2 == 1)
                    r.entry = e
                    r.icon:SetTexture(ItemIcon(e.crateID))
                    local name = ItemName(e.crateID, e.crate.name)
                    if e.have > 0 then name = name .. " " .. ColorText("33ff33", L.COMMERCE_CRATE_IN_BAGS:format(e.have)) end
                    r.name:SetText(name)
                    local best = e.best or e.bundles[1]
                    r.bundle:SetText(best and ColorText("aaaaaa", ("%d x |T%s:0|t %s"):format(best.count, ItemIcon(best.item), ItemName(best.item))) or "")
                    r.cost:SetText(e.cost and ns.Prices.Format(e.cost) or ColorText("808080", L.COMMERCE_NO_PRICE))
                    local favorIcon = select(3, ns.Commerce.GetFavor())
                    r.favor:SetText(e.favor and ((e.learned and "" or "~") .. e.favor
                        .. (favorIcon and (" |T" .. favorIcon .. ":0|t") or "")) or ColorText("808080", "-"))
                    if e.ratio then
                        r.ratio:SetText((e.learned and "" or "~") .. ns.Prices.Format(e.ratio))
                    else
                        r.ratio:SetText(ColorText("808080", "-"))
                    end
                    y = y + CROW_HEIGHT
                end
                y = y + 8
            elseif b.point then
                local o = take("points", NewPoint)
                o:SetPoint("TOPLEFT", 0, -y)
                o:SetWidth(width)
                y = y + DrawPoint(o, b, width) + 6
            elseif b.box then
                local o = take("boxes", NewBox)
                o:SetPoint("TOPLEFT", 0, -y)
                o:SetWidth(width)
                o.text:SetWidth(width - 28)
                o.text:SetText(b.box)
                local h = o.text:GetStringHeight() + 18
                o:SetHeight(h)
                y = y + h + 12
            else
                local fs = take("texts", NewText)
                fs:SetPoint("TOPLEFT", 4, -y)
                fs:SetWidth(width - 8)
                fs:SetText(b.text)
                y = y + fs:GetStringHeight() + 8
            end
        end
        for pool, n in pairs(used) do
            for i = n + 1, #tp[pool] do tp[pool][i]:Hide() end
        end
        if tp.track and not trackShown then tp.track:Hide() end
        if tp.status and not statusShown then tp.status:Hide() end
        if tp.priceBar and not priceBarShown then tp.priceBar:Hide() end
        tp.child:SetHeight(y + 10)
        tp.scroll:SetVerticalScroll(keepScroll and math.min(scrollPos, tp.scroll:GetVerticalScrollRange()) or 0)
    end

    -- Guía de la pantalla de la Autoridad Comercial: el botón "Guía" junto al
    -- título abre un recuadro (el de los tutoriales del juego) que va
    -- sección por sección, apuntándola con una flecha, con Anterior y
    -- Siguiente. Se salta las secciones que no se ven (plegadas o sin datos).
    local function FindHeader(key)
        for _, h in ipairs(tp.headers) do
            if h:IsShown() and h.key == key then return h end
        end
    end
    local function Shown(o) return o and o:IsShown() and o or nil end
    local TOUR = {
        { "STATUS", function() return Shown(tp.status) end },
        { "HOW", function() return FindHeader("commerceHow") end },
        { "REP", function() return FindHeader("commerceRep") end },
        { "CRATES", function() return FindHeader("commerceCrates") end },
        { "PRICES", function() return Shown(tp.priceBar) end },
        { "ROW", function() return Shown(tp.crows[1]) end },
        { "RECIPES", function() return FindHeader("commerceRecipes") end },
        { "NPCS", function() return FindHeader("commerceNpcs") end },
    }
    local ShowTourStep
    local function GetTour()
        if tp.tour then return tp.tour end
        local GLOW = HasTemplate("GlowBoxTemplate")
        local o = CreateFrame("Frame", nil, f, GLOW and "GlowBoxTemplate" or "BackdropTemplate")
        o:SetFrameStrata("DIALOG")
        o:EnableMouse(true)
        o:SetWidth(320)
        if not GLOW then
            o:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            o:SetBackdropColor(0, 0, 0, 0.94)
            o:SetBackdropBorderColor(1, 0.82, 0)
        end
        if HasTemplate("GlowBoxArrowTemplate") then
            o.arrow = CreateFrame("Frame", nil, o, "GlowBoxArrowTemplate")
        end
        o.title = o:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        o.title:SetPoint("TOPLEFT", 14, -14)
        o.title:SetPoint("RIGHT", -34, 0)
        o.title:SetJustifyH("LEFT")
        o.text = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        o.text:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -8)
        o.text:SetWidth(292)
        o.text:SetJustifyH("LEFT")
        o.text:SetSpacing(2)
        local close = CreateFrame("Button", nil, o, "UIPanelCloseButton")
        close:SetSize(24, 24)
        close:SetPoint("TOPRIGHT", -5, -5)
        close:SetScript("OnClick", function() o:Hide() end)
        o.next = CreateFrame("Button", nil, o, "UIPanelButtonTemplate")
        o.next:SetSize(90, 22)
        o.next:SetPoint("BOTTOMRIGHT", -12, 12)
        o.next:SetScript("OnClick", function()
            if o.nextStep then ShowTourStep(o.nextStep, 1) else o:Hide() end
        end)
        o.prev = CreateFrame("Button", nil, o, "UIPanelButtonTemplate")
        o.prev:SetSize(90, 22)
        o.prev:SetPoint("RIGHT", o.next, "LEFT", -6, 0)
        o.prev:SetText(L.TOUR_PREV)
        o.prev:SetScript("OnClick", function()
            if o.prevStep then ShowTourStep(o.prevStep, -1) end
        end)
        o.count = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        o.count:SetPoint("BOTTOMLEFT", 14, 18)
        tp:HookScript("OnHide", function() o:Hide() end)
        tp.tour = o
        return o
    end
    -- Muestra el paso i (o el siguiente que se vea, en la dirección dir).
    function ShowTourStep(i, dir)
        dir = dir or 1
        local target
        while TOUR[i] do
            target = TOUR[i][2]()
            if target then break end
            i = i + dir
        end
        if not target then return end
        local o = GetTour()
        -- Que se vea: el scroll, con la sección arriba del todo.
        local childTop, top = tp.child:GetTop(), target:GetTop()
        if childTop and top then
            local range = tp.scroll:GetVerticalScrollRange() or 0
            tp.scroll:SetVerticalScroll(math.max(0, math.min(childTop - top - 6, range)))
        end
        local key = TOUR[i][1]
        o.title:SetText(L["COMMERCE_TOUR_" .. key .. "_TITLE"])
        o.text:SetText(L["COMMERCE_TOUR_" .. key])
        -- Pasos que se ven, para "2/7" y los botones.
        local shown, index = 0, 0
        o.prevStep, o.nextStep = nil, nil
        for k, step in ipairs(TOUR) do
            if step[2]() then
                shown = shown + 1
                if k == i then index = shown end
                if k < i then o.prevStep = k end
                if k > i and not o.nextStep then o.nextStep = k end
            end
        end
        o.count:SetText(("%d/%d"):format(index, shown))
        o.prev:SetEnabled(o.prevStep ~= nil)
        o.next:SetText(o.nextStep and L.TOUR_NEXT or L.TOUR_DONE)
        o:SetHeight(14 + o.title:GetStringHeight() + 8 + o.text:GetStringHeight() + 14 + 22 + 12)
        -- Debajo de la sección, con la flecha hacia arriba; si no cabe dentro
        -- de la ventana, encima, con la flecha hacia abajo.
        o:ClearAllPoints()
        local below = (target:GetBottom() or 0) - o:GetHeight() - 20 > (tp.scroll:GetBottom() or 0) - 40
        if below then
            o:SetPoint("TOPLEFT", target, "BOTTOMLEFT", 30, -18)
        else
            o:SetPoint("BOTTOMLEFT", target, "TOPLEFT", 30, 18)
        end
        if o.arrow then
            o.arrow:ClearAllPoints()
            if below then
                o.arrow:SetPoint("BOTTOM", o, "TOPLEFT", 40, -4)
            else
                o.arrow:SetPoint("TOP", o, "BOTTOMLEFT", 40, 4)
            end
            for _, k in ipairs({ "Arrow", "Glow" }) do
                local tex = o.arrow[k]
                if tex and tex.SetRotation then tex:SetRotation(below and math.pi or 0) end
            end
        end
        o:Show()
    end

    -- El botón, junto al título (sólo en la guía de la Autoridad Comercial).
    local guide = CreateFrame("Button", nil, tp, "UIPanelButtonTemplate")
    guide:SetSize(96, 22)
    guide:SetPoint("LEFT", tp.title, "RIGHT", 12, 0)
    guide:SetText("|TInterface\\Common\\help-i:20:20:0:0|t " .. L.COMMERCE_GUIDE_BUTTON)
    guide:SetScript("OnClick", function()
        if tp.tour and tp.tour:IsShown() then tp.tour:Hide() else ShowTourStep(1) end
    end)
    guide:SetScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_RIGHT")
        tip:SetText(L.COMMERCE_GUIDE_TIP, 1, 1, 1, 1, true)
        tip:Show()
    end)
    guide:SetScript("OnLeave", function() tip:Hide() end)
    guide:Hide()
    tp.guideButton = guide

    -- Abre la pantalla en una profesión (o en la última que se vio).
    function f.OpenTrainers(prof)
        if prof then state.trainersProf = prof end
        state.trainersRank = nil -- (al abrir, tu siguiente rango)
        f.SelectTab("trainers")
        UpdateTrainersPage()
    end
    -- La guía de la Autoridad Comercial (misma pantalla, otro contenido).
    function f.OpenCommerce(prof)
        if prof then state.trainersProf = prof end
        f.SelectTab("commerce")
        UpdateTrainersPage()
    end
    -- La guía que se esté viendo (instructores o Autoridad), en otra profesión.
    function f.OpenGuide(prof)
        if state.guideMode == "commerce" then f.OpenCommerce(prof) else f.OpenTrainers(prof) end
    end
end

local function CreateBrowser()
    local f = CreateFrame("Frame", "RecipeFinderFrame", UIParent,
        MODERN and "PortraitFrameTemplate" or "BasicFrameTemplateWithInset")
    f:SetSize(WIDTH, HEIGHT)
    if MODERN then
        -- Fondo de la página de profesiones, dentro del marco, sobre una base
        -- opaca (para que la ventana nunca quede transparente).
        if f.Bg then f.Bg:Hide() end
        local solid = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        solid:SetPoint("TOPLEFT", 2, -21)
        solid:SetPoint("BOTTOMRIGHT", -2, 2)
        solid:SetColorTexture(0.07, 0.05, 0.04, 1)
        local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
        bg:SetAllPoints(solid)
        bg:SetAtlas("Profession-Background-Overview")
        if f.SetPortraitToAsset then f:SetPortraitToAsset("Interface\\Icons\\INV_Scroll_03") end
    end
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    -- Que se cierre con Escape.
    tinsert(UISpecialFrames, "RecipeFinderFrame")
    -- La X de la plantilla cierra con HideUIPanel (el gestor de ventanas del
    -- juego), que en combate puede no dejar. La nuestra la oculta sin más.
    local close = f.CloseButton or (f:GetName() and _G[f:GetName() .. "CloseButton"])
    if close then close:SetScript("OnClick", function() f:Hide() end) end

    -- Título: "RecipeFinder - Personaje [v]". Es un botón: al pulsarlo sale
    -- la lista de tus personajes guardados para ver la lista de otro.
    local title = CreateFrame("Button", nil, f)
    title:SetHeight(20)
    title:SetPoint("TOP", 0, -2)
    -- Por encima del marco de metal y de la barra de título de la plantilla
    -- (hijos de la ventana que pueden quedar más altos y lo tapaban). Se
    -- vuelve a hacer al abrir la ventana, por si el juego cambia los niveles.
    local function RaiseTitle()
        local top = f:GetFrameLevel()
        for _, part in ipairs({ f.NineSlice, f.TitleContainer, f.PortraitContainer, f.CloseButton }) do
            if part and part.GetFrameLevel then top = math.max(top, part:GetFrameLevel()) end
        end
        title:SetFrameLevel(top + 5)
    end
    RaiseTitle()
    f.RaiseTitle = RaiseTitle
    title.text = title:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title.text:SetPoint("LEFT")
    title.arrow = title:CreateTexture(nil, "ARTWORK")
    title.arrow:SetSize(16, 16)
    title.arrow:SetPoint("LEFT", title.text, "RIGHT", 2, -1)
    title.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    title:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    local function CharLabel(info)
        local color = info.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
        local label = ("|c%s%s|r"):format(color and color.colorStr or "ffffffff", info.name or "?")
        if info.realm ~= GetRealmName() then label = label .. " |cff999999- " .. info.realm .. "|r" end
        return label
    end
    local function UpdateTitle()
        local key = ViewChar()
        local name, realm = ns.SplitCharKey(key)
        local char = key and RecipeFinderDB.chars[key]
        title.text:SetText(ADDON_NAME .. " - " .. CharLabel({ name = name or "?", realm = realm or GetRealmName(),
            class = char and char.class }))
        title:SetWidth(title.text:GetStringWidth() + 18)
    end
    f.UpdateTitle = UpdateTitle

    local charMenu = CreateFrame("Frame", nil, title, "BackdropTemplate")
    charMenu:SetPoint("TOP", title, "BOTTOM", 0, -2)
    charMenu:SetFrameStrata("DIALOG")
    charMenu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    charMenu:SetBackdropColor(0, 0, 0, 1)
    charMenu:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    charMenu:EnableMouse(true)
    charMenu:Hide()
    charMenu.entries = {}

    -- Una fila por personaje: nombre (color de clase) y los iconos de sus
    -- profesiones a la derecha. El que estás viendo, marcado.
    local function FillCharMenu()
        local chars = ns.GetSavedChars()
        for i, info in ipairs(chars) do
            local e = charMenu.entries[i]
            if not e then
                e = CreateFrame("Button", nil, charMenu)
                e:SetHeight(22)
                e:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 22)
                e:SetPoint("RIGHT", charMenu, "RIGHT", -8, 0)
                e:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                e.check = e:CreateTexture(nil, "ARTWORK")
                e.check:SetSize(14, 14)
                e.check:SetPoint("LEFT", 2, 0)
                e.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
                e.text = e:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                e.text:SetPoint("LEFT", e.check, "RIGHT", 4, 0)
                e.profs = e:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                e.profs:SetPoint("RIGHT", -2, 0)
                e:SetScript("OnClick", function(self)
                    state.char = self.key ~= ns.charKey and self.key or nil
                    state.other = false
                    state.prof = nil -- la primera profesión de ese personaje
                    state.selected = nil
                    charMenu:Hide()
                    f.SelectTab("recipes")
                    UpdateTitle()
                    UpdateProfessionButtons()
                    Refresh()
                end)
                charMenu.entries[i] = e
            end
            e.key = info.key
            e.check:SetShown(info.key == ViewChar())
            e.text:SetText(CharLabel(info))
            local icons = {}
            for prof in pairs(ns.GetCharProfessions(info.key)) do
                icons[#icons + 1] = ("|T%s:16:16|t"):format(ns.GetProfessionIcon(prof))
            end
            table.sort(icons)
            e.profs:SetText(table.concat(icons, " "))
            e:Show()
        end
        for i = #chars + 1, #charMenu.entries do charMenu.entries[i]:Hide() end
        charMenu:SetSize(260, 16 + #chars * 22)
    end

    title:SetScript("OnClick", function()
        if charMenu:IsShown() then
            charMenu:Hide()
        else
            FillCharMenu()
            charMenu:Show()
        end
    end)
    title:SetScript("OnEnter", function(self)
        if charMenu:IsShown() then return end
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L.VIEW_CHARACTER)
        tip:AddLine(L.VIEW_CHARACTER_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    title:SetScript("OnLeave", function() tip:Hide() end)
    f:HookScript("OnHide", function() charMenu:Hide() end)

    -- "Páginas" que ocupan la ventana bajo la fila de pestañas de arriba; se
    -- muestra una u otra (SelectTab).
    local page = CreateFrame("Frame", nil, f)
    page:SetPoint("TOPLEFT", 0, -TAB_BAR)
    page:SetPoint("BOTTOMRIGHT")
    f.recipesPage = page

    f.optionsPage = CreateFrame("Frame", nil, f)
    -- (con el retrato redondo arriba a la izquierda, un poco más abajo)
    f.optionsPage:SetPoint("TOPLEFT", 14, (MODERN and -60 or -36) - TAB_BAR)
    f.optionsPage:SetPoint("BOTTOMRIGHT", -14, 14)
    f.optionsPage:Hide()
    ns.BuildOptions(f.optionsPage) -- Modules/Options.lua

    f.profButtons = {}
    if MODERN then
        -- Barra de nivel como la de la ventana de profesiones ("Encantamiento
        -- 300/300"), a la derecha del retrato. El texto va encima.
        -- holder: fondo y marco (26 de alto: el marco tiene adorno abajo);
        -- bar: el relleno, sólo en la parte de dentro del marco.
        local holder = CreateFrame("Frame", nil, page)
        holder:SetSize(160, 26)
        holder:SetPoint("TOPLEFT", 66, -28)
        local bbg = holder:CreateTexture(nil, "BACKGROUND")
        bbg:SetAtlas("Professions-skillbar-bg")
        bbg:SetAllPoints()
        local bar = CreateFrame("StatusBar", nil, holder)
        bar:SetPoint("TOPLEFT", 3, -3)
        bar:SetPoint("BOTTOMRIGHT", -3, 7)
        bar:SetMinMaxValues(0, 300)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetStatusBarColor(0.85, 0.55, 0.1)
        -- El marco, por encima del relleno.
        local border = bar:CreateTexture(nil, "OVERLAY")
        border:SetAtlas("Professions-skillbar-frame")
        border:SetAllPoints(holder)
        f.rankBar = bar
        f.profTitle = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if _G.Number12FontOutline then f.profTitle:SetFontObject(Number12FontOutline) end
        f.profTitle:SetPoint("CENTER", 0, 2)
        f.profTitle:SetWidth(156)
        f.profTitle:SetWordWrap(false)
    else
        f.profTitle = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        f.profTitle:SetPoint("TOPLEFT", 20, -36)
    end

    f.empty = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.empty:SetPoint("CENTER")
    f.empty:SetText(L.NO_PROFESSIONS)

    -- Menú de arriba, bajo el título: Recetas | Instructores. Una línea
    -- debajo lo separa de la página. TAB_STYLE elige el diseño (en pruebas):
    --   "underline": sólo texto; el activo en dorado y subrayado.
    --   "auction":   las pestañas de la casa de subastas (PanelTopTabButtonTemplate).
    --   "buttons":   botones rojos del juego pegados; el activo, encendido.
    --   "profession": las pestañas de la ventana de profesiones moderna
    --                (TabSystem del juego, la variante que mira hacia arriba).
    local TAB_STYLE = "profession"
    if TAB_STYLE == "auction" and not HasTemplate("PanelTopTabButtonTemplate") then TAB_STYLE = "underline" end
    if TAB_STYLE == "profession" and not (HasTemplate("TabSystemTemplate")
        and HasTemplate("TabSystemTopButtonTemplate") and TabSystemMixin) then
        TAB_STYLE = "buttons"
    end
    local tabY = -(22 + TAB_BAR)
    -- "profession": la tira de pestañas del juego. Coloca ella los botones
    -- (uno al lado del otro); nosotros sólo ponemos la tira sobre la línea.
    local tabStrip
    local TAB_FONT_SIZE, TAB_ICON_SIZE, TAB_ICON_Y = 15, 18, -2 -- (las pestañas de profesiones; Y: el icono, un poco más abajo para que no salga por arriba)
    if TAB_STYLE == "profession" then
        tabStrip = CreateFrame("Frame", nil, f, "TabSystemTemplate")
        tabStrip.tabTemplate = "TabSystemTopButtonTemplate"
        TabSystemMixin.OnLoad(tabStrip) -- (rehace el grupo de botones con la plantilla de arriba)
        tabStrip:SetPoint("BOTTOMLEFT", f, "TOPLEFT", MODERN and 62 or 12, tabY)
    end
    local function TopTab(index, text, icon)
        -- (el icono va delante del nombre, dentro del texto)
        if icon then
            local size, y = tabStrip and TAB_ICON_SIZE or 16, tabStrip and TAB_ICON_Y or 0
            text = ("|T%s:%d:%d:0:%d|t %s"):format(icon, size, size, y, text)
        end
        local t
        if tabStrip then
            -- El botón ya sabe marcarse (SetTabSelected, de la plantilla).
            local id = tabStrip:AddTab(text)
            t = tabStrip:GetTabButton(id)
            t.rfTabID = id
            t.rfTabGlow = true -- (brillo de "puedes subir de rango" con forma de pestaña: SetGlow)
            local markSelected = t.SetTabSelected or function(self, on)
                if on and tabStrip.SetTabVisuallySelected then tabStrip:SetTabVisuallySelected(id) end
            end
            -- Letra más grande que la de la plantilla. Al marcarse, la
            -- plantilla vuelve a poner su letra: se agranda cada vez. Y la
            -- pestaña se ensancha para que quepa (con margen a los lados).
            local function Bigger(self)
                local fs = self.Text or self:GetFontString()
                if not fs then return end
                local file, _, flags = fs:GetFont()
                if file then fs:SetFont(file, TAB_FONT_SIZE, flags) end
                -- El texto tenía el ancho de la letra pequeña (se cortaba en
                -- "Re..."): se suelta y se mide entero, sin límite.
                fs:SetWidth(0)
                local textWidth = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
                local needed = textWidth + 2 * 16
                if self:GetWidth() < needed then
                    if self.SetTabWidth then self:SetTabWidth(needed) else self:SetWidth(needed) end
                end
                fs:SetWidth(0) -- (por si SetTabWidth le vuelve a poner ancho)
                if tabStrip.MarkDirty then tabStrip:MarkDirty() end -- recoloca las pestañas
            end
            function t:SetTabSelected(on)
                markSelected(self, on)
                Bigger(self)
            end
            Bigger(t)
            return t
        end
        if TAB_STYLE == "auction" then
            t = CreateFrame("Button", "RecipeFinderFrameTab" .. index, f, "PanelTopTabButtonTemplate")
            t:SetText(text)
            if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 0) end
            function t:SetTabSelected(on)
                local fn = on and PanelTemplates_SelectTab or PanelTemplates_DeselectTab
                if fn then pcall(fn, self) end
            end
            return t
        end
        if TAB_STYLE == "buttons" then
            -- Como Filtros / Fijadas / Esta zona; el activo se queda
            -- iluminado y con el texto en blanco (el otro, en dorado).
            t = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
            t:SetSize(120, 22)
            t:SetText(text)
            function t:SetTabSelected(on)
                if on then
                    self:LockHighlight()
                    self:GetFontString():SetTextColor(1, 1, 1)
                else
                    self:UnlockHighlight()
                    self:GetFontString():SetTextColor(1, 0.82, 0)
                end
            end
            return t
        end
        -- "underline": texto gris; al pasar el ratón, más claro; el activo,
        -- dorado con una raya dorada debajo.
        t = CreateFrame("Button", nil, f)
        t.label = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t.label:SetPoint("CENTER", 0, 2)
        t.label:SetText(text)
        t:SetSize(t.label:GetStringWidth() + 16, 24)
        t.line = t:CreateTexture(nil, "OVERLAY")
        t.line:SetHeight(2)
        t.line:SetPoint("BOTTOMLEFT", 4, 0)
        t.line:SetPoint("BOTTOMRIGHT", -4, 0)
        t.line:SetColorTexture(1, 0.82, 0, 1)
        local function Paint(self)
            if self.selected then
                self.label:SetTextColor(1, 0.82, 0)
            elseif self:IsMouseOver() then
                self.label:SetTextColor(0.95, 0.95, 0.95)
            else
                self.label:SetTextColor(0.6, 0.6, 0.6)
            end
            self.line:SetShown(self.selected and true or false)
        end
        t:HookScript("OnEnter", Paint)
        t:HookScript("OnLeave", Paint)
        function t:SetTabSelected(on)
            self.selected = on
            Paint(self)
        end
        Paint(t)
        return t
    end
    local recipesTab = TopTab(1, L.TAB_RECIPES, "Interface\\Icons\\INV_Scroll_03")
    if not tabStrip then recipesTab:SetPoint("BOTTOMLEFT", f, "TOPLEFT", MODERN and 62 or 12, tabY + (TAB_STYLE == "auction" and 0 or TAB_STYLE == "buttons" and 4 or 1)) end
    recipesTab:SetScript("OnClick", function()
        f.SelectTab("recipes")
        UpdateProfessionButtons()
        Refresh()
    end)
    local trainersButton = TopTab(2, L.TRAINERS_BUTTON, "Interface\\Icons\\INV_Misc_Book_08") -- (el de instructores de la lista, TrainerGossipIcon, es de 16 px y se ve borroso grande)
    if not tabStrip then trainersButton:SetPoint("LEFT", recipesTab, "RIGHT", TAB_STYLE == "auction" and -2 or TAB_STYLE == "buttons" and 0 or 12, 0) end
    f.recipesTab, f.trainersButton = recipesTab, trainersButton
    -- Consejo de una sola vez (para siempre, en todos tus personajes): la
    -- primera vez que abres la ventana con un rango por aprender, un recuadro
    -- bajo la pestaña Instructores que dice que vayas ahí. (Las ayudas del
    -- juego, HelpTip, no salían: otros addons pueden desactivarlas.)
    local hintBox
    local function HideTrainersHint()
        if hintBox then hintBox:Hide() end
    end
    local function ShowTrainersHint()
        if RecipeFinderDB.trainersHintSeen or not ns.AnyLearnableRank() then return end
        if not (f:IsShown() and f.recipesPage:IsShown()) then return end
        -- El recuadro de tutorial del juego (GlowBoxTemplate: fondo oscuro y
        -- borde dorado que brilla) con su flecha, debajo de la pestaña y
        -- apuntándola. Título, texto y una X. Si no existe, uno parecido.
        local GLOW = HasTemplate("GlowBoxTemplate")
        hintBox = CreateFrame("Frame", nil, f, GLOW and "GlowBoxTemplate" or "BackdropTemplate")
        hintBox:SetFrameStrata("DIALOG")
        hintBox:EnableMouse(true)
        if not GLOW then
            hintBox:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            hintBox:SetBackdropColor(0, 0, 0, 0.94)
            hintBox:SetBackdropBorderColor(1, 0.82, 0)
        end
        hintBox:SetPoint("TOPLEFT", trainersButton, "BOTTOMLEFT", 0, -22)
        if HasTemplate("GlowBoxArrowTemplate") then
            -- La flecha del juego apunta hacia abajo: girada, hacia arriba.
            local arrow = CreateFrame("Frame", nil, hintBox, "GlowBoxArrowTemplate")
            arrow:SetPoint("BOTTOM", hintBox, "TOPLEFT", 40, -4)
            for _, key in ipairs({ "Arrow", "Glow" }) do
                local tex = arrow[key]
                if tex and tex.SetRotation then tex:SetRotation(math.pi) end
            end
        end
        local title = hintBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -14)
        title:SetText(L.TRAINERS_HINT_TITLE)
        local text = hintBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
        text:SetWidth(240)
        text:SetJustifyH("LEFT")
        text:SetSpacing(2)
        text:SetText(L.TRAINERS_HINT)
        local close = CreateFrame("Button", nil, hintBox, "UIPanelCloseButton")
        close:SetSize(24, 24)
        close:SetPoint("TOPRIGHT", -5, -5)
        close:SetScript("OnClick", function() hintBox:Hide() end)
        hintBox:SetSize(268, 14 + title:GetStringHeight() + 8 + text:GetStringHeight() + 16)
        hintBox:Show()
        RecipeFinderDB.trainersHintSeen = true -- (ya visto: no vuelve a salir)
    end
    -- (al abrir, un instante después: ya se ha elegido la página)
    f:HookScript("OnShow", function() C_Timer.After(0.2, ShowTrainersHint) end)
    f:HookScript("OnHide", HideTrainersHint)

    trainersButton:SetScript("OnClick", function()
        HideTrainersHint()
        f.OpenTrainers(state.prof)
    end)
    trainersButton:HookScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L.TRAINERS_BUTTON)
        tip:AddLine(L.TRAINERS_BUTTON_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    trainersButton:HookScript("OnLeave", function() tip:Hide() end)

    -- Tercera pestaña: la Autoridad Comercial de tu bando (Horda: Durotar
    -- Supply and Logistics), con el icono del Merchant's Favor.
    local commerceSide = ns.Commerce.GetSide()
    local commerceTab = TopTab(3, L["COMMERCE_TAB_" .. commerceSide],
        select(3, ns.Commerce.GetFavor()) or "Interface\\Icons\\INV_Crate_04")
    if not tabStrip then commerceTab:SetPoint("LEFT", trainersButton, "RIGHT", TAB_STYLE == "auction" and -2 or TAB_STYLE == "buttons" and 0 or 12, 0) end
    f.commerceTab = commerceTab
    commerceTab:SetScript("OnClick", function()
        HideTrainersHint()
        f.OpenCommerce(state.prof)
    end)
    commerceTab:HookScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L["COMMERCE_FACTION_" .. commerceSide])
        tip:AddLine(L.COMMERCE_TAB_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    commerceTab:HookScript("OnLeave", function() tip:Hide() end)
    local tabLine = f:CreateTexture(nil, "ARTWORK")
    tabLine:SetHeight(1)
    tabLine:SetPoint("TOPLEFT", f, "TOPLEFT", MODERN and 58 or 8, tabY)
    tabLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, tabY)
    tabLine:SetColorTexture(0.6, 0.5, 0.3, 0.6)

    -- Botón "Recetas de esta zona", arriba a la derecha (a la altura de la
    -- barra de nivel, sobre el detalle; se coloca al crear el panel del
    -- detalle): las recetas de todas tus profesiones que se consiguen donde
    -- estás (como la vista de fijadas). La lista se actualiza al cambiar de zona.
    local zoneButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    zoneButton:SetSize(120, 22)
    f.zoneButton = zoneButton
    zoneButton.icon = zoneButton:CreateTexture(nil, "OVERLAY")
    zoneButton.icon:SetSize(16, 16)
    zoneButton.icon:SetPoint("LEFT", 6, 0)
    zoneButton.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    zoneButton:SetText("    " .. L.ZONE_BUTTON)
    function f.UpdateZoneButton()
        if state.zoneView then zoneButton:LockHighlight() else zoneButton:UnlockHighlight() end
    end
    zoneButton:SetScript("OnClick", function()
        state.zoneView = not state.zoneView
        state.pinnedView = false
        state.selected = nil
        f.SelectTab("recipes")
        UpdateProfessionButtons()
        Refresh()
    end)
    zoneButton:SetScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L.ZONE_BUTTON)
        local zone = ns.GetPlayerZone()
        tip:AddLine(L.ZONE_BUTTON_DESC:format(zone and zone.name or "?"), 1, 1, 1, true)
        tip:Show()
    end)
    zoneButton:SetScript("OnLeave", function() tip:Hide() end)
    local zoneEvents = CreateFrame("Frame", nil, page)
    zoneEvents:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    zoneEvents:RegisterEvent("ZONE_CHANGED")
    zoneEvents:RegisterEvent("ZONE_CHANGED_INDOORS")
    local lastZoneKey
    zoneEvents:SetScript("OnEvent", function()
        local zone = ns.GetPlayerZone()
        local key = zone and zone.key
        if key == lastZoneKey then return end
        lastZoneKey = key
        if state.zoneView and f:IsShown() then
            state.selected = nil
            UpdateProfessionButtons()
            Refresh()
        end
    end)

    -- Buscador
    -- Con el estilo de Forever, el buscador del juego (lupa, "Buscar" y botón
    -- para borrar); sus propios scripts se mantienen, el nuestro se añade.
    local searchBoxTemplate = MODERN and HasTemplate("SearchBoxTemplate")
    local search = CreateFrame("EditBox", nil, page, searchBoxTemplate and "SearchBoxTemplate" or "InputBoxTemplate")
    search:SetSize(150, 20) -- estrecho: en la misma fila van Filtros y Fijadas
    search:SetPoint("TOPLEFT", 22, -64)
    search:SetAutoFocus(false)
    search:HookScript("OnTextChanged", function(self)
        state.search = ns.SearchText(strtrim(self:GetText()))
        Refresh()
    end)
    search:HookScript("OnEscapePressed", search.ClearFocus)
    if not searchBoxTemplate then
        -- Texto de ayuda dentro del buscador ("Buscar"), visible sólo cuando
        -- está vacío y no estás escribiendo en él.
        local placeholder = search:CreateFontString(nil, "OVERLAY", "GameFontDisable")
        placeholder:SetPoint("LEFT", 2, 0)
        placeholder:SetText(L.SEARCH)
        local function UpdatePlaceholder(self)
            placeholder:SetShown(self:GetText() == "" and not self:HasFocus())
        end
        search:HookScript("OnTextChanged", UpdatePlaceholder)
        search:HookScript("OnEditFocusGained", UpdatePlaceholder)
        search:HookScript("OnEditFocusLost", UpdatePlaceholder)
    end

    -- Desplegable de filtros: un botón "Filtros (4/4)" que abre un pequeño
    -- panel con una casilla (y su icono) por categoría.
    local filterButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    filterButton:SetSize(100, 22)
    filterButton:SetPoint("LEFT", search, "RIGHT", 12, 0)

    local menu = CreateFrame("Frame", nil, filterButton, "BackdropTemplate")
    menu:SetPoint("TOPLEFT", filterButton, "BOTTOMLEFT", 0, -2)
    menu:SetSize(200, 16 + #CATEGORY_ORDER * 24)
    menu:SetFrameStrata("DIALOG")
    menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8", -- textura lisa, la teñimos de negro
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    menu:SetBackdropColor(0, 0, 0, 1) -- negro opaco
    menu:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    menu:Hide()
    -- Que el panel capture el ratón: así los clics no atraviesan hasta la
    -- lista que hay debajo.
    menu:EnableMouse(true)
    menu:EnableMouseWheel(true)
    menu:SetScript("OnMouseWheel", function() end)

    local function UpdateFilterButton()
        local on = 0
        for _, cat in ipairs(CATEGORY_ORDER) do
            if state.filters[cat] then on = on + 1 end
        end
        filterButton:SetText(L.FILTERS:format(on, #CATEGORY_ORDER))
    end

    for i, cat in ipairs(CATEGORY_ORDER) do
        local cb = CreateFrame("CheckButton", nil, menu, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 24)
        cb:SetChecked(state.filters[cat])
        cb:SetScript("OnClick", function(self)
            state.filters[cat] = self:GetChecked() and true or false
            UpdateFilterButton()
            Refresh()
        end)
        -- Botón que cubre icono + nombre: al hacer clic marca/desmarca la casilla.
        local labelButton = CreateFrame("Button", nil, menu)
        labelButton:SetPoint("LEFT", cb, "RIGHT", 0, 0)
        labelButton:SetPoint("RIGHT", menu, "RIGHT", -8, 0)
        labelButton:SetHeight(20)
        labelButton:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        labelButton:SetScript("OnClick", function() cb:Click() end)

        local icon = labelButton:CreateTexture(nil, "ARTWORK")
        icon:SetSize(16, 16)
        icon:SetPoint("LEFT", 2, 0)
        icon:SetTexture(CATEGORIES[cat].icon)
        local label = labelButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        label:SetText(CATEGORIES[cat].label)
    end

    -- Casilla "Mostrar ya aprendidas", encima de los botones, justo a la
    -- derecha de la barra de nivel (que acaba en x = 226): a 234 px del borde
    -- izquierdo de la página (se guarda en las opciones).
    local knownCb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    knownCb:SetSize(26, 26)
    knownCb:SetPoint("BOTTOMLEFT", search, "TOPLEFT", 212, 3)
    knownCb:SetChecked(ns.GetSetting("showKnown"))
    knownCb:SetScript("OnClick", function(self)
        ns.SetSetting("showKnown", self:GetChecked() and true or false)
        Refresh()
    end)
    local knownIcon = knownCb:CreateTexture(nil, "ARTWORK")
    knownIcon:SetSize(16, 16)
    knownIcon:SetPoint("LEFT", knownCb, "RIGHT", 2, 0)
    knownIcon:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    local knownText = knownCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    knownText:SetPoint("LEFT", knownIcon, "RIGHT", 4, 0)
    knownText:SetText(L.SHOW_KNOWN)
    -- Que también se pueda pulsar en el texto.
    knownCb:SetHitRectInsets(0, -(20 + knownText:GetStringWidth() + 4), 0, 0)

    -- Casilla "Agrupar por pieza", a la derecha de la anterior (también se
    -- guarda en las opciones).
    local groupCb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    groupCb:SetSize(26, 26)
    groupCb:SetPoint("LEFT", knownText, "RIGHT", 12, 0)
    groupCb:SetChecked(ns.GetSetting("groupBySlot"))
    groupCb:SetScript("OnClick", function(self)
        ns.SetSetting("groupBySlot", self:GetChecked() and true or false)
        Refresh()
    end)
    local groupText = groupCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    groupText:SetPoint("LEFT", groupCb, "RIGHT", 2, 0)
    groupText:SetText(L.GROUP_BY_SLOT)
    groupCb:SetHitRectInsets(0, -(groupText:GetStringWidth() + 4), 0, 0)
    groupCb:SetScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L.GROUP_BY_SLOT)
        tip:AddLine(L.GROUP_BY_SLOT_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    groupCb:SetScript("OnLeave", function() tip:Hide() end)
    f.groupCb = groupCb

    filterButton:SetScript("OnClick", function() menu:SetShown(not menu:IsShown()) end)

    -- Botón "Fijadas (n)", a la derecha de los filtros: cambia la lista a
    -- las recetas fijadas de todas las profesiones (y vuelve al pulsarlo otra
    -- vez o al elegir una profesión). Encendido mientras se ven las fijadas.
    local pinnedButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    -- (acaba antes del icono del detalle, que empieza en RIGHT_X)
    pinnedButton:SetSize(100, 22)
    pinnedButton:SetPoint("LEFT", filterButton, "RIGHT", 6, 0)
    pinnedButton.star = pinnedButton:CreateTexture(nil, "OVERLAY")
    pinnedButton.star:SetSize(14, 14)
    pinnedButton.star:SetPoint("LEFT", 8, 0)
    SetPinTexture(pinnedButton.star, true)
    local function UpdatePinnedButton()
        pinnedButton:SetText("    " .. L.PINNED_BUTTON:format(ns.GetPinnedCount()))
        if state.pinnedView then pinnedButton:LockHighlight() else pinnedButton:UnlockHighlight() end
    end
    f.UpdatePinnedButton = UpdatePinnedButton
    pinnedButton:SetScript("OnClick", function()
        state.pinnedView = not state.pinnedView
        state.zoneView = false
        state.selected = nil
        menu:Hide()
        f.SelectTab("recipes") -- (SelectTab se define más abajo)
        UpdateProfessionButtons()
        Refresh()
    end)
    pinnedButton:SetScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L.PINNED_TITLE)
        tip:AddLine(L.PINNED_BUTTON_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    pinnedButton:SetScript("OnLeave", function() tip:Hide() end)
    UpdatePinnedButton()
    page:HookScript("OnHide", function() menu:Hide() end)
    UpdateFilterButton()

    -- Páginas: "recipes" (lista y detalle) u "options". Se cambia con las
    -- pestañas laterales: una profesión -> recetas; la tuerca -> opciones.
    local function SelectTab(name)
        f.recipesPage:SetShown(name == "recipes")
        f.optionsPage:SetShown(name == "options")
        -- (instructores y Autoridad Comercial comparten pantalla)
        if name == "trainers" or name == "commerce" then state.guideMode = name end
        if f.trainersPage then f.trainersPage:SetShown(name == "trainers" or name == "commerce") end
        f.recipesTab:SetTabSelected(name == "recipes")
        f.trainersButton:SetTabSelected(name == "trainers")
        f.commerceTab:SetTabSelected(name == "commerce")
        if f.gear then f.gear:SetChecked(name == "options") end
        for _, b in ipairs(f.profButtons) do
            b:SetChecked(name == "recipes" and not state.other and not MultiView() and b.key == state.prof)
        end
        if f.otherTab then f.otherTab:SetChecked(name == "recipes" and state.other and not MultiView()) end
    end
    f.SelectTab = SelectTab
    SelectTab("recipes")

    f.count = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    -- Debajo de la lista, para que no se pise con los filtros.
    f.count:SetPoint("BOTTOMLEFT", 20, 14)

    -- Marcos de los dos paneles. Con el estilo de Forever: el borde interior
    -- de sus paneles (InsetFrameTemplate) y de fondo, en la lista, el de su
    -- lista de recetas; el detalle deja ver el fondo de la página, un poco
    -- oscurecido para que se lea bien. Si no, fondo oscuro y borde fino.
    local INSET = MODERN and HasTemplate("InsetFrameTemplate")
    -- parent: dónde se crea (por defecto, la página de recetas).
    local function CreatePanel(x, listBackground, parent)
        parent = parent or page
        if INSET then
            local p = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
            p:SetPoint("TOPLEFT", x, PANEL_TOP)
            p:SetSize(PANEL_WIDTH, PANEL_HEIGHT)
            -- Fondo opaco y, encima, el degradado de los recuadros de la
            -- página de profesiones (Botánica, Encantamiento...).
            if p.Bg then p.Bg:Hide() end
            local solid = p:CreateTexture(nil, "BACKGROUND", nil, -8)
            solid:SetAllPoints()
            solid:SetColorTexture(0.06, 0.05, 0.04, 1)
            if HasAtlas("Profession-overview-Card") then
                local card = p:CreateTexture(nil, "BACKGROUND", nil, -7)
                card:SetAllPoints()
                card:SetAtlas("Profession-overview-Card")
                -- La textura tiene arriba una franja dorada; estirada a lo
                -- alto de nuestros paneles se ve gruesa. Recortamos esa parte
                -- (un 8 % de arriba) y nos quedamos con el degradado.
                local info = C_Texture.GetAtlasInfo("Profession-overview-Card")
                local file = info and (info.file or info.filename)
                if file and info.topTexCoord then
                    local top = info.topTexCoord + (info.bottomTexCoord - info.topTexCoord) * 0.08
                    card:SetTexture(file)
                    card:SetTexCoord(info.leftTexCoord, info.rightTexCoord, top, info.bottomTexCoord)
                end
            end
            p:SetFrameLevel(parent:GetFrameLevel()) -- por debajo de filas y texto
            return p
        end
        local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        p:SetPoint("TOPLEFT", x, PANEL_TOP)
        p:SetSize(PANEL_WIDTH, PANEL_HEIGHT)
        p:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        p:SetBackdropColor(0, 0, 0, 0.35)
        p:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
        p:SetFrameLevel(parent:GetFrameLevel()) -- por debajo de filas y texto
        return p
    end
    local listPanel = CreatePanel(PANEL_X, true)

    -- Casilla "Puedo aprenderla ya", debajo de la lista a la derecha (el
    -- texto pegado al borde derecho del panel y la casilla delante).
    local learnText = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    learnText:SetPoint("TOPRIGHT", listPanel, "BOTTOMRIGHT", -6, -8)
    learnText:SetText(L.LEARNABLE_ONLY)
    local learnCb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    learnCb:SetSize(24, 24)
    learnCb:SetPoint("RIGHT", learnText, "LEFT", -2, 0)
    learnCb:SetChecked(ns.GetSetting("learnableOnly"))
    -- Que también se pueda pulsar en el texto.
    learnCb:SetHitRectInsets(0, -(learnText:GetStringWidth() + 2), 0, 0)
    learnCb:SetScript("OnClick", function(self)
        ns.SetSetting("learnableOnly", self:GetChecked() and true or false)
        Refresh()
    end)
    learnCb:SetScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L.LEARNABLE_ONLY)
        tip:AddLine(L.LEARNABLE_ONLY_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    learnCb:SetScript("OnLeave", function() tip:Hide() end)

    -- Casilla "Ocultar BoP", a la izquierda de la anterior. Sólo se ve en la
    -- pestaña de otras profesiones (ver UpdateProfessionButtons).
    local bopText = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bopText:SetPoint("RIGHT", learnCb, "LEFT", -12, 0)
    bopText:SetText(L.HIDE_BOP)
    local bopCb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    bopCb:SetSize(24, 24)
    bopCb:SetPoint("RIGHT", bopText, "LEFT", -2, 0)
    bopCb:SetChecked(ns.GetSetting("hideBop"))
    bopCb:SetHitRectInsets(0, -(bopText:GetStringWidth() + 2), 0, 0)
    bopCb:SetScript("OnClick", function(self)
        ns.SetSetting("hideBop", self:GetChecked() and true or false)
        Refresh()
    end)
    bopCb:SetScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L.HIDE_BOP)
        tip:AddLine(L.HIDE_BOP_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    bopCb:SetScript("OnLeave", function() tip:Hide() end)
    function f.ShowBopCheck(show)
        bopCb:SetShown(show)
        bopText:SetShown(show)
    end
    f.ShowBopCheck(false)

    -- Casilla "Mostrar todas las profesiones", en el mismo sitio que la de
    -- BoP (nunca salen a la vez). Sólo se ve en la vista de tu zona.
    local allText = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    allText:SetPoint("RIGHT", learnCb, "LEFT", -12, 0)
    allText:SetText(L.ZONE_ALL_PROFS)
    local allCb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    allCb:SetSize(24, 24)
    allCb:SetPoint("RIGHT", allText, "LEFT", -2, 0)
    allCb:SetChecked(ns.GetSetting("zoneAllProfs"))
    allCb:SetHitRectInsets(0, -(allText:GetStringWidth() + 2), 0, 0)
    allCb:SetScript("OnClick", function(self)
        ns.SetSetting("zoneAllProfs", self:GetChecked() and true or false)
        state.selected = nil
        Refresh()
    end)
    allCb:SetScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L.ZONE_ALL_PROFS)
        tip:AddLine(L.ZONE_ALL_PROFS_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    allCb:SetScript("OnLeave", function() tip:Hide() end)
    function f.ShowZoneAllCheck(show)
        allCb:SetShown(show)
        allText:SetShown(show)
    end
    f.ShowZoneAllCheck(false)
    local detailPanel = CreatePanel(RIGHT_X)
    -- Botón "Esta zona": alineado a la derecha del detalle, por encima del
    -- icono y la estrella de la receta (que llegan a 42 px sobre el panel).
    f.zoneButton:SetPoint("BOTTOMRIGHT", detailPanel, "TOPRIGHT", 0, 44)

    -- Crédito de los datos (lo exige ForeverDB): debajo del detalle, a la
    -- derecha. Al pasar el ratón, el enlace (el juego no abre webs).
    local credit = CreateFrame("Button", nil, page)
    credit.text = credit:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    credit.text:SetPoint("RIGHT")
    credit.text:SetText(L.DATA_CREDIT)
    credit:SetSize(credit.text:GetStringWidth() + 4, 16)
    credit:SetPoint("TOPRIGHT", detailPanel, "BOTTOMRIGHT", -6, -10)
    credit:SetScript("OnEnter", function(self)
        self.text:SetTextColor(1, 1, 1)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(L.DATA_CREDIT)
        tip:AddLine("https://foreverdb.net", 0.3, 0.65, 1)
        tip:AddLine(L.DATA_CREDIT_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    credit:SetScript("OnLeave", function(self)
        self.text:SetTextColor(0.5, 0.5, 0.5)
        tip:Hide()
    end)
    credit:SetScript("OnClick", function() SelectTab("options") end)

    BuildTrainersPage(f, CreatePanel) -- pantalla de instructores (oculta)

    -- Lista
    local scroll = CreateFrame("ScrollFrame", "RecipeFinderListScroll", page, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", listPanel, "TOPLEFT", 6, -6 - COLUMNS_HEIGHT)
    scroll:SetSize(CONTENT_WIDTH, NUM_ROWS * ROW_HEIGHT)

    -- Cabecera de columnas, alineada con lo que hay en cada fila: el nombre
    -- tras el icono, las fuentes pegadas al nivel y el nivel a la derecha.
    -- Cada título es un botón: clic = ordenar por esa columna; otro clic en
    -- la misma invierte el orden. La activa va en blanco con una flecha.
    local columns = {}
    local function UpdateColumns()
        local sortBy = ns.GetSetting("sortBy") or "level"
        local asc = ns.GetSetting("sortAsc") ~= false
        for key, b in pairs(columns) do
            local active = key == sortBy
            if active then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(1, 0.82, 0) end
            b.arrow:SetShown(active)
            -- La textura apunta hacia abajo: se da la vuelta para ascendente.
            if asc then b.arrow:SetTexCoord(0, 0.5625, 1, 0) else b.arrow:SetTexCoord(0, 0.5625, 0, 1) end
        end
    end
    local function Column(key, text, alignRight, x)
        local b = CreateFrame("Button", nil, listPanel)
        b:SetHeight(14)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.text:SetText(text)
        b.arrow = b:CreateTexture(nil, "OVERLAY")
        b.arrow:SetSize(9, 8)
        b.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
        if alignRight then
            b:SetPoint("BOTTOMRIGHT", scroll, "TOPLEFT", x, 3)
            b.text:SetPoint("RIGHT")
            b.arrow:SetPoint("RIGHT", b.text, "LEFT", -2, 0)
        else
            b:SetPoint("BOTTOMLEFT", scroll, "TOPLEFT", x, 3)
            b.text:SetPoint("LEFT")
            b.arrow:SetPoint("LEFT", b.text, "RIGHT", 2, 0)
        end
        b:SetWidth(b.text:GetStringWidth() + 12)
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        b:SetScript("OnClick", function()
            if (ns.GetSetting("sortBy") or "level") == key then
                ns.SetSetting("sortAsc", not (ns.GetSetting("sortAsc") ~= false))
            else
                ns.SetSetting("sortBy", key)
                ns.SetSetting("sortAsc", true)
            end
            UpdateColumns()
            Refresh()
        end)
        b:SetScript("OnEnter", function(self)
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(L.SORT_BY:format(text))
            tip:Show()
        end)
        b:SetScript("OnLeave", function() tip:Hide() end)
        columns[key] = b
    end
    Column("name", L.COL_NAME, false, ROW_HEIGHT + 6)
    Column("source", L.COL_SOURCE, true, CONTENT_WIDTH - 36)
    Column("level", L.COL_LEVEL, true, CONTENT_WIDTH - 4)
    UpdateColumns()
    local colLine = listPanel:CreateTexture(nil, "ARTWORK")
    colLine:SetColorTexture(0.5, 0.5, 0.5, 0.5)
    colLine:SetHeight(1)
    colLine:SetPoint("BOTTOMLEFT", scroll, "TOPLEFT", 0, 1)
    colLine:SetWidth(CONTENT_WIDTH)
    scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, ROW_HEIGHT, UpdateList)
    end)
    f.scroll = scroll
    page.scroll = scroll
    -- Mensaje en la lista vacía de recetas fijadas: cómo se fija una.
    f.pinnedEmpty = page:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.pinnedEmpty:SetPoint("TOPLEFT", scroll, "TOPLEFT", 16, -40)
    f.pinnedEmpty:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -16, -40)
    f.pinnedEmpty:SetJustifyH("CENTER")
    f.pinnedEmpty:SetText(L.PINNED_EMPTY)
    f.pinnedEmpty:Hide()
    -- Lo mismo en la de tu zona: no hay nada aquí.
    f.zoneEmpty = page:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.zoneEmpty:SetPoint("TOPLEFT", scroll, "TOPLEFT", 16, -40)
    f.zoneEmpty:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -16, -40)
    f.zoneEmpty:SetJustifyH("CENTER")
    f.zoneEmpty:SetText(L.ZONE_EMPTY)
    f.zoneEmpty:Hide()
    f.rows = {}
    for i = 1, NUM_ROWS do f.rows[i] = CreateRow(page, i) end

    -- Detalle (con su propio scroll por si hay muchas fuentes)
    local d = {}
    d.icon = page:CreateTexture(nil, "ARTWORK")
    d.icon:SetSize(36, 36)
    d.icon:SetPoint("BOTTOMLEFT", detailPanel, "TOPLEFT", 2, 6)
    d.title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    d.title:SetPoint("LEFT", d.icon, "RIGHT", 8, 0)
    d.title:SetPoint("RIGHT", page, "RIGHT", -44, 0) -- deja sitio a la estrella
    d.title:SetJustifyH("LEFT")

    -- Zona invisible sobre el icono y el nombre: al pasar el ratón muestra
    -- qué hace la receta. Encantamientos (no fabrican objeto) y recetas de
    -- instructor -> tooltip del hechizo ("Encanta un arma para..."); el
    -- resto -> tooltip del objeto de receta, que incluye lo que fabrica.
    -- Mayúsculas + clic la enlaza en el chat, igual que en la lista.
    local hover = CreateFrame("Button", nil, page)
    hover:SetPoint("TOPLEFT", d.icon, "TOPLEFT")
    hover:SetPoint("BOTTOMRIGHT", d.icon, "BOTTOMRIGHT", PANEL_WIDTH - 40, 0)
    hover:SetScript("OnEnter", function(self)
        local itemID = state.selected
        local recipe = itemID and ns.Data.recipes[itemID]
        if not recipe then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP") -- encima, para no tapar el detalle
        -- product = 0: no fabrica objeto (los encantamientos de equipo).
        if not ns.IsTrainerOnly(itemID) and (recipe.spell or 0) == 0 then
            GameTooltip:SetItemByID(itemID) -- receta vista por ti, sin hechizo conocido
        elseif ns.IsTrainerOnly(itemID) or (recipe.product or 0) == 0 then
            GameTooltip:SetSpellByID(recipe.spell)
        else
            GameTooltip:SetItemByID(itemID)
        end
        GameTooltip:Show()
    end)
    hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hover:SetScript("OnClick", function()
        local itemID = state.selected
        if not (itemID and IsModifiedClick("CHATLINK")) then return end
        local link
        if ns.IsTrainerOnly(itemID) then
            link = GetSpellLink and GetSpellLink(-itemID)
        else
            link = select(2, GetItemInfo(itemID))
        end
        if link then ChatEdit_InsertLink(link) end
    end)

    -- Estrella para fijar la receta (a la derecha del nombre). Las fijadas
    -- salen en el botón "Fijadas" y avisan en tooltips y placas de nombre
    -- aunque sean de una profesión que el personaje no tiene.
    local pinButton = CreateFrame("Button", nil, page)
    pinButton:SetSize(22, 22)
    -- A la altura del centro del icono (que está 6 px encima del panel y mide 36).
    pinButton:SetPoint("BOTTOMRIGHT", detailPanel, "TOPRIGHT", -2, 13)
    pinButton:SetFrameLevel(hover:GetFrameLevel() + 2) -- por encima de la zona del nombre
    pinButton.tex = pinButton:CreateTexture(nil, "ARTWORK")
    pinButton.tex:SetAllPoints()
    pinButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    pinButton:SetScript("OnClick", function()
        if state.selected then ns.ToggleRecipePinned(state.selected) end
    end)
    pinButton:SetScript("OnEnter", function(self)
        local pinned = state.selected and ns.IsRecipePinned(state.selected)
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(pinned and L.UNPIN_RECIPE or L.PIN_RECIPE)
        tip:AddLine(L.PIN_RECIPE_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    pinButton:SetScript("OnLeave", function() tip:Hide() end)
    pinButton:Hide()
    d.pinButton = pinButton

    d.scroll = CreateFrame("ScrollFrame", "RecipeFinderDetailScroll", page, "UIPanelScrollFrameTemplate")
    d.scroll:SetPoint("TOPLEFT", detailPanel, "TOPLEFT", 8, -8)
    d.scroll:SetPoint("BOTTOMRIGHT", detailPanel, "BOTTOMRIGHT", -28, 6)
    d.child = CreateFrame("Frame", nil, d.scroll)
    d.child:SetSize(PANEL_WIDTH - 8 - 28, 10)
    d.scroll:SetScrollChild(d.child)
    d.texts, d.headers, d.entries = {}, {}, {} -- se crean al maquetar (ver UpdateDetail)
    -- Activar los enlaces del texto y reaccionar al clic / al pasar el ratón.
    d.child:SetHyperlinksEnabled(true)
    d.child:SetScript("OnHyperlinkClick", function(_, link)
        local kind, id = link:match("^rfinder:(%a+):(%d+)")
        if kind == "npc" or kind == "obj" then
            ns.ShowPlaceOnMap(kind, tonumber(id))
        elseif link == "rfinder:more" then
            state.worldShown = state.worldShown + WORLD_PAGE
            UpdateDetail(true) -- sin volver arriba del todo
        end
    end)
    d.child:SetScript("OnHyperlinkEnter", function(self, link)
        if not link:match("^rfinder:npc:") and not link:match("^rfinder:obj:") then return end
        tip:SetOwner(self, "ANCHOR_CURSOR")
        tip:SetText(L.CLICK_FOR_MAP)
        tip:Show()
    end)
    d.child:SetScript("OnHyperlinkLeave", function() tip:Hide() end)
    f.detail = d

    -- Los nombres de los objetos llegan del servidor poco a poco; cuando
    -- llegan, redibujamos (agrupando varios avisos en uno).
    local pending = false
    f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    f:SetScript("OnEvent", function()
        if pending or not f:IsShown() then return end
        pending = true
        C_Timer.After(0.3, function()
            pending = false
            Refresh()
            if state.guideMode == "commerce" then UpdateTrainersPage(true) end
        end)
    end)

    -- Pestaña de opciones (tuerca), abajo del todo en el lateral derecho.
    f.gear = CreateSideTab(f, "Interface\\Icons\\INV_Misc_Gear_01")
    f.gear:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 0, 16)
    f.gear:SetScript("OnClick", function()
        SelectTab(f.optionsPage:IsShown() and "recipes" or "options")
    end)
    f.gear:SetScript("OnEnter", function(self)
        tip:SetOwner(self, "ANCHOR_RIGHT")
        tip:SetText(L.OPTIONS)
        tip:Show()
    end)

    -- Pestaña de otras profesiones (las que no tienes), encima de la tuerca.
    -- Al pulsarla sale un desplegable para elegir cuál ver.
    f.otherTab = CreateSideTab(f, OTHER_ICON)
    f.otherTab:SetPoint("BOTTOMLEFT", f.gear, "TOPLEFT", 0, 16)
    local otherMenu = CreateFrame("Frame", nil, f.otherTab, "BackdropTemplate")
    otherMenu:SetPoint("BOTTOMLEFT", f.otherTab, "BOTTOMRIGHT", 10, 0)
    otherMenu:SetFrameStrata("DIALOG")
    otherMenu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    otherMenu:SetBackdropColor(0, 0, 0, 1)
    otherMenu:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    otherMenu:EnableMouse(true)
    otherMenu:Hide()
    local otherTitle = otherMenu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    otherTitle:SetPoint("TOPLEFT", 10, -8)
    otherTitle:SetText(L.OTHER_PROFESSIONS)
    otherMenu.entries = {}

    -- Rellena el desplegable con las profesiones que no tienes, por nombre.
    local function FillOtherMenu()
        local keys = {}
        for key in pairs(ns.PROFESSIONS) do
            if not ViewProfs()[key] then keys[#keys + 1] = key end
        end
        table.sort(keys, function(a, b) return ns.GetProfessionName(a) < ns.GetProfessionName(b) end)
        for i, key in ipairs(keys) do
            local e = otherMenu.entries[i]
            if not e then
                e = CreateFrame("Button", nil, otherMenu)
                e:SetHeight(22)
                e:SetPoint("TOPLEFT", 8, -24 - (i - 1) * 22)
                e:SetPoint("RIGHT", otherMenu, "RIGHT", -8, 0)
                e:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                e.icon = e:CreateTexture(nil, "ARTWORK")
                e.icon:SetSize(18, 18)
                e.icon:SetPoint("LEFT", 2, 0)
                e.text = e:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                e.text:SetPoint("LEFT", e.icon, "RIGHT", 6, 0)
                e:SetScript("OnClick", function(self)
                    local onTrainers = f.trainersPage:IsShown()
                    state.prof = self.key
                    state.other = true
                    state.pinnedView = false
                    state.zoneView = false
                    state.selected = nil
                    otherMenu:Hide()
                    SelectTab("recipes")
                    UpdateProfessionButtons()
                    Refresh()
                    if onTrainers then f.OpenGuide(self.key) end
                end)
                otherMenu.entries[i] = e
            end
            e.key = key
            e.icon:SetTexture(ns.GetProfessionIcon(key))
            local active = state.other and state.prof == key
            e.text:SetText((active and "|cffffd100" or "") .. ns.GetProfessionName(key) .. (active and "|r" or ""))
            e:Show()
        end
        for i = #keys + 1, #otherMenu.entries do otherMenu.entries[i]:Hide() end
        otherMenu:SetSize(180, 32 + #keys * 22)
    end

    f.otherTab:SetScript("OnClick", function(self)
        -- El clic no cambia la iluminación: la decide la profesión que ves.
        self:SetChecked(state.other and not f.optionsPage:IsShown())
        if otherMenu:IsShown() then
            otherMenu:Hide()
        else
            FillOtherMenu()
            otherMenu:Show()
        end
    end)
    f.otherTab:SetScript("OnEnter", function(self)
        if otherMenu:IsShown() then return end
        tip:SetOwner(self, "ANCHOR_RIGHT")
        tip:SetText(L.OTHER_PROFESSIONS)
        tip:AddLine(L.OTHER_PROFESSIONS_DESC, 1, 1, 1, true)
        tip:Show()
    end)
    f:HookScript("OnHide", function() otherMenu:Hide() end)

    -- (HookScript, no SetScript: SetScript borraría lo enganchado antes, como
    -- el aviso de la pestaña Instructores)
    f:HookScript("OnShow", function()
        ns.ScanProfessions()
        if state.char and not RecipeFinderDB.chars[state.char] then state.char = nil end
        f.RaiseTitle()
        UpdateTitle()
        UpdateProfessionButtons()
        Refresh()
        UpdateTrainersPage() -- (sólo si está abierta)
    end)
    return f
end

function ns.ToggleBrowser()
    frame = frame or CreateBrowser()
    frame:SetShown(not frame:IsShown())
end

-- Abre la ventana en la guía de instructores (/rfinder trainers). prof:
-- profesión que mostrar (si no, la de la lista o la primera que tengas).
function ns.ShowTrainers(prof)
    frame = frame or CreateBrowser()
    frame:Show()
    frame.OpenTrainers(prof)
end

-- Abre la ventana directamente en la pestaña de opciones.
function ns.OpenOptions()
    frame = frame or CreateBrowser()
    frame:Show()
    frame.SelectTab("options")
end

-- Al cambiar la opción de facción, rehacer la lista si la ventana existe.
ns.OnSettingChanged("otherFaction", function() Refresh() end)
