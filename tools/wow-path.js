// Dónde está la carpeta Interface/AddOns del juego (para QuestieDB y para
// el enlace de pruebas). El repositorio no tiene por qué estar dentro.
// Por orden:
//   1. la variable de entorno WOW_ADDONS;
//   2. tools/cache/addons-path.txt (lo escribe tools/dev-link.js);
//   3. dos carpetas más arriba, si el repositorio está dentro de AddOns.

const fs = require("fs");
const path = require("path");

const SAVED = path.join(__dirname, "cache", "addons-path.txt");

function addonsDir() {
    if (process.env.WOW_ADDONS) return process.env.WOW_ADDONS;
    if (fs.existsSync(SAVED)) {
        const saved = fs.readFileSync(SAVED, "utf8").trim();
        if (saved) return saved;
    }
    return path.join(__dirname, "..", "..");
}

function saveAddonsDir(dir) {
    fs.mkdirSync(path.dirname(SAVED), { recursive: true });
    fs.writeFileSync(SAVED, dir + "\n");
}

module.exports = { addonsDir, saveAddonsDir, SAVED };
