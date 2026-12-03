-- Data: makes our own copy of the dungeon-quest data from the add-on QuestieDB, so the add-on
-- needs nothing else to run. Used only:
--   * when the add-on has no copy yet (Data/DungeonData.lua missing), or
--   * on "/dqg export" (to refresh the copy after the game / QuestieDB changed).
-- The copy goes into the saved table DungeonCopilotExportDB; after a /reload it is turned into
-- Data/DungeonData.lua (the saved text, renamed). QuestieDB data: GPL-3.0 (Questie team).
--
-- The copy (NA.DungeonData):
--   dungeons[areaId] = { name =, raid = }
--   quests[questID]  = { n = name, l = quest level, r = required level, d = dungeon areaId,
--                        ra = races mask, cl = classes mask, ex = { exclusive }, nx = next in chain,
--                        bc = breadcrumb for, pg = { all needed first }, ps = { one needed first },
--                        pa = parent quest (must be in the log) }
--   givers["n123"/"o456"] = { n = name, f = friendly to ("A"/"H"/"AH"), q = { questIDs },
--                             s = { { uiMapID, x, y }, ... } (x, y 0..1) }
--   places["n123"/"o456"] = { n = name, q = { questIDs }, r = "s"/"e"/"o" letters (starts / hands in / objective),
--                             s = { { uiMapID, x, y }, ... } } - only spots INSIDE a dungeon (for the dungeon map)
--   factionRaceMasks = { Alliance =, Horde = }, classKeys = { WARRIOR =, ... }
local ADDON, NA = ...

local EX = {}
NA.Export = EX

local BATCH = 400
local NEAR = 0.012 -- the same giver's spots closer than this on one map are kept once
-- not dungeons: battlegrounds and the Deeprun Tram
local NOT_DUNGEON = { [2597] = true, [3277] = true, [3358] = true, [2257] = true }
local RAIDS = { [1977] = true, [2159] = true, [2677] = true, [2717] = true, [3428] = true, [3429] = true, [3456] = true }

local QDB, NDB, ODB, LQ

local function get(db, id, key)
    if not db then return nil end
    local ok, v = pcall(db.Get, id, key)
    if ok then return v end
end

local function loadTable(src)
    if type(src) == "table" then return src end
    if type(src) ~= "string" or type(loadstring) ~= "function" then return nil end
    local fn = loadstring(src)
    if not fn then return nil end
    local ok, t = pcall(fn)
    if ok and type(t) == "table" then return t end
end

local function find()
    local q = _G.QuestDB
    if type(q) == "table" and type(q.Get) == "function" and type(q.GetAllIds) == "function" then QDB = q end
    if type(_G.NpcDB) == "table" and type(_G.NpcDB.Get) == "function" then NDB = _G.NpcDB end
    if type(_G.ObjectDB) == "table" and type(_G.ObjectDB.Get) == "function" then ODB = _G.ObjectDB end
    if type(_G.LibQuestieDB) == "table" then LQ = _G.LibQuestieDB end
    return QDB and LQ and LQ.Support and LQ.Support.Get and true or false
end

-- QuestieDB is loaded (whatever we do with it)
function EX.Available() return find() end

local function numbers(t)
    if type(t) ~= "table" then return nil end
    local out = {}
    for _, v in ipairs(t) do if type(v) == "number" then out[#out + 1] = v end end
    return #out > 0 and out or nil
end
local function num(v) return type(v) == "number" and v ~= 0 and v or nil end

local running = false

-- builds the copy a few hundred quests per frame; done(data) when finished
function EX.Run(done)
    if running or not find() then return false end
    running = true
    local zone = LQ.Support.Get("ZoneDB")
    local priv = zone and zone.private or {}
    local data = { dungeons = {}, quests = {}, givers = {}, places = {}, made = date("%Y-%m-%d %H:%M") }
    local dungeonOf = {} -- any of a dungeon's area ids -> its main id
    for areaId, d in pairs(type(priv.dungeons) == "table" and priv.dungeons or {}) do
        if type(d) == "table" and type(d[1]) == "string" and not NOT_DUNGEON[areaId] then
            data.dungeons[areaId] = { name = d[1], raid = RAIDS[areaId] == true }
            dungeonOf[areaId] = areaId
            if type(d[2]) == "table" then for _, alt in ipairs(d[2]) do dungeonOf[alt] = areaId end end
        end
    end
    local uiMapOf = loadTable(priv.areaIdToUiMapId) or {}
    local over = loadTable(priv.areaIdToUiMapIdOverride)
    if over then for k, v in pairs(over) do uiMapOf[k] = v end end

    local enum = type(LQ.Enum) == "table" and LQ.Enum or {}
    if type(enum.factionRaceMasks) == "table" then
        data.factionRaceMasks = { Alliance = enum.factionRaceMasks.Alliance, Horde = enum.factionRaceMasks.Horde }
    end
    if type(enum.classKeys) == "table" then
        data.classKeys = {}
        for k, v in pairs(enum.classKeys) do if type(v) == "number" then data.classKeys[k] = v end end
    end

    local function addGiver(key, questID)
        local g = data.givers[key]
        if not g then g = { q = {} }; data.givers[key] = g end
        for _, q in ipairs(g.q) do if q == questID then return end end
        g.q[#g.q + 1] = questID
    end

    -- NPCs / objects that matter to a dungeon quest inside the dungeon: role s = starts it, e = hands it in,
    -- o = kill / use objective
    local function addPlace(key, questID, role)
        local pl = data.places[key]
        if not pl then pl = { q = {}, r = "" }; data.places[key] = pl end
        if not pl.r:find(role, 1, true) then pl.r = pl.r .. role end
        for _, q in ipairs(pl.q) do if q == questID then return end end
        pl.q[#pl.q + 1] = questID
    end

    local function quest(questID)
        local z = get(QDB, questID, "zoneOrSort")
        local d = type(z) == "number" and z > 0 and dungeonOf[z]
        if not d then return end
        data.quests[questID] = {
            n = get(QDB, questID, "name"), l = num(get(QDB, questID, "questLevel")),
            r = num(get(QDB, questID, "requiredLevel")), d = d,
            ra = num(get(QDB, questID, "requiredRaces")), cl = num(get(QDB, questID, "requiredClasses")),
            ex = numbers(get(QDB, questID, "exclusiveTo")), nx = num(get(QDB, questID, "nextQuestInChain")),
            bc = num(get(QDB, questID, "breadcrumbForQuestId")),
            pg = numbers(get(QDB, questID, "preQuestGroup")), ps = numbers(get(QDB, questID, "preQuestSingle")),
            pa = num(get(QDB, questID, "parentQuest")),
        }
        local e = get(QDB, questID, "finishedBy") -- { npcs, objects }
        if type(e) == "table" then
            if type(e[1]) == "table" then for _, id in ipairs(e[1]) do addPlace("n" .. id, questID, "e") end end
            if type(e[2]) == "table" then for _, id in ipairs(e[2]) do addPlace("o" .. id, questID, "e") end end
        end
        local ob = get(QDB, questID, "objectives") -- { creatures, objects, items, reputation, killCredit }
        if type(ob) == "table" then
            if type(ob[1]) == "table" then for _, o in ipairs(ob[1]) do if type(o) == "table" and o[1] then addPlace("n" .. o[1], questID, "o") end end end
            if type(ob[2]) == "table" then for _, o in ipairs(ob[2]) do if type(o) == "table" and o[1] then addPlace("o" .. o[1], questID, "o") end end end
        end
        local s = get(QDB, questID, "startedBy") -- { npcs, objects, items }
        if type(s) ~= "table" then return end
        if type(s[1]) == "table" then for _, id in ipairs(s[1]) do addGiver("n" .. id, questID); addPlace("n" .. id, questID, "s") end end
        if type(s[2]) == "table" then for _, id in ipairs(s[2]) do addGiver("o" .. id, questID); addPlace("o" .. id, questID, "s") end end
    end

    local function giver(key, g)
        local isNpc = key:sub(1, 1) == "n"
        local id = tonumber(key:sub(2))
        local db = isNpc and NDB or ODB
        g.n = get(db, id, "name")
        if isNpc then
            local f = get(db, id, "friendlyToFaction")
            g.f = type(f) == "string" and f or nil
        end
        g.s = {}
        local spawns = get(db, id, "spawns")
        if type(spawns) ~= "table" then return end
        for areaId, list in pairs(spawns) do
            local mapID = uiMapOf[areaId]
            if type(mapID) == "number" and mapID > 0 and type(list) == "table" then
                for _, p in ipairs(list) do
                    local x = type(p) == "table" and tonumber(p[1])
                    local y = type(p) == "table" and tonumber(p[2])
                    if x and y and x >= 0 and y >= 0 and x <= 100 and y <= 100 then
                        x, y = math.floor(x * 10 + 0.5) / 1000, math.floor(y * 10 + 0.5) / 1000
                        local dup = false
                        for _, o in ipairs(g.s) do
                            if o[1] == mapID and math.abs(o[2] - x) < NEAR and math.abs(o[3] - y) < NEAR then dup = true; break end
                        end
                        if not dup then g.s[#g.s + 1] = { mapID, x, y } end
                    end
                end
            end
        end
    end

    -- the spots of a place that lie inside a dungeon (area ids of dungeons only)
    local function place(key, pl)
        local isNpc = key:sub(1, 1) == "n"
        local id = tonumber(key:sub(2))
        local db = isNpc and NDB or ODB
        pl.n = get(db, id, "name")
        pl.s = {}
        local inDungeon = false
        local spawns = get(db, id, "spawns")
        if type(spawns) == "table" then
            for areaId, list in pairs(spawns) do
                if dungeonOf[areaId] then inDungeon = true end
                local mapID = dungeonOf[areaId] and uiMapOf[areaId]
                if type(mapID) == "number" and mapID > 0 and type(list) == "table" then
                    for _, p in ipairs(list) do
                        local x = type(p) == "table" and tonumber(p[1])
                        local y = type(p) == "table" and tonumber(p[2])
                        if x and y and x >= 0 and y >= 0 and x <= 100 and y <= 100 then
                            x, y = math.floor(x * 10 + 0.5) / 1000, math.floor(y * 10 + 0.5) / 1000
                            local dup = false
                            for _, o in ipairs(pl.s) do
                                if o[1] == mapID and math.abs(o[2] - x) < NEAR and math.abs(o[3] - y) < NEAR then dup = true; break end
                            end
                            if not dup then pl.s[#pl.s + 1] = { mapID, x, y } end
                        end
                    end
                end
            end
        end
        -- Questie has no coordinates inside dungeons (-1,-1): such a place is kept without spots (used for boss tooltips)
        if #pl.s == 0 and not inDungeon then data.places[key] = nil end
    end

    local ok, all = pcall(QDB.GetAllIds)
    local ids = (ok and type(all) == "table") and all or {}
    local pos = 1
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", function(self)
        local last = math.min(#ids, pos + BATCH - 1)
        for i = pos, last do pcall(quest, ids[i]) end
        pos = last + 1
        if pos <= #ids then return end
        self:SetScript("OnUpdate", nil)
        for key, g in pairs(data.givers) do pcall(giver, key, g) end
        local keys = {}
        for key in pairs(data.places) do keys[#keys + 1] = key end
        for _, key in ipairs(keys) do pcall(place, key, data.places[key]) end
        running = false
        DungeonCopilotExportDB = data
        local nq, ng = 0, 0
        for _ in pairs(data.quests) do nq = nq + 1 end
        for _ in pairs(data.givers) do ng = ng + 1 end
        local ok2, err = NA.SafeCall(done, data)
        if not ok2 then NA.LogError(err) end
    end)
    return true
end
