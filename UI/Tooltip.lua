-- UI: the tooltip of a giver's mark (world map, minimap, name): who it is and which dungeon quests
-- they give - per quest: the quest (coloured by difficulty), its dungeon on the line below.
-- The ones you can't take now are greyed, with the reason.
local ADDON, NA = ...

local TT = {}
NA.Tooltip = TT

-- colours (no purple: the user doesn't use it in their add-ons)
local TITLE   = { 1.00, 0.55, 0.10 }   -- header "3 Dungeon Quests" (warm orange)
local GIVER   = { 0.95, 0.92, 0.85 }   -- the NPC (soft cream: the quests below take the difficulty colours, gold included)
local DUNGEON = { 0.45, 0.80, 1.00 }   -- "Shadowfang Keep" (light blue)
local GREY    = { 0.55, 0.55, 0.55 }   -- can't take it now
local REASON  = { 0.80, 0.45, 0.40 }   -- ...and why

local function line(text, c) GameTooltip:AddLine(text, c[1], c[2], c[3]) end

-- the quest's colour by how hard it is for you: the game's own colours (red, orange, yellow,
-- green, grey), as in the quest log; classic rules when the game has no such function
local function difficulty(level)
    if not level then return { 1, 0.82, 0 } end
    if type(GetQuestDifficultyColor) == "function" then
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if ok and type(c) == "table" and c.r then return { c.r, c.g, c.b } end
    end
    local diff = level - (UnitLevel("player") or level)
    if diff >= 5 then return { 1, 0.1, 0.1 } end
    if diff >= 3 then return { 1, 0.5, 0.25 } end
    if diff >= -2 then return { 1, 0.82, 0 } end
    if diff >= -8 then return { 0.25, 0.75, 0.25 } end
    return { 0.5, 0.5, 0.5 }
end

-- keys = one or more givers (marks on top of each other share one tooltip)
function TT.Show(owner, keys)
    local IX = NA.Index
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    -- header: our mark, then how many dungeon quests are here
    local n = 0
    for _, key in ipairs(keys) do n = n + #IX.GiverRows(key) end
    local icon = "|T" .. NA.IconPath() .. ":18:18:0:0|t  "
    line(icon .. n .. (n == 1 and " Dungeon Quest" or " Dungeon Quests"), TITLE)
    GameTooltip:AddLine(" ")
    local first = true
    for _, key in ipairs(keys) do
        local rows = IX.GiverRows(key)
        if #rows > 0 then
            if not first then GameTooltip:AddLine(" ") end
            first = false
            line(IX.GiverName(key), GIVER)
            for _, r in ipairs(rows) do
                local lvl = IX.QuestLevel(r.id)
                local name = (lvl and ("[" .. lvl .. "] ") or "") .. IX.QuestName(r.id)
                local d = IX.Dungeon(r.id)
                local where = d and (d.name .. (d.raid and " (Raid)" or "")) or ""
                -- quest / dungeon / (why not) - all lined up on the left
                line(name, r.ok and difficulty(lvl) or GREY)
                if where ~= "" then line(where, r.ok and DUNGEON or GREY) end
                if not r.ok then line(r.reason or "Not available now", REASON) end
            end
        end
    end
    GameTooltip:Show()
end

function TT.Hide() GameTooltip:Hide() end
