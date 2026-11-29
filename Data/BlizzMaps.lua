-- Data: dungeon maps drawn by Blizzard that the game itself already holds. We ship no picture: the map is
-- painted from the game's own files (by file number), and placed with Blizzard's own measures of where
-- the map lies in the dungeon - so "you are here" lands exactly where the game would put it.
-- File numbers (UiMapArtTile) and map rectangles (UiMapAssignment): Blizzard's game data, read on wago.tools.
-- The game of this client has the pictures but not these tables (asked in game: nothing), hence the copy here.
--
-- [level map id] = {
--   tiles  = { file numbers, row by row, 256x256 px each },  cols = tiles per row,
--   w, h   = size of the map on those tiles (px; the rest of the last row/column is unused),
--   region = { minX, maxX, minY, maxY } = world yards the map covers (game X = north, Y = west),
-- }
local _, NA = ...

NA.BlizzMaps = {
    -- Ragefire Chasm
    ["213"] = {
        tiles = { 449736, 449740, 449741, 449742,
                  449743, 449744, 449745, 449746,
                  449747, 449737, 449738, 449739 },
        cols = 4, w = 1002, h = 668,
        region = { -452.953, 39.6232, -285.993, 452.871 },
    },
}
