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
    -- The Deadmines: the mines
    ["291"] = {
        tiles = { 449591, 449595, 449596, 449597,
                  449598, 449599, 449600, 449601,
                  449602, 449592, 449593, 449594 },
        cols = 4, w = 1002, h = 668,
        region = { -337.51, 35.33, -796.62, -237.36 },
        mask = "Cave291",
        crop = { 0.168, 0.064, 0.698, 0.975 },
        bosses = { { "Rhahk'Zor", 453.2, 191.7 }, { "Miner Johnson", 532.1, 153.1 }, { "Sneed", 508.9, 309.3 } },
    },
    -- The Deadmines: Ironclad Cove
    ["292"] = {
        tiles = { 449603, 449607, 449608, 449609,
                  449610, 449611, 449612, 449613,
                  449614, 449604, 449605, 449606 },
        cols = 4, w = 1002, h = 668,
        region = { -267.51, 65.33, -1016.62, -517.36 },
        mask = "Cave292",
        crop = { 0.037, 0.080, 0.785, 0.944 },
        bosses = { { "Gilnid", 576.7, 178.0 }, { "Mr. Smite", 797.3, 22.8 }, { "Captain Greenskin", 832.9, 64.1 },
                   { "Edwin VanCleef", 819.9, 87.4 }, { "Cookie", 850.1, 69.3 } },
    },
    -- Shadowfang Keep: the courtyard
    ["310"] = {
        tiles = { 448226, 448230, 448231, 448232,
                  448233, 448234, 448235, 448236,
                  448237, 448227, 448228, 448229 },
        cols = 4, w = 1002, h = 668,
        region = { -319.88, -84.93, 2003.77, 2356.2 },
        mask = "Cave310",
        crop = { 0.049, 0.260, 0.754, 0.987 },
        bosses = { { "Rethilgore", -2123.1, 252.1 }, { "Razorclaw the Butcher", -2258.0, 202.6 },
                   { "Baron Silverlaine", -2297.3, 275.3 }, { "Commander Springvale", -2259.4, 222.6 } },
    },
    -- Shadowfang Keep: the wall walk
    ["316"] = {
        tiles = { 448298, 448302, 448303, 448304,
                  448305, 448306, 448307, 448308,
                  448309, 448299, 448300, 448301 },
        cols = 4, w = 1002, h = 668,
        region = { -278.22, -96.6, 2023.77, 2296.2 },
        mask = "Cave316",
        crop = { 0.295, 0.119, 0.760, 0.983 },
        bosses = { { "Odo the Blindwatcher", -2146.1, 236.7 } },
    },
    -- Shadowfang Keep: Lord Godfrey's chamber (Arugal's tower)
    ["315"] = {
        tiles = { 448286, 448290, 448291, 448292,
                  448293, 448294, 448295, 448296,
                  448297, 448287, 448288, 448289 },
        cols = 4, w = 1002, h = 668,
        region = { -182.55, -50.26, 2080.77, 2279.2 },
        mask = "Cave315",
        crop = { 0.369, 0.111, 0.834, 0.975 },
        bosses = { { "Fenrus the Devourer", -2168.7, 135.6 }, { "Wolf Master Nandos", -2162.0, 120.7 },
                   { "Archmage Arugal", -2152.4, 76.8 } },
    },
    -- Blackfathom Deeps: the Pool of Ask'Ar
    ["221"] = {
        tiles = { 447578, 447582, 447583, 447584,
                  447585, 447586, 447587, 447588,
                  447589, 447579, 447580, 447581 },
        cols = 4, w = 1002, h = 668,
        region = { -677.15, -87.67, -381.3, 502.92 },
        mask = "Cave221",
        crop = { 0.070, 0.076, 0.694, 0.983 },
        bosses = { { "Ghamoo-ra", -211.8, 442.4 }, { "Lady Sarevess", -413.8, 299.9 }, { "Gelihast", -40.9, 412.7 } },
    },
    -- Blackfathom Deeps: Moonshrine Sanctum
    ["222"] = {
        tiles = { 447590, 447594, 447595, 447596,
                  447597, 447598, 447599, 447600,
                  447601, 447591, 447592, 447593 },
        cols = 4, w = 1002, h = 668,
        region = { -927.15, -337.67, -581.3, 302.92 },
        mask = "Cave222",
        crop = { 0.267, 0.162, 0.930, 0.959 },
        bosses = { { "Lorgus Jett", 40.3, 455.8 }, { "Baron Aquanis", 63.6, 782.0 },
                   { "Twilight Lord Kelris", 155.6, 818.8 }, { "Aku'mai", 453.9, 848.4 } },
    },
    -- Blackfathom Deeps: the Forgotten Pool
    ["223"] = {
        tiles = { 447602, 447606, 447607, 447608,
                  447609, 447610, 447611, 447612,
                  447613, 447603, 447604, 447605 },
        cols = 4, w = 1002, h = 668,
        region = { -877.15, -687.67, -281.3, 2.93 },
        mask = "Cave223",
        crop = { 0.197, 0.146, 0.717, 0.983 },
        bosses = { { "Old Serra'kis", 169.4, 746.7 } },
    },
    -- The Stockade
    ["225"] = {
        tiles = { 455959, 455963, 455964, 455965,
                  455966, 455967, 455968, 455969,
                  455970, 455960, 455961, 455962 },
        cols = 4, w = 1002, h = 668,
        region = { -31.47, 220.63, -188.33, 189.82 },
        mask = "Cave225",
        crop = { 0.086, 0.072, 0.916, 0.932 },
        bosses = { { "Targorr the Dread", -1.3, -159.6 }, { "Kam Deepfury", 71.9, -142.6 }, { "Hamhock", 105.8, -105.5 },
                   { "Dextren Ward", -134.8, -166.8 }, { "Bazil Thredd", 134.4, -92.0 } },
    },
}
