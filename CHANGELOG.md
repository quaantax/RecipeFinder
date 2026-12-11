# RecipeFinder changelog

Newest version first. When a tag is pushed, CurseForge packages the release and uses this file as the file's changelog (`manual-changelog` in `.pkgmeta`), so add the new version's section before tagging.

### 0.5.0 (2026-12-12)
- **Commerce Authority tab**: a new screen about your faction's supply organization, the Azeroth Commerce Authority for the Alliance or Durotar Supply and Logistics for the Horde (where the tab is called **Durotar Supply**). A card with your reputation, your Merchant's Favor and the camp (click for the map); how the Waylaid supply crates work and every way to raise the reputation, step by step, with a map marker for each camp NPC they name; the camp NPCs; and the profession's recipes sold for Favor, grouped by the reputation they need (and whether you have it), with their price and the ones you already know greyed out.
- **Most profitable crates**: the 30 Waylaid crates sorted by gold per point of Favor, with each crate's cheapest bundle and its cost to fill, the empty crate's price added only if it isn't in your bags. Prices come from **TradeSkillMaster** or **Auctionator** (a dropdown picks one if you have both). The Favor per crate starts as an estimate (marked ~) and is replaced by what you actually get when you hand one in. Crates in your bags are marked; hover for every bundle and the cost breakdown; shift-click to link a crate in chat; a button refreshes the list while you buy and fill crates.
- **Guide** button on that screen: a short tour that points at each section and explains it.
- **New top menu**: Recipes, Trainers and Commerce Authority are now tabs with icons under the title (the old Trainers and Back buttons are gone). The **This zone** button moved to the top right of the details.
- **New rank reminder**: when a profession can learn its next rank, the minimap button shows a pulsing **!** (its tooltip lists them), and the first time ever you open the window with a rank to learn, a tip points to the Trainers tab.
- Search finds recipes by their English name too, and by the game's name before it is cached.
- RecipeFinder is now in the minimap's **Addons** menu (top right), even with the minimap button hidden.
- The window can be closed in combat.
- The addon is now called **RecipeFinder (Recipes + trainer guides)**.
- The "What's new" window shows these notes once.

### 0.4.1 (2026-12-08)
- **Recipes in this zone**: new **This zone** button, left of Trainers. It lists the recipes from all your professions that you can get where you are (mobs that drop them, vendors, trainers, chests and quest givers in your zone or city; inside a dungeon or raid, the ones from that instance), grouped by profession. The list follows you as you change zones. A **Show all professions** checkbox under the list adds professions you don't have.
- Grouped by slot, enchanting recipes no longer repeat the slot in their name ("Crusader" under "Weapon").
- Bigger source icons in the recipe list.
- Nameplates: the profession icon no longer covers Questie's quest item icon; it goes to its left.
- Options: the nameplate option shows a sample nameplate with the icon.
- The "What's new" window shows these notes once.

### 0.3.3 (2026-12-08)
- **Recipe list updated**: the recipe data has been rebuilt.
- Data: recipes from raids that aren't in WoW Forever yet (Molten Core, Blackwing Lair, Zul'Gurub, Ahn'Qiraj, Naxxramas) no longer show; 21 recipes that only dropped there are gone, and those raids' bosses are no longer listed as sources of other recipes.

### 0.3.2 (2026-12-07)
- Fix: in 0.3.1 the interface showed its Spanish texts on every client, whatever its language. English (and any other non-Spanish) clients are back in English. Players on those clients see the "What's new" window once more, now in their language.

### 0.3.1 (2026-12-07)
- **Trainers guide**: new **Trainers** button at the top right of the window. It opens a screen of its own with a **ranks line** at the top (Apprentice 1-75, Journeyman 75-150, Expert 150-225, Artisan 225-300, with your skill on a bar and the state of each rank); click a rank to see what it needs, what's missing, the nearest trainer and all its trainers of your faction with their location on the map. It opens on your next rank. The button, the profession icon and the rank tab glow when you can learn a new rank. A row of icons switches profession, gathering ones included. `/rfinder trainers` opens it.
- **New rank alert**: when a profession (gathering ones included) reaches the skill and level for its next rank, a message on screen and in chat says so and which trainers teach it (new option, on by default).
- Data: the trainers of every profession (Herbalism, Mining and Skinning included) from ForeverDB, with translated names. Which rank each one teaches is a hand-made list checked against WoW Forever and Classic trainer guides (NPC titles are one rank off), with the books and quests of the Cooking, Fishing and First Aid ranks (plus a guide to Nat Pagle's quest with where to catch each of its four fish), and Annora (Artisan Enchanting) inside Uldaman, shown with a picture of the Uldaman map with her spot circled in red.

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
