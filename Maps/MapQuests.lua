-- Dungeon map: quest marks inside the dungeon. Data/Export.lua copies, for every dungeon quest, the NPCs and
-- objects that start it, take it back and that are its kill / use objectives, with their spots INSIDE the dungeon
-- (NA.Index.Places()). Here they become marks for the map level that is showing:
--   yellow "!"  a quest you can take now      yellow "?"  a quest you can hand in now
--   grey "?"    something you still have to kill or use for a quest in your log
local ADDON, NA = ...
local DM = NA.DMap
if not DM then return end

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(r)) then return r end
end

local ICON = {
    start = "Interface\\GossipFrame\\AvailableQuestIcon",
    done = "Interface\\GossipFrame\\ActiveQuestIcon",
    objective = "Interface\\GossipFrame\\IncompleteQuestIcon",
}

local function inLog(q) return call(C_QuestLog.GetLogIndexForQuestID, q) ~= nil or call(C_QuestLog.IsOnQuest, q) == true end

-- quests a boss matters for (tooltip text, or nil)
function DM.BossQuests(npcId)
    if NA.db and NA.db.dmapQuests == false then return nil end
    local places = NA.Index and NA.Index.Ready() and NA.Index.Places()
    local pl = places and npcId and places["n" .. tostring(npcId)]
    if not pl then return nil end
    local lines = {}
    for _, q in ipairs(pl.q) do
        local name = NA.Index.QuestName(q)
        local role = pl.r:find("o", 1, true) and "Quest objective: " or "Quest: "
        local tag = inLog(q) and (call(C_QuestLog.IsComplete, q) and " (complete)" or " (in your log)") or ""
        lines[#lines + 1] = role .. name .. tag
    end
    return #lines > 0 and table.concat(lines, "\n") or nil
end

-- level = the map id (string) of the level that is showing
function DM.QuestPins(level)
    if NA.db and NA.db.dmapQuests == false then return nil end
    local places = NA.Index and NA.Index.Ready() and NA.Index.Places()
    if not places then return nil end
    local mapID = tonumber(level)
    local out = {}
    for key, pl in pairs(places) do
        for _, sp in ipairs(pl.s or {}) do
            if sp[1] == mapID then
                local kind
                local lines = {}
                for _, q in ipairs(pl.q) do
                    local name = NA.Index.QuestName(q)
                    if pl.r:find("e", 1, true) and inLog(q) and call(C_QuestLog.IsComplete, q) then
                        kind = "done"; lines[#lines + 1] = "Hand in: " .. name
                    elseif pl.r:find("s", 1, true) and NA.Index.QuestStatus(q) then
                        if kind ~= "done" then kind = "start" end
                        lines[#lines + 1] = "Quest: " .. name
                    elseif pl.r:find("o", 1, true) and inLog(q) and not call(C_QuestLog.IsComplete, q) then
                        if not kind then kind = "objective" end
                        lines[#lines + 1] = "Needed for: " .. name
                    end
                end
                if kind then
                    out[#out + 1] = {
                        x = sp[2], y = sp[3], size = 22,
                        tip = pl.n or "?", sub = table.concat(lines, "\n"),
                        setup = function(tex) tex:SetTexture(ICON[kind]) end,
                    }
                end
            end
        end
    end
    return out
end

-- redraw when quests change
local f = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function()
    if DM.Redraw then DM.Redraw() end
end)
