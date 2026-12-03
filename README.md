# Runbook

A dungeon and raid companion for **WoW Forever** (classic dungeons, plus the Forever-only ones).
It shows you where you are inside a dungeon, where the bosses stand, and who gives the dungeon quests.

## What it does

### Dungeon map
- Inside a dungeon, the map key opens the dungeon's own map: **Blizzard's own drawings** for every classic
  dungeon, and **Santiago Reyes' maps** (with his permission) for the WoW Forever dungeons.
- A **"you are here" dot** in your class colour, placed with Blizzard's own measures.
- **Levels:** the map follows the game's own level when you take the stairs; small "Level 1, 2, ..." buttons
  let you look at the others.
- **Boss marks** where each boss really stands. Point at one for its name, level and quests. Choose from nine
  marks and set their size.
- Right-click outside the map to see where the dungeon is in the world.

### See-through map
- A small map you can keep open while you walk. It shows only the cave and halls, with no parchment around them.
  Your dot, the stairs and the boss marks are on it, and clicks go through it.
- Its own key. You choose whether it hides or stays in a fight and whether it opens by itself in a dungeon.
  You also set its size, visibility, rotation and dot size. Hold Shift and drag to move it.

### Dungeon quest givers
- Marks the NPCs that give quests done inside a dungeon or raid, on the world map and the minimap.
- "(Dungeon)" / "(Raid)" next to those quests, and tooltips that list each giver's dungeon quests.
- Show only what you can take now, everything of your faction, or everything.

### Outdoor maps
- Flight paths on the zone maps.

## Options
Open them from the minimap button, the add-on list, or with `/dqg`.

## Help improve the maps
In the background, the add-on passes some map details on to other players who use it. These details are:
where bosses stand before their fight, the quest objects and quest items used, and the corridors walked
in dungeons. It sends no names and nothing about you. Future versions use these details to make the maps
more exact. You can turn this off in the options (General).

## Credits
- Blizzard Entertainment: the game's own dungeon maps.
- Santiago Reyes: the WoW Forever dungeon maps, used with his permission.
- Leatrix: entrances, stairs, flight paths and zone levels.
- The Questie team: quest data (GPL-3.0). QuestieDB is optional, used only to refresh the add-on's own copy.
- cMaNGOS: boss places (GPL-3.0).
- Checkov23 / Forever Dungeon Routes: where Blizzard's maps lie, and the idea for more exact positioning (MIT).

## Licence
GPL-3.0. See [LICENSE](LICENSE).
