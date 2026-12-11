# CurseForge: text to paste

Not part of the addon (not in the release zip). Copy each block into the matching field when creating the project or uploading a file. The project description is in its own file, `CURSEFORGE-DESCRIPTION.md`, so it can be copied whole.

## Project name
RecipeFinder (Recipes + trainer guides)

## Summary (short description, one line)
Shows the profession recipes you are missing in WoW Forever and where to get them: drops with chances, vendors with prices, quests and trainers.

## Description
In `CURSEFORGE-DESCRIPTION.md`: copy that whole file (and only it) into the project's Description field.

## Changelog for 0.5.0
- **Commerce Authority tab**: a new screen about your faction's supply organization, the Azeroth Commerce Authority for the Alliance or Durotar Supply and Logistics for the Horde (where the tab is called **Durotar Supply**). A card with your reputation, your Merchant's Favor and the camp (click for the map); how the Waylaid supply crates work and every way to raise the reputation, step by step, with a map marker for each camp NPC they name; the camp NPCs; and the profession's recipes sold for Favor, grouped by the reputation they need (and whether you have it), with their price and the ones you already know greyed out.
- **Most profitable crates**: the 30 Waylaid crates sorted by gold per point of Favor, with each crate's cheapest bundle and its cost to fill, the empty crate's price added only if it isn't in your bags. Prices come from **TradeSkillMaster** or **Auctionator** (a dropdown picks one if you have both). The Favor per crate starts as an estimate (marked ~) and is replaced by what you actually get when you hand one in. Crates in your bags are marked; hover for every bundle and the cost breakdown; shift-click to link a crate in chat; a button refreshes the list while you buy and fill crates.
- **Guide** button on that screen: a short tour that points at each section and explains it.
- **New top menu**: Recipes, Trainers and Commerce Authority are now tabs with icons under the title (the old Trainers and Back buttons are gone). The **This zone** button moved to the top right of the details.
- **New rank reminder**: when a profession can learn its next rank, the minimap button shows a pulsing **!** (its tooltip lists them), and the first time ever you open the window with a rank to learn, a tip points to the Trainers tab.
- Search finds recipes by their English name too, and by the game's name before it is cached.
- RecipeFinder is now in the minimap's **Addons** menu (top right), even with the minimap button hidden.
- The window can be closed in combat.
- The addon is now called **RecipeFinder (Recipes + trainer guides)**.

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
- File: `dist/RecipeFinder-0.5.0.zip` (made with `node tools/package.js`).
- Display name: `RecipeFinder 0.5.0`. Release type: Release.
- Game version: pick the one that matches WoW Forever (Interface 16001) if CurseForge lists it.
- Changelog: comes from `CHANGELOG.md` when the webhook packages the tag; for a manual upload, paste the "Changelog for 0.5.0" block above.
- License: GNU General Public License v3 (GPLv3).
- Source: https://github.com/quaantax/RecipeFinder ; Issues: https://github.com/quaantax/RecipeFinder/issues
