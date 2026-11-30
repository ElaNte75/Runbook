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
--   bosses = { { name, x, y }, ... } the bosses' real places (screen yards): our boss marks,
--   crop   = the part of the picture the cave lies in (0..1; printed by _tools/make_masks.py) - the see-through map shows only it,
--   skulls = { { x, y }, ... } picture px of the skulls painted on the map: each is covered by its patch
--            (Media/BossMarks/Patch<map>_<n>, made from the picture around it by _tools/maptools/skulls.py); our own
--            boss marks stand at the bosses' real places instead (Maps/BossMarks.lua),
-- }
local ADDON, NA = ...
-- Wailing Caverns: the game's own picture leaves out the east of the cave (Lord Pythas, Skum); the add-on brings
-- the classic picture, the whole cave (the same drawing, from the Leatrix sheet), cut in the same 256 px pieces
local WC = "Interface\\AddOns\\" .. ADDON .. "\\Media\\DungeonArt\\WC279_"

NA.BlizzMaps = {
    -- Ragefire Chasm
    ["213"] = {
        tiles = { 449736, 449740, 449741, 449742,
                  449743, 449744, 449745, 449746,
                  449747, 449737, 449738, 449739 },
        cols = 4, w = 1002, h = 668,
        region = { -452.953, 39.6232, -285.993, 452.871 },
        mask = "Cave213", -- Media/Masks: the cave's shape (see-through map: the parchment around is left out)
        skulls = { { 408, 386 }, { 541, 197 }, { 343, 546 }, { 696, 433 } }, -- the painted skulls, covered (Media/BossMarks/Patch213_<n>)
        crop = { 0.224, 0.029, 0.781, 0.975 },
        -- the bosses' real places (screen yards: x east, y south), from cMaNGOS classic-db (GPL-3) via "Dungeon Maps"
        bosses = { { "Oggleflint", -38.7, 147.5 }, { "Taragaman the Hungerer", -150.1, 244.7 },
                   { "Jergosh the Invoker", -209.2, 376.8 }, { "Bazzalan", -146.0, 384.9 } }, -- part of the picture the cave lies in (left, top, right, bottom; 0..1)
    },
    -- Wailing Caverns (the whole classic picture: the game's own leaves out the east of the cave)
    ["279"] = {
        tiles = { WC .. 1, WC .. 2, WC .. 3, WC .. 4,
                  WC .. 5, WC .. 6, WC .. 7, WC .. 8,
                  WC .. 9, WC .. 10, WC .. 11, WC .. 12 }, -- the classic picture (Media/DungeonArt/WC279_<n>)
        cols = 4, w = 1002, h = 668,
        region = { -410.15, 214.17, -375.95, 560.53 },
        mask = "Cave279",
        skulls = { { 344, 93 }, { 552, 312 }, { 616, 359 }, { 307, 289 }, { 930, 528 }, { 159, 380 }, { 858, 194 } }, -- the painted skulls, covered (Media/BossMarks/Patch279_<n>)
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
        skulls = { { 364, 411 }, { 504, 579 } }, -- the painted skulls, covered (Media/BossMarks/Patch291_<n>)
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
        skulls = { { 606, 251 }, { 606, 301 }, { 123, 507 } }, -- the painted skulls, covered (Media/BossMarks/Patch292_<n>)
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
        skulls = { { 279, 402 }, { 668, 483 } }, -- the painted skulls, covered (Media/BossMarks/Patch310_<n>)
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
        skulls = { { 598, 553 } }, -- the painted skulls, covered (Media/BossMarks/Patch316_<n>)
        crop = { 0.199, 0.123, 0.817, 1.000 },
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
        skulls = { { 561, 419 }, { 683, 224 } }, -- the painted skulls, covered (Media/BossMarks/Patch315_<n>)
        crop = { 0.371, 0.099, 0.854, 0.975 },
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
        skulls = { { 329, 404 }, { 113, 266 }, { 544, 381 } }, -- the painted skulls, covered (Media/BossMarks/Patch221_<n>)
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
        skulls = { { 859, 578 }, { 528, 548 } }, -- the painted skulls, covered (Media/BossMarks/Patch222_<n>)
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
        skulls = { { 589, 204 } }, -- the painted skulls, covered (Media/BossMarks/Patch223_<n>)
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
        skulls = { { 217, 177 }, { 501, 143 }, { 784, 306 } }, -- the painted skulls, covered (Media/BossMarks/Patch225_<n>)
        crop = { 0.086, 0.072, 0.916, 0.932 },
        bosses = { { "Targorr the Dread", -1.3, -159.6 }, { "Kam Deepfury", 71.9, -142.6 }, { "Hamhock", 105.8, -105.5 },
                   { "Dextren Ward", -134.8, -166.8 }, { "Bazil Thredd", 134.4, -92.0 } },
    },
    -- Gnomeregan: the Hall of Gears
    ["226"] = {
        tiles = { 449580, 449584, 449585, 449586,
                  449587, 449588, 449589, 449590,
                  449627, 449581, 449582, 449583 },
        cols = 4, w = 1002, h = 668,
        region = { -694, -180.89, -277.77, 491.9 },
        mask = "Cave226",
        skulls = { { 775, 446 } }, -- the painted skulls, covered (Media/BossMarks/Patch226_<n>)
        crop = { 0.306, 0.123, 0.844, 0.971 },
        bosses = { { "Grubbis", 138.5, 514.9 } },
    },
    -- Gnomeregan: the Dormitory
    ["227"] = {
        tiles = { 449628, 449632, 449633, 449634,
                  449635, 449636, 449637, 449638,
                  449639, 449629, 449630, 449631 },
        cols = 4, w = 1002, h = 668,
        region = { -714, -200.89, -77.77, 691.9 },
        mask = "Cave227",
        skulls = { { 242, 455 }, { 759, 311 } }, -- the painted skulls, covered (Media/BossMarks/Patch227_<n>)
        crop = { 0.078, 0.279, 0.887, 0.936 },
        bosses = { { "Viscous Fallout", -48.5, 471.4 }, { "Electrocutioner 6000", -500.9, 549.4 } },
    },
    -- Gnomeregan: Launch Bay
    ["228"] = {
        tiles = { 449640, 449644, 449645, 449646,
                  449647, 449648, 449649, 449650,
                  449651, 449641, 449642, 449643 },
        cols = 4, w = 1002, h = 668,
        region = { -967.33, -387.55, -127.77, 741.9 },
        mask = "Cave228",
        skulls = { { 432, 588 } }, -- the painted skulls, covered (Media/BossMarks/Patch228_<n>)
        crop = { 0.160, 0.119, 0.905, 0.932 },
        bosses = { { "Crowd Pummeler 9-60", -360.7, 889.1 } },
    },
    -- Gnomeregan: Tinkers' Court
    ["229"] = {
        tiles = { 449652, 449656, 449657, 449658,
                  449659, 449660, 449661, 449662,
                  449663, 449653, 449654, 449655 },
        cols = 4, w = 1002, h = 668,
        region = { -937.33, -357.55, 73, 942.67 },
        mask = "Cave229",
        skulls = { { 313, 198 } }, -- the painted skulls, covered (Media/BossMarks/Patch229_<n>)
        crop = { 0.195, 0.123, 0.764, 0.944 },
        bosses = { { "Mekgineer Thermaplugg", -670.2, 531.3 } },
    },
    -- Razorfen Kraul
    ["301"] = {
        tiles = { 448106, 448110, 448111, 448112,
                  448113, 448114, 448115, 448116,
                  448117, 448107, 448108, 448109 },
        cols = 4, w = 1002, h = 668,
        region = { 1858.68, 2349.64, 1322.47, 2058.92 },
        mask = "Cave301",
        skulls = { { 218, 207 }, { 79, 456 }, { 807, 346 }, { 574, 207 }, { 875, 278 } }, -- the painted skulls, covered (Media/BossMarks/Patch301_<n>)
        crop = { 0.015, 0.201, 0.936, 0.916 },
        -- Roogug: moved in Forever to the middle of the dungeon, past the rope bridge (a player's report, kept by OpenMap)
        bosses = { { "Roogug", -1744.4, -2073.2 }, { "Aggem Thorncurse", -1463.5, -2082.3 }, { "Death Speaker Jargba", -1411.2, -2146.4 },
                   { "Overlord Ramtusk", -1640.0, -2203.1 }, { "Agathelos the Raging", -1976.4, -1994.4 }, { "Charlga Razorflank", -1864.3, -2190.4 } },
    },
    -- Scarlet Monastery: the Graveyard
    ["302"] = {
        tiles = { 449760, 449764, 449765, 449766,
                  449767, 449768, 449769, 449770,
                  449771, 449761, 449762, 449763 },
        cols = 4, w = 1002, h = 668,
        region = { 1616.86, 2030.18, 947.99, 1567.97 },
        mask = "Cave302",
        skulls = { { 722, 399 }, { 243, 376 } }, -- the painted skulls, covered (Media/BossMarks/Patch302_<n>)
        crop = { 0.183, 0.381, 0.854, 0.850 },
        bosses = { { "Interrogator Vishas", -1124.4, -1786.5 }, { "Bloodmage Thalnos", -1416.7, -1820.3 } },
    },
    -- Scarlet Monastery: the Library
    ["303"] = {
        tiles = { 449772, 449776, 449777, 449778,
                  449779, 449780, 449781, 449782,
                  449783, 449773, 449774, 449775 },
        cols = 4, w = 1002, h = 668,
        region = { 93.91, 307.37, -482.46, -162.27 },
        mask = "Cave303",
        skulls = { { 294, 564 }, { 835, 498 } }, -- the painted skulls, covered (Media/BossMarks/Patch303_<n>)
        crop = { 0.107, 0.076, 0.924, 0.944 },
        bosses = { { "Houndmaster Loksey", 260.9, -119.9 }, { "Arcanist Doan", 428.7, -148.3 } },
    },
    -- Scarlet Monastery: the Armory
    ["304"] = {
        tiles = { 449784, 449788, 449789, 449790,
                  449791, 449792, 449793, 449794,
                  449795, 449785, 449786, 449787 },
        cols = 4, w = 1002, h = 668,
        region = { 1600.64, 2009.1, -562.42, 50.27 },
        mask = "Cave304",
        skulls = { { 787, 73 } }, -- the painted skulls, covered (Media/BossMarks/Patch304_<n>)
        crop = { 0.586, 0.025, 0.850, 0.944 },
        bosses = { { "Herod", 431.6, -1965.1 } },
    },
    -- Scarlet Monastery: the Cathedral
    ["305"] = {
        tiles = { 449796, 449800, 449801, 449802,
                  449803, 449804, 449805, 449806,
                  449807, 449797, 449798, 449799 },
        cols = 4, w = 1002, h = 668,
        region = { 812.42, 1281.29, 1040.69, 1743.99 },
        mask = "Cave305",
        skulls = { { 492, 112 }, { 490, 186 }, { 555, 168 } }, -- the painted skulls, covered (Media/BossMarks/Patch305_<n>)
        crop = { 0.375, 0.115, 0.639, 0.940 },
        -- Mograine: no place in cMaNGOS (he starts the Whitemane fight) - the painted skull in front of the altar, as the classic map pin
        bosses = { { "Scarlet Commander Mograine", -1400.1, -1150.7 }, { "High Inquisitor Whitemane", -1399.1, -1202.1 }, { "High Inquisitor Fairbanks", -1354.3, -1158.9 } },
    },
    -- Razorfen Downs
    ["300"] = {
        tiles = { 448094, 448098, 448099, 448100,
                  448101, 448102, 448103, 448104,
                  448105, 448095, 448096, 448097 },
        cols = 4, w = 1002, h = 668,
        region = { 2209.85, 2682.55, 570.89, 1279.94 },
        mask = "Cave300",
        skulls = { { 592, 228 }, { 346, 446 }, { 444, 404 }, { 859, 313 } }, -- the painted skulls, covered (Media/BossMarks/Patch300_<n>)
        crop = { 0.181, 0.103, 0.957, 0.881 },
        -- Glutton: cMaNGOS puts him by the wall above the Spiral of Thorns, Tuten'kash on the Caller's Chamber's north wall;
        -- Blizzard's journal (and the classic map pins) in the Spiral of Thorns and the chamber's middle - the journal's places
        bosses = { { "Tuten'kash", -858.6, -2521.7 }, { "Mordresh Fire Eye", -671.4, -2466.6 }, { "Glutton", -1036.8, -2366.8 },
                   { "Ragglesnout", -904.5, -2364.8 }, { "Amnennar the Coldbringer", -960.9, -2403.4 } },
    },
    -- Uldaman: Hall of the Keepers
    ["230"] = {
        tiles = { 448430, 448434, 448435, 448436,
                  448437, 448438, 448439, 448440,
                  448441, 448431, 448432, 448433 },
        cols = 4, w = 1002, h = 668,
        region = { -391.47, 204.31, -248.55, 645.12 },
        mask = "Cave230",
        skulls = { { 266, 218 }, { 289, 402 }, { 220, 174 }, { 475, 296 }, { 370, 494 }, { 586, 616 }, { 533, 485 } }, -- the painted skulls, covered (Media/BossMarks/Patch230_<n>)
        crop = { 0.183, 0.017, 0.692, 1.000 },
        bosses = { { "Revelosh", -161.2, 225.6 }, { "The Lost Dwarves", -117.2, 353.0 }, { "Ironaya", -309.6, 235.7 },
                   { "Obsidian Sentinel", -388.0, 163.8 }, { "Ancient Stone Keeper", -221.3, 38.4 },
                   { "Galgann Firehammer", -414.7, 10.4 }, { "Grimlok", -455.3, -56.7 } },
    },
    -- Uldaman: Khaz'Goroth's Seat
    ["231"] = {
        tiles = { 448442, 448446, 448447, 448448,
                  448449, 448450, 448451, 448452,
                  448453, 448443, 448444, 448445 },
        cols = 4, w = 1002, h = 668,
        region = { -57.77, 270.61, 52.55, 545.12 },
        mask = "Cave231",
        skulls = { { 553, 339 } }, -- the painted skull, covered (Media/BossMarks/Patch231_1)
        crop = { 0.441, 0.267, 0.735, 0.713 },
        bosses = { { "Archaedas", -272.3, -104.3 } },
    },
    -- Zul'Farrak
    ["219"] = {
        tiles = { 449820, 449824, 449825, 449826,
                  449827, 449828, 449829, 449830,
                  449831, 449821, 449822, 449823 },
        cols = 4, w = 1002, h = 668,
        region = { 1129.17, 2052.08, 241.67, 1625 },
        mask = "Cave219",
        skulls = { { 442, 118 }, { 644, 185 }, { 528, 177 }, { 423, 225 }, { 313, 275 }, { 294, 114 } }, -- the painted skulls, covered (Media/BossMarks/Patch219_<n>)
        crop = { 0.054, 0.033, 0.879, 1.000 },
        -- Blizzard's journal places (they match the painted skulls; cMaNGOS puts several on the dunes beside them),
        -- Nekrum and Sezz'ziz (not in the journal) from cMaNGOS
        bosses = { { "Hydromancer Velratha", -1159.9, -1638.2 }, { "Gahz'rilla", -1236.4, -1698.8 }, { "Antu'sul", -731.1, -1796.8 },
                   { "Theka the Martyr", -889.9, -1810.0 }, { "Witch Doctor Zum'rah", -1012.7, -1889.5 },
                   { "Nekrum Gutchewer", -1201.5, -1882.3 }, { "Shadowpriest Sezz'ziz", -1201.7, -1884.0 },
                   { "Chief Ukorz Sandscalp", -1041.1, -1747.6 } },
    },
}
