// Posiciones de QuestieDB (versión Forever) en el formato del addon.
//
// Questie guarda dónde aparece cada NPC u objeto como
//   spawns = { [zona (AreaTable)] = { {x, y}, ... } }   (x, y en %)
// y { -1, -1 } si está dentro de una mazmorra. Aquí lo pasamos a
//   zspawns = { uiMapID, x, y, uiMapID, x, y, ... }   (lista plana)
// y, para las mazmorras, dungeon = uiMapID de la mazmorra (o su nombre) con
// zspawns = sus entradas, y dungeonName = su nombre en inglés. (Ojo: esos
// uiMapID son los del juego moderno; el cliente de Forever no los conoce.)
const fs = require("fs");
const path = require("path");

const MAX_SPAWNS = 40;
const SPAWN_CLUSTER = 2; // en % del mapa: puntos más cercanos se juntan

function load(qdir) {
    // --- Zonas (AreaTable) -> mapas del juego (uiMapID) ---
    const areaToMap = new Map();
    {
        const t = fs.readFileSync(path.join(qdir, "support", "Forever", "Zones", "areaIdToUiMapId.lua"), "utf8");
        // Primero el general y luego las correcciones (que mandan).
        for (const name of ["areaIdToUiMapId", "areaIdToUiMapIdOverride"]) {
            const m = t.match(new RegExp("ZoneDB\\.private\\." + name + " = \\[\\[return \\{([\\s\\S]*?)\\}\\]\\]"));
            if (!m) throw new Error("No encuentro " + name);
            for (const [, a, u] of m[1].matchAll(/\[(\d+)\] = (\d+)/g)) areaToMap.set(+a, +u);
        }
    }
    // --- Mazmorras: zona -> nombre, uiMapID y entradas ---
    const dungeons = new Map();
    {
        const t = fs.readFileSync(path.join(qdir, "support", "Forever", "Zones", "dungeons.lua"), "utf8");
        const re = /^    \[(\d+)\] = \{"([^"]*)",(nil|\{[\d,]*\}),(\d+),\{(.*?)\}\},/gm;
        for (const [, id, name, alts, , entr] of t.matchAll(re)) {
            const entrances = [...entr.matchAll(/\{(\d+), ([\d.]+), ?([\d.]+)\}/g)].map((m) => [+m[1], +m[2], +m[3]]);
            const d = { name, map: areaToMap.get(+id), entrances };
            dungeons.set(+id, d);
            if (alts !== "nil") for (const a of alts.match(/\d+/g)) if (!dungeons.has(+a)) dungeons.set(+a, d);
        }
    }

    // Devuelve { zspawns, count, dungeon }.
    function zoneSpawns(spawns, zoneID) {
        const out = [];
        let count = 0, dungeon, dungeonName, open = false;
        const entries = Object.entries(spawns || {});
        if (!entries.length && zoneID && dungeons.has(zoneID)) entries.push([zoneID, [[-1, -1]]]);
        for (const [zone, rawPoints] of entries) {
            const map = areaToMap.get(+zone);
            const points = rawPoints || [];
            const d = dungeons.get(+zone);
            if (d && points.some((p) => Array.isArray(p) && p[0] < 0)) {
                dungeon = dungeon || d.map || d.name;
                dungeonName = dungeonName || d.name;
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
        return { zspawns: out, count, dungeon: open ? undefined : dungeon, dungeonName: open ? undefined : dungeonName };
    }

    return { zoneSpawns, areaToMap, dungeons };
}

module.exports = { load };
