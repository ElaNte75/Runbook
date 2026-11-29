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
--   mask   = file in Media/Masks with the cave's shape (made by _tools/make_masks.py), for the see-through map,
--   bosses = { { name, x, y }, ... } the bosses' real places (screen yards) - not used yet (planned boss marks),
--   crop   = the part of the picture the cave lies in (0..1; printed by _tools/make_masks.py) - the see-through map shows only it,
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
        mask = "Cave213", -- Media/Masks: the cave's shape (see-through map: the parchment around is left out)
        crop = { 0.224, 0.029, 0.781, 0.975 },
        -- the bosses' real places (screen yards: x east, y south), from cMaNGOS classic-db (GPL-3) via "Dungeon Maps"
        bosses = { { "Oggleflint", -38.7, 147.5 }, { "Taragaman the Hungerer", -150.1, 244.7 },
                   { "Jergosh the Invoker", -209.2, 376.8 }, { "Bazzalan", -146.0, 384.9 } }, -- part of the picture the cave lies in (left, top, right, bottom; 0..1)
    },
    -- Wailing Caverns (the game holds the classic picture, with the east half that later versions left out)
    ["279"] = {
        tiles = { 448454, 448458, 448459, 448460,
                  448461, 448462, 448463, 448464,
                  448465, 448455, 448456, 448457 },
        cols = 4, w = 1002, h = 668,
        region = { -410.15, 214.17, -375.95, 560.53 },
        mask = "Cave279",
        crop = { 0.000, 0.010, 1.000, 0.994 },
        bosses = { { "Lady Anacondra", -274.7, 55.3 }, { "Lord Cobrahn", -414.4, 151.1 }, { "Kresh", -319.1, 64.4 },
                   { "Lord Pythas", 241.1, -36.8 }, { "Skum", 310.9, 283.6 }, { "Lord Serpentis", 25.1, 118.8 },
                   { "Verdan the Everliving", -32.3, 81.9 }, { "Mutanus the Devourer", -240.0, -115.4 } },
    },
}
