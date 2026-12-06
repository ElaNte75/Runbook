# Runbook

A dungeon and raid companion for **WoW Forever** (classic dungeons, plus the Forever-only ones).
It shows you where you are inside a dungeon, where the bosses stand, and who gives the dungeon quests.

## What it does

### Dungeon map
- Inside a dungeon, the map key opens the dungeon's own map: **Blizzard's own drawings** for every classic
  dungeon, and **Santiago Reyes' maps** (with his permission) for the WoW Forever dungeons.
- A **"you are here" dot** in your class colour.
- **Your party and raid members** too, each in their class colour (if they also have Runbook). Point at a dot
  for the name. They show on the see-through map as well.
- **Levels:** the map follows the game's own level when you take the stairs; small "Level 1, 2, ..." buttons
  let you look at the others.
- **Boss marks** where each boss really stands. Point at one for its name, level and quests. Choose from nine
  marks and set their size.
- **Quest objects:** a mark on the books, papers, chests and other things a quest needs inside the dungeon.
  Point at one for its name, its quests and whether each is in your log or done. Show only the quests you have
  now, or all of them; choose from six marks and set their size.
- Right-click outside the map to see where the dungeon is in the world.

### See-through map
- A small map you can keep open while you walk. It shows only the cave and halls, with no parchment around them.
  Your dot, your group, the stairs, the boss marks and the quest objects are on it, and clicks go through it.
- Its own key. You choose whether it hides or stays in a fight and whether it opens by itself in a dungeon.
  You also set its size, visibility, rotation and dot size. Hold Shift and drag to move it.

### Dungeon quest givers
- Marks the NPCs that give quests done inside a dungeon or raid, on the world map and the minimap.
- "(Dungeon)" / "(Raid)" next to those quests, and tooltips that list each giver's dungeon quests.
- Show only what you can take now, everything of your faction, or everything.

### Outdoor maps
- Flight paths on the zone maps.
- Dungeon and raid entrances on the zone maps (classic swirl signs, name on hover, adjustable size).

### Combat
- **Threat on enemy NPCs:** above the name of every enemy in the fight, how much of its attention (threat) is on
  you, in %. Damage / healer: green safe, yellow close to pulling it, red it is attacking you. Tank: the other way
  round. The role is found by itself (group role, or Defensive Stance / Bear Form / Righteous Fury), or set it.
  In a fight the game shows add-ons the exact threat only of your target: the other enemies show their number with
  two colours (on you / not on you). Can stay hidden when you play alone.
- **Nameplates that don't cover each other:** turns on the game's own stacking nameplates.

## Options
Open them from the minimap button, the add-on list, or with `/dqg`.

## Help improve the maps
In the background, the add-on passes some map details on to other players who use it. These details are:
where bosses stand before their fight, the quest objects and quest items used, the corridors walked
in dungeons, where your dot fell outside the map, and which dungeon quests are taken, from whom and in which
dungeon they move on. It sends no names and nothing about you. Future versions use these details to make the maps
more exact. You can turn this off in the options (General).

## Special thanks
- **Santiago Reyes** drew the maps of the dungeons that are new in WoW Forever and kindly let us show them in
  this add-on, exactly as he made them (Atlas de Azeroth: Forever - sreyesmaps.com).
- **The Questie team**: their quest database (QuestieDB, GPL-3.0) tells the add-on which quests are done in each
  dungeon and raid, who gives them and where. QuestieDB is optional, used only to refresh the add-on's own copy.

## Licence
GPL-3.0. See [LICENSE](LICENSE).
