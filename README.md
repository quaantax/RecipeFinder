# RecipeFinder (Recipes + trainer guides)

A World of Warcraft **Forever** addon (client `_forever_`, Interface `16001`) that shows the profession recipes you are missing and **where to get them**, without having to look them up on Wowhead.

## What it does

### Recipe window (`/rfinder`, or left-click the minimap icon)

RecipeFinder is also listed in the minimap's **Addons** menu (the addon compartment, top right): left-click opens the window, right-click the options, and its tooltip shows the ranks you can learn. It stays there even if you hide the minimap icon.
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
- **Search box** by name (the English name or the one in your game language, whichever you type) and **filter dropdown** by category (Loot, Chest / object, Container, Quest, Vendor, Trainer; all on by default). Above the filter button, the **Show learned** checkbox adds the recipes you already know to the list, greyed out with a green check (remembered).
- **Group by slot** checkbox, next to "Show learned" (on by default, remembered): the list is split by the equipment slot of what the recipe makes (Head, Chest, Two-Hand…, in character-sheet order), or by item type for things you can't equip (Potion, Food & Drink…). Enchanting recipes are grouped by the slot in their name (Bracer, Cloak…), and the slot is left out of their name in the list ("Crusader" under "Weapon"). Each group has a header with its recipe count; click it to collapse or expand it. The chosen sort order applies inside each group.
- **Pinned recipes**: pin any recipe, from any profession, with the **star** next to its name in the details or by **right-clicking** it in the list (pinned recipes get a small star on their icon). The **Pinned (n)** button next to Filters switches the list to your pinned recipes from every profession, grouped by profession (search and filters still apply); click it again or pick a profession tab to go back. Pinned recipes also show in **mob tooltips and nameplates**, even if they are from a profession this character doesn't have, until the character learns them (world drops excepted: they are never marked on mobs). Pins are shared by all your characters (saved in `RecipeFinderDB.pinned`), so you can farm a recipe on one character for another. Pinning a recipe that **binds when picked up** from a profession this character doesn't have asks for confirmation first, since if it drops this character couldn't learn it or give it to another.
- **Trainers guide**: the **Trainers** tab (top menu: **Recipes | Trainers**, under the title and above every screen; the tab gets a pulsing gold glow, like a chat tab with a new message, when one of your professions can learn its next rank; the minimap icon then shows a pulsing yellow **!**, and its tooltip lists which ranks you can learn. The first time you open the window with a rank to learn, a one-time tip under the tab (the game's tutorial box: glowing gold border, an arrow pointing at the tab, a title and a close button) tells you to open it; it is shown once ever, for all your characters) opens a screen of its own, like the options: one panel, full width, instead of the list and the details. The **Recipes** tab returns. At the top, an icon per profession, yours first (gathering ones included: Herbalism, Mining, Skinning) and the rest greyed out, with a pulsing gold border on those that can learn their next rank; the side tabs also switch it. The panel has:
  - **Ranks line** at the top: the four ranks as tabs (Apprentice 1-75, Journeyman 75-150, Expert 150-225, Artisan 225-300), each with its state (Learned, You can learn it, or the level and skill it needs), over a 0-300 bar filled up to your skill, with your current cap marked in red and "You: 172/225" under it. Click a rank to see only that rank; it opens on your next one. The rank you can learn now glows like the button.
  - The chosen rank, in a gold box ("Your next step" when it is the next one): your skill, a check or a cross for each requirement (character level, skill and how much is missing), whether you can learn it now, are stuck at the cap or must learn the previous rank first, and the nearest trainer that teaches it. Below, its trainers of your faction in two columns, sorted by zone (Apprentice: every trainer). Click one for the map and a waypoint; the nearest one to you (same continent) is marked "Nearest".
  - **Cooking, Fishing and First Aid**: their trainers teach up to Journeyman; for Expert the tab names the book (Expert Cookbook, Expert Fishing - The Bass and You, Expert First Aid - Under Wraps) and who sells it, and for Artisan the quest (Clamlette Surprise, Nat Pagle, Angler Extreme, Triage) and who gives it, with their locations. For Nat Pagle's fishing quest the tab adds a short guide (requirements, open water, catch rate, lure, route) and where to catch each of the four fish (Feralas Ahi, Sar'theris Striker, Savage Coast Blue Sailfin, Misty Reed Mahi Mahi): click one for the map and a waypoint, hover for the exact spot. The spots are in `tools/trainer-ranks.js`, checked against Forever and Classic guides.
  - Special trainers carry a note: **Annora**, the only Artisan Enchanting trainer, is inside Uldaman (her location points to the back entrance; hover for how to reach her). Trainers inside a dungeon also get a small map of the zone, drawn with the game's own map art, with the entrance marked (click it for a waypoint). Annora gets a picture of the Uldaman map instead, with her spot circled in red (`Textures/AnnoraUldaman.tga`, made by `tools/annora-map.ps1` from the in-game screenshot `media/annora-uldaman.png`).
  - The few Forever trainers whose rank isn't known are listed apart (rank unknown). Specialization trainers (Armorsmith, Gnomish Engineering, Dragonscale Leatherworking…) are left out: they only teach their recipes.
  - `/rfinder trainers` (or `instructores`) opens it. ForeverDB doesn't say which rank each trainer teaches, and NPC titles are misleading (an "Expert Enchanter" teaches up to Journeyman), so the ranks come from `tools/trainer-ranks.js`, a list checked against the [WoW Forever trainer guide on Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/profession-trainers/) and the Classic trainer pages on [wow-professions.com](https://www.wow-professions.com/classic/enchanting-trainers-classic-wow).
- **Commerce Authority** tab (Horde: **Durotar Supply**), third in the top menu, with the Merchant's Favor icon: a guide to the **Azeroth Commerce Authority** / **Durotar Supply and Logistics** reputation, on the same screen as the trainers guide (the profession icons and the side tabs pick the profession). A box with your standing, your Merchant's Favor and the camp (Three Corners in Redridge / outside the Crossroads in the Barrens); **How the supply crates work** (Waylaid Supplies: where they drop, how to fill and hand them in, what the Favor buys); **How to raise reputation** (first crate, Craftsman's Writs, the one-time quests, Forged Delivery Receipts from Friendly, legacy perks, standings); **Most profitable crates**: the 30 Waylaid crates, from the least to the most gold per Merchant's Favor. For each crate, its cheapest bundle at the Auction House, what it costs to fill (that bundle, plus the empty crate's own price if it is not in your bags), the Favor it gives and the gold per Favor (prices from **TradeSkillMaster** (DBMarket, else DBMinBuyout) or **Auctionator** (last scan); with both installed, a dropdown picks which one, saved in the options; with neither, a note asks for one). Crates in your bags are marked, and a refresh button next to the price source reads the prices and your bags again (for when you are buying materials and filling crates); hover a crate for its tier, its Favor, the empty crate's price (added or not), the cheapest bundle, the total and every bundle with its price; shift-click a crate to link it in chat. ForeverDB doesn't have the Favor per crate yet, so it starts with an estimate from player guides (common crate: Apprentice 5, Journeyman 10, Expert 15, Artisan 20; marked with ~); when you hand in a crate, the addon notes the Favor it gave (the Favor rises as a Sealed Crate leaves your bags; it keeps the lowest seen, since Performance Bonus and the first crate give more) and uses that for its tier. Crate data: `Data/Crates.lua`. A **Guide** button next to the title starts a short tour of the screen: a tutorial box points at each section in turn (your standing, how the crates work, reputation, most profitable crates, prices, a crate row, recipes, camp NPCs) and says what it is for, with Back and Next; sections that are collapsed or empty are skipped. Both guides show each step on its own card, and a step that names a camp NPC (who to hand crates in to, who sells the receipts) has a marker under it: click for the map and a waypoint. Then the profession's **recipes for Merchant's Favor** of your faction, grouped by the reputation they require (no requirement, then Neutral to Exalted, each group saying whether you already have it; ForeverDB doesn't have this, so it is read from the recipe's in-game tooltip, and recipes the game hasn't sent yet wait in a last group until they arrive), by skill within each group, with their price, the known ones greyed out with a check, and how many you miss and the Favor they cost (hover: the game's item tooltip, with the reputation it needs; click: open it in the list); and the **camp NPCs** (crates, receipts, supply officer, Pack Kodo and the recipe vendors), click for the map and a waypoint. The guide text comes from player guides (wowforever.be, December 2026), the recipes and prices from ForeverDB; data in `Modules/Commerce.lua`.
- **Can learn now** checkbox under the list, on the right: hides recipes that need more skill than you have now (remembered). Not applied when viewing a profession you don't have.
- **This zone** button, at the top right (level with the skill bar): switches the list to the recipes of **all your professions** that you can get where you are, grouped by profession (like the pinned view; click again to go back). It counts mobs that drop them, vendors, trainers, chests and quest givers in your zone (or city; caves and buildings count as their zone), with the faction filter applied. Inside a dungeon or raid, the ones from that instance; outside, dungeon mobs don't count (their position is the entrance). World drops and containers don't count. The header says "Recipes in <zone>", the tooltip names the zone, and the list follows you when you change zones. A **Show all professions** checkbox under the list (only in this view, remembered) adds the recipes of professions you don't have.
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
- **Nameplates**: the **profession icon** next to enemies that drop recipes you are missing or have pinned (one icon per profession, up to three, e.g. Tailoring and Enchanting; 14 px, centered on the health bar with a small gap). When Questie shows its bag icon there (a mob that drops a quest item), ours goes to its left instead of covering it. The game doesn't let addons measure nameplates, so Questie's icon is found by what it is (an unnamed child frame of the nameplate with an .Icon texture), not by position.
- **Recipe item tooltips**: where to get it and **which characters are missing it** ("Missing for: Alice (150), Bob (80)"), in their class color, with their profession skill in green if they can already learn it or in red if not. "Missing for:" is red. Below, **who already knows it** ("Known by: Carol"), in green. This also works for **new Forever recipes** that aren't in the vanilla data: they are recognized as Recipe-class items (the profession comes from the item subclass), and whether you know them comes from the game tooltip's "Already known" line or from the name saved when opening the profession window.
- **Vendors and auction house**: a **!** on missing recipes (at the auction house, in the "Buy" results list of Forever's modern auction window; the classic window is also supported): yellow if you are missing it, blue if only another of your characters is (when this one doesn't have the profession). Recipes this character already knows get no mark. When you open a vendor, chat lists its recipes your characters are missing, with the stock if limited.

- **Entering a dungeon or raid**: chat lists the recipes you are missing or have pinned that drop there, with the profession icon, a star for pinned ones, and who drops each (with chance), e.g. "Plans: Crusader's Chain Leggings - Targorr the Dread (3%)". Inside instances Forever hides which mob is which (GUID and name are "secret values"), so nameplates and mob tooltips can't mark them there; this tells you who to look for. Shown once per instance (option "Chat alert when entering a dungeon").

- **New profession rank**: when a profession (also Herbalism, Mining and Skinning) reaches the skill, and your character the level, needed for its next rank, a message in the middle of the screen and in chat says so ("You can now learn Expert Tailoring (150-225)."), with up to three trainers that teach it and their zone. Once per rank and character (option "Alert when you can learn a new profession rank"); also checked when you level up.

To know what your other characters are missing, each one saves its professions and recipes when it logs in: **log in once with each character** (and open their profession windows for complete detection). Only characters on the same realm and faction are counted.

World drops (recipes dropped by more than 20 mobs) are not flagged on mobs or nameplates, so the whole game isn't covered in alerts, not even when pinned (they would mark dozens of mobs for a tiny chance).

### Options
In the **gear tab** (at the bottom of the right edge of the window) and also in the game's **Options → AddOns → RecipeFinder**. Shared by all your characters.

| Option | Default |
|---|---|
| Minimap icon | Yes |
| Icon on enemy nameplates (with a sample nameplate below it, dimmed when off) | Yes |
| Alerts in mob tooltips | Yes |
| Alerts in recipe tooltips | Yes |
| Show which characters are missing a recipe | Yes |
| Show which characters already know a recipe | Yes |
| Mark recipes at vendors and the auction house | Yes |
| Chat alert when opening a vendor | Yes |
| Chat alert when entering a dungeon | Yes |
| Alert when you can learn a new profession rank | Yes |
| List tooltip only with Shift | Yes |
| Show vendors and quests of the other faction | No |

### Commands
| Command | What it does |
|---|---|
| `/rfinder` or `/recipefinder` | Opens/closes the window |
| `/rfinder options` | Opens the options tab |
| `/rfinder target` | Lists the recipes dropped by your target |
| `/rfinder trainers` (or `instructores`) | Opens the trainers guide |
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

Generates `Data/ForeverDB.lua` (recipes, world drops, NPCs, quests, containers, chests and each profession's trainers with the rank they teach). Every API answer is cached in `tools/cache/foreverdb/api/`, so later runs only ask for what's new; delete that folder to download everything again (for a new Forever build). The first run makes about 1,900 requests (the 9 professions, each recipe item and each dungeon's loot table) and, with the free limit of 30 a minute, takes about an hour. `--offline` uses only the cache, without asking the API.

```
node tools/build-crates.js
```

Generates `Data/Crates.lua`: the Waylaid crates (tier, level and the bundles each one takes) and the Sealed crates they turn into, from ForeverDB's `/merchants-favor` (1 request; `--offline` uses the cache).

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

Generates `Data/Locale_*.lua` (if the translation tables are missing, they are generated empty). It also translates the trainers listed in `Data/ForeverDB.lua` (`D.trainers`), so after regenerating that file with new trainers, run it again. It also writes the CMaNGOS recipe data to `tools/out/`: the addon doesn't load it, but `build-foreverdb.js` takes the Classic drop chances from there, so run `build-data.js` first (without it, those chances are left out). `build-foreverdb.js` also reads the recipes' reputation requirements straight from `tools/cache/ClassicDB.sql` (without it, they are left out).

### Packaging a release
Set the version in `## Version:` in `RecipeFinder.toc` and run:

```
node tools/package.js
```

It writes `dist/RecipeFinder-<version>.zip` with a `RecipeFinder/` folder inside (unzip it into `Interface/AddOns`). It only contains the TOC, the files it loads, the images in `Textures/` and `README.md` (and `LICENSE` if there is one), never `tools/`; it stops if the ForeverDB key appears in any packaged file. `dist/` is ignored by git. `CHANGELOG.md` is the version history: add the new version's section before pushing the tag, because CurseForge's webhook packages each pushed tag and shows that file as its changelog (`manual-changelog` in `.pkgmeta`); it is not in the zip. `CURSEFORGE.md` has the texts to paste on CurseForge (summary, changelog and an upload checklist) and `CURSEFORGE-DESCRIPTION.md` the project description alone, to copy whole; neither is in the zip. `media/` has the project logo (512×512, drawn by `tools/logo.ps1`, no game art) the screenshots for the project page and the source of the guide images (`annora-uldaman.png`, plus `annora-uldaman-marked.png`, a preview of the result); not in the zip either.

## Layout

```
RecipeFinder.toc        Manifest: game version and files to load
Core.lua                Startup, professions, known recipes, faction,
                        real required skill, options and commands
Locales/enUS.lua        English UI strings (base for every language)
Locales/esES.lua        Spanish UI strings (only with a Spanish client)
Data/ForeverDB.lua      Recipes, world drops, NPCs, quests, chests, containers and trainers (GENERATED)
Data/Crates.lua         Waylaid supply crates and their bundles (GENERATED)
Data/Locale_*.lua       Translated NPC, chest and quest names, one per language (GENERATED)
Modules/Location.lua    Positions of NPCs and chests (zone and x, y); map and waypoints
Modules/Tooltip.lua     Lines in mob and recipe tooltips
Modules/Nameplates.lua  Nameplate icon
Modules/Options.lua     Options page (window and game menu)
Modules/Welcome.lua     First-run notice (data may be wrong; report issues on GitHub)
Modules/Shops.lua       Marks and alerts at vendors and the auction house
Modules/Learn.lua       Records where the recipes you see in game come from (loot, vendors, quests)
Modules/Minimap.lua     Minimap button and entry in the minimap's Addons menu
Modules/Prices.lua      Auction House prices from TradeSkillMaster or Auctionator (whichever is installed, or the one you pick)
Modules/Commerce.lua    Commerce Authority guide: camps, NPCs, reputation, Merchant's Favor recipes, crate costs and learned Favor per crate
Modules/Browser.lua     Main window: list, filters and details; trainers and Commerce Authority guides
Textures/               Images for the trainers guide (Annora in Uldaman)
tools/foreverdb.js      ForeverDB API client (key, cache, request limit)
tools/trainer-ranks.js   Which rank each trainer teaches, ranks learned from a book or quest, notes (by hand, with sources)
tools/build-foreverdb.js  Data/ForeverDB.lua generator
tools/build-crates.js   Data/Crates.lua generator (Waylaid crates and their bundles, from ForeverDB's Merchant's Favor page)
tools/package.js        Release zip (dist/RecipeFinder-<version>.zip)
tools/dev-link.js       Test version linked into the game (RecipeFinder [Dev])
tools/wow-path.js       Where the game's AddOns folder is
tools/logo.ps1          Project logo (media/logo.png)
tools/annora-map.ps1    Annora image for the trainers guide (Textures/AnnoraUldaman.tga)
tools/questie.js        QuestieDB database reader (CBOR inside its .toc)
tools/questie-places.js QuestieDB positions -> map zone and x, y
tools/sqldump.js        SQL dump reader
tools/build-data.js     Data/Locale_*.lua generator (translated names)
```

## Known limitations
- Many drops have no chance in ForeverDB yet (nobody has counted them). Where it has none, the Classic (CMaNGOS) chance is used, which may differ in Forever; drops with neither (mostly new Forever mobs) show without a %. In all, about 4 in 10 drops show one. The ForeverDB dungeon API gives bosses by name only, so they're matched to an NPC by name; a few (e.g. Twin Emperors) can't be. World drops say "any mob of level X-Y" and list the mobs players have seen it on.
- ForeverDB gives chests only by name: they are matched with QuestieDB's chests of that name for their position. Recipes from lockboxes and other containers only come from QuestieDB, for the recipes ForeverDB has no source for.
- Mobs and chests QuestieDB doesn't have (some new Forever ones) show without a location. Dungeon mobs point at the dungeon entrance.
- Raids that aren't open in Forever yet (Molten Core, Blackwing Lair, Zul'Gurub, Ruins and Temple of Ahn'Qiraj, Naxxramas) are dropped as sources: ForeverDB lists their Classic loot anyway. Recipes that only dropped there are left out. The list is `CLOSED_RAIDS` in `tools/build-foreverdb.js`; when a raid opens, remove it and rebuild.
- Recipes with no source in ForeverDB or QuestieDB still show, with "Unknown source". Recipes learned automatically and recipes with neither a recipe item nor a way to learn them are left out.
- Sources learned in game only include what your characters see, and have no drop chance. The name of new chests is taken from the last world-object tooltip you saw before opening it.
- Some recipes come from generic chests that give anything at a very low chance.
- In German, Spanish and French about 480 NPCs have no translation in the data and show in English until you see them in game. In Korean, quests show in English.
- The addon's own strings are in Spanish and English; with a client in any other language they show in English. The `/rfinder debug` output is Spanish only.
- The closest location is computed when the details are shown; if you move a lot, select the recipe again to update it.
- Auction house marks use the classic auction house window; if Forever or another addon replaces it, only the tooltip alert remains.
- Chests that don't spawn anywhere in the world (they only exist as a template in the data) aren't counted as a source.

## Changelog
See [CHANGELOG.md](CHANGELOG.md).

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
