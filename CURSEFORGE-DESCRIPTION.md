**RecipeFinder** shows the profession recipes your characters are missing in **World of Warcraft Forever** and **where to get each one**, without looking them up on a website.

### Features
- **Recipe window** (`/rfinder` or the minimap icon) that looks like Forever's own profession window: one tab per profession, search box, category filters and the recipes you don't know yet.
- **Grouped list**: recipes grouped by equipment slot (head, chest, two-hand...) or item type, with collapsible headers.
- **Difficulty colors** on the required skill (red, orange, yellow, green, grey), like the profession window.
- **Where to get it**, for the selected recipe:
  - mobs that drop it, with level, rank, **drop chance** and location;
  - world drops, chests and containers;
  - **vendors with the price** (money, or the currency or items they ask for) and the **reputation** required;
  - quests and who gives them; trainers and their cost.
- **Click a location** to open the map and set a waypoint (TomTom supported).
- **This zone**: one click lists the recipes from all your professions that you can get where you are, and the list follows you as you move.

### Pinned recipes
- Pin any recipe with the **★** next to its name, or **right-click** it in the list, from **any profession**, even one this character doesn't have.
- The **Pinned** button shows all your pinned recipes, grouped by profession.
- Mobs that drop a pinned recipe list it in their **tooltip** and show its **profession icon** next to their health bar, until you learn it.
- Pins are **shared by all your characters**: pin on your main, farm on your alt.
- Pinning a recipe that binds when picked up, of a profession this character doesn't have, asks first (it couldn't be learned or traded).

### Trainers guide
- The **Trainers** tab opens a guide to profession ranks for every profession, gathering ones included.
- A **line with the four ranks** (Apprentice 1-75, Journeyman 75-150, Expert 150-225, Artisan 225-300) and your skill on it; click a rank to see what it needs (character level and skill) and what you are missing.
- **Its trainers of your faction**, with the nearest one marked; click one for the map and a waypoint.
- **Cooking, Fishing and First Aid**: the book or quest of each rank and who sells or gives it, with a guide to **Nat Pagle's four fish** and where to catch them.
- **Annora** (Artisan Enchanting) with a picture of where she is inside Uldaman.
- When a profession can learn its next rank, a **message on screen and in chat** says so, the tab glows and the minimap button shows a **!**.

### Commerce Authority
- A tab about your faction's supply organization, the **Azeroth Commerce Authority** for the Alliance or **Durotar Supply and Logistics** for the Horde: your reputation, your Merchant's Favor and the camp on the map.
- **How the supply crates work** and **every way to raise the reputation**, step by step, with a map marker for each camp NPC.
- Your profession's **recipes for Favor**, grouped by the reputation they need, with their price and which ones you already know.
- **Most profitable crates**: every Waylaid crate sorted by gold per Favor, with its cheapest bundle and what it costs to fill, using **TradeSkillMaster** or **Auctionator** prices. Shift-click a crate to link it in chat.
- A **Guide** button walks you through the screen.

### Alerts while you play
- **Mob tooltips** list the recipes they drop that you are missing or have pinned, with the chance.
- **Enemy nameplates** show the profession icon of those recipes.
- **Dungeons**: inside instances the game hides which mob is which, so when you enter a dungeon or raid, chat lists the recipes you want that drop there and who drops them.
- **Vendors and auction house**: a **!** on recipes you or your other characters are missing; vendors also list them in chat (handy with limited stock).
- **All your characters**: recipe tooltips say who is missing a recipe and who already knows it; you can browse another character's list.

### Also
- Browse professions you don't have (with a **Hide BoP** option).
- Search ignores case and accents.
- English and Spanish interface.

### About the data
The recipe data comes from **ForeverDB.net**, mob and chest positions from **QuestieDB**, and, where there is no Forever data yet, **Classic** (CMaNGOS). Some of it may be wrong or out of date in Forever. Drop chances that come from Classic are marked with **~**.

**Data from [ForeverDB.net](https://foreverdb.net).**

### Found a bug or wrong data?
Please open an issue on GitHub: https://github.com/quaantax/RecipeFinder/issues

Say what happened and, if a Lua error shows up, paste it (turn errors on with `/console scriptErrors 1`). Type `/rfinder bug` in game to see the version to include.

### Commands
- `/rfinder`: open or close the window
- `/rfinder options`: options
- `/rfinder target`: recipes dropped by your target
- `/rfinder trainers`: open the trainers guide
- `/rfinder bug`: version info for bug reports
- `/rfinder welcome`: show the first-run notice again
- `/rfinder news`: show what's new in this version

### License
GPL v3. Source code: https://github.com/quaantax/RecipeFinder
