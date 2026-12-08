# CurseForge: text to paste

Not part of the addon (not in the release zip). Copy each block into the matching field when creating the project or uploading a file.

## Project name
RecipeFinder

## Summary (short description, one line)
Shows the profession recipes you are missing in WoW Forever and where to get them: drops with chances, vendors with prices, quests and trainers.

## Description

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
- The **Trainers** button opens a guide to profession ranks for every profession, gathering ones included.
- A **line with the four ranks** (Apprentice 1-75, Journeyman 75-150, Expert 150-225, Artisan 225-300) and your skill on it; click a rank to see what it needs (character level and skill) and what you are missing.
- **Its trainers of your faction**, with the nearest one marked; click one for the map and a waypoint.
- **Cooking, Fishing and First Aid**: the book or quest of each rank and who sells or gives it, with a guide to **Nat Pagle's four fish** and where to catch them.
- **Annora** (Artisan Enchanting) with a picture of where she is inside Uldaman.
- When a profession can learn its next rank, a **message on screen and in chat** says so, and the button glows.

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

## Changelog for 0.4.1
- **Recipes in this zone**: new **This zone** button, left of Trainers. It lists the recipes from all your professions that you can get where you are (mobs that drop them, vendors, trainers, chests and quest givers in your zone or city; inside a dungeon or raid, the ones from that instance), grouped by profession. The list follows you as you change zones. A **Show all professions** checkbox under the list adds professions you don't have.
- Grouped by slot, enchanting recipes no longer repeat the slot in their name ("Crusader" under "Weapon").
- Bigger source icons in the recipe list.
- Nameplates: the profession icon no longer covers Questie's quest item icon; it goes to its left.
- Options: the nameplate option shows a sample nameplate with the icon.
- The "What's new" window shows these notes once.

## Changelog for 0.3.3
- **Recipe list updated**: the recipe data has been rebuilt.
- Data: recipes from raids that aren't in WoW Forever yet (Molten Core, Blackwing Lair, Zul'Gurub, Ahn'Qiraj, Naxxramas) no longer show. 21 recipes that only dropped there are gone, and those raids' bosses are no longer listed as sources of other recipes. Onyxia's Lair stays.

## Changelog for 0.3.2
- Fix: in 0.3.1 the interface showed its Spanish texts on every client, whatever its language. English (and any other non-Spanish) clients are back in English. Players on those clients see the "What's new" window once more, now in their language.

## Changelog for 0.3.1
- **Trainers guide**: new **Trainers** button at the top right of the window. A ranks line (Apprentice 1-75, Journeyman 75-150, Expert 150-225, Artisan 225-300) with your skill; click a rank to see what it needs, what you are missing, the nearest trainer and all its trainers of your faction on the map. Gathering professions included. `/rfinder trainers` opens it.
- Cooking, Fishing and First Aid: the book or quest of each rank, with a guide to Nat Pagle's quest and where to catch its four fish.
- Annora (Artisan Enchanting) is inside Uldaman: the guide shows a picture of where she is.
- **New rank alert**: when a profession can learn its next rank, a message on screen and in chat says which trainers teach it (can be turned off in the options). The Trainers button, the profession icon and the rank glow.
- Trainer ranks come from a hand-made list checked against WoW Forever and Classic trainer guides.

## Upload checklist
- File: `dist/RecipeFinder-0.4.1.zip` (made with `node tools/package.js`).
- Display name: `RecipeFinder 0.4.1`. Release type: Release.
- Game version: pick the one that matches WoW Forever (Interface 16001) if CurseForge lists it.
- Changelog: comes from `CHANGELOG.md` when the webhook packages the tag; for a manual upload, paste the "Changelog for 0.4.1" block above.
- License: GNU General Public License v3 (GPLv3).
- Source: https://github.com/quaantax/RecipeFinder ; Issues: https://github.com/quaantax/RecipeFinder/issues
