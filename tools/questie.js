// Lector de la base de datos de QuestieDB (versión "baked" para Forever).
//
// QuestieDB guarda sus datos en su propio .toc, como líneas de metadatos:
//   ## X-<Entidad>-<id>-S: <base64 de un CBOR con los campos simples>
//   ## X-<Entidad>-<id>-<campo>: <base64 de un CBOR con un campo tabla>
//   ## X-<Entidad>-IDS: <base64 de zlib de un CBOR con la lista de ids>
// Un valor "~N~" significa que está partido en las claves <clave>-1..N.
// La fila S lleva una máscara "p": el campo tabla i existe si el bit i-1 está.
//
// Uso como módulo:  const q = require("./questie.js").load(rutaAlToc)
//   q.ids("Item") -> [ids];  q.get("Item", id) -> { name, npcDrops, ... }
const fs = require("fs");
const zlib = require("zlib");

// --- CBOR mínimo (lo que usa C_EncodingUtil.SerializeCBOR) ------------------
function decodeCBOR(buf) {
    let pos = 0;
    const f16 = (h) => {
        const e = (h >> 10) & 31, m = h & 1023, s = h & 0x8000 ? -1 : 1;
        if (e === 0) return s * m * 2 ** -24;
        if (e === 31) return m ? NaN : s * Infinity;
        return s * (1 + m / 1024) * 2 ** (e - 15);
    };
    function len(info) {
        if (info < 24) return info;
        if (info === 24) return buf[pos++];
        if (info === 25) { const v = buf.readUInt16BE(pos); pos += 2; return v; }
        if (info === 26) { const v = buf.readUInt32BE(pos); pos += 4; return v; }
        if (info === 27) { const v = Number(buf.readBigUInt64BE(pos)); pos += 8; return v; }
        if (info === 31) return -1; // longitud indefinida
        throw new Error("CBOR: longitud " + info);
    }
    function item() {
        const b = buf[pos++], major = b >> 5, info = b & 31;
        switch (major) {
            case 0: return len(info);
            case 1: return -1 - len(info);
            case 2: case 3: {
                const n = len(info);
                if (n < 0) { // cadena por trozos
                    let s = "";
                    while (buf[pos] !== 0xff) s += item();
                    pos++;
                    return s;
                }
                const s = buf.slice(pos, pos + n); pos += n;
                return s.toString("utf8");
            }
            case 4: {
                const n = len(info), a = [];
                if (n < 0) { while (buf[pos] !== 0xff) a.push(item()); pos++; }
                else for (let i = 0; i < n; i++) a.push(item());
                return a;
            }
            case 5: {
                const n = len(info), o = new Map();
                const one = () => { const k = item(); o.set(k, item()); };
                if (n < 0) { while (buf[pos] !== 0xff) one(); pos++; }
                else for (let i = 0; i < n; i++) one();
                return toLua(o);
            }
            case 6: len(info); return item(); // etiqueta: se ignora
            case 7:
                if (info === 20) return false;
                if (info === 21) return true;
                if (info === 22 || info === 23) return null;
                if (info === 25) { const v = f16(buf.readUInt16BE(pos)); pos += 2; return v; }
                if (info === 26) { const v = buf.readFloatBE(pos); pos += 4; return v; }
                if (info === 27) { const v = buf.readDoubleBE(pos); pos += 8; return v; }
                throw new Error("CBOR: simple " + info);
        }
    }
    return item();
}
// Un mapa CBOR con claves 1..n seguidas es una lista Lua: lo devolvemos como
// array (índice 0 = clave 1). Si no, un objeto { clave: valor }.
function toLua(m) {
    const keys = [...m.keys()];
    if (keys.length && keys.every((k, i) => k === i + 1)) return [...m.values()];
    const o = {};
    for (const [k, v] of m) o[k] = v;
    return o;
}

// --- Esquemas (de src/meta/<entidad>Meta.lua) --------------------------------
function readMeta(dir, entity) {
    const t = fs.readFileSync(`${dir}/src/meta/${entity.toLowerCase()}Meta.lua`, "utf8");
    const block = (name) => {
        const m = t.match(new RegExp(name + " = \\{\\s*\\n([^\\n]*)"));
        const out = {};
        if (m) for (const [, k, v] of m[1].matchAll(/\[(\d+)\]='([^']*)'/g)) out[k] = v;
        return out;
    };
    return { names: block("names"), types: block("types") };
}

function load(tocPath) {
    const dir = tocPath.replace(/[\\/][^\\/]+$/, "");
    const store = new Map();
    for (const line of fs.readFileSync(tocPath, "utf8").split(/\r?\n/)) {
        const m = line.match(/^## (X-[^:]+): (.*)$/);
        if (m) store.set(m[1], m[2]);
    }
    const stored = (key) => {
        const v = store.get(key);
        if (v === undefined) return undefined;
        const c = v.match(/^~(\d+)~$/);
        if (!c) return v;
        let s = "";
        for (let i = 1; i <= +c[1]; i++) s += store.get(key + "-" + i);
        return s;
    };
    const metas = {};
    const meta = (e) => (metas[e] = metas[e] || readMeta(dir, e));

    function ids(entity) {
        const raw = Buffer.from(stored(`X-${entity}-IDS`), "base64");
        let data;
        try { data = zlib.inflateSync(raw); } catch (e) { data = zlib.inflateRawSync(raw); }
        return decodeCBOR(data);
    }
    // Devuelve la entidad con los campos por nombre, o null si no existe.
    function get(entity, id) {
        const s = stored(`X-${entity}-${id}-S`);
        if (s === undefined) return null;
        const row = decodeCBOR(Buffer.from(s, "base64"));
        const get1 = (i) => Array.isArray(row) ? row[i - 1] : row[i];
        const { names, types } = meta(entity);
        const p = get1 === undefined ? 0 : (Array.isArray(row) ? 0 : row.p || 0);
        const out = { id };
        for (const i of Object.keys(names)) {
            if (types[i] === "table") {
                if (Math.floor(p / 2 ** (i - 1)) % 2 !== 1) continue;
                const v = stored(`X-${entity}-${id}-${i}`);
                if (v !== undefined) out[names[i]] = decodeCBOR(Buffer.from(v, "base64"));
            } else {
                const v = get1(+i);
                if (v !== undefined && v !== null) out[names[i]] = v;
            }
        }
        return out;
    }
    return { ids, get, meta, stored, store };
}

module.exports = { load, decodeCBOR };
