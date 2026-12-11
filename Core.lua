-- Cada archivo .lua de un addon recibe dos valores en "...":
--   ADDON_NAME: el nombre de la carpeta ("RecipeFinder")
--   ns: una tabla compartida por todos los archivos del addon (namespace)
local ADDON_NAME, ns = ...
local L = ns.L

ns.Data = ns.Data or { recipes = {}, npcs = {}, quests = {} }

-- Profesiones que reconocemos. La clave es la misma que usa Data/Recipes.lua;
-- el número es el hechizo de la profesión, que usamos para obtener su nombre
-- traducido al idioma del cliente ("Encantamiento", "Herrería"...).
ns.PROFESSIONS = {
    alchemy = 2259, blacksmithing = 2018, cooking = 2550, enchanting = 7411,
    engineering = 4036, firstaid = 3273, fishing = 7620, leatherworking = 2108,
    tailoring = 3908,
}

-- Profesiones de recolección: no tienen recetas (ni pestaña), pero sí
-- instructores y rangos (guía de instructores y aviso de rango nuevo).
ns.GATHERING = { herbalism = 2366, mining = 2575, skinning = 8613 }

-- Nombre de un hechizo. Las versiones nuevas del cliente usan C_Spell,
-- las antiguas GetSpellInfo; así funciona en ambas.
local function GetSpellName(spellID)
    if C_Spell and C_Spell.GetSpellName then
        return C_Spell.GetSpellName(spellID)
    end
    return (GetSpellInfo(spellID))
end

-- Icono de cada profesión (los mismos que usa el juego en sus pestañas).
local PROFESSION_ICONS = {
    alchemy = "Interface\\Icons\\Trade_Alchemy",
    blacksmithing = "Interface\\Icons\\Trade_BlackSmithing",
    cooking = "Interface\\Icons\\INV_Misc_Food_15",
    enchanting = "Interface\\Icons\\Trade_Engraving",
    engineering = "Interface\\Icons\\Trade_Engineering",
    firstaid = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    fishing = "Interface\\Icons\\Trade_Fishing",
    leatherworking = "Interface\\Icons\\Trade_LeatherWorking",
    tailoring = "Interface\\Icons\\Trade_Tailoring",
    herbalism = "Interface\\Icons\\Trade_Herbalism",
    mining = "Interface\\Icons\\Trade_Mining",
    skinning = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
}
function ns.GetProfessionIcon(key)
    return PROFESSION_ICONS[key] or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Nombre traducido de una profesión ("enchanting" -> "Encantamiento").
-- Dinero (en cobre) con los iconos de oro, plata y cobre: "1[o] 50[p]".
-- Sin GetCoinTextureString en este cliente, así que lo montamos nosotros.
local COIN_ICONS = {
    "Interface\\MoneyFrame\\UI-GoldIcon",
    "Interface\\MoneyFrame\\UI-SilverIcon",
    "Interface\\MoneyFrame\\UI-CopperIcon",
}
function ns.FormatMoney(copper)
    copper = math.floor(copper or 0)
    local amounts = { math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100 }
    local parts = {}
    for i, amount in ipairs(amounts) do
        if amount > 0 then parts[#parts + 1] = ("%d|T%s:0:0:2:0|t"):format(amount, COIN_ICONS[i]) end
    end
    return #parts > 0 and table.concat(parts, " ") or ("0|T%s:0:0:2:0|t"):format(COIN_ICONS[3])
end

-- Lo que cuesta una receta en un vendedor (fuente "vendor"): dinero
-- (price, en cobre) y/u otras monedas u objetos (costs = { "currency" o
-- "item", id, cantidad, ... }), como "45 [icono]". nil si no se sabe.
function ns.FormatVendorCost(source)
    local parts = {}
    if (source.price or 0) > 0 then
        parts[#parts + 1] = ns.FormatMoney(source.price)
    end
    local costs = source.costs or {}
    for i = 1, #costs, 3 do
        local kind, id, amount = costs[i], costs[i + 1], costs[i + 2]
        local icon
        if kind == "currency" then
            local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(id)
            icon = info and info.iconFileID
        else
            icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
        end
        parts[#parts + 1] = icon and ("%d |T%s:0|t"):format(amount, icon) or ("%d x #%d"):format(amount, id)
    end
    return #parts > 0 and table.concat(parts, " ") or nil
end

-- Nombres de las monedas y objetos que pide un vendedor (para el tooltip
-- de la fila): "45 Merchant's Favor".
function ns.GetVendorCostNames(source)
    local lines = {}
    local costs = source.costs or {}
    for i = 1, #costs, 3 do
        local kind, id, amount = costs[i], costs[i + 1], costs[i + 2]
        local name
        if kind == "currency" then
            local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(id)
            name = info and info.name
        else
            name = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(id)
        end
        lines[#lines + 1] = ("%d %s"):format(amount, name or ("#" .. id))
    end
    return lines
end

-- Reputación que pide una receta: texto ("Honorable con Alba Argenta") y si
-- este personaje ya la tiene. nil si no pide ninguna.
function ns.GetRecipeReputation(recipe, itemID)
    -- Lo que dice el juego (vale también para las recetas nuevas de Forever).
    local text, met = ns.ReadItemReputation(itemID)
    if text then return text, met end
    if not (recipe and recipe.rep) then return nil end
    local name, standing
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(recipe.rep)
        if data then name, standing = data.name, data.reaction end
    end
    if not name and GetFactionInfoByID then
        local n, _, s = GetFactionInfoByID(recipe.rep)
        name, standing = n, s
    end
    local rankName = _G["FACTION_STANDING_LABEL" .. recipe.repRank] or tostring(recipe.repRank)
    local text = ns.L.REQUIRES_REP:format(rankName, name or ("#" .. recipe.rep))
    return text, (standing or 0) >= recipe.repRank
end

-- Versión del addon (la del TOC) y dónde avisar de errores.
ns.ISSUES_URL = "https://github.com/quaantax/RecipeFinder/issues"
function ns.GetVersion()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON_NAME, "Version") or "?"
end

function ns.GetProfessionName(key)
    return GetSpellName(ns.PROFESSIONS[key] or ns.GATHERING[key]) or key
end

-- Utilidad para mensajes en el chat.
function ns.Print(...)
    print("|cff33ccff" .. ADDON_NAME .. "|r:", ...)
end

---------------------------------------------------------------------------
-- Índice inverso npcID -> { itemID de receta, ... }
-- Se construye una vez al cargar para que consultar un mob sea instantáneo.
---------------------------------------------------------------------------
ns.npcIndex = {}

local function BuildNpcIndex()
    wipe(ns.npcIndex)
    for itemID, recipe in pairs(ns.Data.recipes) do
        recipe.key = itemID -- para saber la clave teniendo sólo la receta
        for _, source in ipairs(recipe.sources) do
            if source.type == "drop" then
                local list = ns.npcIndex[source.npc]
                if not list then
                    list = {}
                    ns.npcIndex[source.npc] = list
                end
                list[#list + 1] = itemID
            end
        end
    end
end
ns.BuildNpcIndex = BuildNpcIndex -- (Learn.lua lo rehace al apuntar mobs nuevos)

-- El GUID de un mob es un texto como "Creature-0-1234-0-12-4494-0000ABCD".
-- El sexto campo es el ID del NPC, que es lo que usan nuestros datos.
-- Forever (como el WoW moderno) protege algunos valores del juego como
-- "secretos": un addon no puede compararlos ni trocearlos (da error). Esta
-- función devuelve el valor si es normal y nil si es secreto.
function ns.Plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

-- Texto para buscar: en minúsculas y sin tildes ("Élixir" -> "elixir"), así
-- da igual cómo lo escribas. string.lower sólo cambia las letras sin tilde,
-- así que las de Latin-1 (UTF-8 "\195\128".."\195\191") van con una tabla.
-- La ñ se queda como ñ (en español es otra letra).
local ACCENTS = {}
do
    local groups = {
        a = { 128, 133, 160, 165 }, c = { 135, 135, 167, 167 }, e = { 136, 139, 168, 171 },
        i = { 140, 143, 172, 175 }, o = { 146, 150, 178, 182 }, u = { 153, 156, 185, 188 },
        y = { 157, 157, 189, 189 },
    }
    for base, r in pairs(groups) do
        for code = r[1], r[2] do ACCENTS["\195" .. string.char(code)] = base end
        for code = r[3], r[4] do ACCENTS["\195" .. string.char(code)] = base end
    end
    ACCENTS["\195\152"], ACCENTS["\195\184"] = "o", "o" -- ø
    ACCENTS["\195\191"] = "y"                           -- ÿ
    ACCENTS["\195\145"] = "\195\177"                    -- Ñ -> ñ
end
function ns.SearchText(text)
    return ((text or ""):lower():gsub("\195[\128-\191]", ACCENTS))
end

function ns.GetNpcIDFromGUID(guid)
    guid = ns.Plain(guid)
    if not guid then return nil end
    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    if unitType == "Creature" or unitType == "Vehicle" then
        return tonumber(npcID)
    end
end

-- NPCs por nombre (en minúsculas) -> lista de IDs. Para cuando el juego
-- oculta el GUID (Forever lo da como valor secreto dentro de las mazmorras):
-- entonces reconocemos el mob por su nombre. Se rehace si cambia algún
-- nombre (ver LearnNpcName).
local npcNameIndex
function ns.GetNpcIDsByName(name)
    if not name or name == "" then return nil end
    if not npcNameIndex then
        npcNameIndex = {}
        for id, npc in pairs(ns.Data.npcs) do
            if npc.name then
                local key = npc.name:lower()
                npcNameIndex[key] = npcNameIndex[key] or {}
                table.insert(npcNameIndex[key], id)
            end
        end
    end
    return npcNameIndex[name:lower()]
end

-- IDs de NPC de una unidad ("target", "mouseover", "nameplate3"...): el del
-- GUID; si el juego lo oculta, los de los NPCs con ese nombre (puede haber
-- varios con el mismo). Lista vacía si no se sabe.
local NO_IDS = {}
function ns.GetUnitNpcIDs(unit)
    if not ns.Plain(unit) then return NO_IDS end
    local ok, guid = pcall(UnitGUID, unit)
    guid = ok and ns.Plain(guid)
    if guid then
        -- GUID visible: es un NPC (su ID) o no lo es (jugador, mascota...).
        local npcID = ns.GetNpcIDFromGUID(guid)
        return npcID and { npcID } or NO_IDS
    end
    local okName, name = pcall(UnitName, unit)
    return ns.GetNpcIDsByName(okName and ns.Plain(name)) or NO_IDS
end

---------------------------------------------------------------------------
-- Profesiones del personaje
---------------------------------------------------------------------------
-- ns.playerProfessions = { enchanting = 285, tailoring = 300, ... }
ns.playerProfessions = {}

-- Tabla de este personaje dentro de RecipeFinderDB (se rellena al cargar).
-- Tiene que declararse aquí arriba, antes de las funciones que la usan: en
-- Lua, una función sólo ve las variables locales declaradas antes que ella.
local charDB

-- ID de "línea de habilidad" de cada profesión (es fijo en todos los idiomas).
local SKILL_LINE_IDS = {
    [171] = "alchemy", [164] = "blacksmithing", [185] = "cooking", [333] = "enchanting",
    [202] = "engineering", [129] = "firstaid", [356] = "fishing", [165] = "leatherworking",
    [197] = "tailoring",
    -- Líneas propias de Forever (las profesiones tienen dos IDs).
    [2937] = "alchemy", [2938] = "blacksmithing", [2940] = "enchanting",
    [2941] = "engineering", [2945] = "leatherworking", [2948] = "tailoring",
    -- Recolección (sólo para los rangos; no son de ns.playerProfessions).
    [182] = "herbalism", [186] = "mining", [393] = "skinning",
}

-- Nombres conocidos por si el juego no nos da el nombre traducido.
local KNOWN_NAMES = {
    alchemy = { "alchemy", "alquimia" },
    blacksmithing = { "blacksmithing", "herrería" },
    cooking = { "cooking", "cocina" },
    enchanting = { "enchanting", "encantamiento" },
    engineering = { "engineering", "ingeniería" },
    firstaid = { "first aid", "primeros auxilios" },
    fishing = { "fishing", "pesca" },
    leatherworking = { "leatherworking", "peletería" },
    tailoring = { "tailoring", "sastrería" },
    herbalism = { "herbalism", "herboristería" },
    mining = { "mining", "minería" },
    skinning = { "skinning", "desuello" },
}

-- nombre en minúsculas -> clave interna
local function BuildNameLookup()
    local byName = {}
    for _, list in ipairs({ ns.PROFESSIONS, ns.GATHERING }) do
        for key, spellID in pairs(list) do
            local name = GetSpellName(spellID)
            if name then byName[name:lower()] = key end
        end
    end
    for key, names in pairs(KNOWN_NAMES) do
        for _, name in ipairs(names) do byName[name] = key end
    end
    return byName
end

-- Información para /rfinder debug sobre qué método ha funcionado.
ns.professionScanInfo = {}

-- Nivel y tope de cada profesión, también las de recolección:
-- ns.professionSkills = { tailoring = { rank = 120, max = 150 }, mining = {...} }
-- (el tope dice el rango aprendido: 75 aprendiz, 150 oficial...).
ns.professionSkills = {}

-- Apunta una profesión encontrada por cualquiera de los dos métodos.
local function SetProfession(key, rank, max)
    if not key or not rank then return end
    if ns.PROFESSIONS[key] then ns.playerProfessions[key] = rank end
    local old = ns.professionSkills[key]
    -- Si un método no da el tope (0 o nil), nos quedamos con el del otro.
    ns.professionSkills[key] = { rank = rank, max = (max and max > 0) and max or (old and old.max) or 0 }
end

-- Método 1: GetProfessions() (API moderna). Devuelve el ID de la línea de
-- habilidad, así que no depende del idioma.
local function ScanWithGetProfessions(info)
    if not GetProfessions then return end
    local indices = { GetProfessions() }
    info[#info + 1] = "GetProfessions: " .. #indices .. " índices"
    for _, index in pairs(indices) do
        if index then
            local name, _, rank, max, _, _, skillLine = GetProfessionInfo(index)
            info[#info + 1] = ("  %s (línea %s, nivel %s/%s)"):format(tostring(name), tostring(skillLine), tostring(rank), tostring(max))
            -- Si la línea no la conocemos (IDs propios de Forever), por el nombre.
            SetProfession(SKILL_LINE_IDS[skillLine] or (name and BuildNameLookup()[name:lower()]), rank, max)
        end
    end
end

-- Método 2: la ventana de "Habilidades" (API clásica), comparando nombres.
-- Ojo: si una categoría está plegada, sus líneas no aparecen; por eso
-- desplegamos las cabeceras y luego las dejamos como estaban.
local function ScanWithSkillLines(info)
    if not GetNumSkillLines then return end
    local byName = BuildNameLookup()

    local collapsed = {}
    for i = GetNumSkillLines(), 1, -1 do
        local name, isHeader, isExpanded = GetSkillLineInfo(i)
        if isHeader and not isExpanded then
            collapsed[#collapsed + 1] = name
            ExpandSkillHeader(i)
        end
    end

    info[#info + 1] = "GetSkillLineInfo: " .. GetNumSkillLines() .. " líneas"
    for i = 1, GetNumSkillLines() do
        local name, isHeader, _, rank, _, _, max = GetSkillLineInfo(i)
        if not isHeader and name then
            local key = byName[name:lower()]
            if key then
                SetProfession(key, rank, max)
                info[#info + 1] = ("  %s -> %s (%d)"):format(name, key, rank)
            end
        end
    end

    -- Volver a plegar lo que estaba plegado (buscando por nombre, porque los
    -- índices cambian al plegar).
    for _, headerName in ipairs(collapsed) do
        for i = 1, GetNumSkillLines() do
            local name, isHeader = GetSkillLineInfo(i)
            if isHeader and name == headerName then
                CollapseSkillHeader(i)
                break
            end
        end
    end
end

function ns.ScanProfessions()
    wipe(ns.playerProfessions)
    wipe(ns.professionSkills)
    local info = {}
    for _, method in ipairs({ ScanWithGetProfessions, ScanWithSkillLines }) do
        local ok, err = pcall(method, info)
        if not ok then info[#info + 1] = "Error: " .. tostring(err) end
    end
    ns.professionScanInfo = info
    -- Guardamos las profesiones del personaje para poder avisar de las
    -- recetas que les faltan a tus otros personajes (vendedor, subasta...).
    if charDB and next(ns.playerProfessions) then
        charDB.professions = {}
        for key, rank in pairs(ns.playerProfessions) do charDB.professions[key] = rank end
        -- Y las recetas que conoce. Al entrar, a veces el juego aún no ha
        -- dado las profesiones; así se guardan en cuanto las tenemos.
        if ns.RememberKnownSpells then ns.RememberKnownSpells() end
    end
    -- Un poco después: al entrar, el chat aún no está listo.
    if ns.CheckRankUps then C_Timer.After(2, ns.CheckRankUps) end
end

---------------------------------------------------------------------------
-- Recetas conocidas
---------------------------------------------------------------------------
-- Dos métodos:
--  1. IsPlayerSpell(spellID): pregunta directamente al juego si el personaje
--     conoce el hechizo de fabricación. Rápido y sin abrir ventanas.
--  2. Caché: al abrir la ventana de una profesión leemos todas sus recetas y
--     las guardamos en RecipeFinderDB (SavedVariables, persiste entre sesiones).
-- Usamos los dos por si el primero no funcionara con alguna profesión.


-- Devuelve si la receta es conocida y, para /rfinder debug, por qué método.
-- knownNames en minúsculas, por personaje (para comparar sin mayúsculas).
local lowerNames = setmetatable({}, { __mode = "k" })
local function KnowsName(char, name)
    if not (name and char.knownNames) then return false end
    local lower = lowerNames[char]
    if not lower then
        lower = {}
        for n in pairs(char.knownNames) do lower[n:lower()] = true end
        lowerNames[char] = lower
    end
    return lower[name:lower()] or false
end

-- Lo que enseña una receta sin hechizo conocido (las nuevas de Forever):
-- su nombre sin "Receta:" ("Receta: elixir X" -> "elixir X").
local function Taught(recipe)
    if recipe.taught or (recipe.spell or 0) > 0 or not recipe.key or recipe.key <= 0 then
        return recipe.taught
    end
    local name = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(recipe.key)
    if name then recipe.taught = name:match("^[^:]+:%s*(.+)$") or name end
    return recipe.taught
end

function ns.GetKnownMethod(recipe)
    if IsPlayerSpell and recipe.spell > 0 and IsPlayerSpell(recipe.spell) then return "spell" end
    if not charDB then return nil end
    if charDB.known[recipe.spell] then return "cache" end
    if recipe.product > 0 and charDB.knownProducts[recipe.product] then return "product" end
    -- El tooltip del objeto de receta decía "Ya aprendido".
    if recipe.key and charDB.knownItems and charDB.knownItems[recipe.key] then return "item" end
    local name = recipe.spell > 0 and GetSpellName(recipe.spell)
    if name and charDB.knownNames[name] then return "name" end
    if Taught(recipe) and KnowsName(charDB, recipe.taught) then return "name" end
    return nil
end

function ns.IsRecipeKnown(recipe)
    return ns.GetKnownMethod(recipe) ~= nil
end

-- Apunta en la caché las recetas que el juego dice que conoces, para que
-- tus otros personajes sepan cuáles tiene éste aunque no abra la ventana de
-- la profesión (IsPlayerSpell sólo sirve para el personaje conectado).
function ns.RememberKnownSpells()
    if not (charDB and IsPlayerSpell) then return end
    for _, recipe in pairs(ns.Data.recipes) do
        if ns.playerProfessions[recipe.prof] and IsPlayerSpell(recipe.spell) then
            charDB.known[recipe.spell] = true
        end
    end
end

-- ¿Conoce la receta otro personaje? Sólo con lo que tenemos guardado.
local function KnownByChar(char, recipe)
    if char.known and char.known[recipe.spell] then return true end
    if recipe.product > 0 and char.knownProducts and char.knownProducts[recipe.product] then return true end
    if recipe.key and char.knownItems and char.knownItems[recipe.key] then return true end
    local name = recipe.spell > 0 and GetSpellName(recipe.spell)
    if name and char.knownNames and char.knownNames[name] then return true end
    return KnowsName(char, Taught(recipe))
end

-- Separa la clave "Nombre-Reino" de un personaje. Si al guardarlo el juego
-- aún no sabía el reino (clave "Nombre-" o sin guion), se toma el actual.
function ns.SplitCharKey(key)
    key = key or ""
    local name, realm = key:match("^(.-)%-(.*)$")
    if not name or name == "" then name = key end
    if not realm or realm == "" then realm = GetRealmName() end
    return name, realm
end

-- ¿Conoce la receta el personaje guardado con esta clave ("Nombre-Reino")?
-- Para el conectado se pregunta al juego; para los demás, lo guardado.
function ns.IsRecipeKnownByChar(key, recipe)
    if key == ns.charKey then return ns.IsRecipeKnown(recipe) end
    local char = RecipeFinderDB.chars[key]
    return char and KnownByChar(char, recipe) or false
end

-- Profesiones (clave -> nivel) del personaje guardado con esta clave.
function ns.GetCharProfessions(key)
    if key == ns.charKey then return ns.playerProfessions end
    local char = RecipeFinderDB.chars[key]
    return char and char.professions or {}
end

-- Personajes guardados con alguna profesión: { key, name, realm, class },
-- el conectado primero y el resto por nombre.
function ns.GetSavedChars()
    local list = {}
    for key, char in pairs(RecipeFinderDB.chars) do
        local name, realm = ns.SplitCharKey(key)
        local profs = ns.GetCharProfessions(key)
        if key == ns.charKey or next(profs) then
            list[#list + 1] = { key = key, name = name, realm = realm, class = char.class }
        end
    end
    table.sort(list, function(a, b)
        if (a.key == ns.charKey) ~= (b.key == ns.charKey) then return a.key == ns.charKey end
        return a.key < b.key
    end)
    return list
end

-- Personajes (de este reino y facción) que tienen la profesión y no conocen
-- la receta. Devuelve una lista de { name, rank, class, isPlayer }, con el
-- personaje conectado el primero.
function ns.GetCharsMissingRecipe(recipe)
    local result = {}
    if not (recipe and RecipeFinderDB and RecipeFinderDB.chars) then return result end
    if ns.IsRecipeMissing(recipe) then
        result[1] = { name = UnitName("player"), rank = ns.playerProfessions[recipe.prof],
            class = charDB and charDB.class, isPlayer = true }
    end
    local realm, faction = GetRealmName(), UnitFactionGroup("player")
    local others = {}
    for key, char in pairs(RecipeFinderDB.chars) do
        local name, charRealm = ns.SplitCharKey(key)
        if char ~= charDB and charRealm == realm
            and (not char.faction or char.faction == faction)
            and char.professions and char.professions[recipe.prof]
            and not KnownByChar(char, recipe) then
            others[#others + 1] = { name = name, rank = char.professions[recipe.prof], class = char.class }
        end
    end
    table.sort(others, function(a, b) return a.name < b.name end)
    for _, c in ipairs(others) do result[#result + 1] = c end
    return result
end

-- Personajes (de este reino y facción) que ya conocen la receta, con el
-- mismo formato que GetCharsMissingRecipe (el conectado primero).
function ns.GetCharsKnowingRecipe(recipe)
    local result = {}
    if not (recipe and RecipeFinderDB and RecipeFinderDB.chars) then return result end
    if ns.IsRecipeKnown(recipe) then
        result[1] = { name = UnitName("player"), rank = ns.playerProfessions[recipe.prof],
            class = charDB and charDB.class, isPlayer = true }
    end
    local realm, faction = GetRealmName(), UnitFactionGroup("player")
    local others = {}
    for key, char in pairs(RecipeFinderDB.chars) do
        local name, charRealm = ns.SplitCharKey(key)
        if char ~= charDB and charRealm == realm
            and (not char.faction or char.faction == faction)
            and KnownByChar(char, recipe) then
            others[#others + 1] = { name = name, rank = char.professions and char.professions[recipe.prof], class = char.class }
        end
    end
    table.sort(others, function(a, b) return a.name < b.name end)
    for _, c in ipairs(others) do result[#result + 1] = c end
    return result
end

-- Opciones guardadas. ns.SetSetting avisa a quien se haya suscrito con
-- ns.OnSettingChanged (p. ej. las placas de nombre se redibujan).
local settingListeners = {}

ns.DEFAULT_SETTINGS = {
    nameplates = true,    -- icono en las placas de nombre de enemigos
    tooltipMobs = true,   -- líneas en el tooltip de los mobs
    tooltipItems = true,  -- líneas en el tooltip de los objetos de receta
    otherFaction = false, -- mostrar vendedores y misiones de la otra facción
    showKnown = false,    -- incluir en la lista las recetas que ya conoces
    learnableOnly = false, -- sólo las recetas que tu nivel de profesión permite
    zoneAllProfs = false, -- en "Esta zona", también las profesiones que no tienes
    hideBop = false,      -- en otras profesiones, ocultar las que se ligan al recogerlas
    groupBySlot = true,   -- agrupar la lista por pieza de equipo (o tipo de objeto)
    sortBy = "level",     -- columna por la que se ordena la lista: level, name, source
    sortAsc = true,       -- orden ascendente (false = descendente)
    rowTooltipShift = true, -- tooltip de la lista sólo con Mayúsculas pulsada
    tooltipChars = true,  -- "Le falta a: ..." en el tooltip de las recetas
    tooltipKnownBy = true, -- "Ya la conocen: ..." en el tooltip de las recetas
    shopMarks = true,     -- marca en las recetas del vendedor y la subasta
    merchantChat = true,  -- aviso en el chat al abrir un vendedor con recetas
    dungeonChat = true,   -- aviso en el chat al entrar en una mazmorra con recetas
    rankAlert = true,     -- aviso al poder aprender el siguiente rango de una profesión
    minimap = true,       -- botón en el minimapa
    minimapAngle = 220,   -- posición del botón alrededor del minimapa (grados)
}

function ns.GetSetting(key)
    return RecipeFinderDB and RecipeFinderDB.settings and RecipeFinderDB.settings[key]
end

function ns.SetSetting(key, value)
    RecipeFinderDB.settings[key] = value
    for _, fn in ipairs(settingListeners[key] or {}) do fn(value) end
end

function ns.OnSettingChanged(key, fn)
    settingListeners[key] = settingListeners[key] or {}
    table.insert(settingListeners[key], fn)
end

-- Recetas que suelta un NPC y que le interesan al personaje (lista de itemIDs).
function ns.GetWantedRecipesForNpc(npcID)
    local result = {}
    for _, itemID in ipairs(npcID and ns.npcIndex[npcID] or {}) do
        if ns.IsRecipeWanted(ns.Data.recipes[itemID]) then
            result[#result + 1] = itemID
        end
    end
    return result
end

-- Lo mismo para una lista de NPCs (ver ns.GetUnitNpcIDs), sin repetir recetas.
function ns.GetWantedRecipesForNpcs(npcIDs)
    local result, seen = {}, {}
    for _, npcID in ipairs(npcIDs) do
        for _, itemID in ipairs(ns.GetWantedRecipesForNpc(npcID)) do
            if not seen[itemID] then
                seen[itemID] = true
                result[#result + 1] = itemID
            end
        end
    end
    return result
end

---------------------------------------------------------------------------
-- Facción: los vendedores y misiones pueden ser sólo de Alianza ("A") o de
-- Horda ("H"). Los drops de mobs valen para todos.
---------------------------------------------------------------------------
local FACTION_NAMES = {
    alliance = "A", alianza = "A",
    horde = "H", horda = "H",
}

-- UnitFactionGroup devuelve el nombre en inglés ("Alliance") y el traducido
-- ("Alianza"); probamos los dos por si el cliente no se comporta como esperamos.
function ns.GetPlayerFaction()
    local group, localized = UnitFactionGroup("player")
    return FACTION_NAMES[(group or ""):lower()] or FACTION_NAMES[(localized or ""):lower()]
end

function ns.IsSourceAvailable(source)
    if ns.GetSetting("otherFaction") then return true end
    local mine = ns.GetPlayerFaction()
    -- Si no sabemos la facción del personaje, mejor no ocultar nada.
    if not mine then return true end
    local faction
    if source.type == "vendor" or source.type == "trainer" then
        local npc = ns.Data.npcs[source.npc]
        faction = npc and npc.faction
    elseif source.type == "quest" then
        local quest = ns.Data.quests[source.quest]
        faction = quest and quest.faction
    end
    return faction == nil or faction == mine
end

-- Fuentes de una receta que puede usar este personaje.
function ns.GetAvailableSources(recipe)
    local result = {}
    for _, source in ipairs(recipe.sources) do
        if ns.IsSourceAvailable(source) then result[#result + 1] = source end
    end
    return result
end

-- ¿Le interesa esta receta al personaje? (tiene la profesión y no la conoce)
-- La receta es de una profesión del personaje y aún no la conoce.
function ns.IsRecipeMissing(recipe)
    return ns.playerProfessions[recipe.prof] ~= nil and not ns.IsRecipeKnown(recipe)
end

-- Recetas por las que avisar (tooltip de los mobs, placas de nombre): las
-- que le faltan al personaje y las fijadas por el jugador, aunque sean de
-- una profesión que no tiene (mientras no las conozca).
function ns.IsRecipeWanted(recipe)
    if not recipe then return false end
    if ns.IsRecipeMissing(recipe) then return true end
    return ns.pinnedRecipes[recipe] == true and not ns.IsRecipeKnown(recipe)
end

---------------------------------------------------------------------------
-- Recetas fijadas: las elige el jugador desde la ventana (estrella del
-- detalle o clic derecho en la lista), de cualquier profesión. Se guardan
-- para toda la cuenta en RecipeFinderDB.pinned ([itemID] = true).
-- ns.pinnedRecipes es lo mismo pero con la tabla de la receta como clave,
-- para mirarlo rápido desde IsRecipeWanted.
---------------------------------------------------------------------------
ns.pinnedRecipes = {}
local pinListeners = {}

local function RebuildPinned()
    wipe(ns.pinnedRecipes)
    for itemID in pairs(RecipeFinderDB and RecipeFinderDB.pinned or {}) do
        local recipe = ns.Data.recipes[itemID]
        if recipe then ns.pinnedRecipes[recipe] = true end
    end
end

-- Probabilidad de que un NPC suelte una receta (de sus fuentes "drop").
-- Los drops mundiales no cuentan: nunca se marcan en los mobs, ni fijados.
-- Devuelve chance, classic.
function ns.GetNpcDropChance(itemID, npcID)
    local recipe = ns.Data.recipes[itemID]
    for _, s in ipairs(recipe and recipe.sources or {}) do
        if s.type == "drop" and s.npc == npcID then return s.chance, s.classic end
    end
end

function ns.IsRecipePinned(itemID)
    return RecipeFinderDB and RecipeFinderDB.pinned and RecipeFinderDB.pinned[itemID] == true or false
end

function ns.GetPinnedCount()
    local n = 0
    for itemID in pairs(RecipeFinderDB and RecipeFinderDB.pinned or {}) do
        if ns.Data.recipes[itemID] then n = n + 1 end
    end
    return n
end

function ns.SetRecipePinned(itemID, pinned)
    if not (RecipeFinderDB and ns.Data.recipes[itemID]) then return end
    RecipeFinderDB.pinned = RecipeFinderDB.pinned or {}
    RecipeFinderDB.pinned[itemID] = pinned and true or nil
    RebuildPinned()
    for _, fn in ipairs(pinListeners) do fn() end
end

-- Confirmación antes de fijar una receta que se liga al recogerla (BoP) de
-- una profesión que este personaje no tiene: si la consigue, no podrá
-- aprenderla ni dársela a otro personaje.
StaticPopupDialogs["RECIPEFINDER_PIN_BOP"] = {
    text = L.PIN_BOP_CONFIRM,
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, itemID) ns.SetRecipePinned(itemID, true) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function ns.ToggleRecipePinned(itemID)
    if ns.IsRecipePinned(itemID) then
        ns.SetRecipePinned(itemID, false)
        return
    end
    local recipe = ns.Data.recipes[itemID]
    if recipe and recipe.bop and not ns.playerProfessions[recipe.prof] then
        local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[recipe.quality]
        local name = (color and color.hex or "|cffffffff") .. ns.GetRecipeName(itemID) .. "|r"
        StaticPopup_Show("RECIPEFINDER_PIN_BOP", name, ns.GetProfessionName(recipe.prof), itemID)
        return
    end
    ns.SetRecipePinned(itemID, true)
end

-- Para que otros módulos (placas de nombre, ventana) se actualicen.
function ns.OnPinsChanged(fn)
    pinListeners[#pinListeners + 1] = fn
end

-- Los enlaces de recetas son del tipo "|Henchant:20034|h[...]|h": el número
-- es el hechizo de fabricación.
local function SpellIDFromLink(link)
    return link and tonumber(link:match("enchant:(%d+)"))
end

-- De cada receta de la ventana guardamos tres cosas, porque Forever a veces
-- cambia el hechizo o el nombre de una receta respecto a vanilla:
--   known[hechizo]          el hechizo de fabricación (si el enlace lo da)
--   knownProducts[itemID]   el objeto que fabrica
--   knownNames[nombre]      su nombre (para encantamientos, que no fabrican objeto)
local function RememberKnown(spellID, productLink, name)
    if spellID then charDB.known[spellID] = true end
    local product = productLink and tonumber(productLink:match("item:(%d+)"))
    if product then charDB.knownProducts[product] = true end
    if name then charDB.knownNames[name] = true end
end

-- Clave interna de la profesión de la ventana abierta, por su nombre.
local function WindowProfession(name)
    return name and BuildNameLookup()[name:lower()]
end

-- Además de guardarla como conocida, se la pasamos a Learn.lua: si no está
-- en los datos (receta nueva de Forever), la añade a la lista.
local function RememberWindowRecipe(prof, spellID, productLink, name)
    RememberKnown(spellID, productLink, name)
    if prof and spellID and ns.RecordCraft then
        return ns.RecordCraft(prof, spellID, name, productLink and tonumber(productLink:match("item:(%d+)")))
    end
end

local function CacheTradeSkillWindow()
    if not charDB then return end
    -- Ventana normal de profesiones (todas salvo Encantamiento en vanilla).
    if GetNumTradeSkills then
        local prof = WindowProfession(GetTradeSkillLine and GetTradeSkillLine())
        local new = false
        for i = 1, GetNumTradeSkills() do
            local name, skillType = GetTradeSkillInfo(i)
            if skillType ~= "header" then
                new = RememberWindowRecipe(prof,
                    GetTradeSkillRecipeLink and SpellIDFromLink(GetTradeSkillRecipeLink(i)),
                    GetTradeSkillItemLink and GetTradeSkillItemLink(i),
                    name) or new
            end
        end
        if new and ns.SeenChanged then ns.SeenChanged() end
    end
end

local function CacheCraftWindow()
    if not charDB then return end
    -- En vanilla, Encantamiento usa otra ventana ("Craft") con su propia API.
    if GetNumCrafts then
        local prof = WindowProfession((GetCraftDisplaySkillLine and GetCraftDisplaySkillLine())
            or (GetCraftName and GetCraftName()))
        local new = false
        for i = 1, GetNumCrafts() do
            local name, _, craftType = GetCraftInfo(i)
            if craftType ~= "header" then
                new = RememberWindowRecipe(prof,
                    GetCraftRecipeLink and SpellIDFromLink(GetCraftRecipeLink(i)),
                    GetCraftItemLink and GetCraftItemLink(i),
                    name) or new
            end
        end
        if new and ns.SeenChanged then ns.SeenChanged() end
    end
end

---------------------------------------------------------------------------
-- Eventos: el juego nos avisa de cosas que pasan y reaccionamos.
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers = {}

function handlers.ADDON_LOADED(name)
    if name ~= ADDON_NAME then return end
    -- RecipeFinderDB lo carga el juego desde disco (ver ## SavedVariables en el .toc).
    RecipeFinderDB = RecipeFinderDB or {}
    RecipeFinderDB.chars = RecipeFinderDB.chars or {}
    local charKey = UnitName("player") .. "-" .. GetRealmName()
    ns.charKey = charKey
    RecipeFinderDB.chars[charKey] = RecipeFinderDB.chars[charKey] or { known = {} }
    -- Nivel de profesión requerido leído del juego (clave de receta -> nivel):
    -- trainerSkill, de la ventana del instructor; skillTooltip, del tooltip
    -- del objeto de receta.
    RecipeFinderDB.trainerSkill = RecipeFinderDB.trainerSkill or {}
    RecipeFinderDB.skillTooltip = RecipeFinderDB.skillTooltip or {}
    -- Versiones anteriores lo guardaban todo junto en "skill": las recetas de
    -- instructor (clave negativa) venían de su ventana y se conservan; las de
    -- tooltip se leían mal (a veces cogían el nivel para USAR lo fabricado) y
    -- se vuelven a leer.
    if RecipeFinderDB.skill then
        for key, rank in pairs(RecipeFinderDB.skill) do
            if key < 0 and not RecipeFinderDB.trainerSkill[key] then RecipeFinderDB.trainerSkill[key] = rank end
        end
        RecipeFinderDB.skill = nil
    end
    charDB = RecipeFinderDB.chars[charKey]
    charDB.knownProducts = charDB.knownProducts or {}
    charDB.knownNames = charDB.knownNames or {}
    charDB.knownItems = charDB.knownItems or {} -- [itemID de receta] = true si el juego dice "Ya aprendido"
    charDB.class = select(2, UnitClass("player"))
    charDB.faction = UnitFactionGroup("player")

    -- Opciones (compartidas por todos los personajes). Valores por defecto:
    RecipeFinderDB.settings = RecipeFinderDB.settings or {}
    for key, value in pairs(ns.DEFAULT_SETTINGS) do
        if RecipeFinderDB.settings[key] == nil then RecipeFinderDB.settings[key] = value end
    end

    -- Recetas fijadas (de toda la cuenta).
    RecipeFinderDB.pinned = RecipeFinderDB.pinned or {}
    RebuildPinned()

    -- Nombres de NPC tal como los da el juego (ver LearnNpcName).
    RecipeFinderDB.npcNames = RecipeFinderDB.npcNames or {}
    for id, name in pairs(RecipeFinderDB.npcNames) do
        if ns.Data.npcs[id] then ns.Data.npcs[id].name = name end
    end

    -- Fuentes vistas por ti (Learn.lua): se mezclan con los datos antes de
    -- construir el índice de mobs.
    if ns.MergeSeen then ns.MergeSeen() end
    BuildNpcIndex()
    frame:UnregisterEvent("ADDON_LOADED")
end

-- Forever no da el nombre del reino al cargar el addon (ADDON_LOADED), así
-- que el personaje se guarda como "Nombre-". Al entrar al mundo ya lo sabe:
-- si es así, pasamos sus datos a "Nombre-Reino" (juntando lo que hubiera).
local function FixCharKey()
    local realm = GetRealmName()
    if not realm or realm == "" then return end
    local newKey = UnitName("player") .. "-" .. realm
    if newKey == ns.charKey then return end
    local chars = RecipeFinderDB.chars
    local target = chars[newKey]
    if target then
        for _, field in ipairs({ "known", "knownProducts", "knownNames" }) do
            target[field] = target[field] or {}
            for k, v in pairs(charDB[field] or {}) do target[field][k] = v end
        end
        target.class, target.faction = charDB.class, charDB.faction
        target.professions = charDB.professions or target.professions
    else
        target = charDB
    end
    chars[ns.charKey] = nil
    chars[newKey] = target
    ns.charKey, charDB = newKey, target
end

function handlers.PLAYER_LOGIN()
    -- La versión instalada y la de pruebas (RecipeFinder_Dev, ver
    -- tools/dev-link.js) a la vez chocan entre sí: avisar.
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    local other = ADDON_NAME == "RecipeFinder" and "RecipeFinder_Dev" or "RecipeFinder"
    if ADDON_NAME == "RecipeFinder_Dev" and isLoaded and isLoaded(other) then
        ns.Print("|cffff4040RecipeFinder y RecipeFinder [Dev] están activados a la vez: desactiva uno en la lista de AddOns.|r")
    end
    FixCharKey()
    ns.ScanProfessions()
    ns.RememberKnownSpells()
end

-- Al salir, por si has aprendido recetas durante la sesión.
function handlers.PLAYER_LOGOUT()
    ns.RememberKnownSpells()
end

-- Al subir de nivel una profesión o aprender una nueva.
function handlers.SKILL_LINES_CHANGED()
    ns.ScanProfessions()
end

-- Al ver un NPC de nuestros datos (ratón encima, objetivo o placa de
-- nombre), guardamos su nombre tal como lo da el juego: así se corrigen los
-- que falten en las traducciones o los que Forever haya cambiado.
local function LearnNpcName(unit)
    if not (RecipeFinderDB and RecipeFinderDB.npcNames) then return end
    local npcID = ns.GetNpcIDFromGUID(UnitGUID(unit))
    local npc = npcID and ns.Data.npcs[npcID]
    if not npc then return end
    local name = ns.Plain(UnitName(unit))
    if not name or name == "" or name == UNKNOWNOBJECT or name == npc.name then return end
    npc.name = name
    RecipeFinderDB.npcNames[npcID] = name
    npcNameIndex = nil -- se rehace con el nombre nuevo
end
function handlers.UPDATE_MOUSEOVER_UNIT() LearnNpcName("mouseover") end
function handlers.PLAYER_TARGET_CHANGED() LearnNpcName("target") end
function handlers.NAME_PLATE_UNIT_ADDED(unit) LearnNpcName(unit) end

-- Ventana de profesión moderna (C_TradeSkillUI), la que usa Forever. Sólo
-- da recetas mientras la ventana está abierta. El ID de cada receta es el
-- hechizo de fabricación.
local function CacheModernTradeSkill()
    local T = C_TradeSkillUI
    if not (charDB and T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return end
    -- Sólo tus profesiones (no las enlazadas de otro jugador ni las de un NPC).
    if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return end
    if T.IsTradeSkillGuild and T.IsTradeSkillGuild() then return end
    if T.IsNPCCrafting and T.IsNPCCrafting() then return end
    local ok, ids = pcall(T.GetAllRecipeIDs)
    if not ok or type(ids) ~= "table" then return end

    -- Profesión de la ventana (por si una receta no dice la suya).
    local windowProf
    if T.GetBaseProfessionInfo then
        local okBase, base = pcall(T.GetBaseProfessionInfo)
        if okBase and type(base) == "table" then
            windowProf = SKILL_LINE_IDS[base.professionID] or WindowProfession(base.professionName)
        end
    end

    local new = false
    for _, recipeID in ipairs(ids) do
        local okInfo, info = pcall(T.GetRecipeInfo, recipeID)
        if okInfo and info and info.learned then
            local prof = windowProf
            if T.GetTradeSkillLineForRecipe then
                local okLine, line, _, parent = pcall(T.GetTradeSkillLineForRecipe, recipeID)
                if okLine then prof = SKILL_LINE_IDS[line] or SKILL_LINE_IDS[parent] or prof end
            end
            local link
            if T.GetRecipeItemLink then
                local okLink, l = pcall(T.GetRecipeItemLink, recipeID)
                if okLink then link = l end
            end
            new = RememberWindowRecipe(prof, recipeID, link, info.name) or new
        end
    end
    if new and ns.SeenChanged then ns.SeenChanged() end
end

-- La lista llega poco a poco tras abrir la ventana: agrupamos los avisos.
local modernPending = false
local function ScheduleModernCache()
    if modernPending or not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return end
    modernPending = true
    C_Timer.After(0.5, function()
        modernPending = false
        CacheModernTradeSkill()
    end)
end

handlers.TRADE_SKILL_SHOW = function()
    CacheTradeSkillWindow()
    ScheduleModernCache()
end
handlers.TRADE_SKILL_UPDATE = CacheTradeSkillWindow
handlers.TRADE_SKILL_LIST_UPDATE = ScheduleModernCache
handlers.TRADE_SKILL_DATA_SOURCE_CHANGED = ScheduleModernCache
handlers.CRAFT_SHOW = CacheCraftWindow
handlers.CRAFT_UPDATE = CacheCraftWindow

---------------------------------------------------------------------------
-- Nivel de profesión requerido.
-- Manda lo que dice el propio juego: la ventana del instructor
-- (RecipeFinderDB.trainerSkill) y el tooltip del objeto de receta
-- (RecipeFinderDB.skillTooltip). Si aún no lo sabemos, el dato de ForeverDB.
---------------------------------------------------------------------------

-- "Requiere %s (%d)" (texto del juego, ya traducido) -> patrón de búsqueda
-- "Requiere (.+) %((%d+)%)".
local SKILL_PATTERN = ITEM_MIN_SKILL and ITEM_MIN_SKILL
    :gsub("([%(%)%.%-%+%?%[%]%^%$])", "%%%1")
    :gsub("%%%d?%$?s", "(.+)")
    :gsub("%%%d?%$?d", "(%%d+)")

local scanTooltip
-- Líneas de texto del tooltip de un objeto y, aparte, si cada una sale en
-- rojo (lo que el juego pone en rojo es lo que aún no cumples).
local function GetItemTooltipLines(itemID)
    local lines, red = {}, {}
    local function IsRed(r, g, b) return r and r > 0.9 and g < 0.3 and b < 0.3 or false end
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local data = C_TooltipInfo.GetItemByID(itemID)
        for _, line in ipairs(data and data.lines or {}) do
            lines[#lines + 1] = ns.Plain(line.leftText)
            local color = line.leftColor
            red[#lines] = color and IsRed(color.r, color.g, color.b) or false
        end
    else
        -- Clientes antiguos: tooltip oculto que rellenamos y leemos línea a línea.
        if not scanTooltip then
            scanTooltip = CreateFrame("GameTooltip", "RecipeFinderScanTooltip", nil, "GameTooltipTemplate")
        end
        scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
        scanTooltip:SetItemByID(itemID)
        for i = 1, scanTooltip:NumLines() do
            local fs = _G["RecipeFinderScanTooltipTextLeft" .. i]
            lines[#lines + 1] = fs and ns.Plain(fs:GetText())
            red[#lines] = fs and IsRed(fs:GetTextColor()) or false
        end
    end
    return lines, red
end

-- "Requiere %s - %s" (texto del juego, ya traducido) -> patrón.
local REP_PATTERN = ITEM_REQ_REPUTATION and ITEM_REQ_REPUTATION
    :gsub("([%(%)%.%-%+%?%[%]%^%$])", "%%%1")
    :gsub("%%%d?%$?s", "(.+)")

-- Reputación que pide un objeto según su tooltip: la línea tal cual
-- ("Requiere Alba Argenta - Honorable") y si ya la tienes (no sale en rojo).
-- nil si no pide o si el juego aún no tiene el objeto en caché.
function ns.ReadItemReputation(itemID)
    if not (REP_PATTERN and itemID and itemID > 0) then return nil end
    local lines, red = GetItemTooltipLines(itemID)
    for i, text in ipairs(lines) do
        if text and text:match(REP_PATTERN) then return text, not red[i] end
    end
    return nil
end

-- Líneas del tooltip de un objeto del vendedor (índice en su lista). Es el
-- que muestra el juego al pasar el ratón: dice "Ya aprendido" si lo sabes.
-- nil si este cliente no puede leerlo.
function ns.GetMerchantItemLines(index)
    if not (C_TooltipInfo and C_TooltipInfo.GetMerchantItem) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetMerchantItem, index)
    if not ok or not data then return nil end
    local lines = {}
    for _, line in ipairs(data.lines or {}) do lines[#lines + 1] = ns.Plain(line.leftText) end
    return lines
end

-- Existencias de un objeto del vendedor (-1 o nil = sin límite). Los
-- clientes nuevos ya no tienen GetMerchantItemInfo: usan C_MerchantFrame.
function ns.GetMerchantStock(index)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(index)
        return info and info.numAvailable
    end
    if GetMerchantItemInfo then return (select(5, GetMerchantItemInfo(index))) end
end

-- Lee "Requiere Herrería (65)" del tooltip del objeto de receta. El tooltip
-- incluye el del objeto que fabrica, que puede pedir otro nivel para USARLO
-- (la venda de seda pesada pide Primeros auxilios 125; su manual, 180): nos
-- quedamos con el mayor, que es el de la receta.
local function ReadSkillFromItem(itemID)
    if not SKILL_PATTERN then return nil end
    local best
    for _, text in ipairs(GetItemTooltipLines(itemID)) do
        local _, rank = (text or ""):match(SKILL_PATTERN)
        rank = tonumber(rank)
        if rank and (not best or rank > best) then best = rank end
    end
    return best
end

-- ¿Dice el tooltip del objeto "Ya aprendido"? (texto del juego, ya
-- traducido). Sólo sirve para el personaje conectado; lo guardamos para que
-- lo sepan también tus otros personajes. lines: líneas ya leídas (opcional).
function ns.CheckItemKnownByPlayer(itemID, lines)
    lines = lines or GetItemTooltipLines(itemID)
    if #lines < 2 or not ITEM_SPELL_KNOWN then return nil end -- aún no está en caché
    local known = false
    for _, text in ipairs(lines) do
        if text == ITEM_SPELL_KNOWN then known = true break end
    end
    if charDB then
        charDB.knownItems = charDB.knownItems or {}
        charDB.knownItems[itemID] = known or nil
    end
    return known
end

-- Recetas que no están en nuestros datos (las nuevas de Forever): las
-- reconocemos por ser objetos de tipo "Receta". La profesión sale de su
-- subclase y lo que enseña, del nombre ("Receta: elixir X" -> "elixir X").
local RECIPE_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Recipe or 9
local RECIPE_SUBCLASS = {
    [1] = "leatherworking", [2] = "tailoring", [3] = "engineering", [4] = "blacksmithing",
    [5] = "cooking", [6] = "alchemy", [7] = "firstaid", [8] = "enchanting", [9] = "fishing",
}
local extraRecipes = {}
function ns.GetRecipeForItem(itemID)
    if not itemID then return nil end
    local recipe = ns.Data.recipes[itemID] or extraRecipes[itemID]
    if recipe then return recipe end
    local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not getInstant then return nil end
    local _, _, _, _, _, classID, subclassID = getInstant(itemID)
    local prof = classID == RECIPE_CLASS and RECIPE_SUBCLASS[subclassID]
    if not prof then return nil end
    local name = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(itemID)
    if not name then return nil end -- aún no está en caché: la próxima vez
    recipe = {
        key = itemID, prof = prof, spell = 0, product = 0, skill = 0, sources = {},
        taught = name:match("^[^:]+:%s*(.+)$") or name, extra = true,
    }
    extraRecipes[itemID] = recipe
    return recipe
end

function ns.GetRecipeSkill(recipe)
    local key = recipe.key
    local db = RecipeFinderDB
    local trainer = db and db.trainerSkill and db.trainerSkill[key]
    if trainer then return trainer end
    local known = db and db.skillTooltip and db.skillTooltip[key]
    if known then return known end
    if key and key > 0 and db and db.skillTooltip then
        local ok, rank = pcall(ReadSkillFromItem, key)
        if ok and rank then
            db.skillTooltip[key] = rank
            return rank
        end
    end
    return recipe.skill
end

-- Colores de dificultad, como en la ventana de profesiones: rojo si aún no
-- puedes aprenderla y, si puedes, naranja / amarillo / verde / gris según
-- cuánto te falta para que deje de dar puntos (recipe.colors = { naranja,
-- amarillo, verde, gris }, de ForeverDB). Devuelve r, g, b y el color en hex.
local DIFFICULTY = {
    red = { 1, 0.1, 0.1, "ff1a1a" },
    orange = { 1, 0.5, 0.25, "ff8040" },
    yellow = { 1, 1, 0, "ffff00" },
    green = { 0.25, 0.75, 0.25, "40bf40" },
    grey = { 0.5, 0.5, 0.5, "808080" },
}
ns.DIFFICULTY = DIFFICULTY
function ns.GetRecipeDifficulty(recipe, rank)
    rank = rank or 0
    local c = recipe.colors
    local key
    if rank < ns.GetRecipeSkill(recipe) then key = "red"
    elseif not c then key = "green" -- sin datos: se puede aprender, sin más
    elseif rank < c[2] then key = "orange"
    elseif rank < c[3] then key = "yellow"
    elseif rank < c[4] then key = "green"
    else key = "grey" end
    local d = DIFFICULTY[key]
    return d[1], d[2], d[3], d[4]
end

-- Ventana del instructor: cada servicio dice su nivel requerido. Lo
-- relacionamos con nuestras recetas por el nombre traducido del hechizo.
local function CacheTrainerWindow()
    if not (GetNumTrainerServices and GetTrainerServiceSkillReq) then return end
    -- Emparejamos por el objeto que fabrica la receta (lo más fiable) y, si
    -- no fabrica nada (encantamientos), por el nombre.
    local byProduct, bySpellName = {}, {}
    for key, recipe in pairs(ns.Data.recipes) do
        if key < 0 then
            if recipe.product > 0 then byProduct[recipe.product] = key end
            local name = GetSpellName(recipe.spell)
            if name then bySpellName[name] = key end
        end
    end
    for i = 1, GetNumTrainerServices() do
        local name, _, category = GetTrainerServiceInfo(i)
        local link = GetTrainerServiceItemLink and GetTrainerServiceItemLink(i)
        local product = link and tonumber(link:match("item:(%d+)"))
        local key = category ~= "header" and ((product and byProduct[product]) or (name and bySpellName[name]))
        if key then
            local _, rank = GetTrainerServiceSkillReq(i)
            if rank and rank > 0 then RecipeFinderDB.trainerSkill[key] = rank end
        end
    end
end
handlers.TRAINER_SHOW = CacheTrainerWindow
handlers.TRAINER_UPDATE = CacheTrainerWindow

---------------------------------------------------------------------------
-- Aviso al entrar en una mazmorra o banda: qué recetas que te interesan
-- (las que te faltan y las fijadas) sueltan sus mobs, con quién y la
-- probabilidad. Dentro de las instancias Forever oculta el GUID y el nombre
-- de los mobs (valores secretos), así que no podemos marcarlos uno a uno en
-- placas ni tooltips; esto al menos dice a quién buscar.
-- Los NPCs de los datos llevan instance (el ID de instancia que da
-- GetInstanceInfo) y dungeon (el nombre en inglés). A los que sólo tienen
-- el nombre les ponemos el ID de otro NPC de la misma mazmorra.
---------------------------------------------------------------------------
local dungeonIDs -- nombre en inglés -> ID de instancia
local function NpcInstance(npc)
    if npc.instance then return npc.instance end
    if not npc.dungeon then return nil end
    if not dungeonIDs then
        dungeonIDs = {}
        for _, n in pairs(ns.Data.npcs) do
            if n.dungeon and n.instance then dungeonIDs[n.dungeon] = n.instance end
        end
    end
    return dungeonIDs[npc.dungeon]
end

---------------------------------------------------------------------------
-- "En esta zona": ¿se consigue la receta donde estás?
-- Fuera de instancias, la zona del mapa (uiMapID de nivel zona o ciudad: si
-- estás en una cueva o un edificio con mapa propio, se sube a su zona). Dentro
-- de una mazmorra o banda, la instancia. Cuentan los mobs, vendedores,
-- instructores, cofres y quien da las misiones; no el botín del mundo ni los
-- contenedores (no tienen sitio). Los mobs de mazmorra no cuentan fuera de
-- ella (su posición es la entrada).
---------------------------------------------------------------------------
local ZONE_TYPE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3

-- { key, map = uiMapID o nil, instance = ID o nil, name } o nil si no se sabe.
function ns.GetPlayerZone()
    local instanceName, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
    if (instanceType == "party" or instanceType == "raid") and instanceID then
        return { key = "i" .. instanceID, instance = instanceID, name = instanceName }
    end
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    local info = C_Map.GetMapInfo(mapID)
    -- Subir de cueva/edificio (tipos mayores que zona) a la zona que lo contiene.
    for _ = 1, 5 do
        if not info or info.mapType <= ZONE_TYPE or not info.parentMapID or info.parentMapID == 0 then break end
        local parent = C_Map.GetMapInfo(info.parentMapID)
        if not parent then break end
        mapID, info = info.parentMapID, parent
    end
    return { key = "m" .. mapID, map = mapID, name = info and info.name or "?" }
end

local function PlaceInZone(place, zone)
    if not place then return false end
    if zone.instance then return NpcInstance(place) == zone.instance end
    if place.dungeon then return false end
    local z = place.zspawns
    for i = 1, #(z or {}), 3 do
        if z[i] == zone.map then return true end
    end
    return false
end

local zoneCache = { key = nil, recipes = {} }
-- ¿Se consigue esta receta en "zone" (de ns.GetPlayerZone), con las fuentes
-- que puede usar el personaje?
function ns.IsRecipeInZone(itemID, zone)
    if not zone then return false end
    local key = zone.key .. (ns.GetSetting("otherFaction") and "+" or "")
    if zoneCache.key ~= key then zoneCache = { key = key, recipes = {} } end
    local cached = zoneCache.recipes[itemID]
    if cached ~= nil then return cached end
    local recipe, found = ns.Data.recipes[itemID], false
    for _, s in ipairs(recipe and recipe.sources or {}) do
        if ns.IsSourceAvailable(s) then
            if s.type == "drop" or s.type == "vendor" or s.type == "trainer" then
                found = PlaceInZone(ns.Data.npcs[s.npc], zone)
            elseif s.type == "object" then
                found = PlaceInZone(ns.Data.objects and ns.Data.objects[s.object], zone)
            elseif s.type == "quest" then
                local q = ns.Data.quests[s.quest]
                for _, giver in ipairs(q and q.givers or {}) do
                    if PlaceInZone(ns.Data.npcs[giver], zone) then found = true break end
                end
            end
            if found then break end
        end
    end
    zoneCache.recipes[itemID] = found
    return found
end

local function ChanceText(chance, classic)
    if not chance or chance <= 0 then return "" end
    local text = chance >= 1 and ("%d%%"):format(chance + 0.5) or ("%.2f%%"):format(chance)
    return " (" .. (classic and ("~" .. text) or text) .. ")"
end

local announcedInstance -- para no repetirlo al cambiar de zona dentro
local function AnnounceInstance()
    if not ns.GetSetting("dungeonChat") then return end
    local instanceName, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
    if instanceType ~= "party" and instanceType ~= "raid" then
        announcedInstance = nil
        return
    end
    if not instanceID or instanceID == announcedInstance then return end
    announcedInstance = instanceID

    -- Receta -> mobs de esta instancia que la sueltan.
    local byRecipe, order = {}, {}
    for npcID in pairs(ns.npcIndex) do
        local npc = ns.Data.npcs[npcID]
        if npc and NpcInstance(npc) == instanceID then
            for _, itemID in ipairs(ns.GetWantedRecipesForNpc(npcID)) do
                if not byRecipe[itemID] then
                    byRecipe[itemID] = {}
                    order[#order + 1] = itemID
                end
                local chance, classic = ns.GetNpcDropChance(itemID, npcID)
                table.insert(byRecipe[itemID], { name = npc.name, chance = chance or 0, classic = classic })
            end
        end
    end
    if #order == 0 then return end

    table.sort(order, function(a, b)
        local ra, rb = ns.Data.recipes[a], ns.Data.recipes[b]
        if ra.prof ~= rb.prof then return ns.GetProfessionName(ra.prof) < ns.GetProfessionName(rb.prof) end
        return ns.GetRecipeName(a) < ns.GetRecipeName(b)
    end)
    ns.Print(L.DUNGEON_HAS:format(instanceName or "", #order))
    for _, itemID in ipairs(order) do
        local recipe = ns.Data.recipes[itemID]
        local mobs = byRecipe[itemID]
        table.sort(mobs, function(a, b) return a.chance > b.chance end)
        local names = {}
        for i, m in ipairs(mobs) do names[i] = m.name .. ChanceText(m.chance, m.classic) end
        -- (C_Item: este cliente no tiene GetItemInfo global)
        local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local link = getInfo and select(2, getInfo(itemID))
        if not link then
            local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[recipe.quality]
            link = (color and color.hex or "|cffffffff") .. "[" .. ns.GetRecipeName(itemID) .. "]|r"
        end
        local star = ns.IsRecipePinned(itemID) and ns.PIN_ICON_TEXT and (ns.PIN_ICON_TEXT .. " ") or ""
        local icon = "|T" .. ns.GetProfessionIcon(recipe.prof) .. ":14:14|t "
        DEFAULT_CHAT_FRAME:AddMessage("  " .. icon .. star .. link .. " - " .. table.concat(names, ", "))
    end
end

-- Un poco después de entrar, para que el chat ya esté listo.
function handlers.PLAYER_ENTERING_WORLD()
    C_Timer.After(3, AnnounceInstance)
end

---------------------------------------------------------------------------
-- Rangos de las profesiones e instructores (guía de instructores)
---------------------------------------------------------------------------
-- Tope de cada rango, nivel del personaje y nivel de profesión para
-- aprenderlo (los de Classic, que Forever mantiene).
ns.PROFESSION_RANKS = {
    { key = "APPRENTICE", cap = 75, level = 1, skill = 1 },
    { key = "JOURNEYMAN", cap = 150, level = 10, skill = 50 },
    { key = "EXPERT", cap = 225, level = 20, skill = 125 },
    { key = "ARTISAN", cap = 300, level = 35, skill = 200 },
}

-- Rango aprendido (1-4) según el tope de la profesión; 0 si no la tiene.
function ns.GetRankIndex(max)
    local index = 0
    for i, r in ipairs(ns.PROFESSION_RANKS) do
        if (max or 0) >= r.cap then index = i end
    end
    return index
end

-- Instructores de una profesión: lista { npc, rank }, de tu facción (o
-- de las dos con la opción de la otra facción). rank: el más alto que
-- enseña (1 aprendiz, 2 oficial, 3 experto, 4 artesano; 0 si no se sabe).
function ns.GetProfessionTrainers(prof)
    local list, out = ns.Data.trainers and ns.Data.trainers[prof] or {}, {}
    for i = 1, #list, 2 do
        local npc = list[i]
        if ns.Data.npcs[npc] and ns.IsSourceAvailable({ type = "trainer", npc = npc }) then
            out[#out + 1] = { npc = npc, rank = list[i + 1] }
        end
    end
    return out
end

-- Rango que no enseña un instructor (cocina, pesca y primeros auxilios:
-- Experto es un libro y Artesano una misión). Devuelve el texto ("Se
-- aprende con el libro X, que vende:") y la lista { npc } de quién vende el
-- libro o da la misión (de tu facción); nil si lo enseñan los instructores.
function ns.GetRankSpecial(prof, index)
    local sp = ns.Data.rankSpecial and ns.Data.rankSpecial[prof] and ns.Data.rankSpecial[prof][index]
    if not sp then return nil end
    local how
    if sp.item then
        local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local name = getInfo and getInfo(sp.item)
        if not name and C_Item and C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(sp.item) -- la próxima vez ya estará traducido
        end
        how = L.RANK_BOOK:format(name or sp.itemName or ("#" .. sp.item))
    elseif sp.quests and sp.quests[1] then
        local id = sp.quests[1] -- (las de cada facción se llaman igual)
        local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
        local quest = ns.Data.quests[id]
        how = L.RANK_QUEST:format(title or (quest and quest.name) or ("#" .. id))
    end
    local npcs = {}
    for _, npc in ipairs(sp.npcs or {}) do
        if ns.Data.npcs[npc] and ns.IsSourceAvailable({ type = "trainer", npc = npc }) then
            npcs[#npcs + 1] = { npc = npc, rank = index }
        end
    end
    return how, npcs
end

-- Sitios de pesca de la misión de un rango (Artesano de Pesca: los cuatro
-- peces de Nat Pagle). Devuelve la lista de IDs de los peces; cada uno es un
-- lugar "spot" (ns.fishSpots[id] = { name, spawns, zspawns }) para el mapa.
ns.fishSpots = {}
function ns.GetRankSpots(prof, index)
    local sp = ns.Data.rankSpecial and ns.Data.rankSpecial[prof] and ns.Data.rankSpecial[prof][index]
    local list = sp and sp.spots
    if not list then return nil end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ids = {}
    for i = 1, #list, 5 do
        local id = list[i]
        local name = getInfo and getInfo(id)
        if not name and C_Item and C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(id) -- la próxima vez ya estará traducido
        end
        ns.fishSpots[id] = { name = name or list[i + 1], spawns = {},
            zspawns = { list[i + 2], list[i + 3], list[i + 4] } }
        ids[#ids + 1] = id
    end
    return ids
end

-- Siguiente rango que puede aprender el personaje ahora mismo (índice en
-- ns.PROFESSION_RANKS), o nil si aún no le toca o ya es artesano.
function ns.GetLearnableRank(prof)
    local skill = ns.professionSkills[prof]
    if not skill or (skill.max or 0) <= 0 then return nil end
    local nextIndex = ns.GetRankIndex(skill.max) + 1
    local r = ns.PROFESSION_RANKS[nextIndex]
    if not r or nextIndex < 2 then return nil end
    if skill.rank >= r.skill and UnitLevel("player") >= r.level then return nextIndex end
    return nil
end

-- ¿Alguna profesión del personaje puede aprender ya su siguiente rango?
function ns.AnyLearnableRank()
    for prof in pairs(ns.professionSkills) do
        if ns.GetLearnableRank(prof) then return true end
    end
    return false
end

-- "Nombre (Zona)" de los primeros instructores que enseñan ese rango: antes
-- los de ese mismo rango (suelen estar en las capitales) que los de uno más alto.
-- list: en vez de los instructores, esta lista { npc } (libro o misión).
local function TrainerSummary(prof, rankIndex, max, list)
    if not list then
        list = {}
        for _, t in ipairs(ns.GetProfessionTrainers(prof)) do
            if t.rank >= rankIndex then list[#list + 1] = t end
        end
    end
    table.sort(list, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.npc < b.npc end)
    local names = {}
    for _, t in ipairs(list) do
        if #names < max then
            local npc = ns.Data.npcs[t.npc]
            local pos = ns.GetPlacePosition and ns.GetPlacePosition("npc", t.npc)
            local zone = pos and pos.name -- (sólo la zona, sin coordenadas)
            names[#names + 1] = npc.name .. (zone and (" (" .. zone .. ")") or "")
        end
    end
    return names
end

-- Aviso (chat y centro de la pantalla) cuando una profesión llega al
-- nivel con el que se aprende el siguiente rango. Una vez por rango y
-- personaje (charDB.rankAlerts[prof] = tope que tenía al avisar).
function ns.CheckRankUps()
    -- El brillo del botón "Instructores" va aparte del aviso (siempre).
    if ns.UpdateTrainersGlow then ns.UpdateTrainersGlow() end
    if ns.UpdateMinimapAlert then ns.UpdateMinimapAlert() end -- (el "!" del botón del minimapa)
    if not (charDB and ns.GetSetting("rankAlert")) then return end
    charDB.rankAlerts = charDB.rankAlerts or {}
    for prof, skill in pairs(ns.professionSkills) do
        local index = ns.GetLearnableRank(prof)
        if index and charDB.rankAlerts[prof] ~= skill.max then
            charDB.rankAlerts[prof] = skill.max
            local r = ns.PROFESSION_RANKS[index]
            local text = L.RANK_UP:format(L["RANK_" .. r.key], ns.GetProfessionName(prof), ns.PROFESSION_RANKS[index - 1].cap, r.cap)
            local icon = "|T" .. ns.GetProfessionIcon(prof) .. ":16:16|t "
            ns.Print(icon .. text)
            local how, special = ns.GetRankSpecial(prof, index)
            local names = TrainerSummary(prof, index, 3, special)
            if how then
                DEFAULT_CHAT_FRAME:AddMessage("  " .. how .. " " .. table.concat(names, ", "))
            elseif #names > 0 then
                DEFAULT_CHAT_FRAME:AddMessage("  " .. L.RANK_UP_TRAINERS .. " " .. table.concat(names, ", "))
            end
            DEFAULT_CHAT_FRAME:AddMessage("  " .. L.RANK_UP_GUIDE)
            if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
                RaidNotice_AddMessage(RaidWarningFrame, text, ChatTypeInfo["SYSTEM"])
            end
            if PlaySound and SOUNDKIT and SOUNDKIT.UI_PROFESSIONS_NEW_RECIPE_LEARNED_TOAST then
                pcall(PlaySound, SOUNDKIT.UI_PROFESSIONS_NEW_RECIPE_LEARNED_TOAST)
            end
        end
    end
end

-- El nivel del personaje también cuenta (oficial a nivel 10, etc.).
function handlers.PLAYER_LEVEL_UP()
    C_Timer.After(1, ns.CheckRankUps) -- UnitLevel se actualiza un poco después
end

for event in pairs(handlers) do
    -- pcall: si un evento no existe en esta versión del juego, lo ignoramos.
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, ...)
    handlers[event](...)
end)

---------------------------------------------------------------------------
-- Comandos de chat: /rfinder y /recipefinder
---------------------------------------------------------------------------
local function CmdDebug()
    ns.ScanProfessions()
    local count = 0
    for _ in pairs(ns.Data.recipes) do count = count + 1 end
    ns.Print(("Versión del cliente: %s (%s). Recetas en la base de datos: %d")
        :format(GetBuildInfo(), select(4, GetBuildInfo()), count))
    local group, localized = UnitFactionGroup("player")
    ns.Print(("Facción: UnitFactionGroup = %s / %s -> %s")
        :format(tostring(group), tostring(localized), tostring(ns.GetPlayerFaction())))
    ns.Print("Escaneo de profesiones:")
    for _, line in ipairs(ns.professionScanInfo) do print("  " .. line) end

    ns.Print("Profesiones detectadas:")
    local any = false
    for prof, rank in pairs(ns.playerProfessions) do
        any = true
        -- Cuántas recetas detecta cada método (el primero que acierta).
        local total, known = 0, 0
        local by = { spell = 0, cache = 0, product = 0, item = 0, name = 0 }
        for _, recipe in pairs(ns.Data.recipes) do
            if recipe.prof == prof then
                total = total + 1
                local method = ns.GetKnownMethod(recipe)
                if method then
                    known = known + 1
                    by[method] = by[method] + 1
                end
            end
        end
        print(("  %s (%d): %d/%d conocidas  [hechizo: %d, caché: %d, objeto: %d, tooltip: %d, nombre: %d]")
            :format(prof, rank, known, total, by.spell, by.cache, by.product, by.item, by.name))
    end
    if not any then print("  " .. L.NO_PROFESSIONS) end
end

local function CmdTarget()
    -- Diagnóstico: si el juego da el GUID del objetivo como valor secreto
    -- (en algunas zonas Forever lo oculta), no podemos saber qué mob es.
    if UnitExists("target") then
        local guid, name = UnitGUID("target"), UnitName("target")
        local secret = issecretvalue or function() return false end
        ns.Print("GUID: " .. (secret(guid) and "secret value (the game hides it here)" or tostring(guid)))
        ns.Print("Name: " .. (secret(name) and "secret value" or tostring(name)))
    end
    local ids = ns.GetUnitNpcIDs("target")
    if #ids == 0 then
        ns.Print(L.TARGET_FIRST)
        return
    end
    if #ids > 1 then ns.Print("Several NPCs with this name: " .. table.concat(ids, ", ")) end
    local npcID = ids[1]
    local list = ns.npcIndex[npcID]
    ns.Print(L.NPC_RECIPES:format(npcID, list and #list or 0))
    for _, itemID in ipairs(list or {}) do
        local recipe = ns.Data.recipes[itemID]
        local tags = {}
        if ns.IsRecipeKnown(recipe) then tags[#tags + 1] = L.KNOWN_TAG end
        if ns.IsRecipePinned(itemID) then tags[#tags + 1] = "[pinned]" end
        if ns.IsRecipeWanted(recipe) then tags[#tags + 1] = "[wanted]" end
        print("  " .. ns.GetRecipeName(itemID), table.concat(tags, " "))
    end
    -- La placa del objetivo: si se puede leer y si al actualizarla da error.
    if ns.DebugNameplate then ns.Print("Nameplate: " .. ns.DebugNameplate("target")) end
end

-- /rfinder frame [NombreDeVentana]: describe un elemento de la interfaz del
-- juego (nombre, tipo, tamaño, posición, texturas y textos, también de sus
-- hijos). Sirve para copiar el aspecto de las ventanas del juego.
--   * Sin nombre: el elemento bajo el ratón (pon el ratón encima y pulsa
--     Intro sin moverlo), con sus hijos. Las primeras líneas salen en el
--     chat y todo se guarda como abajo.
--   * Con nombre (p. ej. ProfessionsFrame, o una ruta con puntos como
--     ProfessionsFrame.CraftingPage.RecipeList): esa ventana entera, con todos sus
--     hijos. Se guarda en RecipeFinderDB.frameDump (en
--     WTF/.../SavedVariables/RecipeFinder.lua al hacer /reload o salir).
local function CmdFrame(name)
    local root, toChat
    if name and name ~= "" then
        -- Admite rutas con puntos: ProfessionsFrame.CraftingPage.RecipeList
        root = _G
        for key in name:gmatch("[^%.]+") do
            root = type(root) == "table" and root[key] or nil
        end
        if type(root) ~= "table" or not root.GetObjectType then
            print("RecipeFinder: no frame named " .. name)
            return
        end
    else
        root = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
        toChat = true
        if not root or root == WorldFrame then
            print("RecipeFinder: no mouse frame")
            return
        end
    end
    -- Todo se guarda en RecipeFinderDB.frameDump; con el ratón, además, las
    -- primeras líneas salen en el chat.
    local lines = {}
    local function Out(s)
        lines[#lines + 1] = s
        if toChat and #lines <= 12 then print(s) end
    end
    local function NameOf(obj)
        if not obj then return "nil" end
        return ns.Plain(obj.GetDebugName and obj:GetDebugName() or obj:GetName()) or "?"
    end
    local function Anchors(obj)
        local parts = {}
        for i = 1, (obj.GetNumPoints and obj:GetNumPoints() or 0) do
            local p, rel, rp, x, y = obj:GetPoint(i)
            parts[#parts + 1] = ("%s>%s.%s(%.0f,%.0f)"):format(p or "?", rel and NameOf(rel) or "parent", rp or "?", x or 0, y or 0)
        end
        return table.concat(parts, " ")
    end
    local maxDepth = toChat and 4 or 8
    local function Dump(f, indent, depth)
        if #lines > 4000 then return end
        local w, h = f:GetSize()
        Out(("%s%s [%s] %dx%d shown=%s strata=%s @ %s"):format(indent, NameOf(f), f:GetObjectType(),
            w or 0, h or 0, tostring(f:IsShown()), f.GetFrameStrata and f:GetFrameStrata() or "?", Anchors(f)))
        for _, r in ipairs({ f:GetRegions() }) do
            local rw, rh = r:GetSize()
            if r:IsObjectType("Texture") then
                local l, t, _, _, _, _, ri, b = r:GetTexCoord()
                local cr, cg, cb, ca = r:GetVertexColor()
                Out(("%s  TEX %s %s atlas=%s tex=%s %dx%d shown=%s tc=%.2f,%.2f,%.2f,%.2f color=%.2f,%.2f,%.2f,%.2f blend=%s @ %s"):format(
                    indent, r:GetDrawLayer() or "?", NameOf(r), tostring(r.GetAtlas and r:GetAtlas()),
                    tostring(r:GetTexture()), rw or 0, rh or 0, tostring(r:IsShown()),
                    l or 0, t or 0, ri or 0, b or 0, cr or 1, cg or 1, cb or 1, ca or 1,
                    tostring(r:GetBlendMode()), Anchors(r)))
            elseif r:IsObjectType("FontString") then
                local font, size, flags = r:GetFont()
                local cr, cg, cb = r:GetTextColor()
                local obj = r:GetFontObject()
                Out(("%s  TEXT %s %s fontObject=%s font=%s size=%.0f flags=%s color=%.2f,%.2f,%.2f text=%q @ %s"):format(
                    indent, r:GetDrawLayer() or "?", NameOf(r), obj and NameOf(obj) or "nil", tostring(font),
                    size or 0, tostring(flags), cr or 1, cg or 1, cb or 1,
                    tostring(ns.Plain(r:GetText()) or ""):sub(1, 40), Anchors(r)))
            end
        end
        if depth < maxDepth then
            for _, child in ipairs({ f:GetChildren() }) do
                -- Un error en un elemento raro no corta el resto del volcado.
                local ok, err = pcall(Dump, child, indent .. "  ", depth + 1)
                if not ok then Out(indent .. "  ERROR " .. tostring(err)) end
            end
        end
    end
    Dump(root, "", 0)
    if root:GetParent() then Out("parent: " .. NameOf(root:GetParent())) end
    RecipeFinderDB.frameDump = lines
    print(("RecipeFinder: %d lines saved for %s. /reload to write them to the SavedVariables file."):format(
        #lines, NameOf(root)))
end

SLASH_RECIPEFINDER1 = "/recipefinder"
SLASH_RECIPEFINDER2 = "/rfinder"
SlashCmdList.RECIPEFINDER = function(msg)
    msg = strtrim(msg or "")
    -- El nombre de una ventana distingue mayúsculas: se mira antes de pasar a minúsculas.
    local frameName = msg:match("^[Ff][Rr][Aa][Mm][Ee]%s+(%S+)$")
    msg = msg:lower()
    if frameName then
        CmdFrame(frameName)
    elseif msg == "debug" then
        CmdDebug()
    elseif msg == "target" then
        CmdTarget()
    elseif msg == "frame" then
        CmdFrame()
    elseif msg == "options" or msg == "opciones" then
        ns.OpenOptions()
    elseif msg == "bug" or msg == "error" then
        -- Lo que hay que poner al avisar de un error, y el enlace.
        local _, build = GetBuildInfo()
        ns.Print(L.BUG_INFO:format(ns.GetVersion(), tostring(build), GetLocale()))
        ns.Print(L.REPORT_BUG .. " " .. ns.ISSUES_URL)
        if RecipeFinderDB then
            RecipeFinderDB.optionsOpen = RecipeFinderDB.optionsOpen or {}
            RecipeFinderDB.optionsOpen.about = true
        end
        ns.OpenOptions()
    elseif msg == "welcome" or msg == "bienvenida" then
        ns.ShowWelcome()
    elseif msg == "news" or msg == "novedades" then
        ns.ShowNews()
    elseif msg == "trainers" or msg == "instructores" then
        if ns.ShowTrainers then ns.ShowTrainers() end
    elseif msg == "auction" then
        if ns.DebugAuctions then ns.DebugAuctions() end
    elseif msg == "plates" then
        local value = not ns.GetSetting("nameplates")
        ns.SetSetting("nameplates", value)
        ns.Print(value and L.NAMEPLATES_ON or L.NAMEPLATES_OFF)
    elseif ns.ToggleBrowser then
        ns.ToggleBrowser()
    end
end

---------------------------------------------------------------------------
-- Nombre de la receta en el idioma del cliente (o en inglés si el juego aún
-- no tiene el objeto en caché; en ese caso se lo pedimos al servidor).
---------------------------------------------------------------------------
-- En clientes recientes GetItemInfo vive en C_Item.
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- Las recetas de instructor no tienen objeto: su clave es -hechizo.
function ns.IsTrainerOnly(key)
    return key < 0
end

-- Icono: el del objeto de receta, o el del hechizo si es de instructor.
local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
function ns.GetRecipeIcon(key)
    if key > 0 then return GetItemIcon(key) end
    local recipe = ns.Data.recipes[key]
    if recipe.product > 0 then return GetItemIcon(recipe.product) end
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(recipe.spell) end
    return GetSpellTexture(recipe.spell)
end

function ns.GetRecipeName(itemID)
    if itemID < 0 then
        -- Receta de instructor: el nombre traducido es el del hechizo.
        local recipe = ns.Data.recipes[itemID]
        return GetSpellName(-itemID) or (recipe and recipe.name) or ("#" .. itemID)
    end
    local name = GetItemInfo(itemID)
    if name then return name end
    if C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(itemID)
    end
    local recipe = ns.Data.recipes[itemID]
    return recipe and recipe.name or ("#" .. itemID)
end

-- Nombre corto para la lista: sin el tipo de receta delante ("Fórmula:",
-- "Receta:", "Patrón:"...), que es igual en toda la profesión, y en
-- encantamiento también sin "encantar". Así:
--   "Fórmula: encantar brazal: espíritu inferior" -> "Brazal: espíritu inferior"
function ns.GetRecipeShortName(itemID)
    local name = ns.GetRecipeName(itemID)
    local short = name
    if itemID > 0 then
        short = short:gsub("^[^:]+:%s*", "", 1)
    end
    local recipe = ns.Data.recipes[itemID]
    if recipe and recipe.prof == "enchanting" then
        short = short:gsub("^[Ee]ncantar%s+", "", 1):gsub("^Enchant%s+", "", 1)
    end
    if short == "" then return name end
    -- Primera letra en mayúscula (sólo si es una letra normal, sin tilde).
    return (short:gsub("^%l", string.upper))
end
