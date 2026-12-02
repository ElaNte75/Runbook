-- Data: the see-through cut-out for Santiago Reyes' maps (the Forever-only dungeons, no Blizzard map).
-- His pictures are shown as they are - never changed, no patches, no boss marks of ours (their places are not
-- known yet); only the shape of the dungeon is cut out for the see-through map. His signature stays on the big map.
--
-- [level map id] = {
--   mask = file in Media/Masks with the dungeon's shape (made by _tools/make_masks.py from his picture),
--   crop = { left, top, right, bottom } (0..1 of the picture) = the part the see-through map shows,
-- }
-- His pictures: Media/DungeonArt/R<map>_1..12, his 1024 x 683 picture in 256 px pieces (4 across, 3 down), unchanged.
local ADDON, NA = ...

NA.ReyesMaps = {
    -- The Hall of Thanes
    ["3065"] = { mask = "Cave3065", crop = { 0.176, 0.068, 0.875, 0.975 } },
    -- City of Dalaran (1) and (2)
    ["2959"] = { mask = "Cave2959", crop = { 0.265, 0.037, 0.778, 0.979 } },
    ["2959_2"] = { mask = "Cave2959_2", crop = { 0.144, 0.064, 0.815, 0.924 } },
    -- The Drowned City
    ["2970"] = { mask = "Cave2970", crop = { 0.078, 0.119, 0.955, 0.932 } },
    -- Excavation Site: Wetlands
    ["2998"] = { mask = "Cave2998", crop = { 0.031, 0.119, 0.957, 0.854 } },
    -- Ruins of Lordaeron
    ["2999"] = { mask = "Cave2999", crop = { 0.271, 0.111, 0.787, 0.959 } },
    -- Krol'dok Stronghold
    ["3039"] = { mask = "Cave3039", crop = { 0.166, 0.064, 0.813, 0.975 } },
    -- Blackmaw Hold (1) Blackmaw Grove, (2) Festering Grotto, (3) Depths of the Fallen Grove, (4) Depths of the Elders, (5) Depths of the Burrow, (6) Depths of Forbidden Magic
    ["2974"] = { mask = "Cave2974", crop = { 0.103, 0.146, 0.873, 0.951 } },
    ["2974_2"] = { mask = "Cave2974_2", crop = { 0.177, 0.111, 0.865, 0.869 } },
    ["2974_3"] = { mask = "Cave2974_3", crop = { 0.045, 0.111, 0.717, 1.000 } },
    ["2974_4"] = { mask = "Cave2974_4", crop = { 0.314, 0.095, 0.889, 0.959 } },
    ["2974_5"] = { mask = "Cave2974_5", crop = { 0.330, 0.154, 0.707, 0.905 } },
    ["2974_6"] = { mask = "Cave2974_6", crop = { 0.285, 0.158, 0.842, 0.823 } },
    -- Alcaz Prison
    ["2994"] = { mask = "Cave2994", crop = { 0.052, 0.033, 0.748, 0.951 } },
    -- Shaper's Terrace
    ["3001"] = { mask = "Cave3001", crop = { 0.010, 0.041, 0.948, 0.940 } },
}

-- each map's own picture pieces, drawn like Blizzard's maps
for key, r in pairs(NA.ReyesMaps) do
    r.tiles, r.cols, r.w, r.h = {}, 4, 1024, 683
    for i = 1, 12 do r.tiles[i] = "Interface\\AddOns\\" .. ADDON .. "\\Media\\DungeonArt\\R" .. key .. "_" .. i end
end
