-- What the game sees, for the shared map data (Share/Share.lua). Background only: nothing is shown.
-- Records (fields after the type; positions: inside a dungeon our own measure in yards x east, y south, z up -
-- Maps/Locator.lua - only when it is sure; outside, the map id and the place on that map x 10000):
--   B;instance;npc;name;x;y;z;range     a boss seen BEFORE its fight (full health, not fighting): where it stands,
--                                       not where it dies (it is often pulled elsewhere); range 1 = within ~10 yd, 2 = ~28 yd
--   O;where;object;x;y;z;quest;how      a game object used: looted ("loot"), talked to ("talk"); quest = the quest it
--                                       moved on (0: none seen) - where = "i<instance>" or "m<map>"
--   U;where;item;x;y;z;quest            a quest item used from the bags or a button, and the quest it moved on
--   R;instance;cx;cy;cz                 a 4 x 4 x 4 yard cell walked through inside a dungeon (the corridors)
local ADDON, NA = ...

local SH = NA.Share
if not SH then return end

local CELL = 4          -- yd, route cells
local SURE = 6          -- yd: the position must be at least this sure
local SAME_SPOT = 5     -- yd: a boss seen again closer than this from a spot already sent is not sent again

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if ok then return a, b, c, d, e, f end
end
local function secret(v) return issecretvalue and issecretvalue(v) end

-- "Creature-0-1-2-3-<id>-..." -> "Creature", id
local function guidInfo(guid)
    if type(guid) ~= "string" or secret(guid) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    return kind, tonumber(id)
end

-- where we are now: where, x, y, z (nil if not sure)
local function here()
    local inside = call(IsInInstance)
    if inside then
        if NA.MapTest and NA.MapTest.id then return nil end -- the test window's made-up dot
        local ok, _, _, _, _, _, _, _, id = pcall(GetInstanceInfo)
        if not ok then return nil end
        if not id or secret(id) or not NA.Locator then return nil end
        local x, y, z, sigma, fixed = NA.Locator.Get()
        if not (x and fixed and sigma and sigma <= SURE) then return nil end
        return "i" .. id, x, y, z or 0
    end
    local m = call(C_Map.GetBestMapForUnit, "player")
    local p = m and call(C_Map.GetPlayerMapPosition, m, "player")
    if not p then return nil end
    local px, py = p:GetXY()
    if not px or secret(px) or px == 0 then return nil end
    return "m" .. m, math.floor(px * 10000 + 0.5), math.floor(py * 10000 + 0.5), 0
end

-- ---------------------------------------------------------------- bosses, where they stand
local bossIds = {} -- [instance] = { [npc] = true } from the dungeon map data (Leatrix' boss pins)
local function knownBosses(inst)
    if bossIds[inst] then return bossIds[inst] end
    local set = {}
    local d = NA.DungeonMapData and NA.DungeonMapData[inst]
    if d then
        for _, lv in ipairs(d) do
            for _, pin in ipairs(lv.pins or {}) do if pin[1] == "boss" and pin[4] then set[pin[4]] = true end end
        end
    end
    bossIds[inst] = set
    return set
end

local function isBoss(unit, npc, inst)
    if knownBosses(inst)[npc] then return true end
    if call(UnitIsBossMob, unit) then return true end -- (newer games)
    local lvl, cls = call(UnitLevel, unit), call(UnitClassification, unit)
    return lvl == -1 or cls == "worldboss" or cls == "rareelite"
end

local sent = {} -- [npc] = { {x, y, range}, ... } sent this visit
local function lookAt(unit)
    if not call(UnitExists, unit) or call(UnitIsPlayer, unit) or call(UnitIsDead, unit) then return end
    local kind, npc = guidInfo(call(UnitGUID, unit))
    if kind ~= "Creature" or not npc then return end
    local where, x, y, z = here()
    if not where or where:sub(1, 1) ~= "i" then return end
    local inst = tonumber(where:sub(2))
    if not isBoss(unit, npc, inst) then return end
    if call(UnitAffectingCombat, unit) then return end -- standing at its place, not fighting
    local hp, max = call(UnitHealth, unit), call(UnitHealthMax, unit)
    if not hp or secret(hp) or hp < (max or 0) then return end
    local range = (call(CheckInteractDistance, unit, 3) and 1) or (call(CheckInteractDistance, unit, 4) and 2)
    if not range then return end
    local list = sent[npc] or {}
    sent[npc] = list
    for _, s in ipairs(list) do
        if s[3] <= range and (s[1] - x) ^ 2 + (s[2] - y) ^ 2 < SAME_SPOT * SAME_SPOT then return end
    end
    if #list >= 4 then return end
    list[#list + 1] = { x, y, range }
    SH.Report("B", inst, npc, call(UnitName, unit) or "", x, y, z, range)
end

local function scanUnits()
    lookAt("target"); lookAt("mouseover"); lookAt("focus")
    for _, plate in ipairs(call(C_NamePlate.GetNamePlates) or {}) do
        if plate.namePlateUnitToken then lookAt(plate.namePlateUnitToken) end
    end
end

-- ---------------------------------------------------------------- quest objects and quest items
local last -- the last object / item used: { kind = "O" | "U", id, where, x, y, z, t, reported quests }
local function used(kind, id, how)
    local where, x, y, z = here()
    if not where then return end
    last = { kind = kind, id = id, where = where, x = x, y = y, z = z, t = GetTime(), how = how, quests = {} }
    if kind == "O" then SH.Report("O", where, id, x, y, z, 0, how) else SH.Report("U", where, id, x, y, z, 0) end
end

-- a quest moved on: tie it to the object / item used just before
local function questMoved(q)
    if not (last and q and GetTime() - last.t < 6) or last.quests[q] then return end
    last.quests[q] = true
    if last.kind == "O" then SH.Report("O", last.where, last.id, last.x, last.y, last.z, q, last.how)
    else SH.Report("U", last.where, last.id, last.x, last.y, last.z, q) end
end

local function questIdOf(arg)
    arg = tonumber(arg)
    if not arg then return nil end
    if arg > 200 then return arg end -- already a quest id
    local info = call(C_QuestLog.GetInfo, arg) -- a quest log line
    if type(info) == "table" and info.questID then return info.questID end
    return call(C_QuestLog.GetQuestIDForLogIndex, arg)
end

local function lootOpened()
    local seenObj = {}
    for i = 1, (call(GetNumLootItems) or 0) do
        local src = { call(GetLootSourceInfo, i) }
        for k = 1, #src, 2 do
            local kind, id = guidInfo(src[k])
            if kind == "GameObject" and id and not seenObj[id] then seenObj[id] = true; used("O", id, "loot") end
        end
    end
end

local function talkedTo()
    local kind, id = guidInfo(call(UnitGUID, "npc"))
    if kind == "GameObject" and id then used("O", id, "talk") end
end

local function questItem(itemID)
    if not itemID then return end
    local classID = select(6, call(C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant, itemID))
    if classID == 12 then used("U", itemID) end -- 12 = quest items
end

-- ---------------------------------------------------------------- corridors walked
local cells = {}
local function walk()
    local where, x, y, z = here()
    if not where or where:sub(1, 1) ~= "i" then return end
    local cx, cy, cz = math.floor(x / CELL), math.floor(y / CELL), math.floor(z / CELL)
    local key = where .. ":" .. cx .. ":" .. cy .. ":" .. cz
    if cells[key] then return end
    cells[key] = true
    SH.Report("R", where:sub(2), cx, cy, cz)
end

-- ---------------------------------------------------------------- wiring
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED",
    "LOOT_OPENED", "GOSSIP_SHOW", "QUEST_DETAIL", "QUEST_GREETING", "QUEST_PROGRESS", "QUEST_WATCH_UPDATE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, arg1)
    if not SH.Ready() then return end
    NA.SafeCall(function()
        if event == "PLAYER_ENTERING_WORLD" then sent, cells, last = {}, {}, nil
        elseif event == "PLAYER_TARGET_CHANGED" then lookAt("target")
        elseif event == "UPDATE_MOUSEOVER_UNIT" then lookAt("mouseover")
        elseif event == "NAME_PLATE_UNIT_ADDED" then lookAt(arg1)
        elseif event == "LOOT_OPENED" then lootOpened()
        elseif event == "QUEST_WATCH_UPDATE" then questMoved(questIdOf(arg1))
        else talkedTo() end
    end)
end)

-- quest items: from the bags and from the action buttons
if C_Container and C_Container.UseContainerItem then
    hooksecurefunc(C_Container, "UseContainerItem", function(bag, slot)
        if SH.Ready() then NA.SafeCall(questItem, call(C_Container.GetContainerItemID, bag, slot)) end
    end)
end
if UseAction then
    hooksecurefunc("UseAction", function(slot)
        if not SH.Ready() then return end
        local kind, id = call(GetActionInfo, slot)
        if kind == "item" then NA.SafeCall(questItem, id) end
    end)
end

-- every second inside a dungeon: the bosses in view, the corridor cell we are in
local acc = 0
local tick = CreateFrame("Frame")
tick:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 1 then return end
    acc = 0
    if not SH.Ready() or not call(IsInInstance) then return end
    NA.SafeCall(scanUnits)
    NA.SafeCall(walk)
end)
