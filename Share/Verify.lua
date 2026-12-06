-- Checks for the shared map data (Share/Share.lua): how well the add-on does in real play, so its maps and data can be
-- corrected. Background only: nothing is shown. No names. Records (fields after the type; positions = our own measure in
-- yards, Maps/Locator.lua, only when it is sure; ver = this add-on's version):
--   X;instance;level;gamemap;x;y;z;ver    our position fell outside the picture of the level we show (a map cut or placed
--                                         wrong); level = our level's map, gamemap = the level the game says (0: none)
--   L;instance;from;to;why;gap;x;y        the add-on changed the level by itself: why = game / stairs / outside the picture,
--                                         gap = seconds since the change before (small = flipping back and forth)
--   S;instance;sure;minutes;ver           one visit: the share (%) of the time inside with a sure position, and its length
--   P;instance;ver;day                    a group member with Runbook was met in this dungeon, with their version
-- Quest objects and bosses need no record of their own: their "O" / "B" records (Share/Collect.lua) are compared with
-- our data by _tools/share_report.py.
local ADDON, NA = ...

local SH = NA.Share
if not SH then return end

local V = {}
NA.Verify = V

local SURE = 6     -- yd: the position must be at least this sure
local CELL = 6     -- yd: one "outside" record per cell per visit
local OUT = 0.02   -- outside the picture by more than this share of its size

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(a)) then return a end
end

local VER = (call(C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata, ADDON, "Version") or "?"):gsub("[;|]", "")
function V.Version() return VER end

local function instanceId()
    if not call(IsInInstance) then return nil end
    if NA.MapTest and NA.MapTest.id then return nil end -- the test window's made-up dot
    return call(function() return select(8, GetInstanceInfo()) end)
end

-- ---------------------------------------------------------------- one visit
local visit -- { inst, t0, total, sure, out = { [cell] = true }, met = { [ver] = true }, lastChange }

local function endVisit()
    if not visit then return end
    local minutes = visit.total / 60
    if minutes >= 1 then
        SH.Report("S", visit.inst, math.floor(visit.sure / math.max(visit.total, 1) * 100 + 0.5), math.floor(minutes + 0.5), VER)
    end
    visit = nil
end

local function gameMap()
    return call(C_Map and C_Map.GetBestMapForUnit, "player") or 0
end

-- every second inside a dungeon with a map
local function check(inst)
    if not visit or visit.inst ~= inst then
        endVisit()
        visit = { inst = inst, total = 0, sure = 0, out = {}, met = {} }
    end
    visit.total = visit.total + 1
    if not NA.Locator then return end
    local x, y, z, sigma, fixed = NA.Locator.Get()
    if not (x and fixed and sigma and sigma <= SURE) then return end
    visit.sure = visit.sure + 1
    local DM = NA.DMap
    if not (DM and DM.Current) then return end
    local lv = DM.Current()
    if not (lv and DM.CanProject(lv)) then return end
    local u, v = DM.Project(lv, x, y)
    if math.max(0, -u, u - 1, -v, v - 1) <= OUT then return end
    local key = math.floor(x / CELL) .. ":" .. math.floor(y / CELL) .. ":" .. tostring(lv.map)
    if visit.out[key] then return end
    visit.out[key] = true
    SH.Report("X", inst, lv.map, gameMap(), math.floor(x + 0.5), math.floor(y + 0.5), math.floor((z or 0) + 0.5), VER)
end

-- Maps/MapWindow.lua: the add-on changed the level by itself
function V.LevelChanged(fromMap, toMap, why, gap)
    if not (SH.Ready() and visit) then return end
    local x, y = NA.DMap and NA.DMap.pos and NA.DMap.pos.x, NA.DMap and NA.DMap.pos and NA.DMap.pos.y
    SH.Report("L", visit.inst, fromMap or 0, toMap or 0, why or "?", math.min(math.floor(gap or 0), 999),
        x and math.floor(x + 0.5) or "", y and math.floor(y + 0.5) or "")
end

-- Maps/Party.lua: a group member with Runbook (their version) is in this dungeon
function V.Met(ver)
    if not (SH.Ready() and visit) then return end
    ver = tostring(ver or "?"):gsub("[;|]", "")
    if visit.met[ver] then return end
    visit.met[ver] = true
    SH.Report("P", visit.inst, ver, date("%Y%m%d"))
end

local acc = 0
local tick = CreateFrame("Frame")
tick:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 1 then return end
    acc = 0
    if not SH.Ready() then return end
    local inst = instanceId()
    if inst and NA.DMap and NA.DMap.InDungeon and NA.DMap.InDungeon() then
        NA.SafeCall(check, inst)
    elseif visit then
        NA.SafeCall(endVisit)
    end
end)
