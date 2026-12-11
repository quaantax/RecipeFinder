// Genera Data/Crates.lua: las cajas de suministros (Waylaid Crate) de la
// Autoridad Comercial / Durotar Supply, con los lotes que admite cada una, y
// las cajas selladas (Sealed Crate) en las que se convierten al llenarlas.
// Sale de la página de Merchant's Favor de ForeverDB (/merchants-favor).
//
// Uso: node tools/build-crates.js [--offline]
// La clave de la API: tools/cache/foreverdb/foreverdb-key.txt (ver foreverdb.js).
const fs = require("fs");
const path = require("path");
const fdb = require("./foreverdb.js");

const OFFLINE = process.argv.includes("--offline");
const OUT = path.join(__dirname, "..", "Data", "Crates.lua");
const ROUTE = "/merchants-favor";

// Nivel de la caja por su nombre (1 aprendiz ... 4 artesano, 5 élite).
const TIERS = [["Apprentice", 1], ["Journeyman", 2], ["Expert", 3], ["Artisan", 4], ["Elite", 5]];
const QUALITY = { Poor: 0, Common: 1, Uncommon: 2, Rare: 3, Epic: 4 };
const tierOf = (name) => (TIERS.find(([w]) => new RegExp("\\b" + w + "\\b").test(name)) || [null, 0])[1];
const str = (s) => JSON.stringify(String(s));

(async () => {
    let page;
    if (OFFLINE) {
        const file = path.join(fdb.CACHE, "api", "merchants-favor.json");
        page = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, "utf8")) : null;
    } else {
        page = await fdb.get(ROUTE, { refresh: true });
    }
    const d = page && page.data;
    if (!d || !Array.isArray(d.crates)) throw new Error("ForeverDB no ha dado las cajas (" + ROUTE + ")");

    const L = [];
    L.push("-- ARCHIVO GENERADO por tools/build-crates.js. No editar a mano.");
    L.push("-- Data from ForeverDB.net (https://foreverdb.net), " + ROUTE + ". GPL-3.0; reuse requires this credit.");
    L.push("local ADDON_NAME, ns = ...");
    L.push("ns.Data = ns.Data or {}");
    L.push("local D = ns.Data");
    L.push("");
    L.push("-- [itemID de la caja] = { name (inglés), tier (1 aprendiz ... 4 artesano), level (para usarla),");
    L.push("--   bundles = { itemID, cantidad, itemID, cantidad, ... }: se llena con uno cualquiera de esos lotes }");
    L.push("D.crates = {");
    const crates = [...d.crates].sort((a, b) => tierOf(a.name) - tierOf(b.name) || a.itemId - b.itemId);
    for (const c of crates) {
        const bundles = (c.bundles || []).filter((b) => b.itemId && b.count).map((b) => b.itemId + ", " + b.count);
        L.push(`    [${c.itemId}] = { name = ${str(c.name)}, tier = ${tierOf(c.name)}, level = ${c.levelToUse || 0}, bundles = { ${bundles.join(", ")} } },`);
    }
    L.push("}");
    L.push("");
    L.push("-- [itemID de la caja sellada] = { tier, quality }: la caja llena, que se entrega por Favor.");
    L.push("D.sealedCrates = {");
    for (const c of [...(d.sealedCrates || [])].sort((a, b) => a.itemId - b.itemId)) {
        L.push(`    [${c.itemId}] = { tier = ${tierOf(c.name)}, quality = ${QUALITY[c.quality] ?? 1} },`);
    }
    L.push("}");
    L.push("");
    fs.writeFileSync(OUT, L.join("\n"), "utf8");
    console.log(`Cajas: ${crates.length}, selladas: ${(d.sealedCrates || []).length}` +
        (d.favorPerCrate ? "" : " (ForeverDB aún no da el Favor por caja)"));
    if (!OFFLINE) console.log(`Peticiones a la API: ${fdb.requestCount()}`);
    console.log(`Escrito ${OUT}`);
})().catch((e) => { console.error(String(e && e.message || e).replace(/[A-Za-z0-9]{32,}/g, "<oculto>")); process.exit(1); });
