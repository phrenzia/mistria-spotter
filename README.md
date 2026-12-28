# Mistria Spotter

Shows what's around you in Fields of Mistria that you haven't found or donated yet.

Made for game version **1.0.9** (English). This is an early version: tested outside the game, not yet played through.

- **Not found yet**: anything you can catch, pick or pick up that you've never had before. It gets a **golden outline**.
- **Not donated yet**: anything the museum still wants when you don't have one. It gets a **pink outline**.
- **Could be hiding here**: places that could have something like that in them. Dig spots get a **ring**, the others an outline.
- **A list on the left** of everything like that in the area you're in. The small arrow points to the nearest one. If there's too much for one page, the list turns its own pages. When there's nothing, there's no list.
- **New recipes in the shops**, each morning: which shops sell recipes you don't have, and which ones.
- **A soft sound** when something new turns up, once a day for each kind.

"Found" means it's in your almanac. "Have one" means in your bag or a chest, and an unidentified artifact counts. The shipping bin doesn't.

## What it covers

- Bugs, fish, schools of fish and dive spots, artifacts in the water too. An artifact you haven't found before is listed as "Unidentified Artifact", like in the game, so nothing is spoiled.
- Everything that grows and is ready to pick: wild plants, shells, crops, bushes, water plants and fruit trees.
- Things lying on the ground that don't jump into your bag, recipes and clothes too.
- Dig spots, mist spots, and trees you can shake something out of.
- Rocks, stumps, crates, weeds and tall grass, by what can come out of them.
- Monsters, by what they can drop. They're only on the list, without an outline.
- Bugs that can jump out of a rock or tall grass, when it can be one you need here, today, at this hour. The arrow points to the nearest one. They're rare, so nothing lights up.
- Date items you can still find: the Lovely Seashell, the Dollhouse Bench and the Rough Gemstone.

## Only what you can get to

Things in places you can't reach yet are left out, like the far side of a broken bridge or the top of broken stairs. The mod works that out from the game's own map: where you can walk, swim and jump from where you stand, and which rocks and trees your tools can clear. When a place opens up, its things show up by themselves.

Right after you arrive somewhere, the nearest things appear first and the rest follows within a second or two. Something on land you can only swim to says **(swim)**. To leave those out as well, set `swim_places` to `false`.

## New recipes in the shops

Each morning the list first shows what's new: the shop, and up to five recipes by name. It counts cooking and crafting recipes you don't have yet, and the Bath Soap. Market and festival stalls are only there on the days they're open. After a while it goes away by itself.

When you walk into a place with a shop, you see that shop's part again. **SHIFT+F7** shows or hides all of it at any time. It doesn't know opening hours, so a shop can still be closed when you get there.

The mod asks the game for the same stock you'd see at the counter. It buys and changes nothing.

## What "could" means

The game often decides what you get only when you dig, shake or break something. So the mod looks at everything the game could pick there right now. A flagged spot *can* have something you need, but it won't always. Something with a chance below one in ten, like a perfect ore, is on the list but doesn't light up the rock.

It doesn't look inside treasure chests, apart from the Rough Gemstone. It also leaves out extras from perks, and items for a quest.

The list fades when you or a speech bubble are behind it, and clicks go through it.

Press **F7** to switch it off and on.

## Achievements

The mod only looks. It doesn't change what appears, how often, or how you catch it, and it adds nothing to your save. Copies from the Item Chest mod don't count as found.

## Settings

In `mod_data\spotter\spotter.json`, next to your saves folder. Change them with the game closed: `key`, `show_list`, `show_outline`, `not_donated`, `reachable_only`, `swim_places`, `plants`, `dive_spots`, `dig_spots`, `tree_shakes`, `rocks`, `items`, `mist_spots`, `monsters`, `jumping_bugs`, `date_items`, `recipes`, `recipes_key`, `play_sound`.

## Install

You need MOMI, the [Mods of Mistria Installer](https://github.com/Garethp/Mods-of-Mistria-Installer/releases), 0.19.0 Beta 1 or newer. Close the game, copy the `spotter` folder into the `mods` folder in the game's folder, and run MOMI. Keep the name `spotter`.
