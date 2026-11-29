# Changelog

## Unreleased

### Dungeon map
- Ragefire Chasm: the map is now Blizzard's own, painted straight from the game's files (nothing extra
  in the add-on), and placed with Blizzard's own measures - the "you are here" dot lands where the game
  itself would put it. The other dungeons follow.
- Much more exact "you are here": each position is worked out from one fresh round of distances, and a
  round whose distances do not agree is left out (idea from Forever Dungeon Routes' locator, MIT).
- The dot no longer runs on past you or slides back when you stop, and comes to rest at once when you
  stand still.
- Boss portraits removed from the map (a new way to show bosses is coming).

## 0.1.0 — first version

### Dungeon quest givers
- Marks the NPCs that give quests done inside a dungeon or raid, on the world map and the minimap
  (close marks are grouped).
- A mark next to the name of these NPCs, and only their nameplates and names shown (both can be switched off).
- "(Dungeon)" / "(Raid)" next to those quests in the NPC's quest list.
- Tooltips list each giver's dungeon quests and whether you can take them now.
- Choose what to show: only what you can take now, everything of your faction, or everything.

### Dungeon map
- Inside a dungeon the map key opens the dungeon's own map: floors (changing on their own as you move),
  stairs, the entrance and boss portraits with their quests.
- A "you are here" dot in your class colour.
- Right-click outside the map to see where the dungeon is in the world.
- Size settings that change the open map right away.

### Outdoor maps
- Flight paths on the zone maps.

### Other
- Options window (minimap button, the add-on list, or `/dqg`) with a Special Thanks page.
- The add-on keeps its own copy of the dungeon-quest data; QuestieDB is needed only to refresh it.
