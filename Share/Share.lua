-- Shared map data: what players' games learn in dungeons (where a boss stands, quest objects, the corridors walked)
-- is kept here and passed on from game to game, so the add-on's maps can be made more exact over time.
-- Runs in the background: nothing is shown and nothing the player sees depends on it. No character names are
-- sent: each game has a random token (DungeonCopilotShareDB.me) so the same report is not counted twice.
-- The records are read later from the SavedVariables file (_tools/share_report.py) and used to correct the data.
-- Transport: add-on messages in a chat channel nobody sees (and the guild); every game keeps what it hears and passes
-- it on now and then, so records travel from player to player. Collectors: Share/Collect.lua.
-- Option: "Help improve the maps" (General page), on by default.
local ADDON, NA = ...

local SH = {}
NA.Share = SH

local PREFIX = "DungeonCopilotD"
local CHANNEL = "DungeonCopilotData"
local VERSION = "1"
local MAX_RECORDS = 20000
local SEND_EVERY = 2.5   -- s between two messages (the game limits add-on messages)
local RELAY_EVERY = 12   -- s between two passed-on records when we have nothing of our own to send

local db             -- DungeonCopilotShareDB
local queue = {}     -- our own new records, waiting to be sent
local ready = false

local function enabled() return NA.db and NA.db.shareData ~= false end

-- ---------------------------------------------------------------- the store
-- a record is a short text: "<type>;field;field;...;<token>" - its own key (the same report twice is one record)
local TYPES = { B = 9, O = 9, U = 8, R = 6 } -- record type -> number of fields (with the type and the token)

local function valid(rec)
    if type(rec) ~= "string" or #rec > 200 or rec:find("[|\n\r]") then return false end
    local t = rec:sub(1, 1)
    local n = select(2, rec:gsub(";", ";")) + 1
    return TYPES[t] ~= nil and n == TYPES[t] and rec:sub(2, 2) == ";"
end

local function add(rec, own)
    if not db or not valid(rec) then return false end
    if db.recs[rec] then return false end
    db.recs[rec] = time()
    db.count = (db.count or 0) + 1
    local o = db.order
    o[#o + 1] = rec
    while db.count > MAX_RECORDS and db.head <= #o do -- the oldest go first
        local old = o[db.head]; o[db.head] = nil; db.head = db.head + 1
        if old and db.recs[old] then db.recs[old] = nil; db.count = db.count - 1 end
    end
    if db.head > 5000 then -- compact the list now and then
        local n = {}
        for i = db.head, #o do n[#n + 1] = o[i] end
        db.order, db.head = n, 1
    end
    if own then queue[#queue + 1] = rec; db.mine = (db.mine or 0) + 1 else db.heard = (db.heard or 0) + 1 end
    return true
end

-- a collector reports something it saw (fields without ";"): stored and sent
function SH.Report(kind, ...)
    if not (ready and enabled()) then return end
    local parts = { kind }
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "number" then v = (v == math.floor(v)) and tostring(v) or string.format("%.1f", v) end
        parts[#parts + 1] = (tostring(v or ""):gsub("[;|\n\r]", " ")):sub(1, 48)
    end
    parts[#parts + 1] = db.me
    add(table.concat(parts, ";"), true)
end

function SH.Ready() return ready and enabled() end

-- ---------------------------------------------------------------- sending and hearing
local channelReady = false
local function joinChannel()
    if not (JoinTemporaryChannel and GetChannelName) then return end
    if GetChannelName(CHANNEL) == 0 then pcall(JoinTemporaryChannel, CHANNEL) end
    -- not in any chat window: nobody sees it
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local f = _G["ChatFrame" .. i]
        if f and ChatFrame_RemoveChannel then pcall(ChatFrame_RemoveChannel, f, CHANNEL) end
    end
    channelReady = GetChannelName(CHANNEL) ~= 0
end

local function send(rec)
    local msg = VERSION .. "|" .. rec
    local sent = false
    if channelReady then
        local id = GetChannelName(CHANNEL)
        if id and id ~= 0 then sent = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "CHANNEL", id) or sent end
    end
    if IsInGuild and IsInGuild() then sent = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD") or sent end
    return sent
end

-- a record we hold, picked at random (passing on what others told us too)
local function anyRecord()
    local o = db.order
    if #o < db.head then return nil end
    for _ = 1, 5 do
        local rec = o[math.random(db.head, #o)]
        if rec and db.recs[rec] then return rec end
    end
end

local lastSend, lastRelay = 0, 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function()
    if not (ready and enabled()) then return end
    local now = GetTime()
    if now - lastSend < SEND_EVERY then return end
    if InCombatLockdown() then return end -- never during a fight
    local rec = table.remove(queue, 1)
    if not rec and now - lastRelay >= RELAY_EVERY then rec = anyRecord(); lastRelay = now end
    if rec then lastSend = now; send(rec) end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:SetScript("OnEvent", function(_, _, prefix, msg)
    if prefix ~= PREFIX or not (ready and enabled()) or type(msg) ~= "string" then return end
    local v, rec = msg:match("^(%d+)|(.+)$")
    if v == VERSION and rec then add(rec, false) end
end)

NA.OnInit(function()
    DungeonCopilotShareDB = type(DungeonCopilotShareDB) == "table" and DungeonCopilotShareDB or {}
    db = DungeonCopilotShareDB
    db.recs = type(db.recs) == "table" and db.recs or {}
    db.order = type(db.order) == "table" and db.order or {}
    db.head = tonumber(db.head) or 1
    if not db.count then local n = 0; for _ in pairs(db.recs) do n = n + 1 end; db.count = n end
    if type(db.me) ~= "string" or #db.me ~= 8 then -- a random token, nothing about the player
        local t = {}
        for i = 1, 8 do t[i] = string.char(math.random(97, 122)) end
        db.me = table.concat(t)
    end
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
    ready = true
    C_Timer.After(15, function() NA.SafeCall(joinChannel) end) -- after the game's own channels
end)
