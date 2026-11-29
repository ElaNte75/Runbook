-- Data: which quests are done inside a dungeon (or raid), who gives them and where those givers
-- stand on each map. Read from our own copy (Data/DungeonData.lua, made by Data/Export.lua) -
-- the add-on needs nothing else. With no copy yet and QuestieDB loaded, the copy is made first.
-- Status of a quest for you ("can you take it now?") is worked out on demand and kept until
-- something changes (quest taken / handed in / dropped, level up).
local ADDON, NA = ...

local IX = {}
NA.Index = IX

local data            -- the copy in use
local pinsByMap = {}  -- [uiMapID] = { { key =, x =, y =, mapID = }, ... } (x, y 0..1)
local npcGivers = {}  -- [npcID] = key ("n123") for the givers that are NPCs
local ready = false
local readyCallbacks = {}

local function isSecret(v) return type(issecretvalue) == "function" and issecretvalue(v) end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, ...)
    if not ok or isSecret(r) then return nil end
    return r
end

-- ---------------------------------------------------------------- loading the copy

local function use(d)
    if type(d) ~= "table" or type(d.quests) ~= "table" or type(d.givers) ~= "table" then return false end
    data = d
    wipe(pinsByMap); wipe(npcGivers)
    for key, g in pairs(d.givers) do
        if key:sub(1, 1) == "n" then npcGivers[tonumber(key:sub(2))] = key end
        for _, s in ipairs(g.s or {}) do
            local list = pinsByMap[s[1]]
            if not list then list = {}; pinsByMap[s[1]] = list end
            list[#list + 1] = { key = key, mapID = s[1], x = s[2], y = s[3] }
        end
    end
    ready = true
    local cbs = readyCallbacks
    readyCallbacks = {}
    for _, fn in ipairs(cbs) do
        local ok, err = NA.SafeCall(fn)
        if not ok then NA.LogError(err) end
    end
    NA.Changed()
    return true
end

-- "ready" (own copy in use) / "making" (copying from QuestieDB now) / "none" (no copy, no QuestieDB)
local making = false
function IX.Status()
    if making then return "making" end
    if ready then return "ready" end
    return "none"
end
function IX.Made() return data and data.made end
-- places inside dungeons that matter to dungeon quests (see Data/Export.lua); nil until the data was exported again
function IX.Places() return data and data.places end

-- make the copy again from QuestieDB (/dqg export); false when QuestieDB isn't loaded
function IX.Export()
    if making or not NA.Export.Available() then return false end
    making = true
    return NA.Export.Run(function(d)
        making = false
        use(d)
    end)
end

function IX.Ready() return ready end
function IX.OnReady(fn)
    if ready then NA.SafeCall(fn) else readyCallbacks[#readyCallbacks + 1] = fn end
end

-- ---------------------------------------------------------------- what you can take now

local cache = {} -- [questID] = { ok, reason }

local function inLog(questID)
    if call(C_QuestLog.GetLogIndexForQuestID, questID) then return true end
    return call(C_QuestLog.IsOnQuest, questID) == true
end
local function completed(questID)
    return call(C_QuestLog.IsQuestFlaggedCompleted, questID) == true
end

-- masks go past the game's 32-bit bit library: test bit by bit
local function overlap(a, b)
    local bit = 1
    while bit <= a and bit <= b do
        if math.floor(a / bit) % 2 == 1 and math.floor(b / bit) % 2 == 1 then return true end
        bit = bit * 2
    end
    return false
end

local function playerFaction() return call(UnitFactionGroup, "player") end

-- nil = for you; else why not ("Horde only", "Not for your class")
local function notForPlayer(q)
    local faction = playerFaction()
    local masks = data.factionRaceMasks
    local fm = masks and type(faction) == "string" and masks[faction]
    if q.ra and type(fm) == "number" and fm > 0 and not overlap(q.ra, fm) then
        return (faction == "Alliance" and "Horde only") or "Alliance only"
    end
    local _, classFile = UnitClass("player")
    local cb = data.classKeys and type(classFile) == "string" and data.classKeys[classFile]
    if q.cl and type(cb) == "number" and cb > 0 and not overlap(q.cl, cb) then
        return "Not for your class"
    end
end

local function work(questID)
    local q = data.quests[questID]
    if not q then return true end
    if completed(questID) then return false, "Already done" end
    if inLog(questID) then return false, "In your quest log" end
    local why = notForPlayer(q)
    if why then return false, why end
    local me = call(UnitLevel, "player") or 1
    if q.r and q.r > me then return false, "Needs level " .. q.r end
    for _, other in ipairs(q.ex or {}) do
        if completed(other) or inLog(other) then return false, "Closed by another quest" end
    end
    if q.nx and (completed(q.nx) or inLog(q.nx)) then return false, "Closed by another quest" end
    if q.bc and (completed(q.bc) or inLog(q.bc)) then return false, "Closed by another quest" end
    for _, other in ipairs(q.pg or {}) do
        if not completed(other) then return false, "Needs an earlier quest first" end
    end
    if q.ps then
        local any = false
        for _, other in ipairs(q.ps) do if completed(other) then any = true; break end end
        if not any then return false, "Needs an earlier quest first" end
    end
    if q.pa and not inLog(q.pa) then return false, "Needs an earlier quest first" end
    return true
end

-- ok (you can take it now), reason (why not)
function IX.QuestStatus(questID)
    local c = cache[questID]
    if not c then
        local ok, a, b = pcall(work, questID)
        c = ok and { a, b } or { true }
        cache[questID] = c
    end
    return c[1], c[2]
end

-- ---------------------------------------------------------------- questions the UI asks

-- { name =, raid = } of the quest's dungeon, nil for other quests
function IX.Dungeon(questID)
    local q = data and data.quests[questID]
    return q and data.dungeons[q.d] or nil
end

function IX.QuestName(questID)
    local q = data and data.quests[questID]
    return (q and q.n) or ("#" .. tostring(questID))
end
function IX.QuestLevel(questID)
    local q = data and data.quests[questID]
    return q and q.l or nil
end

function IX.GiverName(key)
    local g = data and data.givers[key]
    return (g and g.n) or "?"
end

-- the giver key of an NPC (by its id), nil when it gives no dungeon quest
function IX.NpcGiver(npcID) return npcID and npcGivers[npcID] or nil end

-- an NPC of the other faction can't give you anything
local function giverFriendly(g)
    if type(g.f) ~= "string" then return true end -- not known: don't hide
    local me = playerFaction()
    if me == "Alliance" then return g.f:find("A") ~= nil end
    if me == "Horde" then return g.f:find("H") ~= nil end
    return true
end

-- setting showMode: "now" = only what you can take now; "faction" = everything of your faction
-- (the rest greyed); "all" = everything, both factions (the rest greyed)
function IX.Mode()
    local m = NA.db and NA.db.showMode
    if m == "faction" or m == "all" then return m end
    return "now"
end

-- reasons that mean "the other faction's"
local OTHER_FACTION = { ["Horde only"] = true, ["Alliance only"] = true, ["Other faction's NPC"] = true }

-- the quests of this giver to show, as { { id =, ok =, reason = } } (takeable first);
-- empty = the giver isn't shown in the current mode
function IX.GiverRows(key)
    local rows = {}
    local g = data and data.givers[key]
    if not g then return rows end
    local mode = IX.Mode()
    local friendly = giverFriendly(g)
    for _, q in ipairs(g.q or {}) do
        local ok, reason = IX.QuestStatus(q)
        if not friendly then ok, reason = false, "Other faction's NPC" end
        local show = ok or mode == "all" or (mode == "faction" and not OTHER_FACTION[reason])
        if show then rows[#rows + 1] = { id = q, ok = ok, reason = reason } end
    end
    table.sort(rows, function(a, b)
        if a.ok ~= b.ok then return a.ok end
        return (IX.QuestLevel(a.id) or 0) < (IX.QuestLevel(b.id) or 0)
    end)
    return rows
end

-- the givers' spots on one map: { { key =, x =, y = } }
function IX.PinsOnMap(mapID) return pinsByMap[mapID] or {} end

-- quest of this NPC with this title (the quest-greeting dialog gives titles only)
-- the dungeon quests this NPC gives (list of quest IDs, or an empty list)
function IX.NpcQuests(npcID)
    local g = data and npcID and data.givers["n" .. npcID]
    return g and g.q or {}
end

function IX.NpcQuestByTitle(npcID, title)
    local g = data and npcID and data.givers["n" .. npcID]
    if not (g and type(title) == "string") then return nil end
    for _, q in ipairs(g.q or {}) do
        if IX.QuestName(q) == title then return q end
    end
end

-- ---------------------------------------------------------------- start / changes

local function onChange()
    wipe(cache)
    NA.Changed()
end

NA.OnInit(function()
    if not use(NA.DungeonData) then
        -- no copy yet: make it now (needs QuestieDB this once); let QuestieDB finish its start first
        C_Timer.After(3, function() IX.Export() end)
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    -- the game's quest flags settle a moment after these events
    ev:SetScript("OnEvent", function() C_Timer.After(0.5, onChange) end)
end)

-- the setting changed (options)
function IX.SettingChanged() onChange() end
