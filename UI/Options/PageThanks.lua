-- Options page "Special Thanks": the people and projects whose work the add-on is built on (maps, data).
-- Each one is a little block: the name (gold) and, under it, what they gave (wrapped, as tall as it needs).
-- Only Santiago Reyes and the Questie team (the user's decision, 2026-12-03).
local ADDON, NA = ...

local SPECIAL = {
    { "Santiago Reyes", "He drew the maps of the dungeons that are new in WoW Forever, and kindly let us show them in this "
        .. "add-on. They are shown exactly as he made them. Without his work these dungeons would have no map at all.",
        "Atlas de Azeroth: Forever - sreyesmaps.com" },
    { "Questie team", "Their quest database tells the add-on which quests are done inside each dungeon and raid, who gives "
        .. "them and where they stand. Their open work helps countless players and add-ons.",
        "QuestieDB - GPL-3.0" },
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

    return function() end
end)
