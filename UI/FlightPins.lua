-- UI: flight points on the outdoor maps (zone maps), from Data/FlightPoints.lua.
-- The game's own flight-point signs, as they are: blue = Alliance, red = Horde, gold = both factions.
-- "Show flight paths": yours and the shared ones; "Also show the other faction's": the rest too.
-- Pins on the game's own map, like UI/WorldMapPins.lua. Shown on the outdoor maps also while you are inside a dungeon
-- (the dungeon picture covers the game's map, so they never show on it).
-- Settings: showFlightPaths (on), showFlightPathsOther (off).
local ADDON, NA = ...

local FP = {}
NA.FlightPins = FP

local TEMPLATE = "NewAddonFlightPointPinTemplate"
local SIZE = 20
-- per faction letter: the game's sign, the colour of the name in the tooltip
local SIGN = { A = "TaxiNode_Alliance", H = "TaxiNode_Horde", N = "TaxiNode_Neutral" }
local COLOR = { A = { 0.35, 0.65, 1.00 }, H = { 1.00, 0.30, 0.25 }, N = { 1.00, 0.82, 0.20 } }
local WHO = { A = "Alliance", H = "Horde", N = "Neutral" }

local function kindOf(faction)
    if faction == "N" then return "both" end
    local me = UnitFactionGroup("player")
    if (faction == "A" and me == "Alliance") or (faction == "H" and me == "Horde") then return "mine" end
    return "other"
end

-- ---------------------------------------------------------------- the pin
local Pin = {}

function Pin:OnLoad()
    self.icon = self:CreateTexture(nil, "OVERLAY")
    self.icon:SetAllPoints()
    if self.SetScalingLimits then pcall(self.SetScalingLimits, self, 1, 1.0, 1.25) end
    self:SetScript("OnEnter", function(s)
        if not s.fp then return end
        local c = COLOR[s.fp[3]] or COLOR.N
        GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
        GameTooltip:AddLine(s.fp[4], c[1], c[2], c[3])
        GameTooltip:AddLine(WHO[s.fp[3]] or WHO.N, 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    self:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function Pin:OnAcquired(fp, kind)
    if not self.icon then self:OnLoad() end
    self.fp, self.kind = fp, kind
    -- on this game the map's own picture sits above the default layer of its pins (see UI/WorldMapPins.lua)
    self:SetFrameStrata("HIGH")
    self:SetSize(SIZE, SIZE)
    if not NA.SetAtlasFirst(self.icon, { SIGN[fp[3]] or SIGN.N, "TaxiNode_Neutral" }) then
    end
    self:SetPosition(fp[1], fp[2])
    self:Show()
end

function Pin:OnReleased()
    self.fp, self.kind = nil, nil
end

-- ---------------------------------------------------------------- data provider
local Provider = {}

function Provider:RemoveAllData()
    self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
end

function Provider:RefreshAllData()
    self:RemoveAllData()
    if not (NA.db and NA.db.showFlightPaths ~= false) then return end
    local map = self:GetMap()
    local mapID = map and map:GetMapID()
    local list = mapID and NA.FlightPoints and NA.FlightPoints[mapID]
    if not list then return end
    local other = NA.db.showFlightPathsOther == true
    for _, fp in ipairs(list) do
        local kind = kindOf(fp[3])
        if kind ~= "other" or other then
            local ok, err = pcall(map.AcquirePin, map, TEMPLATE, fp, kind)
            if not ok then NA.LogError(err) end
        end
    end
end

function Provider:OnMapChanged()
    self:RefreshAllData()
end

function FP.Refresh()
    if FP.provider and WorldMapFrame and WorldMapFrame:IsShown() then
        local ok, err = NA.SafeCall(FP.provider.RefreshAllData, FP.provider)
        if not ok then NA.LogError(err) end
    end
end

local function attach()
    if FP.provider then return true end
    if not (WorldMapFrame and WorldMapFrame.AddDataProvider and MapCanvasPinMixin and MapCanvasDataProviderMixin) then
        return false
    end
    NewAddonFlightPointPinMixin = CreateFromMixins(MapCanvasPinMixin, Pin)
    local provider = CreateFromMixins(MapCanvasDataProviderMixin, Provider)
    WorldMapFrame:AddDataProvider(provider)
    FP.provider = provider
    return true
end

NA.OnInit(function()
    NA.OnChange(FP.Refresh)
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
