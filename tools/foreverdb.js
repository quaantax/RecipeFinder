// Cliente de la API de ForeverDB (https://foreverdb.net/developers) para los
// scripts de generación de datos. Sólo se usa en tu ordenador: la clave NUNCA
// va dentro del addon.
//
// La clave se lee de tools/cache/foreverdb/foreverdb-key.txt (carpeta
// ignorada por git). No se imprime nunca.
//
// Cada respuesta se guarda en tools/cache/foreverdb/api/ y se reutiliza en
// las siguientes ejecuciones (así no gastamos peticiones). Para volver a
// descargarlo todo: borrar esa carpeta o usar get(ruta, { refresh: true }).
//
// Límite gratuito: 30 peticiones por minuto y 5.000 al día. Esperamos
// 2,1 s entre peticiones y, si la API dice 429, lo que pida.
const fs = require("fs");
const path = require("path");

const CACHE = path.join(__dirname, "cache", "foreverdb");
const API_CACHE = path.join(CACHE, "api");
const KEY_FILE = path.join(CACHE, "foreverdb-key.txt");
const HOSTS = ["https://api.foreverdb.net/api/v1", "https://foreverdb.net/api/v1"];
const USER_AGENT = "RecipeFinder-databuild/1.0 (+https://github.com/quaantax/RecipeFinder)";
const DELAY_MS = 2100;

let key;
function readKey() {
    if (key) return key;
    if (!fs.existsSync(KEY_FILE)) {
        throw new Error("Falta la clave de la API: guárdala en " + KEY_FILE);
    }
    key = fs.readFileSync(KEY_FILE, "utf8").trim();
    return key;
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let lastRequest = 0;
let requests = 0;

function cacheFile(route) {
    const name = route.replace(/^\//, "").replace(/[^a-zA-Z0-9=&_-]+/g, "_") || "root";
    return path.join(API_CACHE, name + ".json");
}

async function fetchRoute(route) {
    const headers = { "X-API-Key": readKey(), "User-Agent": USER_AGENT, "Accept": "application/json" };
    for (let attempt = 0; attempt < 6; attempt++) {
        const host = HOSTS[attempt % HOSTS.length];
        const wait = lastRequest + DELAY_MS - Date.now();
        if (wait > 0) await sleep(wait);
        lastRequest = Date.now();
        requests++;
        let res;
        try {
            res = await fetch(host + route, { headers });
        } catch (e) {
            console.warn(`  ${route}: ${e.message}, reintento`);
            await sleep(5000);
            continue;
        }
        if (res.ok) return res.json();
        if (res.status === 429) {
            const after = Number(res.headers.get("retry-after")) || 60;
            console.warn(`  ${route}: límite de peticiones, espero ${after} s`);
            await sleep(after * 1000);
            continue;
        }
        if (res.status >= 500) {
            console.warn(`  ${route}: HTTP ${res.status}, reintento`);
            await sleep(3000 * (attempt + 1));
            continue;
        }
        throw new Error(`${route}: HTTP ${res.status} ${(await res.text()).slice(0, 200)}`);
    }
    throw new Error(`${route}: no responde tras varios intentos`);
}

// Respuesta completa { data, meta } de una ruta (de la caché si la hay).
async function get(route, { refresh = false } = {}) {
    const file = cacheFile(route);
    if (!refresh && fs.existsSync(file)) return JSON.parse(fs.readFileSync(file, "utf8"));
    const json = await fetchRoute(route);
    fs.mkdirSync(API_CACHE, { recursive: true });
    fs.writeFileSync(file, JSON.stringify(json));
    return json;
}

// Todas las páginas de una lista paginada (limit/offset). pick(data) da el
// array de cada página (por defecto, data si es un array).
async function getAll(route, pick = (d) => d, opts) {
    const out = [];
    const sep = route.includes("?") ? "&" : "?";
    let first;
    for (let offset = 0; ; offset += 100) {
        const page = await get(`${route}${sep}limit=100&offset=${offset}`, opts);
        first = first || page;
        const items = pick(page.data) || [];
        out.push(...items);
        if (!page.meta || !page.meta.next || items.length === 0) break;
    }
    return { first, items: out };
}

module.exports = { get, getAll, requestCount: () => requests, CACHE };
