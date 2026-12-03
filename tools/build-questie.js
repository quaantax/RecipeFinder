// PRUEBA: genera Data/Questie.lua con lo que aporta la base de datos de
// QuestieDB (versión Forever) sobre los datos de CMaNGOS (Data/Recipes.lua).
// Los datos de CMaNGOS no se tocan: este archivo sólo AÑADE, al cargarse,
// recetas que CMaNGOS no tiene (sobre todo las nuevas de Forever) y fuentes
// nuevas de recetas que ya existen. Quitando su línea del .toc, desaparece.
//
// Uso:  node tools/build-questie.js [ruta a QuestieDB_Forever.toc]
// (por defecto, el addon QuestieDB instalado junto a este).
//
// Lo que Questie NO tiene y por eso queda incompleto en estas recetas:
//   * probabilidad de botín (se muestra sin %),
//   * nivel de profesión (el addon lo lee del tooltip del objeto),
//   * hechizo que enseña (se reconoce como aprendida por el tooltip / nombre),
//   * instructores.
const fs = require("fs");
const path = require("path");
const questie = require("./questie.js");

const ADDONS = path.join(__dirname, "..", "..");
const TOC = process.argv[2] || path.join(ADDONS, "QuestieDB", "QuestieDB_Forever.toc");
const QDIR = path.dirname(TOC);
const RECIPES = path.join(__dirname, "..", "Data", "Recipes.lua");
const OUT = path.join(__dirname, "..", "Data", "Questie.lua");

const WORLD_DROP_THRESHOLD = 20; // igual que build-data.js
const MAX_SPAWNS = 40;
const SPAWN_CLUSTER = 2; // en % del mapa de la zona
const FOREVER_ID = 200000; // IDs a partir de aquí son contenido nuevo de Forever

// Subclase de objeto "Receta" -> profesión
const PROFESSIONS = {
    1: "leatherworking", 2: "tailoring", 3: "engineering", 4: "blacksmithing",
    5: "cooking", 6: "alchemy", 7: "firstaid", 8: "enchanting", 9: "fishing",
};

const q = questie.load(TOC);

// --- Lo que ya hay en los datos de CMaNGOS --------------------------------
const lua = fs.readFileSync(RECIPES, "utf8");
const section = (from, to) => lua.slice(lua.indexOf(from), to ? lua.indexOf(to) : undefined);
const cm = new Map(); // itemID -> { types: Set, keys: Set("tipo:id"), world }
{
    let cur;
    for (const line of section("ns.Data.recipes", "ns.Data.npcs").split("\n")) {
        let m = line.match(/^    \[(-?\d+)\] = \{/);
        if (m) { cur = { types: new Set(), keys: new Set(), world: false }; cm.set(+m[1], cur); continue; }
        m = line.match(/type = "(\w+)"(?:, (\w+) = (\d+))?/);
        if (m && cur) {
            cur.types.add(m[1]);
            if (m[1] === "world") cur.world = true;
            else cur.keys.add(m[1] + ":" + m[3]);
        }
    }
}
const idsIn = (from, to) => new Set([...section(from, to).matchAll(/^    \[(\d+)\] = /gm)].map((m) => +m[1]));
const cmNpcs = idsIn("ns.Data.npcs", "ns.Data.quests");
const cmQuests = idsIn("ns.Data.quests", "ns.Data.containers");
const cmContainers = idsIn("ns.Data.containers", "ns.Data.objects");
const cmObjects = idsIn("ns.Data.objects");

// --- Zonas de Questie (AreaTable) -> mapas del juego (uiMapID) -------------
const areaToMap = new Map();
{
    const t = fs.readFileSync(path.join(QDIR, "support", "Forever", "Zones", "areaIdToUiMapId.lua"), "utf8");
    // Primero el general y luego las correcciones (que mandan).
    for (const name of ["areaIdToUiMapId", "areaIdToUiMapIdOverride"]) {
        const m = t.match(new RegExp("ZoneDB\\.private\\." + name + " = \\[\\[return \\{([\\s\\S]*?)\\}\\]\\]"));
        if (!m) throw new Error("No encuentro " + name);
        for (const [, a, u] of m[1].matchAll(/\[(\d+)\] = (\d+)/g)) areaToMap.set(+a, +u);
    }
}
// Mazmorras: zona de la mazmorra (y sus zonas alternativas) -> nombre y
// entradas { {zona, x, y}, ... }. Questie no da coordenadas dentro de ellas
// (pone -1, -1), así que señalamos la entrada.
const dungeons = new Map();
{
    const t = fs.readFileSync(path.join(QDIR, "support", "Forever", "Zones", "dungeons.lua"), "utf8");
    const re = /^    \[(\d+)\] = \{"([^"]*)",(nil|\{[\d,]*\}),(\d+),\{(.*?)\}\},/gm;
    for (const [, id, name, alts, , entr] of t.matchAll(re)) {
        const entrances = [...entr.matchAll(/\{(\d+), ([\d.]+), ?([\d.]+)\}/g)].map((m) => [+m[1], +m[2], +m[3]]);
        const d = { name, map: areaToMap.get(+id), entrances };
        dungeons.set(+id, d);
        if (alts !== "nil") for (const a of alts.match(/\d+/g)) if (!dungeons.has(+a)) dungeons.set(+a, d);
    }
}
// spawns de Questie { [zona] = { {x, y}, ... } } -> lista plana { uiMapID, x, y, ... }
// Si está en una mazmorra, devuelve también dungeon = uiMapID de la mazmorra.
function zoneSpawns(spawns, zoneID) {
    const out = [];
    let count = 0, dungeon, open = false;
    const entries = Object.entries(spawns || {});
    if (!entries.length && zoneID && dungeons.has(zoneID)) entries.push([zoneID, [[-1, -1]]]);
    for (const [zone, rawPoints] of entries) {
        let map = areaToMap.get(+zone);
        let points = rawPoints || [];
        const d = dungeons.get(+zone);
        if (d && points.some((p) => Array.isArray(p) && p[0] < 0)) {
            dungeon = dungeon || d.map || d.name;
            count++;
            for (const [area, x, y] of d.entrances) {
                const m = areaToMap.get(area);
                if (m && !out.some((v, i) => i % 3 === 0 && v === m && out[i + 1] === x && out[i + 2] === y)) out.push(m, x, y);
            }
            continue;
        }
        for (const p of points) {
            if (!Array.isArray(p) || p[0] < 0 || p[1] < 0) continue;
            count++; open = true;
            if (!map || out.length / 3 >= MAX_SPAWNS) continue;
            let near = false;
            for (let i = 0; i < out.length; i += 3) {
                if (out[i] === map && Math.hypot(out[i + 1] - p[0], out[i + 2] - p[1]) < SPAWN_CLUSTER) { near = true; break; }
            }
            if (!near) out.push(map, Math.round(p[0] * 10) / 10, Math.round(p[1] * 10) / 10);
        }
    }
    // Si además aparece fuera de mazmorras, no la tratamos como de mazmorra.
    return { zspawns: out, count, dungeon: open ? undefined : dungeon };
}

// --- Recetas de Questie -----------------------------------------------------
const newRecipes = [];         // recetas que CMaNGOS no tiene
const extraSources = new Map(); // itemID -> fuentes nuevas para recetas existentes
const worldDrops = new Map();   // itemID -> [npcs] (drop con muchos mobs)
const usedNpcs = new Set(), usedObjects = new Set(), usedQuests = new Set(), usedContainers = new Set();
const npcCache = new Map();
const npc = (id) => {
    if (!npcCache.has(id)) npcCache.set(id, q.get("Npc", id));
    return npcCache.get(id);
};

for (const id of q.ids("Item")) {
    const it = q.get("Item", id);
    if (!it || it.class !== 9 || !PROFESSIONS[it.subClass]) continue;
    if (/deprecated|\btest\b|\bOLD\b|^Monster -/i.test(it.name || "")) continue;
    const existing = cm.get(id);

    // ¿Añadimos esta fuente? En recetas nuevas, todas. En las que ya tiene
    // CMaNGOS: las que no están ya y, si CMaNGOS ya tiene fuentes de ese tipo
    // (con probabilidades), sólo las de contenido nuevo de Forever.
    const wanted = (type, srcID) => {
        if (!existing) return true;
        if (existing.keys.has(type + ":" + srcID)) return false;
        if (type === "drop" && existing.world) return false;
        if (existing.types.has(type) && srcID < FOREVER_ID) return false;
        return true;
    };
    const sources = [];
    const drops = (it.npcDrops || []).filter((n) => wanted("drop", n) && npc(n));
    if (!existing && drops.length > WORLD_DROP_THRESHOLD) {
        const levels = drops.map((n) => npc(n));
        sources.push({ type: "world", mobs: drops.length,
            minLevel: Math.min(...levels.map((n) => n.minLevel || 1)),
            maxLevel: Math.max(...levels.map((n) => n.maxLevel || n.minLevel || 1)) });
        worldDrops.set(id, drops);
        drops.forEach((n) => usedNpcs.add(n));
    } else {
        for (const n of drops) { sources.push({ type: "drop", npc: n }); usedNpcs.add(n); }
    }
    for (const n of it.vendors || []) {
        if (!wanted("vendor", n) || !npc(n)) continue;
        sources.push({ type: "vendor", npc: n }); usedNpcs.add(n);
    }
    for (const qid of it.questRewards || []) {
        if (!wanted("quest", qid)) continue;
        sources.push({ type: "quest", quest: qid }); usedQuests.add(qid);
    }
    for (const c of it.itemDrops || []) {
        if (!wanted("container", c)) continue;
        sources.push({ type: "container", item: c }); usedContainers.add(c);
    }
    for (const o of it.objectDrops || []) {
        if (!wanted("object", o)) continue;
        sources.push({ type: "object", object: o }); usedObjects.add(o);
    }

    if (existing) {
        if (sources.length) extraSources.set(id, sources);
    } else if (sources.length) {
        newRecipes.push({ id, name: it.name, prof: PROFESSIONS[it.subClass], sources });
    }
}

// --- Misiones, NPCs, objetos y contenedores que faltan ---------------------
function raceFaction(races) {
    races = Number(races || 0) % 2 ** 32;
    const alliance = Math.floor(races) & 77, horde = Math.floor(races) & 178;
    if (alliance && !horde) return "A";
    if (horde && !alliance) return "H";
    return null;
}
const quests = new Map();
for (const id of usedQuests) {
    if (cmQuests.has(id)) continue;
    const qq = q.get("Quest", id);
    if (!qq) continue;
    const givers = ((qq.startedBy || [])[0] || []).filter((n) => npc(n));
    givers.forEach((n) => usedNpcs.add(n));
    quests.set(id, { name: qq.name, level: qq.questLevel || qq.requiredLevel || 0, faction: raceFaction(qq.requiredRaces), givers });
}
const npcs = new Map();
for (const id of usedNpcs) {
    if (cmNpcs.has(id)) continue;
    const n = npc(id);
    const { zspawns, count, dungeon } = zoneSpawns(n.spawns, n.zoneID);
    const fr = n.friendlyToFaction;
    npcs.set(id, { name: n.name, minLevel: n.minLevel || 0, maxLevel: n.maxLevel || n.minLevel || 0,
        rank: n.rank || 0, spawnCount: count, faction: fr === "A" || fr === "H" ? fr : null, zspawns, dungeon });
}
const objects = new Map();
for (const id of usedObjects) {
    if (cmObjects.has(id)) continue;
    const o = q.get("Object", id);
    if (!o) continue;
    const { zspawns, count, dungeon } = zoneSpawns(o.spawns, o.zoneID);
    objects.set(id, { name: o.name, spawnCount: count, zspawns, dungeon });
}
const containers = new Map();
for (const id of usedContainers) {
    if (cmContainers.has(id)) continue;
    const c = q.get("Item", id);
    containers.set(id, c && c.name || "#" + id);
}

// --- Escribir Lua ------------------------------------------------------------
const luaStr = (s) => JSON.stringify(s);
function sourceToLua(s) {
    switch (s.type) {
        case "drop": return `{ type = "drop", npc = ${s.npc} }`;
        case "world": return `{ type = "world", mobs = ${s.mobs}, minLevel = ${s.minLevel}, maxLevel = ${s.maxLevel} }`;
        case "vendor": return `{ type = "vendor", npc = ${s.npc} }`;
        case "quest": return `{ type = "quest", quest = ${s.quest} }`;
        case "container": return `{ type = "container", item = ${s.item} }`;
        case "object": return `{ type = "object", object = ${s.object} }`;
    }
}
// dungeon: uiMapID (el juego da su nombre traducido) o, si no tiene, el nombre.
const dungeonLua = (d) => d === undefined ? "" : `, dungeon = ${typeof d === "number" ? d : luaStr(d)}`;
const sorted = (m) => [...m].sort((a, b) => a[0] - b[0]);
const L = [];
L.push("-- ARCHIVO GENERADO por tools/build-questie.js. No editar a mano.");
L.push("-- PRUEBA. Datos: QuestieDB (GPL v3), https://github.com/Questie/QuestieDB");
L.push("-- Sólo AÑADE a los datos de CMaNGOS (Data/Recipes.lua): recetas que no tiene");
L.push("-- (sobre todo las nuevas de Forever) y fuentes nuevas de recetas existentes.");
L.push("-- Sin probabilidades de botín ni nivel de profesión (se lee del tooltip).");
L.push("-- Posiciones en zspawns = { uiMapID, x, y, ... } (x, y en % del mapa de la zona).");
L.push("-- dungeon = mazmorra donde está (uiMapID o nombre); zspawns es entonces su entrada.");
L.push("local ADDON_NAME, ns = ...");
L.push("local D = ns.Data");
L.push("");
L.push("local recipes = {");
for (const r of newRecipes.sort((a, b) => a.id - b.id)) {
    L.push(`    [${r.id}] = { name = ${luaStr(r.name)}, spell = 0, product = 0, prof = "${r.prof}", skill = 0, quality = 1, bop = false, questie = true,`);
    L.push(`        sources = { ${r.sources.map(sourceToLua).join(", ")} } },`);
}
L.push("}");
L.push("local extra = {");
for (const [id, list] of sorted(extraSources)) L.push(`    [${id}] = { ${list.map(sourceToLua).join(", ")} },`);
L.push("}");
L.push("local worldDrops = {");
for (const [id, list] of sorted(worldDrops)) L.push(`    [${id}] = { ${list.map((n) => n + ", 0").join(", ")} },`);
L.push("}");
L.push("local npcs = {");
for (const [id, n] of sorted(npcs)) {
    L.push(`    [${id}] = { name = ${luaStr(n.name)}, minLevel = ${n.minLevel}, maxLevel = ${n.maxLevel}, rank = ${n.rank}, spawnCount = ${n.spawnCount}${n.faction ? `, faction = "${n.faction}"` : ""}, spawns = {}, zspawns = { ${n.zspawns.join(", ")} }${dungeonLua(n.dungeon)} },`);
}
L.push("}");
L.push("local quests = {");
for (const [id, qq] of sorted(quests)) {
    L.push(`    [${id}] = { name = ${luaStr(qq.name)}, level = ${qq.level}${qq.faction ? `, faction = "${qq.faction}"` : ""}, givers = { ${qq.givers.join(", ")} } },`);
}
L.push("}");
L.push("local containers = {");
for (const [id, name] of sorted(containers)) L.push(`    [${id}] = ${luaStr(name)},`);
L.push("}");
L.push("local objects = {");
for (const [id, o] of sorted(objects)) {
    L.push(`    [${id}] = { name = ${luaStr(o.name)}, spawnCount = ${o.spawnCount}, spawns = {}, zspawns = { ${o.zspawns.join(", ")} }${dungeonLua(o.dungeon)} },`);
}
L.push("}");
L.push("");
L.push("-- Añadir sin pisar nada de lo que ya hay.");
L.push("local function Add(into, from) for k, v in pairs(from) do if into[k] == nil then into[k] = v end end end");
L.push("D.worldDrops = D.worldDrops or {}");
L.push("D.containers = D.containers or {}");
L.push("D.objects = D.objects or {}");
L.push("Add(D.recipes, recipes)");
L.push("Add(D.worldDrops, worldDrops)");
L.push("Add(D.npcs, npcs)");
L.push("Add(D.quests, quests)");
L.push("Add(D.containers, containers)");
L.push("Add(D.objects, objects)");
L.push("for id, list in pairs(extra) do");
L.push("    local r = D.recipes[id]");
L.push("    if r then for _, s in ipairs(list) do r.sources[#r.sources + 1] = s end end");
L.push("end");
L.push("");
fs.writeFileSync(OUT, L.join("\n"), "utf8");

const extraCount = [...extraSources.values()].reduce((a, l) => a + l.length, 0);
const noPos = [...npcs.values()].filter((n) => !n.zspawns.length && !n.dungeon).length;
console.log(`En mazmorra: ${[...npcs.values()].filter((n) => n.dungeon).length}`);
console.log(`Recetas nuevas: ${newRecipes.length} (de Forever: ${newRecipes.filter((r) => r.id >= FOREVER_ID).length})`);
console.log(`Fuentes nuevas en ${extraSources.size} recetas de CMaNGOS: ${extraCount}`);
console.log(`NPCs nuevos: ${npcs.size} (sin posición: ${noPos}), misiones: ${quests.size}, objetos: ${objects.size}, contenedores: ${containers.size}`);
console.log(`Escrito ${OUT} (${(fs.statSync(OUT).size / 1024).toFixed(0)} KB)`);
