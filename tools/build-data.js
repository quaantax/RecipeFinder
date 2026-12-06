// Genera los nombres traducidos (Data/Locale_*.lua) a partir de CMaNGOS
// Classic-DB y AzerothCore. Las recetas ya NO salen de aquí: las genera
// tools/build-foreverdb.js. Recipes.lua y WorldDrops.lua se escriben en
// tools/out/ sólo como referencia (el addon no los carga).
// Uso:  node tools/build-data.js
// Requiere tools/cache/ClassicDB.sql (descomprimido).

const fs = require("fs");
const path = require("path");
const { loadTables } = require("./sqldump.js");

const DUMP = path.join(__dirname, "cache", "ClassicDB.sql");
const OUT = path.join(__dirname, "out", "Recipes.lua");
fs.mkdirSync(path.dirname(OUT), { recursive: true });

// Si un objeto lo sueltan más mobs que esto, lo tratamos como "drop mundial"
// y guardamos sólo un resumen (si no, el archivo tendría miles de entradas).
const WORLD_DROP_THRESHOLD = 20;
// Número máximo de posiciones de aparición que guardamos por NPC.
// Apariciones: guardamos una por "grupo" (las que están a menos de
// SPAWN_CLUSTER yardas de otra ya guardada no aportan nada para el mapa),
// hasta MAX_SPAWNS. El addon elige la más cercana al jugador.
const MAX_SPAWNS = 40;
const SPAWN_CLUSTER = 250;
function clusterSpawns(rows) {
    const kept = [];
    for (const s of rows) {
        const x = Math.round(s.position_x), y = Math.round(s.position_y);
        const near = kept.some((k) => k[0] === s.map && Math.hypot(k[1] - x, k[2] - y) < SPAWN_CLUSTER);
        if (!near) kept.push([s.map, x, y]);
        if (kept.length >= MAX_SPAWNS) break;
    }
    return kept;
}

const PROFESSIONS = {
    164: "blacksmithing", 165: "leatherworking", 171: "alchemy",
    185: "cooking", 197: "tailoring", 202: "engineering",
    333: "enchanting", 356: "fishing", 129: "firstaid",
};

console.log("Leyendo volcado SQL...");
const db = loadTables(DUMP, [
    "item_template", "spell_template", "creature_template", "creature",
    "creature_loot_template", "reference_loot_template",
    "npc_vendor", "npc_vendor_template", "quest_template", "creature_questrelation",
    "npc_trainer", "npc_trainer_template",
    "item_loot_template", "gameobject_template", "gameobject_loot_template", "gameobject",
]);

const groupBy = (rows, key) => {
    const m = new Map();
    for (const r of rows) {
        if (!m.has(r[key])) m.set(r[key], []);
        m.get(r[key]).push(r);
    }
    return m;
};

// --- 1. Objetos de receta ---------------------------------------------------
const spells = new Map(db.spell_template.map((s) => [s.Id, s]));
const recipes = new Map(); // itemID -> receta

for (const it of db.item_template) {
    if (it.class !== 9 || !PROFESSIONS[it.RequiredSkill]) continue;
    if (/deprecated|\btest\b|\bOLD\b/i.test(it.name)) continue;

    // spellid_1 es el hechizo "aprender"; su efecto 36 (LEARN_SPELL)
    // apunta al hechizo de fabricación, que es lo que conoce el jugador.
    const learn = spells.get(it.spellid_1);
    if (!learn || learn.Effect1 !== 36) continue;
    const craft = spells.get(learn.EffectTriggerSpell1);

    recipes.set(it.entry, {
        item: it.entry,
        name: it.name,
        spell: learn.EffectTriggerSpell1,
        product: craft && craft.Effect1 === 24 ? craft.EffectItemType1 : 0, // 24 = CREATE_ITEM
        prof: PROFESSIONS[it.RequiredSkill],
        skill: it.RequiredSkillRank,
        bop: it.bonding === 1,
        quality: it.Quality,
        drops: [],
        sources: [],
    });
}

// --- 2. Probabilidades de botín ---------------------------------------------
// Las tablas de botín pueden referenciar otras tablas compartidas
// (reference_loot_template). Calculamos la probabilidad final de cada objeto.
const creatureLoot = groupBy(db.creature_loot_template, "entry");
const referenceLoot = groupBy(db.reference_loot_template, "entry");
const refCache = new Map();

const combine = (a, b) => 1 - (1 - a) * (1 - b); // P(a o b)

function resolveLoot(rows, depth = 0) {
    const result = new Map();
    const add = (item, p) => result.set(item, combine(result.get(item) || 0, p));
    if (!rows || depth > 5) return result;

    // Los objetos de un mismo grupo se reparten una única tirada: los que
    // tienen probabilidad 0 se reparten a partes iguales lo que sobra.
    const groups = new Map();
    for (const r of rows) {
        const chance = Math.abs(r.ChanceOrQuestChance) / 100;
        if (r.mincountOrRef < 0) {
            const ref = refLoot(-r.mincountOrRef, depth + 1);
            const times = Math.max(1, r.maxcount);
            const c = chance || 1;
            for (const [item, p] of ref) add(item, 1 - Math.pow(1 - c * p, times));
        } else if (r.groupid === 0) {
            add(r.item, chance);
        } else {
            if (!groups.has(r.groupid)) groups.set(r.groupid, []);
            groups.get(r.groupid).push(r);
        }
    }
    for (const g of groups.values()) {
        const explicit = g.filter((r) => r.ChanceOrQuestChance !== 0);
        const equal = g.filter((r) => r.ChanceOrQuestChance === 0);
        const used = explicit.reduce((s, r) => s + Math.abs(r.ChanceOrQuestChance), 0);
        const share = equal.length ? Math.max(0, 100 - used) / equal.length / 100 : 0;
        for (const r of explicit) add(r.item, Math.abs(r.ChanceOrQuestChance) / 100);
        for (const r of equal) add(r.item, share);
    }
    return result;
}

function refLoot(entry, depth) {
    if (!refCache.has(entry)) refCache.set(entry, resolveLoot(referenceLoot.get(entry), depth));
    return refCache.get(entry);
}

// --- 3. Qué mobs sueltan cada receta ----------------------------------------
const creaturesByLootId = groupBy(db.creature_template.filter((c) => c.LootId), "LootId");
const usedNpcs = new Set();

for (const [lootId, rows] of creatureLoot) {
    const loot = resolveLoot(rows);
    for (const [item, p] of loot) {
        const recipe = recipes.get(item);
        if (!recipe || p <= 0) continue;
        for (const c of creaturesByLootId.get(lootId) || []) {
            recipe.drops.push({ npc: c.Entry, chance: p * 100, level: c.MinLevel, maxLevel: c.MaxLevel });
        }
    }
}

for (const recipe of recipes.values()) {
    if (recipe.drops.length === 0) continue;
    if (recipe.drops.length > WORLD_DROP_THRESHOLD) {
        const chances = recipe.drops.map((d) => d.chance);
        recipe.sources.push({
            type: "world",
            mobs: recipe.drops.length,
            minLevel: Math.min(...recipe.drops.map((d) => d.level)),
            maxLevel: Math.max(...recipe.drops.map((d) => d.maxLevel)),
            chance: Math.max(...chances),
        });
        // Lista completa para la ventana (se muestra de 20 en 20).
        recipe.worldChances = new Map(recipe.drops.map((d) => [d.npc, d.chance]));
        recipe.drops.forEach((d) => usedNpcs.add(d.npc));
    } else {
        recipe.drops.sort((a, b) => b.chance - a.chance);
        for (const d of recipe.drops) {
            recipe.sources.push({ type: "drop", npc: d.npc, chance: d.chance });
            usedNpcs.add(d.npc);
        }
    }
}

// --- 4. Vendedores ----------------------------------------------------------
const vendorTemplates = groupBy(db.npc_vendor_template, "entry");
const addVendor = (npc, row) => {
    const recipe = recipes.get(row.item);
    if (!recipe || recipe.sources.some((s) => s.type === "vendor" && s.npc === npc)) return;
    recipe.sources.push({ type: "vendor", npc, limited: row.maxcount > 0 });
    usedNpcs.add(npc);
};
for (const row of db.npc_vendor) addVendor(row.entry, row);
for (const c of db.creature_template) {
    for (const row of vendorTemplates.get(c.VendorTemplateId) || []) addVendor(c.Entry, row);
}

// --- 5. Misiones ------------------------------------------------------------
// creature_questrelation: qué NPC da cada misión.
const questGivers = groupBy(db.creature_questrelation, "quest");
const usedQuests = new Map();

// RequiredRaces es una máscara de razas (0 = todas).
// Alianza: Humano 1, Enano 4, Elfo de la noche 8, Gnomo 64  -> 77
// Horda:   Orco 2, No-muerto 16, Tauren 32, Trol 128        -> 178
function questFaction(races) {
    const alliance = (races & 77) !== 0;
    const horde = (races & 178) !== 0;
    if (alliance && !horde) return "A";
    if (horde && !alliance) return "H";
    return null;
}
for (const q of db.quest_template) {
    const rewards = [1, 2, 3, 4].map((i) => q["RewItemId" + i])
        .concat([1, 2, 3, 4, 5, 6].map((i) => q["RewChoiceItemId" + i]));
    for (const item of rewards) {
        const recipe = item && recipes.get(item);
        if (!recipe) continue;
        recipe.sources.push({ type: "quest", quest: q.entry });
        const givers = (questGivers.get(q.entry) || []).map((r) => r.id);
        givers.forEach((id) => usedNpcs.add(id));
        usedQuests.set(q.entry, { name: q.Title, level: q.QuestLevel, givers, faction: questFaction(q.RequiredRaces) });
    }
}

// Misiones que enseñan la receta directamente (RewSpell / RewSpellCast) en
// vez de dar el objeto.
const recipeByLearnOrCraft = new Map();
for (const it of db.item_template) {
    const r = recipes.get(it.entry);
    if (!r) continue;
    recipeByLearnOrCraft.set(it.spellid_1, r);
    recipeByLearnOrCraft.set(r.spell, r);
}
for (const q of db.quest_template) {
    for (const sp of [q.RewSpell, q.RewSpellCast]) {
        const recipe = sp && recipeByLearnOrCraft.get(sp);
        if (!recipe || recipe.sources.some((s) => s.type === "quest" && s.quest === q.entry)) continue;
        recipe.sources.push({ type: "quest", quest: q.entry });
        const givers = (questGivers.get(q.entry) || []).map((r) => r.id);
        givers.forEach((id) => usedNpcs.add(id));
        usedQuests.set(q.entry, { name: q.Title, level: q.QuestLevel, givers, faction: questFaction(q.RequiredRaces) });
    }
}

// --- 5a. Contenedores (regalos, sacos, cajas que se abren) ------------------
const usedContainers = new Map(); // itemID del contenedor -> nombre
const itemNames = new Map(db.item_template.map((i) => [i.entry, i.name]));
for (const [containerID, rows] of groupBy(db.item_loot_template, "entry")) {
    for (const [item, p] of resolveLoot(rows)) {
        const recipe = recipes.get(item);
        if (!recipe || p <= 0) continue;
        recipe.sources.push({ type: "container", item: containerID, chance: p * 100 });
        usedContainers.set(containerID, itemNames.get(containerID) || ("#" + containerID));
    }
}

// --- 5a'. Cofres y objetos del mundo -----------------------------------------
// gameobject_template.data1 es el ID de botín para cofres (tipo 3) y bancos
// de pesca (tipo 25); su contenido está en gameobject_loot_template.
const objectLoot = groupBy(db.gameobject_loot_template, "entry");
const objectSpawns = groupBy(db.gameobject, "id");
const usedObjects = new Map();
for (const go of db.gameobject_template) {
    if ((go.type !== 3 && go.type !== 25) || !go.data1) continue;
    const rows = objectLoot.get(go.data1);
    if (!rows) continue;
    for (const [item, p] of resolveLoot(rows)) {
        const recipe = recipes.get(item);
        if (!recipe || p <= 0) continue;
        if (recipe.sources.some((s) => s.type === "object" && s.object === go.entry)) continue;
        // Plantillas de cofre sin ninguna aparición en el mundo: no se
        // pueden encontrar, así que no cuentan como origen.
        const spawns = objectSpawns.get(go.entry) || [];
        if (spawns.length === 0) continue;
        recipe.sources.push({ type: "object", object: go.entry, chance: p * 100 });
        usedObjects.set(go.entry, {
            name: go.name,
            spawnCount: spawns.length,
            spawns: clusterSpawns(spawns),
        });
    }
}

// --- 5b. Instructores -------------------------------------------------------
// npc_trainer (y las plantillas npc_trainer_template) dicen qué enseña cada
// instructor. Igual que con los objetos, el hechizo listado es el de
// "aprender"; su efecto 36 apunta al hechizo de fabricación.
// Las recetas que sólo enseña un instructor no tienen objeto: las guardamos
// con clave negativa (-hechizo) para distinguirlas de los itemID.
const trainerTemplates = groupBy(db.npc_trainer_template, "entry");
const recipeBySpell = new Map([...recipes.values()].map((r) => [r.spell, r]));
const addTrainerRow = (npc, row) => {
    const prof = PROFESSIONS[row.reqskill];
    const learn = spells.get(row.spell);
    if (!prof || !learn || learn.Effect1 !== 36) return;
    const craftID = learn.EffectTriggerSpell1;
    const craft = spells.get(craftID);
    if (!craft || craft.Effect1 === 47) return; // 47 = rango de profesión (Aprendiz, Oficial...)

    let recipe = recipeBySpell.get(craftID);
    if (!recipe) {
        recipe = {
            item: -craftID,
            name: craft.SpellName,
            spell: craftID,
            product: craft.Effect1 === 24 ? craft.EffectItemType1 : 0,
            prof,
            skill: row.reqskillvalue,
            bop: false,
            quality: 1,
            sources: [],
            trainer: true,
        };
        recipes.set(recipe.item, recipe);
        recipeBySpell.set(craftID, recipe);
    }
    if (recipe.sources.some((s) => s.type === "trainer" && s.npc === npc)) return;
    recipe.sources.push({ type: "trainer", npc, cost: row.spellcost });
    usedNpcs.add(npc);
};
for (const row of db.npc_trainer) addTrainerRow(row.entry, row);
for (const c of db.creature_template) {
    for (const row of trainerTemplates.get(c.TrainerTemplateId) || []) addTrainerRow(c.Entry, row);
}

// --- 6. Datos de los NPC usados ---------------------------------------------
const creatureTemplates = new Map(db.creature_template.map((c) => [c.Entry, c]));

// Facción de cada NPC, a partir de su plantilla de facción (FactionTemplate
// del cliente; la sacamos de AzerothCore porque CMaNGOS no la incluye).
// EnemyGroup es una máscara: 2 = hostil a la Alianza, 4 = hostil a la Horda.
// Devuelve "A" (sólo Alianza), "H" (sólo Horda) o null (ambas / neutral).
const factionTemplates = new Map(
    loadTables(path.join(__dirname, "cache", "factiontemplate_dbc.sql"), ["factiontemplate_dbc"])
        .factiontemplate_dbc.map((f) => [f.ID, f]));
function npcFaction(templateID) {
    const f = factionTemplates.get(templateID);
    if (!f) return null;
    const hostileToAlliance = (f.EnemyGroup & 2) !== 0;
    const hostileToHorde = (f.EnemyGroup & 4) !== 0;
    if (hostileToHorde && !hostileToAlliance) return "A";
    if (hostileToAlliance && !hostileToHorde) return "H";
    return null;
}
const spawnsByNpc = groupBy(db.creature, "id");
const npcs = new Map();
for (const id of usedNpcs) {
    const c = creatureTemplates.get(id);
    if (!c) continue;
    const spawns = clusterSpawns(spawnsByNpc.get(id) || []);
    npcs.set(id, {
        name: c.Name, minLevel: c.MinLevel, maxLevel: c.MaxLevel, rank: c.Rank,
        spawnCount: (spawnsByNpc.get(id) || []).length, spawns,
        faction: npcFaction(c.Faction),
    });
}

// --- 7. Escribir Lua --------------------------------------------------------
const luaStr = (s) => JSON.stringify(s); // las cadenas JSON son válidas en Lua
const num = (n) => Number.isInteger(n) ? String(n) : n.toFixed(2).replace(/\.?0+$/, "");

function sourceToLua(s) {
    switch (s.type) {
        case "drop": return `{ type = "drop", npc = ${s.npc}, chance = ${num(s.chance)} }`;
        case "world": return `{ type = "world", mobs = ${s.mobs}, minLevel = ${s.minLevel}, maxLevel = ${s.maxLevel}, chance = ${num(s.chance)} }`;
        case "vendor": return `{ type = "vendor", npc = ${s.npc}${s.limited ? ", limited = true" : ""} }`;
        case "quest": return `{ type = "quest", quest = ${s.quest} }`;
        case "trainer": return `{ type = "trainer", npc = ${s.npc}, cost = ${s.cost} }`;
        case "container": return `{ type = "container", item = ${s.item}, chance = ${num(s.chance)} }`;
        case "object": return `{ type = "object", object = ${s.object}, chance = ${num(s.chance)} }`;
    }
}

const kept = [...recipes.values()].filter((r) => r.sources.length > 0).sort((a, b) => a.item - b.item);
const lines = [];
lines.push("-- ARCHIVO GENERADO por tools/build-data.js. No editar a mano.");
lines.push("-- Datos: CMaNGOS Classic-DB (GPL v3), https://github.com/cmangos/classic-db");
lines.push("local ADDON_NAME, ns = ...");
lines.push("ns.Data = ns.Data or {}");
lines.push("");
lines.push("-- [itemID de la receta] = datos de la receta");
lines.push("ns.Data.recipes = {");
for (const r of kept) {
    lines.push(`    [${r.item}] = { -- ${r.name}`);
    lines.push(`        name = ${luaStr(r.name)}, spell = ${r.spell}, product = ${r.product}, prof = "${r.prof}", skill = ${r.skill}, quality = ${r.quality}, bop = ${r.bop},`);
    lines.push("        sources = {");
    for (const s of r.sources) lines.push("            " + sourceToLua(s) + ",");
    lines.push("        },");
    lines.push("    },");
}
lines.push("}");
lines.push("");
lines.push("-- [npcID] = { name, minLevel, maxLevel, rank, spawnCount, spawns = { {mapID, x, y}, ... } }");
lines.push("-- rank: 0 normal, 1 élite, 2 élite raro, 3 jefe, 4 raro");
lines.push("ns.Data.npcs = {");
for (const [id, n] of [...npcs].sort((a, b) => a[0] - b[0])) {
    const sp = n.spawns.map((s) => `{ ${s.join(", ")} }`).join(", ");
    lines.push(`    [${id}] = { name = ${luaStr(n.name)}, minLevel = ${n.minLevel}, maxLevel = ${n.maxLevel}, rank = ${n.rank}, spawnCount = ${n.spawnCount}${n.faction ? `, faction = "${n.faction}"` : ""}, spawns = { ${sp} } },`);
}
lines.push("}");
lines.push("");
lines.push("-- [questID] = { name, level, givers = { npcID que da la misión, ... } }");
lines.push("ns.Data.quests = {");
for (const [id, q] of [...usedQuests].sort((a, b) => a[0] - b[0])) {
    lines.push(`    [${id}] = { name = ${luaStr(q.name)}, level = ${q.level}${q.faction ? `, faction = "${q.faction}"` : ""}, givers = { ${q.givers.join(", ")} } },`);
}
lines.push("}");
lines.push("");
lines.push("-- [itemID del contenedor] = nombre en inglés (el juego da el traducido)");
lines.push("ns.Data.containers = {");
for (const [id, name] of [...usedContainers].sort((a, b) => a[0] - b[0])) {
    lines.push(`    [${id}] = ${luaStr(name)},`);
}
lines.push("}");
lines.push("");
lines.push("-- [gameobjectID] = { name, spawnCount, spawns = { {mapID, x, y}, ... } }  (cofres, bancos de pesca...)");
lines.push("ns.Data.objects = {");
for (const [id, o] of [...usedObjects].sort((a, b) => a[0] - b[0])) {
    const sp = o.spawns.map((s) => `{ ${s.join(", ")} }`).join(", ");
    lines.push(`    [${id}] = { name = ${luaStr(o.name)}, spawnCount = ${o.spawnCount}, spawns = { ${sp} } },`);
}
lines.push("}");
lines.push("");

fs.writeFileSync(OUT, lines.join("\n"), "utf8");

// Drops mundiales: por receta, lista plana { npc, %, npc, %, ... } ordenada
// por probabilidad y, a igualdad, por número de apariciones del mob (los
// más comunes primero, que son más fáciles de encontrar).
const OUT_WORLD = path.join(__dirname, "out", "WorldDrops.lua");
const spawnCount = (id) => (npcs.get(id) || {}).spawnCount || 0;
const wl = [];
wl.push("-- ARCHIVO GENERADO por tools/build-data.js. No editar a mano.");
wl.push("local ADDON_NAME, ns = ...");
wl.push("ns.Data = ns.Data or {}");
wl.push("-- [itemID de la receta] = { npcID, probabilidad, npcID, probabilidad, ... }");
wl.push("ns.Data.worldDrops = {");
for (const r of kept) {
    if (!r.worldChances) continue;
    const ids = [...r.worldChances.keys()].sort((a, b) =>
        (r.worldChances.get(b) - r.worldChances.get(a)) || (spawnCount(b) - spawnCount(a)));
    wl.push(`    [${r.item}] = { ${ids.map((id) => id + ", " + num(r.worldChances.get(id))).join(", ")} },`);
}
wl.push("}");
wl.push("");
fs.writeFileSync(OUT_WORLD, wl.join("\n"), "utf8");
console.log(`Escrito ${OUT_WORLD} (${(fs.statSync(OUT_WORLD).size / 1024).toFixed(0)} KB)`);

// --- Resumen ----------------------------------------------------------------
const count = (t) => kept.filter((r) => r.sources.some((s) => s.type === t)).length;
console.log(`Recetas con fuente: ${kept.length} (de ${recipes.size}; sin fuente conocida: ${recipes.size - kept.length})`);
console.log(`  drop de mobs concretos: ${count("drop")}, drop mundial: ${count("world")}, vendedor: ${count("vendor")}, misión: ${count("quest")}, contenedor: ${count("container")}, cofre: ${count("object")}, instructor: ${count("trainer")} (sólo instructor: ${kept.filter((r) => r.item < 0).length})`);
console.log(`  ligadas al recogerlas: ${kept.filter((r) => r.bop).length}`);
console.log(`NPCs: ${npcs.size}, misiones: ${usedQuests.size}`);
console.log(`Escrito ${OUT} (${(fs.statSync(OUT).size / 1024).toFixed(0)} KB)`);

// --- Traducciones -----------------------------------------------------------
// Nombres de NPC, cofres y misiones en el idioma del cliente, de AzerothCore
// (traducciones oficiales del juego). Un archivo por idioma, que sólo hace
// algo si el cliente está en ese idioma. Para que pesen poco: sólo lo que usa
// el addon y sólo cuando el nombre cambia respecto al inglés. El juego da ya
// traducidos los objetos (recetas y contenedores), así que esos no hacen falta.
// Requiere en tools/cache/ creature_template_locale.sql,
// gameobject_template_locale.sql y quest_template_locale.sql.
//
// archivo -> idiomas del cliente que lo cargan y de qué datos sale (por
// orden de preferencia: si falta en el primero, se usa el segundo).
const LOCALES = {
    deDE: { clients: ["deDE"], data: ["deDE"] },
    esES: { clients: ["esES", "esMX"], data: ["esES", "esMX"] },
    frFR: { clients: ["frFR"], data: ["frFR"] },
    koKR: { clients: ["koKR"], data: ["koKR"] },
    ruRU: { clients: ["ruRU"], data: ["ruRU"] },
    zhCN: { clients: ["zhCN"], data: ["zhCN", "zhTW"] },
    zhTW: { clients: ["zhTW"], data: ["zhTW", "zhCN"] },
};
// Devuelve { idioma: Map(id -> nombre) } con todos los idiomas de la tabla.
function loadLocale(table, idCol, nameCol) {
    const file = path.join(__dirname, "cache", table + ".sql");
    const byLocale = {};
    if (!fs.existsSync(file)) { console.log(`  (falta ${file}: sin traducciones)`); return byLocale; }
    for (const row of loadTables(file, [table])[table]) {
        const name = row[nameCol];
        if (!name) continue;
        (byLocale[row.locale] = byLocale[row.locale] || new Map()).set(row[idCol], name);
    }
    return byLocale;
}
console.log("Leyendo traducciones...");
const localeNames = {
    npc: loadLocale("creature_template_locale", "entry", "Name"),
    obj: loadLocale("gameobject_template_locale", "entry", "name"),
    quest: loadLocale("quest_template_locale", "ID", "Title"),
};
function localeTable(title, used, byLocale, dataLocales) {
    const out = [];
    for (const [id, rec] of [...used].sort((a, b) => a[0] - b[0])) {
        let name;
        for (const l of dataLocales) {
            name = byLocale[l] && byLocale[l].get(id);
            if (name) break;
        }
        if (name && name !== rec.name) out.push(`[${id}]=${luaStr(name)}`);
    }
    // Varias entradas por línea: menos bytes que una por línea.
    const lines = [`local ${title} = {`];
    for (let i = 0; i < out.length; i += 8) lines.push("    " + out.slice(i, i + 8).join(",") + ",");
    lines.push("}");
    return { lines, count: out.length };
}
// Instructores de la guía de rangos (D.trainers y D.rankSpecial en Data/ForeverDB.lua, que
// genera build-foreverdb.js): también sus nombres traducidos, aunque no
// enseñen recetas (recolección). Si aún no existe, sólo los de las recetas.
const localeNpcs = new Map(npcs);
{
    const fdbFile = path.join(__dirname, "..", "Data", "ForeverDB.lua");
    const text = fs.existsSync(fdbFile) ? fs.readFileSync(fdbFile, "utf8") : "";
    const start = text.indexOf("D.trainers = {");
    if (start >= 0) {
        const block = text.slice(start, text.indexOf("\n}", start));
        for (const m of block.matchAll(/\{ ([\d, ]+) \}/g)) {
            const v = m[1].split(", ").map(Number);
            for (let i = 0; i < v.length; i += 2) {
                const c = creatureTemplates.get(v[i]);
                if (c && !localeNpcs.has(v[i])) localeNpcs.set(v[i], { name: c.Name });
            }
        }
    }
    // Y quien vende los libros o da las misiones de rango (D.rankSpecial).
    const sp = text.indexOf("D.rankSpecial = {");
    if (sp >= 0) {
        for (const m of text.slice(sp, text.indexOf("\n}", sp)).matchAll(/npcs = \{ ([\d, ]+) \}/g)) {
            for (const id of m[1].split(", ").map(Number)) {
                const c = creatureTemplates.get(id);
                if (c && !localeNpcs.has(id)) localeNpcs.set(id, { name: c.Name });
            }
        }
    }
}
for (const [fileLocale, cfg] of Object.entries(LOCALES)) {
    const out = path.join(__dirname, "..", "Data", `Locale_${fileLocale}.lua`);
    const loc = [];
    loc.push("-- ARCHIVO GENERADO por tools/build-data.js. No editar a mano.");
    loc.push("-- Nombres traducidos: AzerothCore (AGPL v3), https://github.com/azerothcore/azerothcore-wotlk");
    loc.push(`-- Sólo se usa con el cliente en ${cfg.clients.join(" o ")}; sólo los nombres que cambian.`);
    loc.push("local ADDON_NAME, ns = ...");
    loc.push("local locale = GetLocale()");
    loc.push(`if ${cfg.clients.map((c) => `locale ~= "${c}"`).join(" and ")} then return end`);
    const tNpc = localeTable("npcNames", localeNpcs, localeNames.npc, cfg.data);
    const tObj = localeTable("objectNames", usedObjects, localeNames.obj, cfg.data);
    const tQuest = localeTable("questNames", usedQuests, localeNames.quest, cfg.data);
    loc.push(...tNpc.lines, ...tObj.lines, ...tQuest.lines, "");
    loc.push("-- Sustituir los nombres en inglés (las tablas, al ser locales, se liberan solas).");
    loc.push("local function apply(names, records)");
    loc.push("    for id, name in pairs(names) do");
    loc.push("        local r = records[id]");
    loc.push("        if r then r.name = name end");
    loc.push("    end");
    loc.push("end");
    loc.push("apply(npcNames, ns.Data.npcs)");
    loc.push("apply(objectNames, ns.Data.objects)");
    loc.push("apply(questNames, ns.Data.quests)");
    loc.push("");
    fs.writeFileSync(out, loc.join("\n"), "utf8");
    console.log(`${fileLocale}: ${tNpc.count}/${localeNpcs.size} NPC, ${tObj.count}/${usedObjects.size} cofres, ${tQuest.count}/${usedQuests.size} misiones (${(fs.statSync(out).size / 1024).toFixed(0)} KB)`);
}
