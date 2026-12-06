// Qué rango enseña cada instructor (guía de instructores del addon).
//
// ForeverDB no lo dice: sólo da la receta más alta que enseña cada uno, y el
// título engaña (un "Expert Enchanter" enseña hasta Oficial, un "Artisan
// Enchanter" hasta Experto). Por eso va a mano, contrastado en:
//   - Warcraft Tavern, guía de instructores de WoW Forever (por rangos):
//     https://www.warcrafttavern.com/forever/guides/profession-trainers/
//   - wow-professions.com, instructores de Classic por profesión (mismos
//     instructores de Oficial, Experto y Artesano; requisitos por rango):
//     https://www.wow-professions.com/classic/enchanting-trainers-classic-wow (y alchemy-, blacksmithing-...)
// Revisado el 2026-12-06. Si Forever cambia algo, se corrige aquí.
//
// Rango: 1 aprendiz, 2 oficial, 3 experto, 4 artesano (el más alto que
// enseña; también enseña los de debajo). Por nombre en inglés: el script
// busca el NPC en ForeverDB y, si no está, en QuestieDB.
//
// notes: aviso corto de un instructor (clave de texto del addon, L.NOTE_...).
// special: rangos que no enseña un instructor (libro o misión), con quién
// vende el libro o da la misión.

module.exports = {
    ranks: {
        alchemy: {
            1: ["Alchemist Mallory", "Cyndra Kindwhisper", "Ghak Healtouch", "Iaadaria Bitterwind", "Milla Fairancora",
                "Nyassa Swiftdraught", "Tel'Athir", "Valiena Swiftgale", "Vosur Brakthel", "Carolai Anise",
                "Doctor Martin Felben", "Kray", "Miao'zan", "Whuut"],
            2: ["Alchemist Narett", "Jaxin Chong", "Kylanna", "Lilyssia Nightbreeze", "Tally Berryfizz",
                "Bena Winterhoof", "Doctor Marsh", "Serge Hinott", "Yelmak"],
            3: ["Ainethil", "Linzy Blackbolt", "Patricia Egan", "Sylvanna Forestmoon", "Doctor Herbert Halsey"],
            4: ["Kylanna Windwhisper", "Master Mycologist Shurome", "Rogvar"],
        },
        blacksmithing: {
            1: ["Aedi Thriceforged", "Alphonse Dumas", "Dane Lindgren", "Delfrum Flintbeard", "Gelman Stonehand",
                "Groum Stonebeard", "Smith Argus", "Tognus Flintfire", "Basil Frye", "Dwukk", "Guillaume Sorouy",
                "Gur'dok", "Thrag Stonehoof", "Ug'thok"],
            2: ["Clarise Gnarltree", "Daeann Steelwind", "Rotgath Stonebeard", "Therum Deepforge", "Angus Hammerhand",
                "James Van Brunt", "Karn Stonehoof", "Snarl", "Traugh"],
            3: ["Alard Schmied", "Bengus Deepforge", "Saru Steelfury"],
            4: ["Brikk Keencraft"],
        },
        enchanting: {
            1: ["Alanna Raveneye", "Betty Quin", "Eaysaa Brightgust", "Lalina Summermoon", "Nasalanna Windsinger",
                "Thonys Pillarstone", "Jhag", "Malcomb Wynn", "Mot Dawnstrider", "Pa'zula", "Vance Undergloom"],
            2: ["Gimble Thistlefuzz", "Lucan Cordell", "Taladan", "Xylinnia Starshine", "Godan", "Lavinia Crowe",
                "Teg Dawnstrider"],
            3: ["Kitta Firewind", "Melanie Sable", "Vanessa Sellers", "Hgarth"],
            4: ["Annora"],
        },
        engineering: {
            1: ["Bronk Guzzlegear", "Deek Fizzlebizz", "Jemma Quikswitch", "Jenna Lemkenilli", "Sprite Jumpsprocket",
                "Strange Hermit", "Tinkerwiz", "Graham Van Talen", "Mukdrak", "Thund", "Twizwick Sprocketgrind"],
            2: ["Finbus Geargrind", "Lilliam Sparkspindle", "Trixie Quikswitch", "Franklin Lloyd", "Nogg"],
            3: ["Springspindle Fizzlegear", "Roxxik"],
            4: ["Buzzek Bracketswing", "Kaylaena Springwhisper"],
        },
        leatherworking: {
            1: ["Adele Fielder", "Darianna", "Gretta Finespindle", "Indari Sunseam", "Nadyia Maneweaver", "Randal Worth",
                "Waldor", "Chaw Stronghide", "Dan Golthas", "Kamari", "Mak", "Shelene Rhobart"],
            2: ["Aayndia Floralwind", "Emerii Tallgust", "Faldron", "Fimble Finespindle", "Simon Tanner", "Arthur Moore",
                "Brawn", "Karolek", "Krulmoo Fullmoon", "Narv Hidecrafter", "Tarn"],
            3: ["Telonis", "Una"],
            4: ["Drakk Stonehand", "Hahrana Ironhide"],
        },
        tailoring: {
            1: ["Eldrin", "Grondal Moonbreeze", "Trianna", "Uthrar Threx", "Bowen Brisboise", "Kil'hala", "Snang",
                "Vhan", "Victor Ward"],
            2: ["Grarnik Goodstitch", "Jormund Stonebrow", "Me'lynn", "Othesia Evengale", "Sellandus",
                "Taleen Shimmerthread", "Magar", "Mahani", "Rhiannon Davis", "Tepa"],
            3: ["Charles Worth", "Georgio Bolero", "Lawrence Schneider", "Josef Gregorian"],
            4: ["Timothy Worthington", "Daryl Stack"],
        },
        // Secundarias: los instructores enseñan hasta Oficial; Experto y
        // Artesano son un libro y una misión (ver special).
        cooking: {
            2: ["Alegorn", "Cook Ghilm", "Crystal Boughman", "Daryl Riknussun", "Gremlock Pilsnor", "Hnaz Blunderflame",
                "Katherine Lee", "Nyalah Brightfire", "Stephen Ryback", "Tomas", "Zarrin", "Zerril Softbreeze",
                "Aska Mistrunner", "Cook Torka", "Duhng", "Eunice Burch", "Gorg", "Mudduk", "Ortak Lomgok",
                "Pyall Silentstride", "William Pickman", "Zamja"],
        },
        fishing: {
            2: ["Androl Oakhand", "Arnold Leland", "Astaia", "Baelann Swiftcurrent", "Brannock", "Donald Rabonne",
                "Fenn Fairweather", "Grimnur Stonebrand", "Harold Riggs", "Hunter Moore", "Krix", "Lee Brown",
                "Matthew Hooper", "Myizz Luckycatch", "Paxton Ganter", "Warg Deepwater", "Armand Cromwell",
                "Clyde Kellen", "Kah Mistrunner", "Katoom the Angler", "Kil'Hiwana", "Lau'Tiki", "Lui'Mala", "Lumak",
                "Uthan Stillwater"],
        },
        firstaid: {
            2: ["Angelique Butler", "Byancie", "Dannelor", "Fremal Doohickey", "Melasa Fairmend", "Michelle Belle",
                "Naleeia Tattermend", "Nissa Firestone", "Shaina Fuller", "Thamner Pol", "Arnok", "Mary Edras",
                "Nurse Neela", "Pand Stonebinder", "Rawrk", "Vira Younghoof"],
        },
        // Recolección: los de las zonas de inicio sólo enseñan Aprendiz; el
        // resto, todos los rangos.
        herbalism: {
            1: ["Eleyna Duskbreeze", "Emrys Flintbeard", "Nancy Songflower", "Florence Nightshade", "Garan Sunstrider", "Zor'la"],
            4: ["Alma Jainrose", "Brant Jasperbloom", "Cylania Rootstalker", "Edward Egan", "Firodren Mooncaller",
                "Flora Silverwind", "Halassa Fernbreeze", "Herbalist Pomeroy", "Kali Healtouch", "Malorne Bladeleaf",
                "Malvor", "Reyna Stonebranch", "Shylamiir", "Syriel Nightrain", "Tannysa", "Telurinon Moonshadow",
                "Angrun", "Aranae Venomblood", "Faruza", "Jandi", "Komin Winterhoof", "Martha Alliestar", "Mishiki", "Ruw"],
        },
        mining: {
            1: ["Fanorran Stilloak", "Kelsey Fargo", "Sally Swiftwrench", "Norzsh", "Vartha Rockmane", "Walter Mason"],
            4: ["Brock Stoneseeker", "Dank Drizzlecut", "Gelman Stonehand", "Geofram Bouldertoe", "Grungle",
                "Halavuul Cragwind", "Kurdram Stonehammer", "Matt Johnson", "Messana Crestwind", "Pikkle",
                "Yarr Hammerstone", "Brek Stonehoof", "Brom Killian", "Johan Focht", "Krunn", "Makaru"],
        },
        skinning: {
            1: ["Brighid Stormflayer", "Riley Peltskinner", "Terunne Bearshaper", "Kagil", "Margaret Weaver", "Nawka Wildsong"],
            4: ["Balthus Stoneflayer", "Eladriel", "Helene Peltskinner", "Ishlee Breezewhisper", "Jayla", "Maris Granger",
                "Mendalass Tattermend", "Radnaal Maneweaver", "Wilma Ranthal", "Dranh", "Killian Hagey",
                "Kulleg Stonehorn", "Malux", "Mooranta", "Rand Rhobart", "Thuwd", "Yonn Deepcut"],
        },
    },

    // NPC que ForeverDB da como instructores pero no enseñan rangos: los de
    // especialización (sólo enseñan sus recetas: armero, forjador de armas,
    // ingeniería gnómica o goblin, peletería dracónica, elemental o tribal,
    // tejido de sombra...), recetas sueltas y quien da la misión de Artesano
    // de primeros auxilios (ver special). No salen en la guía.
    exclude: [
        "Grumnus Steelshaper", "Ironus Coldsteel", "Borgus Steelhand", "Borgosh Corebender", "Kelgruk Bloodaxe",
        "Okothos Ironrager", "Shayis Steelfury", "Oglethorpe Obnoticus", "Nixx Sprocketspring", "Vazario Linkgrease",
        "Tinkmaster Overspark", "Peter Galen", "Caryssia Moonhunter", "Sarah Tanner", "Brumn Winterhoof",
        "Thorkaf Dragoneye", "Se'Jib", "Jalane Ayrole", "Josephine Lister", "Pyrewood Tailor", "Slagg",
        "Doctor Gustaf VanHowzen", "Doctor Gregory Victor",
    ],

    // Posición a mano de instructores que los datos no sitúan. Annora está
    // dentro de Uldaman (Tierras Inhóspitas): la entrada trasera (la de las
    // guías; la delantera es 44.6, 12.1) queda mucho más cerca de ella.
    places: {
        "Annora": { dungeon: "Uldaman", zspawns: [1418, 65.2, 43.5] },
    },

    // Avisos de instructores concretos (texto en Locales: L.NOTE_<clave>).
    notes: {
        "Annora": "ANNORA",
    },

    // Rangos que no enseña un instructor. item: libro (se usa desde la
    // bolsa; itemName, su nombre en inglés por si el juego aún no lo tiene); quest: misión (por nombre en inglés, se busca en QuestieDB).
    // npcs: quién vende el libro o da la misión.
    special: {
        cooking: {
            3: { item: 16072, itemName: "Expert Cookbook", npcs: ["Shandrina", "Wulan"] },
            4: { quest: "Clamlette Surprise", npcs: ["Dirge Quikcleave"] },
        },
        fishing: {
            3: { item: 16083, itemName: "Expert Fishing - The Bass and You", npcs: ["Old Man Heming"] },
            // spots: dónde se pesca cada pez de la misión (pez, nombre en inglés, uiMapID, x, y).
            // Contrastado en guías de Forever y de Classic; no coinciden del
            // todo porque se pescan en toda esa orilla o ese río, no en un punto:
            //   https://wowhandbook.com/professions/fishing/artisan-quest/
            //   https://guided.news/en/guides/wow-forever-fishing-1-225-route-trainers-lures/
            //   https://www.wowhead.com/classic/quest=6607/nat-pagle-angler-extreme
            4: {
                quest: "Nat Pagle, Angler Extreme", npcs: ["Nat Pagle"],
                spots: [
                    { item: 16967, name: "Feralas Ahi", map: 1444, x: 62.5, y: 51.5 }, // Feralas Ahi: río Verdantis, Feralas (SE de La Masacre)
                    { item: 16968, name: "Sar'theris Striker", map: 1443, x: 25, y: 80 },     // Sar'theris Striker: Playa de Sar'theris, Desolace (S de Shadowprey)
                    { item: 16969, name: "Savage Coast Blue Sailfin", map: 1434, x: 33, y: 32 },     // Savage Coast Blue Sailfin: Costa Salvaje, Tuercespina (S de Grom'gol)
                    { item: 16970, name: "Misty Reed Mahi Mahi", map: 1435, x: 94, y: 56 },     // Misty Reed Mahi Mahi: Playa Juncobruma, Pantano de las Penas (costa E)
                ],
            },
        },
        firstaid: {
            3: { item: 16084, itemName: "Expert First Aid - Under Wraps", npcs: ["Deneb Walker", "Balai Lok'Wein"] },
            4: { quest: "Triage", npcs: ["Doctor Gustaf VanHowzen", "Doctor Gregory Victor"] },
        },
    },
};
