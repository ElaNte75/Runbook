-- Options page "Special Thanks": the people and projects whose work the add-on is built on (maps, data).
-- Each one is a little block: the name (gold) and, under it, what they gave (wrapped, as tall as it needs).
-- "Special thanks" = the ones the add-on is built on; "Also uses" = the rest we must / want to name.
-- Keep it true: who made what (see NOTES.md, licences before publishing).
local ADDON, NA = ...

local SPECIAL = {
    { "Santiago Reyes", "Maps of the dungeons new in WoW Forever", "Atlas de Azeroth: Forever - sreyesmaps.com" },
    { "Leatrix", "Where the dungeon entrances, stairs and flight paths are, and the zone levels", "Leatrix Maps" },
    { "Questie team", "All the quest data: which quests are done in a dungeon, who gives them and where", "QuestieDB - GPL-3.0" },
}

local ALSO = {
    { "cMaNGOS", "Where the bosses stand in the classic dungeons", "classic-db - GPL-3.0" },
    { "Checkov23", "Where Blizzard's dungeon maps lie in the game world", "ForeverDungeonRoutes - MIT" },
    { "Blizzard Entertainment", "The game's own maps and flight-path signs" },
}

local NAME_GAP, LINE_GAP, BLOCK_GAP = 3, 2, 12

-- one credit: name, what they gave, where it comes from; its height fits its text
local function credit(W, parent, width, c, small)
    local C = W.colors
    local f = CreateFrame("Frame", nil, parent)
    local name = W.Text(f, small and W.size.font or 13, C.gold)
    name:SetPoint("TOPLEFT", 0, 0)
    name:SetText(c[1])
    local what = W.Text(f, W.size.small, C.text)
    what:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -NAME_GAP)
    what:SetWidth(width)
    what:SetWordWrap(true)
    what:SetText(c[2])
    local h = name:GetStringHeight() + NAME_GAP + what:GetStringHeight()
    if c[3] then
        local src = W.Text(f, W.size.small, C.textDim)
        src:SetPoint("TOPLEFT", what, "BOTTOMLEFT", 0, -LINE_GAP)
        src:SetWidth(width)
        src:SetText(c[3])
        h = h + LINE_GAP + src:GetStringHeight()
    end
    f:SetHeight(h + BLOCK_GAP)
    return f
end

NA.Options.AddPage("thanks", "Special Thanks", function(parent)
    local W = NA.Widgets
    local st = W.Stack(parent)
    local width = parent:GetWidth()
    if not width or width < 100 then width = 370 end

    st:Add(W.PageHeader(parent, "Special Thanks",
        "This add-on is built on their work. Thank you!"), "header")

    st:Add(W.Section(parent, "Maps and data"), "section")
    for _, c in ipairs(SPECIAL) do st:Add(credit(W, parent, width, c), "note") end

    st:Add(W.Section(parent, "Also uses"), "section")
    for _, c in ipairs(ALSO) do st:Add(credit(W, parent, width, c, true), "note") end

    return function() end
end)
