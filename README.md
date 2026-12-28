# Mistria Spotter

Shows what's around you in Fields of Mistria that you haven't caught or donated yet.

Made for game version **1.0.9** (English). This is an early version: tested outside the game, not yet played through.

- **Not caught yet**: fish, bugs and dive finds you've never caught. They get a **golden outline**.
- **Not donated yet**: fish, bugs, dive finds, and plants and fruit that are ready to pick, when the museum still wants them and you don't have one. They get a **pink outline**.
- **Could be hiding here**: dig spots, and trees you can shake something out of, when there could be something in them you haven't found or donated. Dig spots get a **ring**, trees an outline: golden for something new, pink for something the museum still wants.
- **A list on the left** of everything like that in the area you're in. The small arrow points to the nearest one. If there's too much for one page, the list turns its own pages. When there's nothing, there's no list.
- **A soft sound** when something new turns up, once a day for each kind.

It covers bugs, fish, schools of fish and dive spots. A school is outlined when at least one fish in it is new. Artifacts in the water count too. One you haven't found before is listed as "Unidentified Artifact", like in the game, so nothing is spoiled. Treasure chests, wood and fiber are left out.

"Caught" means it's in your almanac. "Have one" means in your bag or a chest. The shipping bin doesn't count.

The game only decides what's in a dig spot when you dig, and which bug is in a tree when you shake it. So the mod looks at everything the game could pick there right now. A flagged spot *can* have something you need, but it won't always. One that isn't flagged has nothing new for you, except perhaps a furniture recipe in the mines or something for a quest or date, which the mod doesn't look at. It can't tell for rocks and tall grass.

An artifact in your bag or a chest that hasn't been identified yet counts as one you have.

The list fades when you or a speech bubble are behind it, and clicks go through it.

Press **F7** to switch it off and on.

## Achievements

The mod only looks. It doesn't change what appears, how often, or how you catch it, and it adds nothing to your save. Copies from the Item Chest mod don't count as caught.

## Settings

In `mod_data\spotter\spotter.json`, next to your saves folder. Change them with the game closed: `key`, `show_list`, `show_outline`, `not_donated`, `plants`, `dive_spots`, `dig_spots`, `tree_shakes`, `play_sound`.

## Install

You need MOMI, the [Mods of Mistria Installer](https://github.com/Garethp/Mods-of-Mistria-Installer/releases), 0.19.0 Beta 1 or newer. Close the game, copy the `spotter` folder into the `mods` folder in the game's folder, and run MOMI. Keep the name `spotter`.
