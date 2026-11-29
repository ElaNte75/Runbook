-- UI: on the world map, our own mark on every giver of a dungeon quest (Data/Index.lua).
-- The marks are pins on the game's own map, so they follow it when you zoom or move it.
-- "now" mode: only givers with a dungeon quest you can take now. "all": every giver; the ones
-- with nothing for you now are greyed.
local ADDON, NA = ...

local WP = {}
NA.WorldMapPins = WP

local TEMPLATE = "NewAddonDungeonGiverPinTemplate"
local NEAR = 0.012 -- the same giver's spots closer than this (part of the map) show once
-- setting groupNearby (on): givers this close together (part of the map) share ONE mark, placed
-- in their middle; its tooltip says how many dungeon quests are there and which.
-- Off: only givers on the very same spot share a mark.
local GROUP = 0.035

function WP.Grouping() return NA.db.groupNearby ~= false end

-- ---------------------------------------------------------------- the pin
-- (made once the game's map exists: its pin and provider bases come with it)
local Pin = {}

function Pin:OnLoad()
    self.icon = self:CreateTexture(nil, "OVERLAY")
    self.icon:SetAllPoints()
    if self.SetScalingLimits then pcall(self.SetScalingLimits, self, 1, 1.0, 1.25) end
    self:SetScript("OnEnter", function(s) NA.Tooltip.Show(s, s.keys or {}) end)
    self:SetScript("OnLeave", function() NA.Tooltip.Hide() end)
end

function Pin:OnAcquired(spot)
    if not self.icon then self:OnLoad() end
    self.keys = spot.keys
    -- on this game the map's own picture sits above the default layer of its pins: ours go higher
    self:SetFrameStrata("HIGH")
    local size = NA.Size("worldmap") -- picture and size from the options
    self:SetSize(size, size)
    NA.SetIcon(self.icon)
    self.icon:SetDesaturated(not spot.any)
    self.icon:SetAlpha(spot.any and 1 or 0.7)
    self:SetPosition(spot.x, spot.y)
    self:Show()
end

function Pin:OnReleased()
    self.keys = nil
end

-- ---------------------------------------------------------------- what goes on a map

-- spots on one map: { x, y, n, keys = { giver keys }, any = something to take now }
function WP.Spots(mapID)
    local IX = NA.Index
    if not (IX and IX.Ready() and mapID) then return {} end
    local spots, shown = {}, {}
    local radius = WP.Grouping() and GROUP or NEAR / 3
    for _, p in ipairs(IX.PinsOnMap(mapID)) do
        local s = shown[p.key]
        if s == nil then
            local rows = IX.GiverRows(p.key)
            if #rows == 0 then s = false
            else s = { any = rows[1].ok, placed = {} } end
            shown[p.key] = s
        end
        if s then
            local dup = false
            for _, q in ipairs(s.placed) do
                if math.abs(q.x - p.x) < NEAR and math.abs(q.y - p.y) < NEAR then dup = true; break end
            end
            if not dup then
                s.placed[#s.placed + 1] = p
                -- another giver close by (grouping) or on the very same spot: one mark for them all
                local merged = false
                for _, sp in ipairs(spots) do
                    if math.abs(sp.x - p.x) < radius and math.abs(sp.y - p.y) < radius then
                        local has = false
                        for _, k in ipairs(sp.keys) do if k == p.key then has = true; break end end
                        if not has then sp.keys[#sp.keys + 1] = p.key end
                        -- the mark moves to the middle of what it holds
                        sp.n = sp.n + 1
                        sp.x = sp.x + (p.x - sp.x) / sp.n
                        sp.y = sp.y + (p.y - sp.y) / sp.n
                        sp.any = sp.any or s.any
                        merged = true
                        break
                    end
                end
                if not merged then
                    spots[#spots + 1] = { x = p.x, y = p.y, n = 1, keys = { p.key }, any = s.any }
                end
            end
        end
    end
    return spots
end

-- ---------------------------------------------------------------- data provider

local Provider = {}

function Provider:RemoveAllData()
    self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
end

function Provider:RefreshAllData()
    self:RemoveAllData()
    local map = self:GetMap()
    local mapID = map and map:GetMapID()
    local spots = WP.Spots(mapID)
    local firstErr
    for _, spot in ipairs(spots) do
        local ok, err = pcall(map.AcquirePin, map, TEMPLATE, spot)
        if not ok and not firstErr then firstErr = err end
    end
    if firstErr then NA.LogError(firstErr) end
end

function Provider:OnMapChanged()
    self:RefreshAllData()
end

function WP.Refresh()
    if WP.provider and WorldMapFrame and WorldMapFrame:IsShown() then
        local ok, err = NA.SafeCall(WP.provider.RefreshAllData, WP.provider)
        if not ok then NA.LogError(err) end
    end
end

local function attach()
    if WP.provider then return true end
    if not (WorldMapFrame and WorldMapFrame.AddDataProvider and MapCanvasPinMixin and MapCanvasDataProviderMixin) then
        return false
    end
    NewAddonDungeonGiverPinMixin = CreateFromMixins(MapCanvasPinMixin, Pin)
    local provider = CreateFromMixins(MapCanvasDataProviderMixin, Provider)
    WorldMapFrame:AddDataProvider(provider)
    WP.provider = provider
    return true
end

NA.OnInit(function()
    NA.Index.OnReady(WP.Refresh)
    NA.OnChange(WP.Refresh)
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
