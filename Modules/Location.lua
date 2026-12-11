local ADDON_NAME, ns = ...

-- Convierte la posición de un NPC (mapa + coordenadas del servidor, tal como
-- vienen de la base de datos) en zona + coordenadas como las del mapa.
--
-- El juego tiene dos tipos de identificadores de mapa:
--   * ID de instancia (el del servidor): 0 = Reinos del Este, 1 = Kalimdor,
--     y otro número para cada mazmorra/banda (229 = Cumbre de Roca Negra...).
--   * uiMapID: el de los mapas que ves en pantalla (1414 = Kalimdor,
--     1415 = Reinos del Este, y uno por zona).

-- Mapa de continente (uiMapID) para cada ID de instancia de continente.
local CONTINENT_UIMAP = { [0] = 1415, [1] = 1414 }

-- Si las coordenadas salen cruzadas al probar en el juego, cambiar a true.
local SWAP_AXES = false

local cache = {}

-- Devuelve uiMapID de la zona, x, y (0..1) y el nombre de la zona.
local function WorldToZone(instanceID, x, y)
    local continent = CONTINENT_UIMAP[instanceID]
    if not (continent and C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then
        return nil
    end
    if SWAP_AXES then x, y = y, x end
    local world = CreateVector2D(x, y)

    -- Posición (0..1) del punto en un mapa concreto, o nil si cae fuera.
    local function PosOn(mapID)
        local _, pos = C_Map.GetMapPosFromWorldPos(instanceID, world, mapID)
        if not pos then return nil end
        local px, py = pos:GetXY()
        if px < 0 or px > 1 or py < 0 or py > 1 then return nil end
        return px, py
    end

    -- 1. Bajar desde el continente preguntando "¿qué mapa hay en este punto?"
    --    hasta llegar al más concreto (Kalimdor -> Durotar -> Orgrimmar).
    local current = continent
    for _ = 1, 4 do
        local px, py = PosOn(current)
        if not px then break end
        local child = C_Map.GetMapInfoAtPosition(current, px, py)
        if not child or child.mapID == current then break end
        current = child.mapID
    end

    -- 2. Si nos hemos quedado en el continente (pasa con algunas ciudades),
    --    probar todas las zonas del continente que contengan el punto y
    --    quedarnos con la más pequeña: una ciudad es más pequeña que su zona.
    if current == continent and C_Map.GetMapChildrenInfo and C_Map.GetMapRectOnMap then
        local bestArea
        for _, info in ipairs(C_Map.GetMapChildrenInfo(continent, nil, true) or {}) do
            if PosOn(info.mapID) then
                local minX, maxX, minY, maxY = C_Map.GetMapRectOnMap(info.mapID, continent)
                local area = minX and (maxX - minX) * (maxY - minY)
                if area and area > 0 and (not bestArea or area < bestArea) then
                    bestArea, current = area, info.mapID
                end
            end
        end
    end

    local zx, zy = PosOn(current)
    if not zx then return nil end
    local info = C_Map.GetMapInfo(current)
    return current, zx, zy, info and info.name or "?"
end

-- Los lugares pueden ser NPCs (ns.Data.npcs) u objetos como cofres
-- (ns.Data.objects); ambos guardan sus apariciones igual: spawns = {{mapa, x, y}}.
local SOURCES = {
    npc = function(id) return ns.Data.npcs[id] end,
    obj = function(id) return ns.Data.objects and ns.Data.objects[id] end,
    -- Sitios de pesca de una misión (ns.GetRankSpots): { name, spawns = {}, zspawns }.
    spot = function(id) return ns.fishSpots and ns.fishSpots[id] end,
    -- NPC del campamento de la Autoridad Comercial (Modules/Commerce.lua).
    camp = function(id) return ns.commerceCamp and ns.commerceCamp[id] end,
}

-- Posición del jugador en coordenadas del mundo (las mismas que los datos):
-- devuelve instanceID, x, y o nil. Se calcula desde su posición en el mapa
-- para usar exactamente el mismo sistema de ejes que WorldToZone.
local function PlayerWorldPos()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetWorldPosFromMapPos) then return nil end
    local mapID = C_Map.GetBestMapForUnit("player")
    local mapPos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if not mapPos then return nil end
    local instanceID, world = C_Map.GetWorldPosFromMapPos(mapID, mapPos)
    if not world then return nil end
    local x, y = world:GetXY()
    if SWAP_AXES then x, y = y, x end
    return instanceID, x, y
end

ns.PlayerWorldPos = PlayerWorldPos

-- Elige la aparición más cercana al jugador. Si el jugador no está en el
-- mismo continente que ninguna (o está en una mazmorra), la primera.
local function NearestSpawn(spawns)
    local best = spawns[1]
    local pInstance, px, py = PlayerWorldPos()
    if not pInstance then return best end
    local bestDist
    for _, s in ipairs(spawns) do
        if s[1] == pInstance then
            local dx, dy = s[2] - px, s[3] - py
            local dist = dx * dx + dy * dy
            if not bestDist or dist < bestDist then best, bestDist = s, dist end
        end
    end
    return best
end

-- Posición de una aparición concreta (se guarda en caché: no cambia).
local function SpawnPosition(spawn)
    local instanceID, x, y = spawn[1], spawn[2], spawn[3]
    local cacheKey = instanceID .. ":" .. x .. ":" .. y
    if cache[cacheKey] ~= nil then return cache[cacheKey] or nil end
    local pos
    if CONTINENT_UIMAP[instanceID] then
        local ok, mapID, zx, zy, name = pcall(WorldToZone, instanceID, x, y)
        if ok and mapID then pos = { mapID = mapID, x = zx, y = zy, name = name } end
    else
        local name = GetRealZoneText(instanceID)
        if name and name ~= "" then pos = { name = name } end
    end
    cache[cacheKey] = pos or false
    return pos
end

-- Posiciones de los datos (Data/ForeverDB.lua): vienen ya en coordenadas de
-- mapa de zona, como lista plana zspawns = { uiMapID, x, y, ... } con x, y
-- en %. Si el lugar está dentro de una mazmorra, dungeon es su nombre en
-- inglés, instance su ID de instancia (para el nombre traducido) y
-- zspawns, su entrada.
local function ZoneName(mapID)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name or "?"
end

-- Nombre de la mazmorra: el traducido del juego a partir de su ID de
-- instancia (record.instance) y, si no, el de los datos (en inglés).
local function DungeonName(record)
    local name = record.instance and GetRealZoneText and GetRealZoneText(record.instance)
    if name and name ~= "" then return name end
    if type(record.dungeon) == "number" then return ZoneName(record.dungeon) end
    return record.dungeon
end

-- Elige el punto de zspawns más cercano al jugador (pasando cada uno a
-- coordenadas del mundo para poder comparar distancias entre zonas).
local function NearestZoneSpawn(list)
    local best = 1
    local pInstance, px, py = PlayerWorldPos()
    if pInstance and #list > 3 and C_Map.GetWorldPosFromMapPos and CreateVector2D then
        local bestDist
        for i = 1, #list, 3 do
            local ok, instanceID, world = pcall(C_Map.GetWorldPosFromMapPos, list[i],
                CreateVector2D(list[i + 1] / 100, list[i + 2] / 100))
            if ok and world and instanceID == pInstance then
                local wx, wy = world:GetXY()
                if SWAP_AXES then wx, wy = wy, wx end
                local dist = (wx - px) ^ 2 + (wy - py) ^ 2
                if not bestDist or dist < bestDist then best, bestDist = i, dist end
            end
        end
    end
    return list[best], list[best + 1], list[best + 2]
end

local function ZoneSpawnPosition(record)
    local list = record.zspawns
    if not (list and list[1]) then
        if record.dungeon then return { name = DungeonName(record) } end
        return nil
    end
    local mapID, x, y = NearestZoneSpawn(list)
    local name = ZoneName(mapID)
    -- En una mazmorra: "Mazmorra - Zona" y el punto es la entrada.
    if record.dungeon then name = DungeonName(record) .. " - " .. name end
    return { mapID = mapID, x = x / 100, y = y / 100, name = name }
end

-- ¿Tenemos alguna posición de este lugar?
function ns.HasPlacePosition(record)
    return record and (record.spawns[1] or (record.zspawns and record.zspawns[1]) or record.dungeon) and true or false
end

-- Posición de un lugar: devuelve una tabla { mapID, x, y, name } o nil.
-- Si aparece en varios sitios, la del más cercano a ti ahora mismo.
-- En mazmorras sólo hay name (no hay mapID ni coordenadas).
function ns.GetPlacePosition(kind, id)
    local record = SOURCES[kind](id)
    if not record then return nil end
    if record.spawns[1] then return SpawnPosition(NearestSpawn(record.spawns)) end
    return ZoneSpawnPosition(record)
end

-- Distancia (en metros del juego) del jugador al punto más cercano de un
-- NPC con posición de zona, o nil si no está en tu continente (o no se
-- puede calcular). Para marcar el instructor más cercano.
function ns.GetNpcDistance(npcID)
    local record = SOURCES.npc(npcID)
    local list = record and record.zspawns
    if not (list and list[1]) or record.dungeon then return nil end
    local pInstance, px, py = PlayerWorldPos()
    if not (pInstance and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local best
    for i = 1, #list, 3 do
        local ok, instanceID, world = pcall(C_Map.GetWorldPosFromMapPos, list[i],
            CreateVector2D(list[i + 1] / 100, list[i + 2] / 100))
        if ok and world and instanceID == pInstance then
            local wx, wy = world:GetXY()
            if SWAP_AXES then wx, wy = wy, wx end
            local dist = (wx - px) ^ 2 + (wy - py) ^ 2
            if not best or dist < best then best = dist end
        end
    end
    return best and math.sqrt(best)
end

-- Texto "Zona (x, y)" o nil.
function ns.GetPlaceLocation(kind, id)
    local pos = ns.GetPlacePosition(kind, id)
    if not pos then return nil end
    if not pos.mapID then return pos.name end
    return ("%s (%.0f, %.0f)"):format(pos.name, pos.x * 100, pos.y * 100)
end

-- Abre el mapa en la zona del lugar y pone un marcador en su posición.
-- Usa TomTom si está instalado; si no, el marcador del propio juego.
function ns.ShowPlaceOnMap(kind, id)
    local pos = ns.GetPlacePosition(kind, id)
    local record = SOURCES[kind](id)
    local title = record and record.name or (kind .. " " .. id)
    if not (pos and pos.mapID) then
        ns.Print(ns.L.NO_MAP_POSITION:format(title))
        return
    end

    local placed = false
    if TomTom and TomTom.AddWaypoint then
        TomTom:AddWaypoint(pos.mapID, pos.x, pos.y, { title = title, from = ADDON_NAME })
        placed = true
    elseif C_Map.SetUserWaypoint and UiMapPoint and C_Map.CanSetUserWaypointOnMap
        and C_Map.CanSetUserWaypointOnMap(pos.mapID) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(pos.mapID, pos.x, pos.y))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
        placed = true
    end

    -- Abrir el mapa del mundo en esa zona.
    if not WorldMapFrame:IsShown() then ToggleWorldMap() end
    WorldMapFrame:SetMapID(pos.mapID)

    local where = ns.GetPlaceLocation(kind, id)
    if placed then
        ns.Print(ns.L.WAYPOINT_SET:format(title, where))
    else
        ns.Print(ns.L.NO_WAYPOINT_API:format(title, where))
    end
end

-- Atajos para NPCs (lo más habitual).
function ns.GetNpcPosition(npcID) return ns.GetPlacePosition("npc", npcID) end
function ns.GetNpcLocation(npcID) return ns.GetPlaceLocation("npc", npcID) end
function ns.ShowNpcOnMap(npcID) return ns.ShowPlaceOnMap("npc", npcID) end
