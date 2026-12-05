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
- **Difficulty colors** on the required skill (red, orange, yellow, green, grey), like the profession window.
- **Where to get it**, for the selected recipe:
  - mobs that drop it, with level, rank, **drop chance** and location;
  - world drops, chests and containers;
  - **vendors with the price** (money, or the currency or items they ask for) and the **reputation** required;
  - quests and who gives them; trainers and their cost.
- **Click a location** to open the map and set a waypoint (TomTom supported).
- **Alerts**: mob tooltips list the recipes they drop that you are missing; a scroll icon on enemy nameplates; a **!** on missing recipes at vendors and the auction house.
- **All your characters**: recipe tooltips say who is missing a recipe and who already knows it; you can browse another character's list.
- **Grouped list**: recipes grouped by equipment slot (head, chest, two-hand...) or item type, with collapsible headers.
- Search ignores case and accents. English and Spanish interface.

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
- `/rfinder bug`: version info for bug reports
- `/rfinder welcome`: show the first-run notice again

### License
GPL v3. Source code: https://github.com/quaantax/RecipeFinder

## Changelog for 0.1.2
- The recipe list is grouped by equipment slot (head, chest, two-hand...) or, for items you can't equip, by item type (potion, food...). Enchantments are grouped by the slot in their name. Click a header to collapse it; turn it off with the new "Group by slot" checkbox.
- Fixed the sort arrow and highlight of the list column headers.

## Upload checklist
- File: `dist/RecipeFinder-0.1.2.zip` (made with `node tools/package.js`).
- Display name: `RecipeFinder 0.1.2`. Release type: Release.
- Game version: pick the one that matches WoW Forever (Interface 16001) if CurseForge lists it.
- Changelog: the "Changelog for 0.1.2" block above.
- License: GNU General Public License v3 (GPLv3).
- Source: https://github.com/quaantax/RecipeFinder ; Issues: https://github.com/quaantax/RecipeFinder/issues
