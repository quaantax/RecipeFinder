// Genera Data/ForeverDB.lua: todos los datos de recetas del addon.
//
// Fuente principal: la API de ForeverDB (https://foreverdb.net), con los
// datos de WoW Forever: recetas, nivel para aprenderlas, instructores y
// vendedores (con su posición), misiones y quién suelta cada receta.
// Datos GPL-3.0 con una condición: mostrar "Data from ForeverDB.net" con
// enlace a https://foreverdb.net donde se usen (ver README).
//
// QuestieDB (versión Forever, GPL-3.0) sólo pone lo que la API no tiene:
//   * dónde está cada mob o cofre que suelta una receta (y su nivel),
//   * quién da cada misión,
//   * las fuentes de recetas para las que ForeverDB aún no sabe ninguna.
//
// Uso:  node tools/build-foreverdb.js [--offline]
//   --offline  no pide nada a la API: sólo usa lo que ya está en caché
//              (tools/cache/foreverdb/api). Lo que falte queda por defecto.
// La clave de la API va en tools/cache/foreverdb/foreverdb-key.txt.
const fs = require("fs");
const path = require("path");
const fdb = require("./foreverdb.js");
const questie = require("./questie.js");
const places = require("./questie-places.js");

const OFFLINE = process.argv.includes("--offline");
// Carpeta AddOns del juego (ver tools/wow-path.js): ahí está QuestieDB.
const ADDONS = require("./wow-path.js").addonsDir();
const QTOC = path.join(ADDONS, "QuestieDB", "QuestieDB_Forever.toc");
if (!fs.existsSync(QTOC)) {
    console.error(`No encuentro QuestieDB en ${ADDONS}. Ejecuta antes "node tools/dev-link.js <carpeta AddOns>" o pon WOW_ADDONS.`);
    process.exit(1);
}
const OUT = path.join(__dirname, "..", "Data", "ForeverDB.lua");
// Probabilidades de Classic (CMaNGOS) para los drops que ForeverDB deja sin %.
// Salen de tools/build-data.js (que las escribe en tools/out/); si no están,
// se omiten.
const CLASSIC_RECIPES = path.join(__dirname, "out", "Recipes.lua");
// Reputación que pide cada receta (ForeverDB no la da): de la base de Classic
// (CMaNGOS) que descarga tools/build-data.js. Si no está, se omite.
const CLASSIC_DB = path.join(__dirname, "cache", "ClassicDB.sql");
const CLASSIC_WORLD = path.join(__dirname, "out", "WorldDrops.lua");

const WORLD_DROP_THRESHOLD = 20; // más mobs que esto: "botín del mundo"
const OBJECT_ID_BASE = 1000000000; // IDs inventados para cofres sin ID conocido

// Profesiones de ForeverDB -> claves del addon (las de recolección no tienen recetas).
const PROFESSIONS = {
    alchemy: "alchemy", blacksmithing: "blacksmithing", enchanting: "enchanting",
    engineering: "engineering", leatherworking: "leatherworking", tailoring: "tailoring",
    cooking: "cooking", "first-aid": "firstaid", fishing: "fishing",
};
// Profesiones de las que guardamos los instructores (guía de rangos): las de
// recetas y las de recolección.
const TRAINER_PROFESSIONS = { ...PROFESSIONS, mining: "mining", herbalism: "herbalism", skinning: "skinning" };
// Qué rango enseña cada instructor, y los rangos que son un libro o una
// misión: a mano, contrastado en guías de Forever y de Classic (ver el
// archivo). ForeverDB no lo dice y el título de los NPC engaña.
const TRAINER_RANKS = require("./trainer-ranks.js");

// Subclase de objeto "Receta" -> profesión (para las fuentes de Questie).
const SUBCLASS_PROF = {
    1: "leatherworking", 2: "tailoring", 3: "engineering", 4: "blacksmithing",
    5: "cooking", 6: "alchemy", 7: "firstaid", 8: "enchanting", 9: "fishing",
};

const q = questie.load(QTOC);
const { zoneSpawns } = places.load(path.dirname(QTOC));
const qCache = new Map();
const qget = (entity, id) => {
    const k = entity + id;
    if (!qCache.has(k)) qCache.set(k, (id && q.get(entity, id)) || null);
    return qCache.get(k);
};

// Respuesta de la API: de la caché o pidiéndola (salvo --offline).
async function api(route) {
    if (OFFLINE) {
        const file = path.join(fdb.CACHE, "api", route.replace(/^\//, "").replace(/[^a-zA-Z0-9=&_-]+/g, "_") + ".json");
        return fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, "utf8")) : null;
    }
    return fdb.get(route);
}
async function apiAll(route, pick) {
    const out = [];
    for (let offset = 0; ; offset += 100) {
        const page = await api(`${route}?limit=100&offset=${offset}`);
        if (!page) break;
        const items = pick(page.data) || [];
        out.push(...items);
        if (!page.meta || !page.meta.next || !items.length) break;
    }
    return out;
}

const side = (f) => (f === "Alliance" ? "A" : f === "Horde" ? "H" : null);

// --- NPCs, misiones y objetos que usan las recetas ---------------------------
const npcs = new Map();    // id -> registro del addon
const quests = new Map();
const objects = new Map();
const objectByName = new Map(); // nombre -> [ids]
let nextObjectID = OBJECT_ID_BASE;

// Capitales (uiMapID): un NPC "de ambas" facciones que está en una capital
// sólo lo puede usar en la práctica esa facción.
const CAPITAL_SIDE = { 1453: "A", 1455: "A", 1457: "A", 1454: "H", 1456: "H", 1458: "H" };

// Facción de un NPC de ForeverDB. Si dice "Both", miramos Questie (algunos
// sí son de una facción) y si está en una capital.
function npcSide(v, qn) {
    const s = side(v.faction);
    if (s) return s;
    const fr = qn && qn.friendlyToFaction;
    if (fr === "A" || fr === "H") return fr;
    return CAPITAL_SIDE[v.mapId] || null;
}

// NPC de ForeverDB (instructor o vendedor): su posición viene de ForeverDB.
function placedNpc(v) {
    let n = npcs.get(v.npcId);
    if (!n) {
        const qn = qget("Npc", v.npcId);
        n = { name: v.name, minLevel: qn ? qn.minLevel || 0 : 0, maxLevel: qn ? qn.maxLevel || qn.minLevel || 0 : 0,
            rank: qn ? qn.rank || 0 : 0, spawnCount: 0, faction: npcSide(v, qn), zspawns: [] };
        if (/^NPC \d+$/.test(n.name) && qn && qn.name) n.name = qn.name;
        npcs.set(v.npcId, n);
    } else if (!n.faction) {
        n.faction = npcSide(v, qget("Npc", v.npcId)); // ya estaba (p. ej. como quien da una misión)
    }
    if (v.mapId && v.x != null && v.y != null) {
        const z = n.zspawns;
        let dup = false;
        for (let i = 0; i < z.length; i += 3) if (z[i] === v.mapId && z[i + 1] === v.x && z[i + 2] === v.y) dup = true;
        if (!dup) { z.push(v.mapId, v.x, v.y); n.spawnCount++; }
    }
    return v.npcId;
}

// NPC sin posición en ForeverDB (mobs, quien da misiones): posición de Questie.
function questieNpc(id, fallbackName) {
    if (npcs.has(id)) return id;
    const qn = qget("Npc", id);
    let name = fallbackName;
    if ((!name || /^NPC \d+$/.test(name)) && qn && qn.name) name = qn.name;
    const n = { name: name || "NPC " + id, minLevel: 0, maxLevel: 0, rank: 0, spawnCount: 0, faction: null, zspawns: [] };
    if (qn) {
        const p = zoneSpawns(qn.spawns, qn.zoneID);
        Object.assign(n, { minLevel: qn.minLevel || 0, maxLevel: qn.maxLevel || qn.minLevel || 0, rank: qn.rank || 0,
            spawnCount: p.count, zspawns: p.zspawns, dungeon: p.dungeonName });
        const fr = qn.friendlyToFaction;
        if (fr === "A" || fr === "H") n.faction = fr;
    }
    npcs.set(id, n);
    return id;
}

function questieObject(id) {
    if (objects.has(id)) return id;
    const o = qget("Object", id);
    if (!o) return null;
    const p = zoneSpawns(o.spawns, o.zoneID);
    objects.set(id, { name: o.name, spawnCount: p.count, zspawns: p.zspawns, dungeon: p.dungeonName });
    return id;
}

// Cofres de ForeverDB: sólo traen el nombre. Buscamos en Questie los objetos
// con ese nombre ("Solid Chest" son varios); si no hay, uno sin posición.
function objectsNamed(name) {
    if (objectByName.size === 0) {
        for (const id of q.ids("Object")) {
            const o = qget("Object", id);
            if (!o || !o.name) continue;
            if (!objectByName.has(o.name)) objectByName.set(o.name, []);
            objectByName.get(o.name).push(id);
        }
    }
    const ids = (objectByName.get(name) || []).map(questieObject).filter((id) => id != null);
    if (ids.length) return ids;
    const id = nextObjectID++;
    objects.set(id, { name, spawnCount: 0, zspawns: [] });
    objectByName.set(name, [id]);
    return [id];
}

function raceFaction(races) {
    races = Number(races || 0) % 2 ** 32;
    const alliance = Math.floor(races) & 77, horde = Math.floor(races) & 178;
    if (alliance && !horde) return "A";
    if (horde && !alliance) return "H";
    return null;
}

function addQuest(id, fdbQuest) {
    if (!quests.has(id)) {
        const qq = qget("Quest", id);
        const givers = qq ? ((qq.startedBy || [])[0] || []).filter((n) => qget("Npc", n)) : [];
        givers.forEach((n) => questieNpc(n));
        quests.set(id, {
            name: (fdbQuest && fdbQuest.name) || (qq && qq.name) || "#" + id,
            level: qq ? qq.questLevel || qq.requiredLevel || 0 : 0,
            faction: (fdbQuest && side(fdbQuest.faction)) || (qq ? raceFaction(qq.requiredRaces) : null),
            givers,
        });
    }
    return id;
}

// --- Fuentes de una receta -----------------------------------------------------
function bothSides(list) {
    const seen = new Set(), out = [];
    for (const v of [...((list || {}).alliance || []), ...((list || {}).horde || [])]) {
        if (!v.npcId || seen.has(v.npcId)) continue;
        seen.add(v.npcId);
        out.push(v);
    }
    return out;
}

// Nombre de mob -> npcID, de los drops de ForeverDB (para los jefes de las
// mazmorras, que la API da sólo por nombre).
const npcByName = new Map();

// Mazmorras: Questie y ForeverDB a veces las llaman distinto.
const DUNGEON_ALIASES = {
    "the stockade": "stormwind stockade",
    "the temple of atal'hakkar": "sunken temple",
    "temple of ahn'qiraj": "ahn'qiraj temple",
};
function dungeonKey(name) {
    const k = (name || "").toLowerCase();
    return (DUNGEON_ALIASES[k] || k).replace(/^the /, "");
}

// npcID de un jefe por su nombre: el de los drops de ForeverDB o, si no, el
// NPC de Questie con ese nombre que esté en esa mazmorra.
let questieNpcsByName;
function bossNpc(name, dungeon) {
    if (npcByName.has(name)) return npcByName.get(name);
    if (!questieNpcsByName) {
        questieNpcsByName = new Map();
        for (const id of q.ids("Npc")) {
            const n = qget("Npc", id);
            if (!n || !n.name) continue;
            if (!questieNpcsByName.has(n.name)) questieNpcsByName.set(n.name, []);
            questieNpcsByName.get(n.name).push(id);
        }
    }
    const ids = questieNpcsByName.get(name) || [];
    let best = null, bestScore = -1;
    for (const id of ids) {
        const n = qget("Npc", id);
        const p = zoneSpawns(n.spawns, n.zoneID);
        const score = (p.dungeonName && dungeonKey(p.dungeonName) === dungeonKey(dungeon) ? 4 : 0)
            + (p.dungeonName ? 2 : 0) + ((n.rank || 0) > 0 ? 1 : 0);
        if (score > bestScore) { best = id; bestScore = score; }
    }
    return best;
}

// Devuelve { sources, worldDrops } con las fuentes de ForeverDB.
function fdbSources(s) {
    const sources = [];
    let worldDrops = null;
    for (const t of bothSides(s.trainers)) {
        sources.push({ type: "trainer", npc: placedNpc(t), cost: s.trainerCost || 0 });
    }
    for (const v of bothSides(s.vendors)) {
        sources.push({ type: "vendor", npc: placedNpc(v), limited: !!v.limitedStock, price: v.price || 0,
            costs: (v.costs || []).filter((x) => x.id && x.amount).map((x) => [x.type === "item" ? "item" : "currency", x.id, x.amount]) });
    }
    for (const qq of s.quests || []) {
        if (qq.questId) sources.push({ type: "quest", quest: addQuest(qq.questId, qq) });
    }
    const drops = (s.drops || []).filter((d) => d.kind === "drop" && d.npcId);
    for (const d of drops) if (d.from && !/^NPC \d+$/.test(d.from) && !npcByName.has(d.from)) npcByName.set(d.from, d.npcId);
    const world = (s.drops || []).find((d) => d.kind === "world drop");
    if (world || drops.length > WORLD_DROP_THRESHOLD) {
        const levels = drops.map((d) => qget("Npc", d.npcId)).filter(Boolean);
        const lv = world && world.creatureLevels;
        const chances = drops.map((d) => d.chancePercent || 0);
        // Botín del mundo de ForeverDB: cualquier mob de esos niveles (no dice
        // cuántos): mobs = 0. Los mobs que lista van aparte, en worldDrops.
        sources.push({ type: "world", mobs: world ? 0 : drops.length,
            minLevel: lv ? lv[0] : Math.min(...levels.map((n) => n.minLevel || 1), 60),
            maxLevel: lv ? lv[1] : Math.max(...levels.map((n) => n.maxLevel || n.minLevel || 1), 1),
            chance: world ? 0 : Math.max(0, ...chances) });
        worldDrops = drops
            .map((d) => [questieNpc(d.npcId, d.from), d.chancePercent || 0])
            .sort((a, b) => b[1] - a[1]);
    } else {
        for (const d of drops) sources.push({ type: "drop", npc: questieNpc(d.npcId, d.from), chance: d.chancePercent || 0 });
    }
    for (const d of s.drops || []) {
        if (d.kind !== "object" || !d.from || d.from === "an object") continue;
        for (const id of objectsNamed(d.from)) sources.push({ type: "object", object: id, chance: d.chancePercent || 0 });
    }
    return { sources, worldDrops };
}

// Fuentes de Questie para recetas sin ninguna en ForeverDB.
const containers = new Map();
function questieSources(itemID) {
    const it = qget("Item", itemID);
    const sources = [];
    let worldDrops = null;
    if (!it) return { sources, worldDrops };
    const drops = (it.npcDrops || []).filter((n) => qget("Npc", n));
    if (drops.length > WORLD_DROP_THRESHOLD) {
        const levels = drops.map((n) => qget("Npc", n));
        sources.push({ type: "world", mobs: drops.length,
            minLevel: Math.min(...levels.map((n) => n.minLevel || 1)),
            maxLevel: Math.max(...levels.map((n) => n.maxLevel || n.minLevel || 1)), chance: 0 });
        worldDrops = drops.map((n) => [questieNpc(n), 0]);
    } else {
        for (const n of drops) sources.push({ type: "drop", npc: questieNpc(n), chance: 0 });
    }
    for (const n of it.vendors || []) if (qget("Npc", n)) sources.push({ type: "vendor", npc: questieNpc(n), limited: false });
    for (const id of it.questRewards || []) if (qget("Quest", id)) sources.push({ type: "quest", quest: addQuest(id) });
    for (const c of it.itemDrops || []) {
        const ci = qget("Item", c);
        containers.set(c, (ci && ci.name) || "#" + c);
        sources.push({ type: "container", item: c, chance: 0 });
    }
    for (const o of it.objectDrops || []) {
        const id = questieObject(o);
        if (id != null) sources.push({ type: "object", object: id, chance: 0 });
    }
    return { sources, worldDrops };
}

// --- Principal -------------------------------------------------------------------
(async () => {
    const recipes = new Map();
    const worldDrops = new Map();
    const stats = { fdb: 0, questie: 0, unknown: 0, auto: 0, skipped: 0, itemsMissing: 0 };
    let build = "?";

    for (const [slug, prof] of Object.entries(PROFESSIONS)) {
        const list = await apiAll("/professions/" + slug, (d) => d.recipes);
        if (!list.length) throw new Error(`Sin datos de ${slug}: ¿falta la clave o la caché?`);
        for (const r of list) {
            const lf = r.learnedFrom;
            const s = lf.sources;
            const ways = s.ways || [];
            const notInClient = new Set([...(lf.recipeItemsNotInClient || []), ...(s.recipeItemsNotInClient || [])]);
            const items = (lf.recipeItems || []).filter((it) => !notInClient.has(it.itemId));
            // Se aprenden solas al subir la profesión: no hace falta buscarlas.
            if (ways.length && ways.every((w) => w === "auto")) { stats.auto++; continue; }
            if (!ways.length && !items.length) { stats.skipped++; continue; }

            const base = {
                spell: r.spellId || 0,
                product: (r.makes && r.makes.itemId) || 0,
                prof,
                skill: s.learnAtSkill || (r.skill && r.skill.orange) || 0,
                // Colores de dificultad: naranja desde, amarillo, verde y gris.
                colors: r.skill && r.skill.yellow != null && r.skill.grey != null
                    ? [r.skill.orange || 0, r.skill.yellow, r.skill.green || r.skill.yellow, r.skill.grey] : null,
            };
            if (!items.length) {
                // Sólo de instructor: la clave es -hechizo.
                const { sources } = fdbSources(s);
                recipes.set(-base.spell, { ...base, name: r.name, quality: 1, bop: false, sources });
                stats.fdb++;
                continue;
            }
            for (const it of items) {
                if (recipes.has(it.itemId)) continue;
                let { sources, worldDrops: wd } = fdbSources(s);
                if (sources.length) stats.fdb++;
                else {
                    ({ sources, worldDrops: wd } = questieSources(it.itemId));
                    stats[sources.length ? "questie" : "unknown"]++;
                }
                const info = await api("/items/" + it.itemId);
                if (info) build = (info.meta && info.meta.build) || build;
                else stats.itemsMissing++;
                const d = info && info.data;
                recipes.set(it.itemId, {
                    ...base, name: it.name,
                    quality: d && d.qualityId != null ? d.qualityId : 1,
                    bop: !!(d && d.bonding && /pick/i.test(d.bonding)),
                    sources,
                });
                if (wd) worldDrops.set(it.itemId, wd);
            }
        }
    }

    // --- Origen de cada % ------------------------------------------------------------
    // origin: "forever" (medido en Forever, con kills = muertes contadas),
    // "classic" (dato de Classic, puede cambiar en Forever) o "fdb" (de
    // ForeverDB sin saber cómo se obtuvo). La lista de recetas de ForeverDB
    // no lo dice: si su % es igual que el de CMaNGOS, es el de Classic.
    // "npc:objeto de receta" y "o<objeto>:objeto de receta" -> % en Classic.
    const classic = new Map();
    if (fs.existsSync(CLASSIC_RECIPES) && fs.existsSync(CLASSIC_WORLD)) {
        let item;
        for (const line of fs.readFileSync(CLASSIC_RECIPES, "utf8").split("\n")) {
            const m = line.match(/^    \[(-?\d+)\] = \{/);
            if (m) { item = +m[1]; continue; }
            for (const d of line.matchAll(/type = "drop", npc = (\d+), chance = ([\d.]+)/g)) {
                if (+d[2] > 0) classic.set(d[1] + ":" + item, +d[2]);
            }
            for (const d of line.matchAll(/type = "object", object = (\d+), chance = ([\d.]+)/g)) {
                if (+d[2] > 0) classic.set("o" + d[1] + ":" + item, +d[2]);
            }
        }
        for (const m of fs.readFileSync(CLASSIC_WORLD, "utf8").matchAll(/^    \[(\d+)\] = \{ (.*) \},$/gm)) {
            const v = m[2].split(", ").map(Number);
            for (let i = 0; i < v.length; i += 2) if (v[i + 1] > 0) classic.set(v[i] + ":" + m[1], v[i + 1]);
        }
    } else {
        console.log("Sin probabilidades de Classic: ejecuta antes node tools/build-data.js");
    }
    const sameAsClassic = (key, chance) => classic.has(key) && Math.abs(classic.get(key) - chance) < 0.0051;
    for (const [id, recipe] of recipes) {
        for (const s of recipe.sources) {
            if (!(s.chance > 0)) continue;
            if (s.type === "drop") s.origin = sameAsClassic(s.npc + ":" + id, s.chance) ? "classic" : "fdb";
            else if (s.type === "object") s.origin = sameAsClassic("o" + s.object + ":" + id, s.chance) ? "classic" : "fdb";
        }
        for (const e of worldDrops.get(id) || []) {
            if (e[1] > 0) e[2] = sameAsClassic(e[0] + ":" + id, e[1]) ? "classic" : "fdb";
        }
    }

    // --- Botín de los jefes de mazmorra --------------------------------------------
    // La API de mazmorras da, por jefe, la probabilidad medida en Forever
    // (dropChancePercent, sobre dropChanceKills muertes) y si no, la de Classic.
    // La de Forever manda; la de Classic sólo rellena los drops sin %. Si el
    // jefe no estaba como fuente de la receta, se añade.
    const bossStats = { measured: 0, classic: 0, added: 0, noNpc: new Set() };
    for (const dg of await apiAll("/dungeons", (x) => x)) {
        const full = await api(`/dungeons/${dg.id}?loot=full`);
        for (const b of (full && full.data && full.data.bosses) || []) {
            for (const l of b.loot || []) {
                const recipe = recipes.get(l.itemId);
                if (!recipe) continue;
                const measured = l.dropChancePercent > 0 ? l.dropChancePercent : 0;
                const classicBoss = l.classicDropChancePercent > 0 ? l.classicDropChancePercent : 0;
                const kills = l.dropChanceKills || 0;
                const npc = bossNpc(b.name, dg.name);
                if (!npc) { bossStats.noNpc.add(b.name); continue; }
                // Devuelve [%, origen, muertes] nuevos, o null si no cambia.
                const better = (old) => {
                    if (measured) return [measured, "forever", kills];
                    if (!(old > 0) && classicBoss) return [classicBoss, "classic", 0];
                    return null;
                };
                let found = false;
                for (const s of recipe.sources) {
                    if (s.type === "drop" && s.npc === npc) {
                        found = true;
                        const n = better(s.chance);
                        if (n) { bossStats[n[1] === "forever" ? "measured" : "classic"]++; [s.chance, s.origin, s.kills] = n; }
                    }
                }
                for (const e of worldDrops.get(l.itemId) || []) {
                    if (e[0] === npc) {
                        found = true;
                        const n = better(e[1]);
                        if (n) { bossStats[n[1] === "forever" ? "measured" : "classic"]++; [e[1], e[2], e[3]] = n; }
                    }
                }
                if (!found) {
                    const n = better(0) || [0, undefined, 0];
                    recipe.sources.push({ type: "drop", npc: questieNpc(npc, b.name), chance: n[0], origin: n[1], kills: n[2] });
                    bossStats.added++;
                }
            }
        }
    }

    // --- Probabilidades de Classic (CMaNGOS) donde no hay ninguna --------------
    let classicFilled = 0;
    for (const [id, recipe] of recipes) {
        for (const s of recipe.sources) {
            if (s.type === "drop" && !(s.chance > 0) && classic.has(s.npc + ":" + id)) {
                s.chance = classic.get(s.npc + ":" + id);
                s.origin = "classic";
                classicFilled++;
            }
        }
        const list = worldDrops.get(id);
        if (!list) continue;
        for (const e of list) {
            if (!(e[1] > 0) && classic.has(e[0] + ":" + id)) { e[1] = classic.get(e[0] + ":" + id); e[2] = "classic"; classicFilled++; }
        }
        // "N mobs distintos (hasta X%)": la mayor de la lista.
        for (const s of recipe.sources) {
            if (s.type === "world" && s.mobs > 0) s.chance = Math.max(s.chance || 0, ...list.map((e) => e[1]));
        }
    }

    for (const list of worldDrops.values()) list.sort((a, b) => b[1] - a[1]);

    // --- Bandas que aún no están en Forever ---------------------------------------
    // ForeverDB trae el botín de las bandas de Classic aunque no estén abiertas.
    // Se quitan como fuente; las recetas que sólo salían de ahí desaparecen.
    // Al abrir una banda, quitarla de esta lista y regenerar.
    const CLOSED_RAIDS = new Set(["molten core", "blackwing lair", "zul'gurub",
        "ruins of ahn'qiraj", "temple of ahn'qiraj", "naxxramas"]);
    const closedNpc = (id) => {
        const n = npcs.get(id);
        return !!(n && n.dungeon && CLOSED_RAIDS.has(n.dungeon.toLowerCase()));
    };
    const closedStats = { sources: 0, recipes: [] };
    for (const [id, list] of worldDrops) {
        const kept = list.filter((e) => !closedNpc(e[0]));
        closedStats.sources += list.length - kept.length;
        if (kept.length) worldDrops.set(id, kept); else worldDrops.delete(id);
    }
    for (const [id, recipe] of recipes) {
        const before = recipe.sources.length;
        recipe.sources = recipe.sources.filter((s) => !(s.type === "drop" && closedNpc(s.npc)));
        // "N mobs distintos": contar sólo los que quedan (y quitarla si no queda
        // ninguno; mobs = 0 querría decir "cualquier mob").
        recipe.sources = recipe.sources.filter((s) => {
            if (s.type !== "world" || !(s.mobs > 0)) return true;
            const list = worldDrops.get(id) || [];
            s.mobs = list.length;
            s.chance = Math.max(0, ...list.map((e) => e[1]));
            return list.length > 0;
        });
        closedStats.sources += before - recipe.sources.length;
        if (!recipe.sources.length && before) { recipes.delete(id); worldDrops.delete(id); closedStats.recipes.push(recipe.name); }
    }
    console.log(`Bandas cerradas: ${closedStats.sources} fuentes quitadas; recetas quitadas (${closedStats.recipes.length}): ${closedStats.recipes.join(", ")}`);

    // --- Instructores de cada profesión (guía de rangos) -------------------------
    // Los instructores salen de ForeverDB (primera página de /professions/<slug>)
    // y su rango de tools/trainer-ranks.js, por nombre. Los de la tabla que
    // ForeverDB no tiene (Annora, en Uldaman, o los nuevos de Forever) se
    // buscan en los NPC ya conocidos y en QuestieDB.
    const SIDE = { alliance: "Alliance", horde: "Horde" };
    const knownByName = new Map(); // nombre -> id (NPC ya en los datos)
    for (const [id, n] of npcs) if (!knownByName.has(n.name)) knownByName.set(n.name, id);
    const unresolved = [];
    // NPC por nombre: el que tiene posición, si hay varios en QuestieDB.
    function npcNamed(name) {
        if (knownByName.has(name)) return knownByName.get(name);
        bossNpc("", ""); // (crea el índice de nombres de QuestieDB)
        const ids = (questieNpcsByName.get(name) || []).slice().sort((x, y) => {
            const px = zoneSpawns(qget("Npc", x).spawns, qget("Npc", x).zoneID);
            const py = zoneSpawns(qget("Npc", y).spawns, qget("Npc", y).zoneID);
            return (py.count > 0) - (px.count > 0) || x - y;
        });
        if (!ids.length) return null;
        const id = questieNpc(ids[0], name);
        knownByName.set(name, id);
        return id;
    }
    const profTrainers = new Map(); // prof -> [[npcID, rango], ...]
    const notOnList = [];
    for (const [slug, prof] of Object.entries(TRAINER_PROFESSIONS)) {
        const page = await api(`/professions/${slug}?limit=100&offset=0`);
        const fdbByName = new Map();
        for (const t of (page && page.data && page.data.trainers) || []) {
            if (t.npcId) fdbByName.set(t.name, t);
        }
        const rankOf = new Map();
        for (const [rank, names] of Object.entries(TRAINER_RANKS.ranks[prof] || {})) {
            for (const name of names) rankOf.set(name, Number(rank));
        }
        const list = [], seen = new Set();
        for (const [name, rank] of rankOf) {
            const t = fdbByName.get(name);
            const id = t ? placedNpc({ ...t, faction: SIDE[t.side] || "Both" }) : npcNamed(name);
            if (!id) { unresolved.push(prof + ": " + name); continue; }
            if (!seen.has(id)) { seen.add(id); list.push([id, rank]); }
        }
        // De ForeverDB pero no en la tabla: rango desconocido (se listan aparte).
        const exclude = new Set(TRAINER_RANKS.exclude);
        for (const [name, t] of fdbByName) {
            if (rankOf.has(name) || exclude.has(name)) continue;
            const id = placedNpc({ ...t, faction: SIDE[t.side] || "Both" });
            if (!seen.has(id)) { seen.add(id); list.push([id, 0]); notOnList.push(prof + ": " + name + " (" + id + ")"); }
        }
        list.sort((x, y) => y[1] - x[1] || x[0] - y[0]);
        profTrainers.set(prof, list);
    }
    // Posiciones a mano (p. ej. Annora, dentro de Uldaman).
    for (const [name, place] of Object.entries(TRAINER_RANKS.places)) {
        const id = knownByName.get(name) || npcNamed(name);
        const n = id && npcs.get(id);
        if (!n) { unresolved.push("posición: " + name); continue; }
        n.zspawns = place.zspawns.slice();
        n.spawnCount = Math.max(1, n.spawnCount || 0);
        if (place.dungeon) n.dungeon = place.dungeon;
    }
    // Avisos de instructores concretos.
    const trainerNotes = new Map();
    for (const [name, key] of Object.entries(TRAINER_RANKS.notes)) {
        const id = knownByName.get(name) || npcNamed(name);
        if (id) trainerNotes.set(id, key); else unresolved.push("nota: " + name);
    }
    // Rangos que son un libro o una misión (cocina, pesca, primeros auxilios).
    let questsByName;
    const rankSpecial = new Map(); // prof -> [[rango, { item, quests, npcs }], ...]
    for (const [prof, ranks] of Object.entries(TRAINER_RANKS.special)) {
        const out = [];
        for (const [rank, sp] of Object.entries(ranks)) {
            const entry = { npcs: [] };
            if (sp.item) { entry.item = sp.item; entry.itemName = sp.itemName; }
            if (sp.spots) entry.spots = sp.spots;
            if (sp.quest) {
                if (!questsByName) {
                    questsByName = new Map();
                    for (const id of q.ids("Quest")) {
                        const qq = qget("Quest", id);
                        if (qq && qq.name) questsByName.set(qq.name, [...(questsByName.get(qq.name) || []), id]);
                    }
                }
                entry.quests = (questsByName.get(sp.quest) || []).map((id) => addQuest(id));
                if (!entry.quests.length) unresolved.push(prof + ": misión " + sp.quest);
            }
            for (const name of sp.npcs) {
                const id = npcNamed(name);
                if (id) entry.npcs.push(id); else unresolved.push(prof + ": " + name);
            }
            out.push([Number(rank), entry]);
        }
        rankSpecial.set(prof, out);
    }

    // Reputación que piden las recetas (Classic): facción y rango (4 amistoso,
    // 5 honorable, 6 reverenciado, 7 exaltado).
    if (fs.existsSync(CLASSIC_DB)) {
        const { loadTables } = require("./sqldump.js");
        let n = 0;
        for (const it of loadTables(CLASSIC_DB, ["item_template"]).item_template) {
            const r = it.RequiredReputationFaction > 0 && recipes.get(it.entry);
            if (r) { r.rep = [it.RequiredReputationFaction, it.RequiredReputationRank]; n++; }
        }
        console.log(`Recetas con reputación (Classic): ${n}`);
    } else {
        console.log("Sin " + CLASSIC_DB + ": sin requisitos de reputación.");
    }

    // --- Escribir Lua -------------------------------------------------------------
    const str = (s) => JSON.stringify(s);
    const num = (n) => String(Math.round(n * 1000) / 1000);
    // Origen del %: classic = true (dato de Classic) o kills = N (medido en
    // Forever en N muertes). Sin nada: de ForeverDB, sin más detalle.
    const originLua = (s) => !(s.chance > 0) ? ""
        : s.origin === "classic" ? ", classic = true"
        : s.origin === "forever" && s.kills ? `, kills = ${s.kills}` : "";
    const srcLua = (s) => {
        switch (s.type) {
            case "trainer": return `{ type = "trainer", npc = ${s.npc}, cost = ${s.cost} }`;
            case "vendor": return `{ type = "vendor", npc = ${s.npc}${s.limited ? ", limited = true" : ""}${s.price ? `, price = ${s.price}` : ""}${
                s.costs && s.costs.length ? `, costs = { ${s.costs.map(([k, id, n]) => `"${k}", ${id}, ${n}`).join(", ")} }` : ""} }`;
            case "quest": return `{ type = "quest", quest = ${s.quest} }`;
            case "drop": return `{ type = "drop", npc = ${s.npc}, chance = ${num(s.chance)}${originLua(s)} }`;
            case "object": return `{ type = "object", object = ${s.object}, chance = ${num(s.chance)}${originLua(s)} }`;
            case "container": return `{ type = "container", item = ${s.item}, chance = ${num(s.chance)} }`;
            case "world": return `{ type = "world", mobs = ${s.mobs}, minLevel = ${s.minLevel}, maxLevel = ${s.maxLevel}, chance = ${num(s.chance)} }`;
        }
        throw new Error("Tipo de fuente desconocido: " + s.type);
    };
    // Mazmorras: nombre en inglés (de Questie) y, si ForeverDB la tiene con ese
    // nombre, su ID de instancia: con él el juego da el nombre traducido.
    const instanceByName = new Map();
    for (const d of await apiAll("/dungeons", (x) => x)) {
        const k = dungeonKey(d.name || "");
        if (k && !instanceByName.has(k)) instanceByName.set(k, d.id);
    }
    const dungeonsMissing = new Set();
    const dungeonLua = (d) => {
        if (d === undefined) return "";
        const instance = instanceByName.get(dungeonKey(d));
        if (!instance) dungeonsMissing.add(d);
        return `, dungeon = ${str(d)}${instance ? `, instance = ${instance}` : ""}`;
    };
    const sorted = (m) => [...m].sort((a, b) => a[0] - b[0]);

    const L = [];
    L.push("-- ARCHIVO GENERADO por tools/build-foreverdb.js. No editar a mano.");
    L.push(`-- Data from ForeverDB.net (https://foreverdb.net), build ${build}. GPL-3.0; reuse requires this credit.`);
    L.push("-- Positions of mobs and chests, and quest givers: QuestieDB (GPL-3.0), https://github.com/Questie/QuestieDB");
    L.push("-- Posiciones en zspawns = { uiMapID, x, y, ... } (x, y en % del mapa de la zona).");
    L.push("-- dungeon = mazmorra donde está (nombre en inglés); zspawns es entonces su entrada.");
    L.push("-- instance = ID de instancia de la mazmorra (el juego da su nombre traducido).");
    L.push("local ADDON_NAME, ns = ...");
    L.push("ns.Data = ns.Data or {}");
    L.push("local D = ns.Data");
    L.push(`D.source = { name = "ForeverDB.net", url = "https://foreverdb.net", build = ${str(build)} }`);
    L.push("");
    L.push("-- [itemID de la receta, o -hechizo si sólo la enseña un instructor] = receta");
    L.push("D.recipes = {");
    for (const [id, r] of sorted(recipes)) {
        L.push(`    [${id}] = { name = ${str(r.name)}, spell = ${r.spell}, product = ${r.product}, prof = "${r.prof}", skill = ${r.skill}, quality = ${r.quality}, bop = ${r.bop},`);
        const colorsLua = r.colors ? `colors = { ${r.colors.join(", ")} }, ` : "";
        const repLua = r.rep ? `rep = ${r.rep[0]}, repRank = ${r.rep[1]}, ` : "";
        L.push(`        ${colorsLua}${repLua}sources = { ${r.sources.map(srcLua).join(", ")} } },`);
    }
    L.push("}");
    L.push("");
    L.push("-- [itemID de la receta] = { npcID, probabilidad, npcID, probabilidad, ... }");
    L.push("-- Probabilidad negativa: es la de Classic (puede ser distinta en Forever).");
    L.push("D.worldDrops = {");
    for (const [id, list] of sorted(worldDrops)) L.push(`    [${id}] = { ${list.map(([n, ch, origin]) => n + ", " + num(origin === "classic" && ch > 0 ? -ch : ch)).join(", ")} },`);
    L.push("}");
    L.push("");
    L.push("-- [npcID] = { name, minLevel, maxLevel, rank, spawnCount, faction, spawns, zspawns, dungeon }");
    L.push("-- rank: 0 normal, 1 élite, 2 élite raro, 3 jefe, 4 raro");
    L.push("D.npcs = {");
    for (const [id, n] of sorted(npcs)) {
        L.push(`    [${id}] = { name = ${str(n.name)}, minLevel = ${n.minLevel}, maxLevel = ${n.maxLevel}, rank = ${n.rank}, spawnCount = ${n.spawnCount}${n.faction ? `, faction = "${n.faction}"` : ""}, spawns = {}, zspawns = { ${n.zspawns.join(", ")} }${dungeonLua(n.dungeon)} },`);
    }
    L.push("}");
    L.push("");
    L.push("-- [questID] = { name, level, faction, givers = { npcID, ... } }");
    L.push("D.quests = {");
    for (const [id, qq] of sorted(quests)) {
        L.push(`    [${id}] = { name = ${str(qq.name)}, level = ${qq.level}${qq.faction ? `, faction = "${qq.faction}"` : ""}, givers = { ${qq.givers.join(", ")} } },`);
    }
    L.push("}");
    L.push("");
    L.push("-- [itemID del contenedor] = nombre en inglés (el juego da el traducido)");
    L.push("D.containers = {");
    for (const [id, name] of sorted(containers)) L.push(`    [${id}] = ${str(name)},`);
    L.push("}");
    L.push("");
    L.push(`-- [gameobjectID] = { name, spawnCount, spawns, zspawns, dungeon } (cofres). IDs desde ${OBJECT_ID_BASE}: sin ID conocido.`);
    L.push("D.objects = {");
    for (const [id, o] of sorted(objects)) {
        L.push(`    [${id}] = { name = ${str(o.name)}, spawnCount = ${o.spawnCount}, spawns = {}, zspawns = { ${o.zspawns.join(", ")} }${dungeonLua(o.dungeon)} },`);
    }
    L.push("}");
    L.push("");
    L.push("-- [profesión] = { npcID, rango, npcID, rango, ... }: sus instructores. Rango:");
    L.push("-- 1 aprendiz, 2 oficial, 3 experto, 4 artesano (el más alto que enseña, de tools/trainer-ranks.js); 0 = no se sabe.");
    L.push("D.trainers = {");
    for (const [prof, list] of profTrainers) L.push(`    ${prof} = { ${list.map(([id, r]) => id + ", " + r).join(", ")} },`);
    L.push("}");
    L.push("");
    L.push("-- [npcID] = clave del aviso de ese instructor (L.NOTE_<clave>)");
    L.push("D.trainerNotes = {");
    for (const [id, key] of [...trainerNotes].sort((x, y) => x[0] - y[0])) L.push(`    [${id}] = "${key}",`);
    L.push("}");
    L.push("");
    L.push("-- [profesión] = { [rango] = { item = libro, itemName, quests = { misiones }, spots = { pez, nombre, uiMapID, x, y, ... }, npcs = { quién lo vende o la da } } }");
    L.push("-- Rangos que no enseña un instructor.");
    L.push("D.rankSpecial = {");
    for (const [prof, list] of rankSpecial) {
        const parts = list.map(([rank, e]) => `[${rank}] = { ${e.item ? `item = ${e.item}, itemName = ${str(e.itemName || "")}, ` : ""}${e.quests ? `quests = { ${e.quests.join(", ")} }, ` : ""}${e.spots ? `spots = { ${e.spots.map((p) => [p.item, str(p.name), p.map, p.x, p.y].join(", ")).join(", ")} }, ` : ""}npcs = { ${e.npcs.join(", ")} } }`);
        L.push(`    ${prof} = { ${parts.join(", ")} },`);
    }
    L.push("}");
    L.push("");
    fs.writeFileSync(OUT, L.join("\n"), "utf8");

    const all = [...recipes.values()];
    const count = (t) => all.reduce((a, r) => a + r.sources.filter((s) => s.type === t).length, 0);
    const noPos = [...npcs.values()].filter((n) => !n.zspawns.length && !n.dungeon).length;
    console.log(`ForeverDB build ${build}`);
    console.log(`Recetas: ${recipes.size} (fuentes de ForeverDB: ${stats.fdb}, sólo de Questie: ${stats.questie}, sin fuente conocida: ${stats.unknown})`);
    console.log(`Omitidas: ${stats.auto} automáticas, ${stats.skipped} sin objeto ni forma de aprenderlas`);
    console.log(`Fuentes: instructor ${count("trainer")}, vendedor ${count("vendor")}, misión ${count("quest")}, botín ${count("drop")}, botín del mundo ${count("world")}, cofre ${count("object")}, contenedor ${count("container")}`);
    console.log(`NPCs: ${npcs.size} (sin posición: ${noPos}), misiones: ${quests.size}, objetos: ${objects.size}, contenedores: ${containers.size}`);
    if (stats.itemsMissing) console.log(`Objetos de receta sin datos de la API (calidad/ligado por defecto): ${stats.itemsMissing}`);
    if (!OFFLINE) console.log(`Peticiones a la API: ${fdb.requestCount()}`);
    if (dungeonsMissing.size) console.log(`Mazmorras sin ID de instancia (nombre en inglés): ${[...dungeonsMissing].join(", ")}`);
    console.log(`Jefes de mazmorra: ${bossStats.measured} % medidos en Forever, ${bossStats.classic} % de Classic, ${bossStats.added} drops nuevos` +
        (bossStats.noNpc.size ? `; sin NPC: ${[...bossStats.noNpc].join(", ")}` : ""));
    const allDrops = [...all.flatMap((r) => r.sources.filter((s) => s.type === "drop").map((s) => s.chance)),
        ...[...worldDrops.values()].flatMap((l) => l.map((e) => e[1]))];
    console.log(`Instructores: ${[...profTrainers].map(([p, l]) => p + " " + l.length).join(", ")}`);
    if (unresolved.length) console.log(`Instructores de la tabla sin NPC: ${unresolved.join("; ")}`);
    if (notOnList.length) console.log(`Instructores de ForeverDB sin rango en la tabla: ${notOnList.join("; ")}`);
    console.log(`Rellenados con el % de Classic: ${classicFilled}`);
    console.log(`Drops con %: ${allDrops.filter((c) => c > 0).length} de ${allDrops.length}`);
    console.log(`Escrito ${OUT} (${(fs.statSync(OUT).size / 1024).toFixed(0)} KB)`);
})().catch((e) => { console.error(e.message); process.exit(1); });
