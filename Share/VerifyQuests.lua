-- Checks on the dungeon-quest data (Data/DungeonData.lua) for the shared map data (Share/Share.lua): who really gives and
-- takes the quests, and in which dungeon they are really done. Background only, nothing is shown, no names. Only the
-- player's own quest log is seen (the game shows no one else's); group members with Runbook report their own.
-- Records (where = "i<instance>" with our own measure in yards, or "m<map>" with the place on that map x 10000;
-- giver = "c<npc>" / "o<object>" / "i<item>", "0" when unknown):
--   A;quest;giver;where;x;y     a quest taken, from whom and where you stood
--   T;quest;giver;where;x;y     a quest handed in, to whom and where you stood
--   D;instance;name;quest;how   a quest moved on inside a dungeon (name = the dungeon's name in the game):
--                               how = "p" (an objective went up) / "c" (now complete)
-- Read by _tools/share_report.py and compared with Data/DungeonData.lua.
local ADDON, NA = ...

local SH = NA.Share
if not SH then return end

local SURE = 6 -- yd: inside a dungeon the position must be at least this sure

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end
local function secret(v) return issecretvalue and issecretvalue(v) end

local function instanceId()
    if not call(IsInInstance) then return nil end
    local id = call(function() return select(8, GetInstanceInfo()) end)
    if id == nil or secret(id) then return nil end
    return id
end

-- where we stand now: where, x, y ("", "" when not known)
local function here()
    local inst = instanceId()
    if inst then
        local x, y, _, sigma, fixed
        if NA.Locator then x, y, _, sigma, fixed = NA.Locator.Get() end
        if x and fixed and sigma and sigma <= SURE then return "i" .. inst, math.floor(x + 0.5), math.floor(y + 0.5) end
        return "i" .. inst, "", ""
    end
    local m = call(C_Map.GetBestMapForUnit, "player")
    local p = m and call(C_Map.GetPlayerMapPosition, m, "player")
    local px, py
    if p then px, py = p:GetXY() end
    if not px or secret(px) or px == 0 then return m and ("m" .. m) or "0", "", "" end
    return "m" .. m, math.floor(px * 10000 + 0.5), math.floor(py * 10000 + 0.5)
end

-- the one we talk to in the quest window: "c<npc>" / "o<object>" / "i<item>" / "0"
local function giverNow()
    local guid = call(UnitGUID, "npc")
    if type(guid) ~= "string" or secret(guid) then return "0" end
    local kind, _, _, _, _, id = strsplit("-", guid)
    id = tonumber(id)
    if not id then return "0" end
    if kind == "Creature" or kind == "Vehicle" then return "c" .. id end
    if kind == "GameObject" then return "o" .. id end
    if kind == "Item" then return "i" .. id end
    return "0"
end

local function questIdOf(a, b)
    local q = tonumber(b) or tonumber(a)
    if not q then return nil end
    if q > 200 or tonumber(b) then return q end -- already a quest id
    local info = call(C_QuestLog.GetInfo, q)      -- a quest log line
    if type(info) == "table" and info.questID then return info.questID end
    return call(C_QuestLog.GetQuestIDForLogIndex, q)
end

-- ---------------------------------------------------------------- taken / handed in
local talk = { giver = "0", t = 0 } -- the last quest window: who it was with
local function remember() local g = giverNow(); if g ~= "0" then talk.giver, talk.t = g, GetTime() end end
local function whoNow()
    local g = giverNow()
    if g == "0" and GetTime() - talk.t < 10 then g = talk.giver end
    return g
end

local function taken(q)
    if not q then return end
    local where, x, y = here()
    SH.Report("A", q, whoNow(), where, x, y)
end

local function handedIn(q)
    if not q then return end
    local where, x, y = here()
    SH.Report("T", q, whoNow(), where, x, y)
end

-- ---------------------------------------------------------------- moved on inside a dungeon
local seen, seenInst -- [quest] = "fulfilled counts|complete" when we last looked, in this dungeon

local function questState(q)
    local parts = {}
    local objs = call(C_QuestLog.GetQuestObjectives, q)
    if type(objs) == "table" then
        for i, o in ipairs(objs) do parts[i] = tostring(o.numFulfilled or (o.finished and 1 or 0)) end
    end
    local done = call(C_QuestLog.IsComplete, q)
    return table.concat(parts, ","), done == true
end

local function logQuests()
    local list = {}
    local n = call(C_QuestLog.GetNumQuestLogEntries) or 0
    for i = 1, n do
        local info = call(C_QuestLog.GetInfo, i)
        if type(info) == "table" and not info.isHeader and info.questID then list[#list + 1] = info.questID end
    end
    return list
end

local function compare()
    local inst = instanceId()
    if not inst then seen, seenInst = nil, nil; return end
    local fresh = seenInst ~= inst or not seen
    local now = {}
    for _, q in ipairs(logQuests()) do
        local counts, done = questState(q)
        now[q] = counts .. "|" .. (done and "1" or "0")
        local before = not fresh and seen[q]
        if before and before ~= now[q] then
            local bc, bd = before:match("^(.*)|([01])$")
            local name = call(GetInstanceInfo) or ""
            if done and bd ~= "1" then SH.Report("D", inst, name, q, "c")
            elseif counts ~= bc then SH.Report("D", inst, name, q, "p") end
        end
    end
    seen, seenInst = now, inst
end

-- ---------------------------------------------------------------- wiring
local pending = false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_ACCEPTED", "QUEST_TURNED_IN",
    "QUEST_LOG_UPDATE", "PLAYER_ENTERING_WORLD" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a, b)
    if not SH.Ready() then return end
    NA.SafeCall(function()
        if event == "QUEST_DETAIL" or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then remember()
        elseif event == "QUEST_ACCEPTED" then taken(questIdOf(a, b))
        elseif event == "QUEST_TURNED_IN" then handedIn(tonumber(a))
        elseif event == "PLAYER_ENTERING_WORLD" then seen, seenInst = nil, nil; compare()
        elseif event == "QUEST_LOG_UPDATE" and not pending then
            pending = true -- the log changes in bursts: look once, a moment later
            C_Timer.After(0.5, function() pending = false; if SH.Ready() then NA.SafeCall(compare) end end)
        end
    end)
end)
