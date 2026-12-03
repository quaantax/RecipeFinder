local ADDON_NAME, ns = ...
local L = ns.L

-- Aprender de lo que ves en el juego: cuando una receta te cae de un mob, de
-- un cofre, de algo que abres de la bolsa, pescando, la ves en un vendedor o
-- es recompensa de una misión, guardamos de dónde sale y dónde estabas.
--
-- Se guarda en RecipeFinderDB.seen (común a todos tus personajes):
--   recipes[itemID] = { prof = "alchemy", sources = { "drop:1234", "vendor:567", ... } }
--   npcs[npcID]     = { name, level, rank, spawns = { {instancia, x, y}, ... } }
--   objects[id]     = { name, spawns = { ... } }   (cofres; la pesca usa id = -mapa)
--   quests[id]      = { name, givers = { npcID } }
--   crafts[hechizo] = { prof, name, product }  recetas de la ventana de la
--                     profesión que no están en los datos (sin fuente)
-- Al cargar (y con cada cosa nueva) se mezcla con ns.Data, así el resto del
-- addon (lista, detalle, tooltips, placas) lo usa igual que los datos.

local MAX_SPAWNS = 10      -- posiciones que guardamos por NPC u objeto
local SPAWN_CLUSTER = 250  -- yardas: más cerca que esto de otra, no se guarda

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local RECIPE_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Recipe or 9
local RECIPE_SUBCLASS = {
    [1] = "leatherworking", [2] = "tailoring", [3] = "engineering", [4] = "blacksmithing",
    [5] = "cooking", [6] = "alchemy", [7] = "firstaid", [8] = "enchanting", [9] = "fishing",
}

local function DB()
    RecipeFinderDB.seen = RecipeFinderDB.seen or {}
    local seen = RecipeFinderDB.seen
    seen.recipes = seen.recipes or {}
    seen.npcs = seen.npcs or {}
    seen.objects = seen.objects or {}
    seen.quests = seen.quests or {}
    seen.crafts = seen.crafts or {}
    return seen
end

-- Profesión de un objeto si es una receta (no hace falta que esté en caché).
local function RecipeProfession(itemID)
    if not (itemID and GetItemInfoInstant) then return nil end
    local _, _, _, _, _, classID, subclassID = GetItemInfoInstant(itemID)
    return classID == RECIPE_CLASS and RECIPE_SUBCLASS[subclassID] or nil
end

local function ItemIDFromLink(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- Posición actual del jugador como { instancia, x, y } (como los datos).
-- En mazmorras sólo la instancia (la ubicación se muestra como su nombre).
local function PlayerSpawn()
    local instanceID, x, y = ns.PlayerWorldPos()
    if instanceID then return { instanceID, math.floor(x + 0.5), math.floor(y + 0.5) } end
    local _, _, _, _, _, _, _, instance = GetInstanceInfo()
    if instance then return { instance, 0, 0 } end
end

-- Añade una posición si no hay otra guardada cerca.
local function AddSpawn(record, spawn)
    if not spawn then return end
    record.spawns = record.spawns or {}
    if #record.spawns >= MAX_SPAWNS then return end
    for _, s in ipairs(record.spawns) do
        if s[1] == spawn[1] then
            local dx, dy = s[2] - spawn[2], s[3] - spawn[3]
            if dx * dx + dy * dy < SPAWN_CLUSTER * SPAWN_CLUSTER then return end
        end
    end
    record.spawns[#record.spawns + 1] = spawn
end

---------------------------------------------------------------------------
-- Mezclar lo visto con ns.Data
---------------------------------------------------------------------------
-- Copia un lugar visto (NPC u objeto) en los datos: si no existe, se crea;
-- si existe, se le añaden las posiciones nuevas.
local function MergePlace(dataTable, id, seenRecord)
    local record = dataTable[id]
    if not record then
        record = { name = seenRecord.name, minLevel = seenRecord.level or 0, maxLevel = seenRecord.level or 0,
            rank = seenRecord.rank or 0, spawnCount = 0, spawns = {}, seen = true }
        dataTable[id] = record
    end
    for _, s in ipairs(seenRecord.spawns or {}) do
        local before = #record.spawns
        AddSpawn(record, s)
        if #record.spawns > before then record.spawnCount = (record.spawnCount or 0) + 1 end
    end
end

-- "drop:1234" -> fuente como las de los datos (sin probabilidad).
local function SourceFromKey(key)
    local kind, id = key:match("^(%a+):(%-?%d+)$")
    id = tonumber(id)
    if kind == "drop" then return { type = "drop", npc = id, seen = true }
    elseif kind == "vendor" then return { type = "vendor", npc = id, seen = true }
    elseif kind == "limited" then return { type = "vendor", npc = id, limited = true, seen = true }
    elseif kind == "object" then return { type = "object", object = id, seen = true }
    elseif kind == "container" then return { type = "container", item = id, seen = true }
    elseif kind == "quest" then return { type = "quest", quest = id, seen = true }
    end
end

-- ¿Tiene ya la receta esta fuente (de los datos o vista antes)?
local function HasSource(recipe, source)
    for _, s in ipairs(recipe.sources) do
        if s.type == source.type and s.npc == source.npc and s.object == source.object
            and s.item == source.item and s.quest == source.quest then
            return true
        end
    end
    return false
end

local function MergeRecipe(itemID, seenRecipe)
    local recipe = ns.Data.recipes[itemID]
    if not recipe then
        -- Receta que no está en los datos (nueva de Forever).
        local name, _, quality = GetItemInfo(itemID)
        recipe = { key = itemID, name = name or ("#" .. itemID), spell = 0, product = 0,
            prof = seenRecipe.prof, skill = 0, quality = quality or 1, sources = {}, seen = true }
        ns.Data.recipes[itemID] = recipe
    end
    recipe.key = itemID
    for _, key in ipairs(seenRecipe.sources) do
        local source = SourceFromKey(key)
        if source and not HasSource(recipe, source) then
            recipe.sources[#recipe.sources + 1] = source
        end
    end
end

---------------------------------------------------------------------------
-- Recetas de la ventana de la profesión que no están en los datos
---------------------------------------------------------------------------
-- Índices de las recetas que ya tenemos, para saber si una de la ventana es
-- nueva: por hechizo, por objeto que fabrica y por nombre (en minúsculas).
local index
local function BuildIndex()
    index = { spell = {}, product = {}, name = {} }
    local getSpellName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    for key, recipe in pairs(ns.Data.recipes) do
        if not recipe.craft then
            if (recipe.spell or 0) > 0 then
                index.spell[recipe.spell] = key
                local name = getSpellName(recipe.spell)
                if name then index.name[name:lower()] = key end
            end
            if (recipe.product or 0) > 0 then index.product[recipe.product] = key end
            -- Recetas vistas sin hechizo: por lo que enseñan ("Receta: X" -> "x").
            if (recipe.spell or 0) == 0 and key > 0 then
                local itemName = GetItemInfo(key) or (recipe.questie and recipe.name)
                local taught = itemName and (itemName:match("^[^:]+:%s*(.+)$") or itemName)
                if taught then index.name[taught:lower()] = key end
            end
        end
    end
end

-- La receta de los datos que corresponde a una de la ventana, o nil.
local function FindExisting(spellID, name, product)
    if not index then BuildIndex() end
    return index.spell[spellID]
        or (product and product > 0 and index.product[product])
        or (name and index.name[name:lower()])
end

-- Llamada desde Core al leer la ventana de la profesión. Devuelve true si
-- es una receta nueva (no estaba en los datos ni apuntada antes).
function ns.RecordCraft(prof, spellID, name, product)
    if not RecipeFinderDB then return false end
    local crafts = DB().crafts
    if crafts[spellID] then return false end
    local existing = FindExisting(spellID, name, product)
    if existing and not (ns.Data.recipes[existing] or {}).seen then return false end
    crafts[spellID] = { prof = prof, name = name, product = product }
    return true
end

-- Mezcla una receta de la ventana: si coincide con una receta vista (objeto
-- nuevo de Forever sin hechizo), se completa ésa; si no, se añade aparte con
-- clave -hechizo (como las de instructor) y sin fuentes.
local function MergeCraft(spellID, craft)
    local existing = FindExisting(spellID, craft.name, craft.product)
    local key = -spellID
    if existing and existing ~= key then
        local recipe = ns.Data.recipes[existing]
        if (recipe.seen or recipe.questie) and (recipe.spell or 0) == 0 then
            recipe.spell = spellID
            recipe.product = craft.product or 0
        end
        -- Si antes se había añadido aparte, quitarla (ya está en la otra).
        if ns.Data.recipes[key] and ns.Data.recipes[key].craft then ns.Data.recipes[key] = nil end
        return
    end
    if not ns.Data.recipes[key] then
        ns.Data.recipes[key] = { key = key, name = craft.name or ("#" .. spellID), spell = spellID,
            product = craft.product or 0, prof = craft.prof, skill = 0, quality = 1,
            sources = {}, seen = true, craft = true }
    end
end

-- Todo lo visto -> ns.Data. Se llama al cargar (Core, antes de construir el
-- índice de mobs) y tras cada cosa nueva.
function ns.MergeSeen()
    local seen = DB()
    for id, npc in pairs(seen.npcs) do MergePlace(ns.Data.npcs, id, npc) end
    ns.Data.objects = ns.Data.objects or {}
    for id, obj in pairs(seen.objects) do MergePlace(ns.Data.objects, id, obj) end
    for id, q in pairs(seen.quests) do
        local quest = ns.Data.quests[id]
        if not quest then
            ns.Data.quests[id] = { name = q.name, givers = q.givers or {}, seen = true }
        end
    end
    for itemID, r in pairs(seen.recipes) do MergeRecipe(itemID, r) end
    -- Las de la ventana al final: así se juntan con las recetas vistas.
    index = nil
    for spellID, craft in pairs(seen.crafts) do MergeCraft(spellID, craft) end
    index = nil
end

-- Tras guardar algo nuevo: mezclar, rehacer el índice de mobs y refrescar.
local pendingRefresh = false
local function Changed()
    index = nil
    ns.MergeSeen()
    if ns.BuildNpcIndex then ns.BuildNpcIndex() end
    if pendingRefresh then return end
    pendingRefresh = true
    C_Timer.After(0.5, function()
        pendingRefresh = false
        if ns.RefreshBrowser then ns.RefreshBrowser() end
    end)
end

ns.SeenChanged = function() Changed() end

-- Apunta que la receta itemID sale de "key" (p. ej. "drop:1234").
local function RecordRecipe(itemID, prof, key)
    local seen = DB()
    local r = seen.recipes[itemID]
    if not r then
        r = { prof = prof, sources = {} }
        seen.recipes[itemID] = r
    end
    for _, k in ipairs(r.sources) do
        if k == key then return false end
    end
    r.sources[#r.sources + 1] = key
    return true
end

-- Apunta un lugar (NPC u objeto) y la posición actual.
local function RecordPlace(tableName, id, name, extra)
    local seen = DB()
    local record = seen[tableName][id]
    if not record then
        record = { name = name }
        seen[tableName][id] = record
    end
    if name and name ~= "" then record.name = name end
    for k, v in pairs(extra or {}) do record[k] = v end
    AddSpawn(record, PlayerSpawn())
end

---------------------------------------------------------------------------
-- Botín: mobs, cofres, contenedores de la bolsa y pesca
---------------------------------------------------------------------------
-- Último objeto de la bolsa que has usado (para saber qué contenedor abres).
local lastUsedItem, lastUsedTime
local function OnUseContainerItem(bag, slot)
    local getID = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
    lastUsedItem = getID and getID(bag, slot)
    lastUsedTime = GetTime()
end
if C_Container and C_Container.UseContainerItem then
    hooksecurefunc(C_Container, "UseContainerItem", OnUseContainerItem)
end
if UseContainerItem then hooksecurefunc("UseContainerItem", OnUseContainerItem) end

-- Último objeto del mundo bajo el ratón (su nombre sale en el tooltip).
local lastWorldObject, lastWorldObjectTime
GameTooltip:HookScript("OnShow", function(self)
    -- Los objetos del mundo usan el tooltip por defecto (dueño: UIParent).
    if ns.Plain(self:GetOwner()) ~= UIParent then return end
    local ok, unit = pcall(self.GetUnit, self)
    if ok and unit then return end
    local okItem, _, link = pcall(self.GetItem, self)
    if okItem and link then return end
    local text = GameTooltipTextLeft1 and ns.Plain(GameTooltipTextLeft1:GetText())
    if text and text ~= "" then
        lastWorldObject, lastWorldObjectTime = text, GetTime()
    end
end)

-- Nombre, nivel y rango de un mob, si es tu objetivo (al saquear suele serlo).
local function NpcInfo(npcID)
    if ns.GetNpcIDFromGUID(UnitGUID("target")) == npcID then
        local class = UnitClassification("target")
        local rank = ({ elite = 1, rareelite = 2, worldboss = 3, rare = 4 })[class] or 0
        return ns.Plain(UnitName("target")), ns.Plain(UnitLevel("target")), rank
    end
    local known = ns.Data.npcs[npcID]
    return known and known.name or (RecipeFinderDB.npcNames and RecipeFinderDB.npcNames[npcID]) or ("NPC " .. npcID)
end

local function OnLoot()
    local changed = false
    local fishing = IsFishingLoot and IsFishingLoot()
    for slot = 1, GetNumLootItems() do
        local itemID = ItemIDFromLink(GetLootSlotLink(slot))
        local prof = RecipeProfession(itemID)
        if prof then
            local guid = GetLootSourceInfo and GetLootSourceInfo(slot)
            local unitType, _, _, _, _, id = strsplit("-", guid or "")
            id = tonumber(id)
            local key
            if fishing then
                -- Pesca: un "objeto" por zona (id = -mapa), con la posición.
                local mapID = C_Map.GetBestMapForUnit("player")
                local info = mapID and C_Map.GetMapInfo(mapID)
                if mapID then
                    RecordPlace("objects", -mapID, L.FISHING .. (info and (": " .. info.name) or ""))
                    key = "object:" .. -mapID
                end
            elseif (unitType == "Creature" or unitType == "Vehicle") and id then
                local name, level, rank = NpcInfo(id)
                RecordPlace("npcs", id, name, { level = level, rank = rank })
                key = "drop:" .. id
            elseif unitType == "GameObject" and id then
                local known = ns.Data.objects and ns.Data.objects[id]
                local name = known and known.name
                if not name and lastWorldObjectTime and GetTime() - lastWorldObjectTime < 15 then
                    name = lastWorldObject
                end
                RecordPlace("objects", id, name or L.CAT_OBJECT)
                key = "object:" .. id
            elseif lastUsedItem and GetTime() - (lastUsedTime or 0) < 5 then
                -- Botín sin mob ni objeto del mundo justo después de usar algo
                -- de la bolsa: un contenedor.
                key = "container:" .. lastUsedItem
            elseif not guid then
                -- Clientes sin GetLootSourceInfo: el mob muerto que tienes de objetivo.
                local npcID = UnitIsDead("target") and ns.GetNpcIDFromGUID(UnitGUID("target"))
                if npcID then
                    local name, level, rank = NpcInfo(npcID)
                    RecordPlace("npcs", npcID, name, { level = level, rank = rank })
                    key = "drop:" .. npcID
                end
            end
            if key and RecordRecipe(itemID, prof, key) then changed = true end
            if key then changed = true end -- (posición nueva, aunque la fuente ya estuviera)
        end
    end
    if changed then Changed() end
end

---------------------------------------------------------------------------
-- Vendedores
---------------------------------------------------------------------------
local function OnMerchant()
    local npcID = ns.GetNpcIDFromGUID(UnitGUID("npc"))
    if not npcID then return end
    local any = false
    for i = 1, GetMerchantNumItems() do
        local itemID = ItemIDFromLink(GetMerchantItemLink(i))
        local prof = RecipeProfession(itemID)
        if prof then
            local _, _, _, _, numAvailable = GetMerchantItemInfo(i)
            local limited = numAvailable and numAvailable >= 0
            RecordRecipe(itemID, prof, (limited and "limited:" or "vendor:") .. npcID)
            any = true
        end
    end
    if any then
        RecordPlace("npcs", npcID, ns.Plain(UnitName("npc")), { level = ns.Plain(UnitLevel("npc")) })
        Changed()
    end
end

---------------------------------------------------------------------------
-- Misiones (recompensas al entregarlas)
---------------------------------------------------------------------------
local function OnQuestComplete()
    local questID = GetQuestID and GetQuestID()
    if not questID or questID == 0 then return end
    local any = false
    local function check(kind, count)
        for i = 1, count do
            local itemID = ItemIDFromLink(GetQuestItemLink(kind, i))
            local prof = RecipeProfession(itemID)
            if prof then
                RecordRecipe(itemID, prof, "quest:" .. questID)
                any = true
            end
        end
    end
    check("reward", GetNumQuestRewards())
    check("choice", GetNumQuestChoices())
    if not any then return end
    local seen = DB()
    local quest = seen.quests[questID] or { givers = {} }
    quest.name = GetTitleText() or quest.name
    seen.quests[questID] = quest
    -- Quien te la entrega (con su posición).
    local npcID = ns.GetNpcIDFromGUID(UnitGUID("npc"))
    if npcID then
        RecordPlace("npcs", npcID, ns.Plain(UnitName("npc")), { level = ns.Plain(UnitLevel("npc")) })
        local found = false
        for _, g in ipairs(quest.givers) do if g == npcID then found = true end end
        if not found then quest.givers[#quest.givers + 1] = npcID end
    end
    Changed()
end

local events = CreateFrame("Frame")
events:RegisterEvent("LOOT_OPENED")
events:RegisterEvent("MERCHANT_SHOW")
events:RegisterEvent("QUEST_COMPLETE")
events:SetScript("OnEvent", function(_, event)
    if not RecipeFinderDB then return end
    -- pcall: si algo de la API no existe en esta versión, que no rompa el juego.
    local ok, err
    if event == "LOOT_OPENED" then ok, err = pcall(OnLoot)
    elseif event == "MERCHANT_SHOW" then ok, err = pcall(OnMerchant)
    elseif event == "QUEST_COMPLETE" then ok, err = pcall(OnQuestComplete)
    end
    if not ok and err then geterrorhandler()(err) end
end)
