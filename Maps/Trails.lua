-- Walked trails: inside a dungeon that has a map, where the player really walked (sure positions only), kept per
-- instance and level. Later turned into extra "rubber sheet" points for the map pictures (_tools/make_trailctrl.py)
-- so the "you are here" dot follows the drawn corridors better. Nothing is shown or printed; no names, no times.
-- Saved: DungeonCopilotDB.trails = { v = 1, ["<instance id>"] = { ["<level map>"] = { "<segment>", ... } } }
--   segment = one continuous walk: "x,y x,y ..." in half yards (screen yards x east, y south, times 2, whole numbers)
local ADDON, NA = ...

local T = {}
NA.Trails = T

local VERSION = 1
local STEP = 4          -- yd: a new point after moving this far from the last one kept
local BREAK = 40        -- yd: a bigger jump (teleport, lost track) starts a new segment
local MAX_SIGMA = 3     -- yd: only positions this sure
local SEG_POINTS = 120  -- points per segment string
local MAX_POINTS = 3000 -- points kept per level (the oldest segments go first)
local EVERY = 0.5       -- s between checks

local cur -- the walk being recorded: { inst =, level =, pts = { "x,y", ... }, lx =, ly = }

local function store()
    local db = NA.db
    if not db then return nil end
    if type(db.trails) ~= "table" or db.trails.v ~= VERSION then db.trails = { v = VERSION } end
    return db.trails
end

-- the current walk goes into the saved table (it is kept in memory meanwhile: no string work while walking)
local function close()
    if not cur then return end
    local walk = cur
    cur = nil
    if #walk.pts < 2 then return end
    local t = store()
    if not t then return end
    t[walk.inst] = t[walk.inst] or {}
    local list = t[walk.inst][walk.level] or {}
    t[walk.inst][walk.level] = list
    list[#list + 1] = table.concat(walk.pts, " ")
    -- size cap: count points (spaces + 1 per segment), drop the oldest segments
    local total = 0
    for _, s in ipairs(list) do total = total + select(2, s:gsub(" ", "")) + 1 end
    while total > MAX_POINTS and #list > 1 do
        total = total - (select(2, list[1]:gsub(" ", "")) + 1)
        table.remove(list, 1)
    end
end

local function half(v) return math.floor(v * 2 + 0.5) end

local function check()
    if not (NA.DMap and NA.DMap.InDungeon() and NA.Locator and NA.Locator.IsRunning()) then close(); return end
    if InCombatLockdown() then close(); return end -- nothing recorded in a fight
    local x, y, _, sigma, fixed, paused = NA.Locator.Get()
    if not x or not fixed or paused or not sigma or sigma > MAX_SIGMA then return end
    local inst, level = NA.DMap.TrackedLevel(x, y)
    if not inst then close(); return end
    inst, level = tostring(inst), tostring(level)
    if cur and (cur.inst ~= inst or cur.level ~= level) then close() end
    if cur then
        local d2 = (x - cur.lx) ^ 2 + (y - cur.ly) ^ 2
        if d2 < STEP * STEP then return end
        if d2 > BREAK * BREAK then close() end
    end
    if not cur then cur = { inst = inst, level = level, pts = {} } end
    cur.pts[#cur.pts + 1] = half(x) .. "," .. half(y)
    cur.lx, cur.ly = x, y
    if #cur.pts >= SEG_POINTS then
        close()
        cur = { inst = inst, level = level, pts = { half(x) .. "," .. half(y) }, lx = x, ly = y } -- the next one goes on from here
    end
end

local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < EVERY then return end
    acc = 0
    local ok, err = NA.SafeCall(check)
    if not ok then NA.LogError("trails: " .. tostring(err)) end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGOUT") -- also at /reload: the walk so far is saved
ev:SetScript("OnEvent", function() NA.SafeCall(close) end)

-- points saved (for checks): instance, level -> count
function T.Count(inst, level)
    local t = NA.db and NA.db.trails
    local list = type(t) == "table" and t[tostring(inst)] and t[tostring(inst)][tostring(level)]
    local n = 0
    for _, s in ipairs(list or {}) do n = n + select(2, s:gsub(" ", "")) + 1 end
    return n
end
