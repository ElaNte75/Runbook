-- UI: our own line in the middle of the world map's top bar (the one with World > Kalimdor > ...).
-- Zone map: "Level 15-27" (from the game when it gives it, else Data/ZoneLevels.lua).
-- Our dungeon picture showing: "Dungeon: <name>" / "Raid: <name>". The game's own texts are not touched.
-- Settings: showMapTitle (on), mapTitleSize (px, 18).
local ADDON, NA = ...

local MT = {}
NA.MapTitle = MT

local fs, driver, lastText

local function levelsOf(mapID)
    if C_Map and C_Map.GetMapLevels then
        local ok, lo, hi = pcall(C_Map.GetMapLevels, mapID)
        if ok and type(lo) == "number" and type(hi) == "number" and lo > 0 and hi >= lo then return lo, hi end
    end
    local z = NA.ZoneLevels and NA.ZoneLevels[mapID]
    if z then return z[1], z[2] end
end

local function textNow()
    if not (NA.db and NA.db.showMapTitle ~= false) then return "" end
    local dname = NA.DMap and NA.DMap.ShownName and NA.DMap.ShownName()
    if dname then
        local _, kind = GetInstanceInfo()
        return ((kind == "raid") and "Raid: " or "Dungeon: ") .. dname
    end
    local mapID = WorldMapFrame:GetMapID()
    if not mapID or (issecretvalue and issecretvalue(mapID)) then return "" end
    local lo, hi = levelsOf(mapID)
    if not lo then return "" end
    return (lo == hi) and ("Level " .. lo) or ("Level " .. lo .. "-" .. hi)
end

local DEFAULT_SIZE = 18
local function applySize()
    local size = math.min(math.max(math.floor((tonumber(NA.db and NA.db.mapTitleSize) or DEFAULT_SIZE) + 0.5), 10), 32)
    if fs.size ~= size then
        local font, _, flags = GameFontNormal:GetFont()
        fs:SetFont(font, size, flags)
        fs.size = size
    end
end

local function update()
    applySize()
    local t = textNow()
    if t ~= lastText then
        lastText = t
        fs:SetText(t)
    end
end

local function build()
    if fs or not WorldMapFrame then return end
    local bar = WorldMapFrame.NavBar or WorldMapFrame.BorderFrame or WorldMapFrame
    local holder = CreateFrame("Frame", nil, bar)
    holder:SetAllPoints(bar)
    holder:SetFrameLevel(bar:GetFrameLevel() + 20)
    holder:EnableMouse(false)
    fs = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("CENTER", bar, "CENTER", 0, 0)
    fs:SetTextColor(1, 0.82, 0.2)
    -- a few checks a second while the map is open (map changes, our dungeon picture showing / hiding)
    driver = CreateFrame("Frame", nil, WorldMapFrame)
    local acc = 0
    driver:SetScript("OnUpdate", function(_, dt)
        acc = acc + dt
        if acc < 0.2 then return end
        acc = 0
        local ok, err = NA.SafeCall(update)
        if not ok then NA.LogError("maptitle: " .. tostring(err)) end
    end)
    driver:SetScript("OnShow", function() lastText = nil; acc = 1 end)
end

function MT.Refresh()
    if fs then lastText = nil; NA.SafeCall(update) end
end

NA.OnInit(function()
    NA.OnChange(MT.Refresh)
    if WorldMapFrame then NA.SafeCall(build); return end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("ADDON_LOADED")
    ev:SetScript("OnEvent", function(self, _, name)
        if name == "Blizzard_WorldMap" then
            NA.SafeCall(build)
            self:UnregisterAllEvents()
        end
    end)
end)
