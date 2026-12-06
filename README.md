# RecipeFinder

A World of Warcraft **Forever** addon (client `_forever_`, Interface `16001`) that shows the profession recipes you are missing and **where to get them**, without having to look them up on Wowhead.

## What it does

### Recipe window (`/rfinder`, or left-click the minimap icon)
- **Same look as Forever's own profession window**: metal frame with a round portrait (the active profession's icon), the profession page background, panels with the same gradient background as the profession page cards, a skill bar ("Enchanting 300/300") and the game's search box. On a client without those textures, the classic look is used.
- A **tab with the icon** of each of your character's professions on the right edge of the window, like the game's profession tabs (hover for name and skill). The active profession and your skill are shown at the top left.
- **View another character's list**: the window title ("RecipeFinder - Character") is a dropdown with your saved characters, in their class color and with their profession icons. Pick one and the tabs, list, skill levels, "Can learn now" and "Show learned" switch to theirs. Their data is what was saved the last time you logged in with them (open their profession windows for complete known-recipe detection).
- **Other professions**: the book tab above the gear opens a dropdown with the professions you don't have. Pick one to see all of its recipes (skill in red, since you don't have it); the tab takes its icon and the header says "(not learned)". Click one of your professions to go back. In this view, a **Hide BoP** checkbox under the list (left of "Can learn now", remembered) hides recipes that bind when picked up, since this character couldn't learn or trade them.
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
- **Group by slot** checkbox, next to "Show learned" (on by default, remembered): the list is split by the equipment slot of what the recipe makes (Head, Chest, Two-Hand…, in character-sheet order), or by item type for things you can't equip (Potion, Food & Drink…). Enchanting recipes are grouped by the slot in their name (Bracer, Cloak…). Each group has a header with its recipe count; click it to collapse or expand it. The chosen sort order applies inside each group.
- **Pinned recipes**: pin any recipe, from any profession, with the **star** next to its name in the details or by **right-clicking** it in the list (pinned recipes get a small star on their icon). The **Pinned (n)** button next to Filters switches the list to your pinned recipes from every profession, grouped by profession (search and filters still apply); click it again or pick a profession tab to go back. Pinned recipes also show in **mob tooltips and nameplates**, even if they are from a profession this character doesn't have, until the character learns them (world drops excepted: they are never marked on mobs). Pins are shared by all your characters (saved in `RecipeFinderDB.pinned`), so you can farm a recipe on one character for another. Pinning a recipe that **binds when picked up** from a profession this character doesn't have asks for confirmation first, since if it drops this character couldn't learn it or give it to another.
- **Can learn now** checkbox under the list, on the right: hides recipes that need more skill than you have now (remembered). Not applied when viewing a profession you don't have.
- Recipe tooltip when holding **Shift** over a row (configurable); it appears outside the window so it doesn't cover the details. Shift + click links the recipe in chat.
- Hovering the **recipe name** (top of the details) shows what it does: the enchantment's effect or the item it makes. Shift + click links it in chat.
- **Details** of the selected recipe, in sections with the same headers as the categories in Forever's profession recipe list (same bar, gold title and -/+ on the right). Click a section title to collapse or expand it; this is remembered for all recipes and between sessions:
  - Mobs that drop it, with level, rank (elite, boss…), drop chance and location.
  - World drops: list of mobs sorted by chance, 20 at a time ("Show 20 more").
  - Chests and world objects, with chance and clickable location (if they are in several places, how many).
  - Containers that can give it when opened.
  - Vendors (noting limited stock), quests (with who gives them) and trainers (with the cost).
  - Each source is a **row**: name on the left (level and rank in grey), chance in gold on the right and the location below with a map icon. Rows alternate background to tell them apart.
  - **Where each chance comes from**: a Classic chance (which may differ in Forever) has a **~** in front and a duller gold ("~0.07%"); one measured in Forever or given by ForeverDB has none. Hover the row to see which: "measured in Forever over 39 kills", "Classic drop chance" or "from ForeverDB". The "~" also shows in mob and recipe tooltips.
  - If the row has a location, **clicking anywhere on it** opens the map on that zone and sets a waypoint (with TomTom if installed, or the game's own waypoint). If the NPC or chest appears in several places, **the one closest to you** is used.

### Alerts outside the window
- **Mob tooltips**: "Drops recipes you are missing:" with each recipe and its chance. Pinned recipes are included (with a star), even from professions you don't have.
- **Nameplates**: the **profession icon** next to enemies that drop recipes you are missing or have pinned (one icon per profession, up to three, e.g. Tailoring and Enchanting; 14 px, centered on the health bar with a small gap).
- **Recipe item tooltips**: where to get it and **which characters are missing it** ("Missing for: Alice (150), Bob (80)"), in their class color, with their profession skill in green if they can already learn it or in red if not. "Missing for:" is red. Below, **who already knows it** ("Known by: Carol"), in green. This also works for **new Forever recipes** that aren't in the vanilla data: they are recognized as Recipe-class items (the profession comes from the item subclass), and whether you know them comes from the game tooltip's "Already known" line or from the name saved when opening the profession window.
- **Vendors and auction house**: a **!** on missing recipes (at the auction house, in the "Buy" results list of Forever's modern auction window; the classic window is also supported): yellow if you are missing it, blue if only another of your characters is (when this one doesn't have the profession). Recipes this character already knows get no mark. When you open a vendor, chat lists its recipes your characters are missing, with the stock if limited.

- **Entering a dungeon or raid**: chat lists the recipes you are missing or have pinned that drop there, with the profession icon, a star for pinned ones, and who drops each (with chance), e.g. "Plans: Crusader's Chain Leggings - Targorr the Dread (3%)". Inside instances Forever hides which mob is which (GUID and name are "secret values"), so nameplates and mob tooltips can't mark them there; this tells you who to look for. Shown once per instance (option "Chat alert when entering a dungeon").

To know what your other characters are missing, each one saves its professions and recipes when it logs in: **log in once with each character** (and open their profession windows for complete detection). Only characters on the same realm and faction are counted.

World drops (recipes dropped by more than 20 mobs) are not flagged on mobs or nameplates, so the whole game isn't covered in alerts, not even when pinned (they would mark dozens of mobs for a tiny chance).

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
| `/rfinder welcome` | Shows the first-run notice again |
| `/rfinder news` | Shows the "What's new" window of this version again |
| `/rfinder bug` | Shows in chat the version, client build and language to include in a bug report, and opens the options on "About" with the link |
| `/rfinder debug` | Diagnostics: version, faction, professions and known recipes by method (spell, cache, item, name) |
| `/rfinder frame [Name]` | Developer helper: describes the UI element under the mouse (name, textures, texts and its children): the first lines go to chat and all of it into `RecipeFinderDB.frameDump` (written to the SavedVariables file on /reload). With a frame name (e.g. `ProfessionsFrame`) or a dotted path (e.g. `ProfessionsFrame.CraftingPage.RecipeList`) it dumps that whole window |

## Where the data comes from

The game tells you which recipes you know, but **not** who drops each one. That information ships inside the addon (`Data/ForeverDB.lua`), generated by a script:

- **[ForeverDB.net](https://foreverdb.net)** (GPL v3 with an attribution term), the main source, through its developer API: every WoW Forever recipe with the skill needed to learn it, its recipe item (quality and whether it binds when picked up), trainers and vendors **with their position** (and limited stock), quests, mobs and chests that drop it with the chance where known, and world drops. Much of it is what players' ForeverDB addon saw in Forever; the rest is Classic data that ForeverDB marks as such.
- **[QuestieDB](https://github.com/Questie/QuestieDB)** (GPL v3), Forever version, only for what ForeverDB's API doesn't give: **where** each mob and chest that drops a recipe is (and the mob's level and rank; dungeon mobs point at the dungeon entrance), who gives each quest, and the sources of the recipes ForeverDB doesn't have any for yet (mostly new Forever recipes).
- **[CMaNGOS Classic-DB](https://github.com/cmangos/classic-db)** (GPL v3): the Classic drop chance for the mob drops ForeverDB has no % for (mostly world drops).
- **[AzerothCore](https://github.com/azerothcore/azerothcore-wotlk)** (AGPL v3) and CMaNGOS: the translated NPC, chest and quest names (`Data/Locale_*.lua`).

**Credit:** ForeverDB's data may be reused only with a visible "Data from ForeverDB.net" and a link to https://foreverdb.net. The addon shows it under the recipe details (hover it for the link) and in the options, with the link in a box you can copy.

The data can still differ from the game, so the addon prefers what the game itself says whenever it can:

- **Required profession skill**: what the game says wins: the trainer window (when you open it) and the recipe item's tooltip ("Requires First Aid (180)"), both saved. Until the game has said it, ForeverDB's value is used. It sometimes differs (often by 25 points) from what Forever's trainers and tooltips show.
- **Sources learned in game**: when a recipe drops from a mob, a chest, something you open from your bags or fishing, when you see it at a vendor or get it as a quest reward, the addon saves where it came from and where you were (`RecipeFinderDB.seen`, shared by all your characters). This is merged into the data: that's how **new Forever recipes** show up in the list and how sources vanilla didn't have get added, with clickable location, filters and alerts on mobs, nameplates and tooltips. These sources have no drop chance. Also, when you open a profession window, the recipes you know that aren't in the data (new in Forever) are added to the list as **already learned** (visible with "Show learned") with "Unknown source"; your other characters with that profession see them as missing. If you later see that recipe's item (vendor, loot), they are merged by the name of what it teaches.
- **Known recipes**: the game is asked (`IsPlayerSpell`) and, when each profession window is opened, each recipe's spell, crafted item and name are saved. Recipe items the game marks as "Already known" in their tooltip (or at the vendor and auction house) are saved too. A recipe counts as known if any of these match, so recipes Forever changed or renamed are detected as well. **Open each profession window once** for complete detection.
- **Names**: recipe, container and profession names come translated from the game. NPC, chest and quest names come translated from AzerothCore in one file per language (`Data/Locale_xxXX.lua`: German, Spanish, French, Korean, Russian, Simplified and Traditional Chinese). Each one only acts with the client in its language and only stores the names that differ from English. With other languages (e.g. Portuguese or Italian) they show in English. In addition, when you see an NPC (mouseover, target or nameplate) the name the game gives is saved and takes precedence over the data.
- **Character faction**: what your faction can't use is filtered out (trainers, vendors and quests of the other faction). When ForeverDB says an NPC is for both factions, QuestieDB's faction is used if it has one, and NPCs in a capital city count as that city's faction.

### Development setup (repository + installed addon)
The repository lives outside the game (e.g. `Documents\RecipeFinder`), so the released addon can be installed normally (CurseForge, WowUp) in `AddOns\RecipeFinder`. For testing, run once:

```
node tools/dev-link.js "G:\World of Warcraft\_forever_\Interface\AddOns" --copy-saved
```

It writes `RecipeFinder_Dev.toc` (ignored by git and not in the zip) and creates `AddOns\RecipeFinder_Dev` as a link (junction) to the repository, so the game loads "RecipeFinder [Dev]" straight from your working copy. `--copy-saved` copies your saved data to the test version's (`RecipeFinder_Dev.lua`) the first time; after that each version keeps its own. In the game's AddOns list, **enable only one** of the two; the test version warns in chat if both are on. Run the script again after adding files to the TOC.

### Regenerating the data
Requires Node.js 18 or newer, a ForeverDB API key and the QuestieDB addon installed in the game. The scripts find the game's `Interface/AddOns` folder through `tools/wow-path.js`: the `WOW_ADDONS` environment variable, the folder saved by `tools/dev-link.js`, or two folders up if the repository is inside `AddOns`.

1. Save the API key in `tools/cache/foreverdb/foreverdb-key.txt`. `tools/cache/` is ignored by git: **never commit the key or put it in the addon**. The scripts never print it.
2. Run:

```
node tools/build-foreverdb.js
```

Generates `Data/ForeverDB.lua` (recipes, world drops, NPCs, quests, containers and chests). Every API answer is cached in `tools/cache/foreverdb/api/`, so later runs only ask for what's new; delete that folder to download everything again (for a new Forever build). The first run makes about 1,900 requests (the 9 professions, each recipe item and each dungeon's loot table) and, with the free limit of 30 a minute, takes about an hour. `--offline` uses only the cache, without asking the API.

Translated names (optional, they rarely change). The dumps go into `tools/cache/`:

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

Generates `Data/Locale_*.lua` (if the translation tables are missing, they are generated empty). It also writes the CMaNGOS recipe data to `tools/out/`: the addon doesn't load it, but `build-foreverdb.js` takes the Classic drop chances from there, so run `build-data.js` first (without it, those chances are left out). `build-foreverdb.js` also reads the recipes' reputation requirements straight from `tools/cache/ClassicDB.sql` (without it, they are left out).

### Packaging a release
Set the version in `## Version:` in `RecipeFinder.toc` and run:

```
node tools/package.js
```

It writes `dist/RecipeFinder-<version>.zip` with a `RecipeFinder/` folder inside (unzip it into `Interface/AddOns`). It only contains the TOC, the files it loads and `README.md` (and `LICENSE` if there is one), never `tools/`; it stops if the ForeverDB key appears in any packaged file. `dist/` is ignored by git. `CURSEFORGE.md` has the texts to paste on CurseForge (summary, description, changelog and an upload checklist); it is not in the zip. `media/` has the project logo (512×512, drawn by `tools/logo.ps1`, no game art) and the screenshots for the project page; not in the zip either.

## Layout

```
RecipeFinder.toc        Manifest: game version and files to load
Core.lua                Startup, professions, known recipes, faction,
                        real required skill, options and commands
Locales/enUS.lua        English UI strings (base for every language)
Locales/esES.lua        Spanish UI strings (only with a Spanish client)
Data/ForeverDB.lua      Recipes, world drops, NPCs, quests, chests and containers (GENERATED)
Data/Locale_*.lua       Translated NPC, chest and quest names, one per language (GENERATED)
Modules/Location.lua    Positions of NPCs and chests (zone and x, y); map and waypoints
Modules/Tooltip.lua     Lines in mob and recipe tooltips
Modules/Nameplates.lua  Nameplate icon
Modules/Options.lua     Options page (window and game menu)
Modules/Welcome.lua     First-run notice (data may be wrong; report issues on GitHub)
Modules/Shops.lua       Marks and alerts at vendors and the auction house
Modules/Learn.lua       Records where the recipes you see in game come from (loot, vendors, quests)
Modules/Minimap.lua     Minimap button
Modules/Browser.lua     Main window: list, filters and details
tools/foreverdb.js      ForeverDB API client (key, cache, request limit)
tools/build-foreverdb.js  Data/ForeverDB.lua generator
tools/package.js        Release zip (dist/RecipeFinder-<version>.zip)
tools/dev-link.js       Test version linked into the game (RecipeFinder [Dev])
tools/wow-path.js       Where the game's AddOns folder is
tools/logo.ps1          Project logo (media/logo.png)
tools/questie.js        QuestieDB database reader (CBOR inside its .toc)
tools/questie-places.js QuestieDB positions -> map zone and x, y
tools/sqldump.js        SQL dump reader
tools/build-data.js     Data/Locale_*.lua generator (translated names)
```

## Known limitations
- Many drops have no chance in ForeverDB yet (nobody has counted them). Where it has none, the Classic (CMaNGOS) chance is used, which may differ in Forever; drops with neither (mostly new Forever mobs) show without a %. In all, about 4 in 10 drops show one. The ForeverDB dungeon API gives bosses by name only, so they're matched to an NPC by name; a few (e.g. Twin Emperors) can't be. World drops say "any mob of level X-Y" and list the mobs players have seen it on.
- ForeverDB gives chests only by name: they are matched with QuestieDB's chests of that name for their position. Recipes from lockboxes and other containers only come from QuestieDB, for the recipes ForeverDB has no source for.
- Mobs and chests QuestieDB doesn't have (some new Forever ones) show without a location. Dungeon mobs point at the dungeon entrance.
- Recipes with no source in ForeverDB or QuestieDB still show, with "Unknown source". Recipes learned automatically and recipes with neither a recipe item nor a way to learn them are left out.
- Sources learned in game only include what your characters see, and have no drop chance. The name of new chests is taken from the last world-object tooltip you saw before opening it.
- Some recipes come from generic chests that give anything at a very low chance.
- In German, Spanish and French about 480 NPCs have no translation in the data and show in English until you see them in game. In Korean, quests show in English.
- The addon's own strings are in Spanish and English; with a client in any other language they show in English. The `/rfinder debug` output is Spanish only.
- The closest location is computed when the details are shown; if you move a lot, select the recipe again to update it.
- Auction house marks use the classic auction house window; if Forever or another addon replaces it, only the tooltip alert remains.
- Chests that don't spawn anywhere in the world (they only exist as a template in the data) aren't counted as a source.

## Changelog
### 0.2.1 (2026-12-06)
- **Pinned recipes**: pin recipes from any profession (star in the details, or right-click in the list) and see them all with the new **Pinned** button next to Filters. Pinned recipes show in mob tooltips and nameplates even if they are from a profession the character doesn't have. Pins are shared by all characters.
- **Hide BoP** checkbox in the other-professions view: hides recipes that bind when picked up (useless to a character without the profession).
- Pinning a bind-on-pickup recipe of a profession the character doesn't have asks for confirmation (it couldn't be learned or traded if it drops).
- The search box and the Filters button are a bit narrower to make room for the Pinned button; the "Show learned" checkbox stays to the right of the skill bar.
- **Nameplates show the profession icon** instead of a scroll: one per profession of the recipes the enemy drops (up to three), small (14 px), centered on the health bar and a few pixels away from it, so you can tell at a glance what it's for.
- **"What's new" window**: after updating, the first login shows once (per account) what's new in this version, starting with pinned recipes. `/rfinder news` shows it again. New installs only get the first-run notice. To announce something in a future version, change `NEWS_ID` in `Modules/Welcome.lua` and the `NEWS_TEXT` texts.
- **Dungeon alert**: inside dungeons and raids Forever hides the GUID and the name of mobs ("secret values"), so nameplates and mob tooltips can't show their recipes there. Instead, when you enter a dungeon or raid, chat lists the recipes you are missing or have pinned that drop there and who drops them (new option, on by default). Where the GUID is hidden but the name isn't, mobs are now recognized by name. `/rfinder target` now also says whether the GUID and the name are hidden, which recipes are pinned or wanted, and what the nameplate shows.
- **Auction house marks now work in Forever**: the **!** on missing recipes is shown in the results list of the modern auction house (Forever doesn't use the classic window the marks were made for).

### 0.1.3 (2026-12-05)
- **Fixed a Lua error when hovering some mobs** (`Tooltip.lua:25: bad argument #1 to 'UnitGUID'`): Forever sometimes gives the tooltip's unit as a "secret" value that `UnitGUID` rejects. The mob tooltip now uses the GUID that comes with the tooltip data, and skips secret values instead of erroring.

### 0.1.2 (2026-12-05)
- **Group the list by equipment slot**: new "Group by slot" checkbox above the list (on by default). Recipes are grouped under collapsible headers by the slot of the item they make, by item type when it can't be equipped, or by the slot in the name for enchantments.
- Fixed the sort arrow and highlight of the list column headers (wrong texture paths).
- **Development setup**: the repository can live outside the game; `tools/dev-link.js` links it as "RecipeFinder [Dev]" next to the installed addon, with its own saved data, and it warns if both are enabled.

### 0.1.1 (2026-12-04)
- **Bug reports**: the options' last group is now "About": addon version, the GitHub Issues link to copy and the ForeverDB credit. New `/rfinder bug` command.
- **First-run notice**: the first time you log in with the addon, a window warns that the data comes from several sources (some from Classic) and may be wrong, and asks to report wrong data or bugs as a GitHub issue (link to copy). It shows once per account; `/rfinder welcome` shows it again, and the same text is in the options under "About".

### 0.1.0 (2026-12-04)
First release.
- **License**: the addon is released under the GPL v3 (`LICENSE` file, also included in the release zip).

- **Difficulty colors**: the Skill column is colored like the profession window: red if you can't learn it yet, then orange, yellow, green or grey depending on your skill (grey: it no longer gives points). The details show the four levels where the color changes, e.g. `300 315 330 345`. The ranges come from ForeverDB (2,241 of 2,243 recipes; most read from the Forever client). In the generated data: `colors = { orange, yellow, green, grey }` on recipes.
- **Search ignores case and accents**: "elixir", "Elixir" and "Élixir" find the same recipes (á, é, í, ó, ú, ü, ç and the like count as their plain letter; ñ stays ñ).
- **Vendor prices and reputation**: each vendor in the details shows what the recipe costs on the right: money, or the currency or items it asks for with their icon (e.g. 45 Merchant's Favor; hover the row for their names). The recipe tooltip shows it too. Recipes that need reputation say so under the Vendors header ("Requires Honored with Argent Dawn"), in green if your character already has it and red if not (the recipe item's own tooltip already shows it). The requirement is read from the recipe item's tooltip in game, so it also works for recipes new in Forever; until the game has the item cached, the Classic value is used. Prices come from ForeverDB (1,127 in money, 682 in other currencies or items); money and the trainer cost show with gold, silver and copper coin icons (the Forever client lacks `GetCoinTextureString`); ForeverDB doesn't give reputation requirements: the Classic (CMaNGOS) ones (85 recipes) are only a fallback. In the generated data: `price` and `costs` on vendor sources, `rep` / `repRank` on recipes.
- **Fixed**: the window title ("RecipeFinder - Character", which opens the character menu) could be hidden behind the window's metal border. It is now placed above the border and the template's title bar every time the window opens.
- **Options in collapsible groups**: the options page no longer runs off the screen. Options are grouped into General, Tooltips, Vendors/auction house/nameplates and Data, each with a header like the details' sections (click to open or close it; only General is open the first time, and what you open is remembered). The page scrolls if everything is open.
- **Fixed**: trainers and vendors of the other faction were showing. The faction filter now covers trainers too, and NPCs that ForeverDB lists for both factions take QuestieDB's faction when it has one (e.g. Sutara Plainstalker in Mulgore) or the faction of the capital city they stand in (e.g. the Smokywood Pastures vendors in Orgrimmar and Stormwind).
- **Forever or Classic chance**: Classic drop chances show with "~" and a duller gold, in the details and in tooltips; hovering a row in the details says where its chance comes from (measured in Forever over N kills, Classic, or ForeverDB). ForeverDB's recipe list doesn't say where its chances come from: the ones equal to CMaNGOS's are marked as Classic (796 of 886). In the generated data, `classic = true` / `kills = N` on drops and chests, and a negative chance in `D.worldDrops` means Classic.
- **Fixed**: wrong required skill on some recipes (e.g. "Manual: Heavy Silk Bandage" showed 125 instead of 180). The recipe tooltip also includes the tooltip of what it makes, and the bandage needs First Aid 125 to *use*; the addon took that line. Now it takes the highest "Requires" value in the tooltip. Values read the old way are discarded and read again; the ones from trainer windows are kept.
- **Selected recipe and hover like the profession window's list**: the selected row uses the game's `Professions_Recipe_Active` texture and hovering uses `Professions_Recipe_Hover` (read from the game with `/rfinder frame`). On a client without them, the old blue highlight is kept.
- **Fixed**: error when opening a vendor that sells recipes (`GetMerchantItemInfo` no longer exists in the Forever client; the stock is now read with `C_MerchantFrame.GetItemInfo`).
- **Fixed**: vendor marks showed a yellow **!** on recipes you already know. The addon now reads the tooltip of that vendor slot (the one that says "Already known") instead of the generic item tooltip. And recipes the current character already knows get no mark at all, not even the blue one for your other characters (those still show in the recipe tooltip's "Missing for:" and in the chat summary).
- **`/rfinder frame`** with the mouse over something now also saves the full detail (children included) to the SavedVariables file, not only a few chat lines; it also accepts a dotted path to a frame without a global name.
- **Data from ForeverDB.net**: all the recipe data now comes from WoW Forever itself through ForeverDB's API, instead of vanilla CMaNGOS data plus QuestieDB: 2,243 recipes (new Forever ones included) with the skill to learn them, Forever trainers and vendors with their position, quests, and mobs and chests with the chance seen in Forever where known. QuestieDB only adds where mobs and chests are, who gives quests and the sources ForeverDB doesn't know yet. New generator `tools/build-foreverdb.js`; `Data/Recipes.lua`, `Data/WorldDrops.lua` and `Data/Questie.lua` are replaced by `Data/ForeverDB.lua`. "Data from ForeverDB.net" credit under the details and in the options (link to copy).
- World drops from ForeverDB show as "Any mob of level X-Y" followed by the mobs it has been seen on.
- **Section headers like the profession window's**: the details' sections use the same textures as the categories in Forever's profession recipe list, read from the game with `/rfinder frame` (`common-button-list-collapseExpand` bar, gold title in the game's 15 pt font, `common-button-list-minus` -/+ on the right). On a client without those textures, the old blue headers are kept.
- Recipe item quality and "binds when picked up" now come from ForeverDB for every recipe item (969 recipes bind when picked up in Forever).
- **Classic drop chances** (CMaNGOS) on the 1,115 mob drops that have no % in ForeverDB, mostly world drops. With the boss chances, 2,210 of 5,195 drops now show a %.
- **Dungeon boss drop chances measured in Forever**: taken from ForeverDB's dungeon loot tables (kills counted by players), they replace the missing or Classic % on 120 boss drops, and 94 boss drops that weren't listed as a source are added.
- **Fixed**: dungeon mobs showed "? - Orgrimmar" instead of "Ragefire Chasm - Orgrimmar": QuestieDB's dungeon map IDs don't exist in the Forever client. The dungeon name is now taken from the game through its instance ID (from ForeverDB's dungeon list), so it's translated; a few new Forever places ForeverDB doesn't list show in English.
- **New look** copied from Forever's profession window: metal frame with the profession as round portrait, page background, panels with the profession cards' gradient background, skill bar and search box with magnifying glass.
- **`/rfinder frame`**: developer helper that prints the textures of the UI element under the mouse; `/rfinder frame Name` dumps a whole game window (textures, fonts, colors, positions) to the SavedVariables file, to copy its design.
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

## Reporting bugs
Open an issue at https://github.com/quaantax/RecipeFinder/issues saying what happened and, if a Lua error shows up, paste it (turn them on with `/console scriptErrors 1`). Include what `/rfinder bug` prints (addon version, client build and language). The link is also in the options, under "About".

## License
RecipeFinder is free software, released under the **GNU General Public License v3** (see `LICENSE`): you can use, share and modify it, and anything you distribute based on it must be GPL v3 too, with its source.

The data it ships comes from:
- **ForeverDB.net** (https://foreverdb.net): recipe data, GPL v3 with its attribution term: reuse it only with the credit "Data from ForeverDB.net" and a link to the site (the addon shows it under the details and in the options).
- **QuestieDB**: positions of mobs and chests, and quest givers (GPL v3).
- **CMaNGOS Classic-DB**: Classic drop chances and reputation requirements (GPL v3).
- **AzerothCore**: translated NPC, chest and quest names in `Data/Locale_*.lua` (AGPL v3; GPL v3 section 13 allows combining them, and those files keep their AGPL v3 terms).

World of Warcraft and its content are the property of Blizzard Entertainment.
