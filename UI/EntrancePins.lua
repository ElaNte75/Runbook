-- UI: dungeon and raid entrances on the outdoor maps (zone maps), from Data/DungeonMapData.lua (zone, zx, zy).
-- The game's classic signs: the blue swirl = dungeon, the green swirl = raid. The game itself does not show them
-- on its maps (only other add-ons do). Point at one to see its name.
-- Pins on the game's own map, like UI/FlightPins.lua.
-- Settings: showEntrances (on), entranceSize (px, 24-40).
local ADDON, NA = ...

local EP = {}
NA.EntrancePins = EP

local TEMPLATE = "RunbookEntrancePinTemplate"
local SIZE = 28
local GLOW, SHINE, SHINE_HOVER = 0.45, 0.30, 0.60 -- brightness of the soft halo behind and the sheen on top

local NAMES = { [33] = "Shadowfang Keep", [34] = "The Stockade", [36] = "The Deadmines", [43] = "Wailing Caverns",
    [47] = "Razorfen Kraul", [48] = "Blackfathom Deeps", [70] = "Uldaman", [90] = "Gnomeregan", [109] = "Sunken Temple",
    [129] = "Razorfen Downs", [189] = "Scarlet Monastery", [209] = "Zul'Farrak", [229] = "Blackrock Spire",
    [230] = "Blackrock Depths", [249] = "Onyxia's Lair", [289] = "Scholomance", [309] = "Zul'Gurub", [329] = "Stratholme",
    [349] = "Maraudon", [389] = "Ragefire Chasm", [409] = "Molten Core", [429] = "Dire Maul", [469] = "Blackwing Lair",
    [509] = "Ruins of Ahn'Qiraj", [531] = "Temple of Ahn'Qiraj", [533] = "Naxxramas",
    [2999] = "Ruins of Lordaeron", [3065] = "The Hall of Thanes", [2959] = "City of Dalaran", [2970] = "The Drowned City",
    [2974] = "Blackmaw Hold", [2994] = "Alcaz Prison", [2998] = "Excavation Site: Wetlands", [3001] = "The Shaper's Terrace",
    [3039] = "Krol'dok Stronghold" }
local RAID = { [249] = true, [309] = true, [409] = true, [469] = true, [509] = true, [531] = true, [533] = true }

-- the game's signs, first one this game has wins
local SIGN = { dungeon = { "Dungeon", "worldquest-icon-dungeon" }, raid = { "Raid", "worldquest-icon-raid", "Dungeon" } }

-- zone map id -> list of { x, y, name, isRaid }, built once
local byZone
local function build()
    byZone = {}
    for id, d in pairs(NA.DungeonMapData or {}) do
        if d.zone and d.zx and d.zy then
            local list = byZone[d.zone]
            if not list then list = {}; byZone[d.zone] = list end
            list[#list + 1] = { d.zx, d.zy, NAMES[id] or ("Instance " .. id), RAID[id] == true }
        end
    end
end

-- ---------------------------------------------------------------- the pin
local Pin = {}

function Pin:OnLoad()
    -- the sign, a soft halo of the same sign behind it, and a sheen (the same sign again, added on top): brighter, glossier
    self.glow = self:CreateTexture(nil, "ARTWORK")
    self.glow:SetPoint("CENTER")
    self.glow:SetBlendMode("ADD")
    self.glow:SetAlpha(GLOW)
    self.icon = self:CreateTexture(nil, "OVERLAY", nil, 1)
    self.icon:SetAllPoints()
    self.shine = self:CreateTexture(nil, "OVERLAY", nil, 2)
    self.shine:SetAllPoints()
    self.shine:SetBlendMode("ADD")
    self.shine:SetAlpha(SHINE)
    if self.SetScalingLimits then pcall(self.SetScalingLimits, self, 1, 1.0, 1.25) end
    self:SetScript("OnEnter", function(s)
        if not s.e then return end
        s.shine:SetAlpha(SHINE_HOVER)
        GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
        GameTooltip:AddLine(s.e[3], 1, 0.82, 0.2)
        GameTooltip:AddLine(s.e[4] and "Raid" or "Dungeon", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    self:SetScript("OnLeave", function(s) s.shine:SetAlpha(SHINE); GameTooltip:Hide() end)
end

function Pin:OnAcquired(e)
    if not self.icon then self:OnLoad() end
    self.e = e
    -- on this game the map's own picture sits above the default layer of its pins (see UI/WorldMapPins.lua)
    self:SetFrameStrata("HIGH")
    local size = tonumber(NA.db and NA.db.entranceSize) or SIZE
    self:SetSize(size, size)
    self.glow:SetSize(size * 1.5, size * 1.5)
    local ok, atlas = NA.SetAtlasFirst(self.icon, e[4] and SIGN.raid or SIGN.dungeon)
    if ok then
        self.glow:SetAtlas(atlas); self.shine:SetAtlas(atlas)
    else
    end
    self.shine:SetAlpha(SHINE)
    self:SetPosition(e[1], e[2])
    self:Show()
end

function Pin:OnReleased()
    self.e = nil
end

-- ---------------------------------------------------------------- data provider
local Provider = {}

function Provider:RemoveAllData()
    self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
end

function Provider:RefreshAllData()
    self:RemoveAllData()
    if not (NA.db and NA.db.showEntrances ~= false) then return end
    local map = self:GetMap()
    local mapID = map and map:GetMapID()
    if not mapID then return end
    if not byZone then build() end
    local list = byZone[mapID]
    if not list then return end
    for _, e in ipairs(list) do
        local ok, err = pcall(map.AcquirePin, map, TEMPLATE, e)
        if not ok then NA.LogError(err) end
    end
end

function Provider:OnMapChanged()
    self:RefreshAllData()
end

function EP.Refresh()
    if EP.provider and WorldMapFrame and WorldMapFrame:IsShown() then
        local ok, err = NA.SafeCall(EP.provider.RefreshAllData, EP.provider)
        if not ok then NA.LogError(err) end
    end
end

local function attach()
    if EP.provider then return true end
    if not (WorldMapFrame and WorldMapFrame.AddDataProvider and MapCanvasPinMixin and MapCanvasDataProviderMixin) then
        return false
    end
    RunbookEntrancePinMixin = CreateFromMixins(MapCanvasPinMixin, Pin)
    local provider = CreateFromMixins(MapCanvasDataProviderMixin, Provider)
    WorldMapFrame:AddDataProvider(provider)
    EP.provider = provider
    return true
end

NA.OnInit(function()
    NA.OnChange(EP.Refresh)
    if attach() then return end
    -- the game's map may load later
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("ADDON_LOADED")
    ev:SetScript("OnEvent", function(self)
        local ok, done = NA.SafeCall(attach)
        if not ok then NA.LogError(done) end
        if ok and done then self:UnregisterAllEvents() end
    end)
end)
