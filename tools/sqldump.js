// Lector mínimo de volcados SQL de MySQL: extrae las filas de los
// "INSERT INTO `tabla` VALUES (...),(...);" de las tablas pedidas.
// Devuelve { tabla: { columns: [...], rows: [[...], ...] } }.

const fs = require("fs");

function readColumns(sql, table) {
    const start = sql.indexOf("CREATE TABLE `" + table + "` (");
    if (start < 0) throw new Error("No existe la tabla " + table);
    const end = sql.indexOf("\n)", start);
    const cols = [];
    for (const line of sql.slice(start, end).split("\n").slice(1)) {
        const m = line.match(/^\s+`([^`]+)`/);
        if (m) cols.push(m[1]);
    }
    return cols;
}

// Parsea las tuplas a partir de la posición i (justo después de "VALUES ").
function parseValues(sql, i, rows) {
    const n = sql.length;
    while (i < n) {
        const c = sql[i];
        if (c === ";") return i + 1;
        if (c !== "(") { i++; continue; }
        i++;
        const row = [];
        while (true) {
            while (sql[i] === " ") i++;
            if (sql[i] === "'") {
                let s = "";
                i++;
                while (sql[i] !== "'") {
                    if (sql[i] === "\\") { i++; s += sql[i] === "n" ? "\n" : sql[i]; }
                    else s += sql[i];
                    i++;
                }
                i++;
                row.push(s);
            } else {
                let j = i;
                while (sql[j] !== "," && sql[j] !== ")") j++;
                const raw = sql.slice(i, j).trim();
                row.push(raw === "NULL" ? null : Number(raw));
                i = j;
            }
            if (sql[i] === ",") { i++; continue; }
            if (sql[i] === ")") { i++; break; }
        }
        rows.push(row);
    }
    return i;
}

function loadTables(file, tables) {
    const sql = fs.readFileSync(file, "utf8");
    const out = {};
    for (const t of tables) {
        const columns = readColumns(sql, t);
        const rows = [];
        // "VALUES" puede ir seguido de espacio o de salto de línea según el volcado.
        const marker = "INSERT INTO `" + t + "` VALUES";
        let pos = sql.indexOf(marker);
        while (pos >= 0) {
            const endPos = parseValues(sql, pos + marker.length, rows);
            pos = sql.indexOf(marker, endPos);
        }
        // Convierte cada fila en objeto { columna: valor } para que sea legible.
        out[t] = rows.map((r) => Object.fromEntries(columns.map((c, k) => [c, r[k]])));
    }
    return out;
}

module.exports = { loadTables };
