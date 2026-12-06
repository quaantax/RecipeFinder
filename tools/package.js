// Empaqueta el addon para publicarlo: dist/RecipeFinder-<versión>.zip con una
// carpeta RecipeFinder/ dentro (lo que se descomprime en Interface/AddOns).
// Sólo lleva el TOC y los archivos que carga, más README y LICENSE si están:
// nunca tools/ (ni la clave de ForeverDB de tools/cache/).
//
// Uso: node tools/package.js
// La versión sale de "## Version:" del TOC.

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const ROOT = path.join(__dirname, "..");
const NAME = "RecipeFinder";
const TOC = path.join(ROOT, NAME + ".toc");

const toc = fs.readFileSync(TOC, "utf8");
const version = (toc.match(/^## Version:\s*(\S+)/m) || [])[1];
if (!version || version.startsWith("@")) throw new Error("El TOC no tiene versión (## Version:)");

// Archivos: el TOC, lo que carga y la documentación.
const files = [NAME + ".toc"];
for (const line of toc.split(/\r?\n/)) {
    const f = line.trim();
    if (f && !f.startsWith("#")) files.push(f.replace(/\\/g, "/"));
}
for (const extra of ["README.md", "LICENSE"]) {
    if (fs.existsSync(path.join(ROOT, extra))) files.push(extra);
}
// Imágenes que usa el addon (Textures/, p. ej. la de Annora en Uldaman).
const TEXTURES = path.join(ROOT, "Textures");
if (fs.existsSync(TEXTURES)) {
    for (const f of fs.readdirSync(TEXTURES)) {
        if (/\.(tga|blp)$/i.test(f)) files.push("Textures/" + f);
    }
}
for (const f of files) {
    if (f.startsWith("tools/")) throw new Error("tools/ no se publica: " + f);
    if (!fs.existsSync(path.join(ROOT, f))) throw new Error("Falta " + f);
}

// ZIP mínimo (deflate) sin dependencias.
function zip(entries) {
    const local = [], central = [];
    let offset = 0;
    const time = new Date();
    const dosTime = (time.getHours() << 11) | (time.getMinutes() << 5) | (time.getSeconds() >> 1);
    const dosDate = ((time.getFullYear() - 1980) << 9) | ((time.getMonth() + 1) << 5) | time.getDate();
    for (const { name, data } of entries) {
        const nameBuf = Buffer.from(name, "utf8");
        const deflated = zlib.deflateRawSync(data, { level: 9 });
        const crc = zlib.crc32(data);
        const head = Buffer.alloc(30);
        head.writeUInt32LE(0x04034b50, 0);
        head.writeUInt16LE(20, 4);          // versión necesaria
        head.writeUInt16LE(0x0800, 6);      // nombres en UTF-8
        head.writeUInt16LE(8, 8);           // deflate
        head.writeUInt16LE(dosTime, 10);
        head.writeUInt16LE(dosDate, 12);
        head.writeUInt32LE(crc, 14);
        head.writeUInt32LE(deflated.length, 18);
        head.writeUInt32LE(data.length, 22);
        head.writeUInt16LE(nameBuf.length, 26);
        local.push(head, nameBuf, deflated);

        const cen = Buffer.alloc(46);
        cen.writeUInt32LE(0x02014b50, 0);
        cen.writeUInt16LE(20, 4);
        cen.writeUInt16LE(20, 6);
        cen.writeUInt16LE(0x0800, 8);
        cen.writeUInt16LE(8, 10);
        cen.writeUInt16LE(dosTime, 12);
        cen.writeUInt16LE(dosDate, 14);
        cen.writeUInt32LE(crc, 16);
        cen.writeUInt32LE(deflated.length, 20);
        cen.writeUInt32LE(data.length, 24);
        cen.writeUInt16LE(nameBuf.length, 28);
        cen.writeUInt32LE(offset, 42);
        central.push(cen, nameBuf);
        offset += head.length + nameBuf.length + deflated.length;
    }
    const centralSize = central.reduce((n, b) => n + b.length, 0);
    const end = Buffer.alloc(22);
    end.writeUInt32LE(0x06054b50, 0);
    end.writeUInt16LE(entries.length, 8);
    end.writeUInt16LE(entries.length, 10);
    end.writeUInt32LE(centralSize, 12);
    end.writeUInt32LE(offset, 16);
    return Buffer.concat([...local, ...central, end]);
}

const entries = files.map((f) => ({ name: NAME + "/" + f, data: fs.readFileSync(path.join(ROOT, f)) }));

// Por si acaso: que la clave de ForeverDB no vaya dentro de ningún archivo.
const keyFile = path.join(ROOT, "tools", "cache", "foreverdb", "foreverdb-key.txt");
if (fs.existsSync(keyFile)) {
    const key = fs.readFileSync(keyFile, "utf8").trim();
    if (key && entries.some((e) => e.data.includes(key))) throw new Error("¡La clave de ForeverDB está en un archivo del paquete!");
}

const outDir = path.join(ROOT, "dist");
fs.mkdirSync(outDir, { recursive: true });
const out = path.join(outDir, `${NAME}-${version}.zip`);
fs.writeFileSync(out, zip(entries));
console.log(`${out} (${entries.length} archivos, ${Math.round(fs.statSync(out).size / 1024)} KB)`);
