# Mistria Spotter

Shows which fish and bugs around you in Fields of Mistria you haven't caught yet.

Made for game version **1.0.9** (English). This is an early version: tested outside the game, not yet played through.

- **A list on the left**, "Not caught yet", with everything new in the area you're in. The small arrow points to the nearest one. When there's nothing new, there's no list.
- **A golden outline** around each of them, so you know which one to go for. Fish you've already caught look the same as always.
- **A soft sound** when something new turns up, once a day for each kind.

It covers bugs, fish, schools of fish and dive spots. A school is outlined when at least one fish in it is new. Treasure chests, wood, fiber and artifacts are left out.

"Caught" means it's in your almanac. The list fades when you or a speech bubble are behind it, and clicks go through it.

Press **F7** to switch it off and on.

## Achievements

The mod only looks. It doesn't change what appears, how often, or how you catch it, and it adds nothing to your save. Copies from the Item Chest mod don't count as caught.

## Settings

In `mod_data\spotter\spotter.json`, next to your saves folder. Change them with the game closed: `key`, `show_list`, `show_outline`, `dive_spots`, `play_sound`.

## Install

You need MOMI, the [Mods of Mistria Installer](https://github.com/Garethp/Mods-of-Mistria-Installer/releases), 0.19.0 Beta 1 or newer. Close the game, copy the `spotter` folder into the `mods` folder in the game's folder, and run MOMI. Keep the name `spotter`.
