# RecipeFinder

A World of Warcraft **Forever** addon (client `_forever_`, Interface `16001`) that shows the profession recipes you are missing and **where to get them**, without having to look them up on Wowhead.

## What it does

### Recipe window (`/rfinder`, or left-click the minimap icon)
- A **tab with the icon** of each of your character's professions on the right edge of the window, like the game's profession tabs (hover for name and skill). The active profession and your skill are shown at the top left.
- **View another character's list**: the window title ("RecipeFinder - Character") is a dropdown with your saved characters, in their class color and with their profession icons. Pick one and the tabs, list, skill levels, "Can learn now" and "Show learned" switch to theirs. Their data is what was saved the last time you logged in with them (open their profession windows for complete known-recipe detection).
- **Other professions**: the book tab above the gear opens a dropdown with the professions you don't have. Pick one to see all of its recipes (skill in red, since you don't have it); the tab takes its icon and the header says "(not learned)". Click one of your professions to go back.
- List of the recipes you **don't know yet** (short names: no "Formula:", "Recipe:"… or "Enchant"), with the required skill in green if you can already learn it or in red if not.
- Column headers (**Name**, **Source**, **Skill**): click one to sort by it, click again to reverse the order. The active one is white with an arrow, and it is remembered. Default: by required skill.
- Icons on each row for the ways to get the recipe. Hover an icon for an explanation:
  - Bag: mob loot (tradeable)
  - Skull: loot that binds when picked up
  - "!": quest reward
  - Merchant bag: vendor
  - Book: trainer
  - Crate: chest or world object (generic chests are grouped by name)
  - Gift: container opened from your bags (boxes, sacks, caches…)
- **Search box** by name and **filter dropdown** by category (Loot, Chest / object, Container, Quest, Vendor, Trainer; all on by default). Above the filter button, the **Show learned** checkbox adds the recipes you already know to the list, greyed out with a green check (remembered).
- **Can learn now** checkbox under the list, on the right: hides recipes that need more skill than you have now (remembered). Not applied when viewing a profession you don't have.
- Recipe tooltip when holding **Shift** over a row (configurable); it appears outside the window so it doesn't cover the details. Shift + click links the recipe in chat.
- Hovering the **recipe name** (top of the details) shows what it does: the enchantment's effect or the item it makes. Shift + click links it in chat.
- **Details** of the selected recipe, in sections. Click a section title (+/-) to collapse or expand it; this is remembered for all recipes and between sessions:
  - Mobs that drop it, with level, rank (elite, boss…), drop chance and location.
  - World drops: list of mobs sorted by chance, 20 at a time ("Show 20 more").
  - Chests and world objects, with chance and clickable location (if they are in several places, how many).
  - Containers that can give it when opened.
  - Vendors (noting limited stock), quests (with who gives them) and trainers (with the cost).
  - Each source is a **row**: name on the left (level and rank in grey), chance in gold on the right and the location below with a map icon. Rows alternate background to tell them apart.
  - If the row has a location, **clicking anywhere on it** opens the map on that zone and sets a waypoint (with TomTom if installed, or the game's own waypoint). If the NPC or chest appears in several places, **the one closest to you** is used.

### Alerts outside the window
- **Mob tooltips**: "Drops recipes you are missing:" with each recipe and its chance.
- **Nameplates**: a scroll icon next to enemies that drop recipes you are missing.
- **Recipe item tooltips**: where to get it and **which characters are missing it** ("Missing for: Alice (150), Bob (80)"), in their class color, with their profession skill in green if they can already learn it or in red if not. "Missing for:" is red. Below, **who already knows it** ("Known by: Carol"), in green. This also works for **new Forever recipes** that aren't in the vanilla data: they are recognized as Recipe-class items (the profession comes from the item subclass), and whether you know them comes from the game tooltip's "Already known" line or from the name saved when opening the profession window.
- **Vendors and auction house**: a **!** on missing recipes: yellow if you are missing it, blue if only another of your characters is. When you open a vendor, chat lists its recipes your characters are missing, with the stock if limited.

To know what your other characters are missing, each one saves its professions and recipes when it logs in: **log in once with each character** (and open their profession windows for complete detection). Only characters on the same realm and faction are counted.

World drops (recipes dropped by more than 20 mobs) are not flagged on mobs or nameplates, so the whole game isn't covered in alerts.

### Options
In the **gear tab** (at the bottom of the right edge of the window) and also in the game's **Options → AddOns → RecipeFinder**. Shared by all your characters.

| Option | Default |
|---|---|
| Minimap icon | Yes |
| Icon on enemy nameplates | Yes |
| Alerts in mob tooltips | Yes |
| Alerts in recipe tooltips | Yes |
| Show which characters are missing a recipe | Yes |
| Show which characters already know a recipe | Yes |
| Mark recipes at vendors and the auction house | Yes |
| Chat alert when opening a vendor | Yes |
| List tooltip only with Shift | Yes |
| Show vendors and quests of the other faction | No |

### Commands
| Command | What it does |
|---|---|
| `/rfinder` or `/recipefinder` | Opens/closes the window |
| `/rfinder options` | Opens the options tab |
| `/rfinder target` | Lists the recipes dropped by your target |
| `/rfinder plates` | Toggles the nameplate icon |
| `/rfinder debug` | Diagnostics: version, faction, professions and known recipes by method (spell, cache, item, name) |
| `/rfinder frame` | Developer helper: prints the name and textures of the UI element under the mouse (to copy the look of the game's windows) |

## Where the data comes from

The game tells you which recipes you know, but **not** who drops each one. That information ships inside the addon (`Data/`), generated by a script from community server databases:

- **[CMaNGOS Classic-DB](https://github.com/cmangos/classic-db)** (GPL v3): recipe items, loot tables with drop chances (mobs, containers and chests), vendors, quests (including those that teach the recipe directly), trainers, and NPC and chest positions.
- **[QuestieDB](https://github.com/Questie/QuestieDB)** (GPL v3), Forever version, **trial**: new Forever recipes that don't exist in vanilla (Forever vendors, mobs, chests, containers and quests) and new Forever sources for recipes we already had. It has no drop chances, no profession skill (the addon reads it from the tooltip) and no trainers. It lives in a separate file (`Data/Questie.lua`) that only adds to the CMaNGOS data without removing or changing anything.
- **[AzerothCore](https://github.com/azerothcore/azerothcore-wotlk)** (AGPL v3): `factiontemplate_dbc` (faction templates, to know whether an NPC is Alliance, Horde or neutral) and `creature_template_locale`, `gameobject_template_locale` and `quest_template_locale` (translated names).

This is **vanilla (1.12)** data. Forever has changed some things, so the addon prefers what the game itself says whenever it can:

- **Required profession skill**: read from the recipe item's tooltip and from the trainer window (when opened), and saved.
- **Sources learned in game**: when a recipe drops from a mob, a chest, something you open from your bags or fishing, when you see it at a vendor or get it as a quest reward, the addon saves where it came from and where you were (`RecipeFinderDB.seen`, shared by all your characters). This is merged into the data: that's how **new Forever recipes** show up in the list and how sources vanilla didn't have get added, with clickable location, filters and alerts on mobs, nameplates and tooltips. These sources have no drop chance. Also, when you open a profession window, the recipes you know that aren't in the data (new in Forever) are added to the list as **already learned** (visible with "Show learned") with "Unknown source"; your other characters with that profession see them as missing. If you later see that recipe's item (vendor, loot), they are merged by the name of what it teaches.
- **Known recipes**: the game is asked (`IsPlayerSpell`) and, when each profession window is opened, each recipe's spell, crafted item and name are saved. Recipe items the game marks as "Already known" in their tooltip (or at the vendor and auction house) are saved too. A recipe counts as known if any of these match, so recipes Forever changed or renamed are detected as well. **Open each profession window once** for complete detection.
- **Names**: recipe, container and profession names come translated from the game. NPC, chest and quest names come translated from AzerothCore in one file per language (`Data/Locale_xxXX.lua`: German, Spanish, French, Korean, Russian, Simplified and Traditional Chinese). Each one only acts with the client in its language and only stores the names that differ from English. With other languages (e.g. Portuguese or Italian) they show in English. In addition, when you see an NPC (mouseover, target or nameplate) the name the game gives is saved and takes precedence over the data.
- **Character faction**: what your faction can't use is filtered out (vendors and quests of the other faction).

### Regenerating the data
Requires Node.js. The dump and the faction table are downloaded into `tools/cache/` (ignored by git):

```
tools/cache/ClassicDB.sql            (ClassicDB_1_12_1_z2815.sql.gz, decompressed)
tools/cache/factiontemplate_dbc.sql
tools/cache/creature_template_locale.sql     (AzerothCore, data/sql/base/db_world/)
tools/cache/gameobject_template_locale.sql
tools/cache/quest_template_locale.sql
```

```
node tools/build-data.js
```

Generates `Data/Recipes.lua` (recipes, NPCs, quests, chests and containers), `Data/WorldDrops.lua` (mobs of each world drop) and `Data/Locale_*.lua` (translated names per language; if the translation tables are missing, they are generated empty).

QuestieDB data (trial). Needs the QuestieDB addon installed next to this one (or the path to its `QuestieDB_Forever.toc` as an argument) and must run **after** `build-data.js`, because it only adds what is missing from `Data/Recipes.lua`:

```
node tools/build-questie.js
```

Generates `Data/Questie.lua`. To remove the trial, just delete its line from the `.toc`.

## Layout

```
RecipeFinder.toc        Manifest: game version and files to load
Core.lua                Startup, professions, known recipes, faction,
                        real required skill, options and commands
Locales/enUS.lua        English UI strings (base for every language)
Locales/esES.lua        Spanish UI strings (only with a Spanish client)
Data/Recipes.lua        Recipes, NPCs, quests, chests and containers (GENERATED)
Data/WorldDrops.lua     World drop mobs (GENERATED)
Data/Questie.lua        TRIAL: Forever recipes and sources from QuestieDB (GENERATED)
Data/Locale_*.lua       Translated NPC, chest and quest names, one per language (GENERATED)
Modules/Location.lua    Server coordinates -> zone (x, y) for NPCs and chests; map and waypoints
Modules/Tooltip.lua     Lines in mob and recipe tooltips
Modules/Nameplates.lua  Nameplate icon
Modules/Options.lua     Options page (window and game menu)
Modules/Shops.lua       Marks and alerts at vendors and the auction house
Modules/Learn.lua       Records where the recipes you see in game come from (loot, vendors, quests)
Modules/Minimap.lua     Minimap button
Modules/Browser.lua     Main window: list, filters and details
tools/sqldump.js        SQL dump reader
tools/build-data.js     Data/ generator
tools/questie.js        QuestieDB database reader (CBOR inside its .toc)
tools/build-questie.js  Data/Questie.lua generator (trial)
```

## Known limitations
- QuestieDB recipes (trial): no drop chance; the profession skill shows as 0 until the game has the item cached and the addon reads it from its tooltip. Dungeon NPCs are pointed at the dungeon entrance. Names of new Forever NPCs are in English.
- Sources learned in game only include what your characters see, and have no drop chance. The name of new chests is taken from the last world-object tooltip you saw before opening it.
- 51 recipes don't appear as loot, vendor item, quest reward or trainer recipe in the data: they are left out of the list because they probably can't be obtained.
- Some recipes come from generic chests or lockboxes that give anything at a very low chance.
- If Forever has changed drops, vendors or recipes compared to vanilla, the data doesn't reflect it.
- In German, Spanish and French about 480 NPCs have no translation in the data and show in English until you see them in game. In Korean, quests show in English.
- The addon's own strings are in Spanish and English; with a client in any other language they show in English. The `/rfinder debug` output is Spanish only.
- The closest location is computed when the details are shown; if you move a lot, select the recipe again to update it.
- Auction house marks use the classic auction house window; if Forever or another addon replaces it, only the tooltip alert remains.
- Chests that don't spawn anywhere in the world (they only exist as a template in the data) aren't counted as a source.

## Changelog
- **`/rfinder frame`**: developer helper that prints the textures of the UI element under the mouse.
- **README in English.**
- **QuestieDB data trial**: 879 new Forever recipes with their source (vendors, mobs, chests, containers, quests) and 95 new Forever sources on 39 existing recipes; 346 more NPCs with their position (dungeon ones at the entrance). The CMaNGOS data is unchanged: the Questie data is kept separately in `Data/Questie.lua`.
- **Sort by column**: click Name, Source or Skill to sort the list; click again to reverse the order.
- **Fixed**: error with Forever's "secret values" (e.g. the minimap tooltip): the addon no longer tries to compare protected game text.
- **Fixed**: Forever's profession window uses the modern API (`C_TradeSkillUI`), so the addon couldn't read it. Now it does: known recipes are saved when it opens, and already-learned Forever recipes show up.
- **Already-learned Forever recipes**: read from the profession window and shown in the list (with "Show learned") with an unknown source; merged with the seen recipe if you find it later.
- **Learns from what you see**: saves where the recipes you loot (mobs, chests, containers, fishing), see at vendors or get from quests come from, and adds them to the list and details. That's how new Forever recipes show up in the window.
- **New Forever recipes** (the ones that don't exist in vanilla) in the "Missing for:" / "Known by:" alerts and in the vendor and auction house marks. Known recipes are also detected through the game tooltip's "Already known". "Missing for:" in red.
- Each character's known recipes are also saved when its professions are detected (not only on login and logout), in case the game hadn't provided them yet at login.
- **"Known by:"** in recipe tooltips, with your characters who already know it (option to turn it off). The window title's tooltip now shows above it.
- **Fixed**: each character's professions weren't saved, so other characters didn't show up in the dropdown or in "Missing for:". The character is now saved with its realm too (before it was stored as "Name-").
- Fixed an error when opening the character list if one had been saved without the realm name.
- **View another character's list** from the window title.
- **Can learn now**: checkbox under the list to see only the recipes your current profession skill allows you to learn.
- **English UI**: the addon's strings are in English with any client that isn't Spanish (before they were always Spanish).
- **Translated names in every language** with data in AzerothCore: German, French, Korean, Russian and Chinese (Simplified and Traditional), plus Spanish. One file per language (100-190 KB); only the client's language file acts.
- **Spanish names** for NPCs (3381 of 3866), chests and quests, from AzerothCore; a 105 KB file only used with a Spanish client. The addon also learns the name the game gives each NPC when you see it.
- **Column headers** in the list: Name, Source and Skill (the window grows a bit to fit).
- **More readable details**: each source on its own row with alternating background, the chance right-aligned in gold and the location below with a map icon; the whole row is clickable.
- **Other professions**: a book tab above the gear; opens a dropdown with the professions you don't have to see their recipes.
- The **Show learned** checkbox moves above the filter button.
- The **Show learned** checkbox moves out of the filter dropdown into the top bar, next to the filter button, so it's always visible.
- **Vendor and auction house alerts**: a **!** on recipes missing for you or your other characters, a chat summary when opening a vendor and "Missing for:" in recipe tooltips. Each character saves its professions on login. Three new options.
- **Tooltip on the recipe name** in the details: what the enchantment does or what it makes.
- **More readable names in the list**: without the profession's common prefix, and the icons next to the skill to leave more room for the name.
- **Show learned**: checkbox in the filter dropdown to also see the recipes you already know.
- **New layout**: list and details in two framed panels of the same size; options move to a gear tab under the profession tabs (the Recipes/Options buttons at the top are removed).
- Sorted tabs: primary professions first, then secondary ones.
- Bigger profession tabs (48 px); "Search" as placeholder text inside the search box.
- **Profession tabs** with icons on the right edge of the window.
- **Collapsible sections** in the details: the title is a button with a dark blue background (highlights on hover); click to collapse or expand instantly; remembered.
- **Closest location**: NPCs and chests with several spawns lead to the one closest to the player; chests show how many places there are in the world, and chests with no spawn ("unknown location") no longer appear.
- **Details by section**: each source with its icon, gold title and separator line; several vendors or quests go under a single header.
- **Darker background** in the filter dropdown and in the tooltips of the window's icons and links.
- **Recipes without a source**: chests and world objects (with clickable location), containers opened from your bags and quests that teach the recipe directly are now read. Two new categories and filters.
- **More robust known-recipe detection**: also by crafted item and by name; `/rfinder debug` shows which method detects each one.
- **Trainer recipes** and categories with game icons, filter dropdown and a description when hovering each icon.
- **Real required skill** read from the game (Forever changes many from vanilla).
- **Faction filter** for vendors and quests.
- **Options** in their own tab and in the game menu; **minimap button**.
- **Icon on enemy nameplates**.
- **Clickable locations** with a map waypoint (mobs, vendors, quest givers); city detection.
- **World drops** paginated 20 at a time.
- **Window** with list, search box and details.
- **Tooltips** on mobs and recipe items; profession and known-recipe detection.
- **Data generator** from CMaNGOS Classic-DB.

## License
The data is derived from CMaNGOS Classic-DB (GPL v3), QuestieDB (GPL v3) and AzerothCore (GPL). World of Warcraft and its content are the property of Blizzard Entertainment.
