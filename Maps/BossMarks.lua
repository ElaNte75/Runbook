-- Boss marks on the dungeon maps drawn by Blizzard (Data/BlizzMaps.lua).
-- The skulls Blizzard painted on its maps often sit beside the boss (or where no boss is in this game), so:
--   * each painted skull is covered by a patch made from the picture around it (Media/BossMarks/Patch<map>_<n>),
--   * our own mark stands at the boss' real place (BlizzMaps bosses), on the big map and on the see-through map.
-- The player picks the mark (options page "Dungeon Map"); its size is set for each map on its own page.
-- Used by Maps/MapWindow.lua (big map) and Maps/MiniOverlay.lua (see-through map).
local ADDON, NA = ...

local BM = {}
NA.BossMarks = BM

local DIR = "Interface\\AddOns\\" .. ADDON .. "\\Media\\BossMarks\\"
local PATCH = 36 -- picture px a patch covers (its file is 64 x 64, the patch scaled to fill it)

-- the marks the player can pick (Media/BossMarks/Mark<key>), the first is the default
BM.MARKS = {
    { key = "1", label = "Bone skull" },
    { key = "D", label = "Skull & swords" },
    { key = "E", label = "Skull above swords" },
    { key = "A", label = "Swords" },
    { key = "B", label = "Swords & shield" },
    { key = "C", label = "Swords & crown" },
    { key = "2", label = "Ink skull" },
    { key = "3", label = "Red skull" },
    { key = "4", label = "Gold swords" },
}
local valid = {}
for _, m in ipairs(BM.MARKS) do valid[m.key] = true end

local function db() return NA.db or {} end

function BM.File(key)
    key = key or db().dmapBossMark
    if not valid[key] then key = BM.MARKS[1].key end
    return DIR .. "Mark" .. key
end
-- a mark's picture inside text (the options list shows each one)
function BM.Icon(key, size) return "|T" .. BM.File(key) .. ":" .. (size or 18) .. "|t" end

function BM.BigSize() return math.min(math.max(tonumber(db().dmapBossSize) or 30, 16), 64) end
function BM.MiniSize() return math.min(math.max(tonumber(db().dmapMiniBossSize) or 18, 8), 48) end

-- the painted skulls of a level: { file, x, y } (picture px of the middle), and the size a patch covers
function BM.Patches(lv)
    local b = lv and lv.blizz
    if not (b and b.skulls) then return nil end
    local out = {}
    for i, s in ipairs(b.skulls) do out[i] = { DIR .. "Patch" .. lv.map .. "_" .. i, s[1], s[2] } end
    return out, PATCH
end

-- the bosses of a level at their real places: { name, u, v (0..1 on the picture), npc, level }
-- (npc id and level from the older map data, for the tooltip and its quests)
function BM.List(lv, project)
    local b = lv and lv.blizz
    if not (b and b.bosses) then return {} end
    local known = {}
    for _, pin in ipairs(lv.pins or {}) do
        if pin[1] == "boss" and pin[5] then known[pin[5]] = pin end
    end
    local out = {}
    for _, boss in ipairs(b.bosses) do
        local u, v = project(lv, boss[2], boss[3])
        local pin = known[boss[1]]
        out[#out + 1] = { name = boss[1], u = u, v = v, npc = pin and pin[4], level = pin and pin[6] }
    end
    return out
end

-- tooltip lines under a boss' name
function BM.Sub(b)
    local sub = b.level and ("Level " .. tostring(b.level)) or nil
    local q = b.npc and NA.DMap and NA.DMap.BossQuests and NA.DMap.BossQuests(b.npc)
    if q then sub = sub and (sub .. "\n" .. q) or q end
    return sub
end
