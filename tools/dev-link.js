// Versión de pruebas del addon junto a la instalada (p. ej. desde CurseForge):
//   - crea RecipeFinder_Dev.toc (copia del TOC con el título "[Dev]");
//   - crea Interface/AddOns/RecipeFinder_Dev como enlace (junction) a este
//     repositorio: el juego carga lo que editas aquí, sin copiar nada;
//   - con --copy-saved, copia tus datos guardados (RecipeFinder.lua) a los
//     de la de pruebas (RecipeFinder_Dev.lua) si aún no existen.
// En el juego, activa sólo una de las dos en la lista de AddOns.
//
// Uso:  node tools/dev-link.js "G:\World of Warcraft\_forever_\Interface\AddOns" [--copy-saved]
// La carpeta AddOns se recuerda (tools/cache/addons-path.txt). Vuelve a
// ejecutarlo si añades archivos al TOC, para rehacer el TOC de pruebas.

const fs = require("fs");
const path = require("path");
const wow = require("./wow-path.js");

const ROOT = path.resolve(__dirname, "..");
const NAME = "RecipeFinder";
const DEV = NAME + "_Dev";

const args = process.argv.slice(2);
const dirArg = args.find((a) => !a.startsWith("--"));
const addons = path.resolve(dirArg || wow.addonsDir());
if (!fs.existsSync(path.join(addons, "..", "..", "WTF")) && !fs.existsSync(path.join(addons, "QuestieDB"))) {
    throw new Error("No parece la carpeta Interface/AddOns del juego: " + addons);
}
if (path.resolve(addons, NAME) === ROOT) {
    throw new Error("El repositorio está dentro de AddOns como " + NAME + ": muévelo fuera antes.");
}
wow.saveAddonsDir(addons);

// TOC de pruebas: el mismo, con otro título y versión "-dev".
const toc = fs.readFileSync(path.join(ROOT, NAME + ".toc"), "utf8")
    .replace(/^## Title:.*$/m, "## Title: RecipeFinder |cffff8000[Dev]|r")
    .replace(/^(## Version:\s*\S+)/m, "$1-dev");
fs.writeFileSync(path.join(ROOT, DEV + ".toc"), toc);
console.log("TOC de pruebas: " + DEV + ".toc");

// Enlace AddOns/RecipeFinder_Dev -> repositorio.
const link = path.join(addons, DEV);
let existing = null;
try { existing = fs.lstatSync(link); } catch (e) { /* no existe */ }
if (existing) {
    if (!existing.isSymbolicLink()) throw new Error(link + " existe y no es un enlace: no lo toco.");
    const target = path.resolve(fs.readlinkSync(link));
    if (target.toLowerCase() !== ROOT.toLowerCase()) {
        fs.unlinkSync(link);
        existing = null;
    }
}
if (!existing) fs.symlinkSync(ROOT, link, "junction");
console.log(`Enlace: ${link} -> ${ROOT}`);

// Datos guardados: copiar los de la versión normal a la de pruebas.
if (args.includes("--copy-saved")) {
    const accounts = path.join(addons, "..", "..", "WTF", "Account");
    for (const acc of fs.existsSync(accounts) ? fs.readdirSync(accounts) : []) {
        const dir = path.join(accounts, acc, "SavedVariables");
        const from = path.join(dir, NAME + ".lua");
        const to = path.join(dir, DEV + ".lua");
        if (fs.existsSync(from) && !fs.existsSync(to)) {
            fs.copyFileSync(from, to);
            console.log("Datos copiados: " + to);
        }
    }
}
