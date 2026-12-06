-- Dungeon map inside the game's own world map window: when you are in a dungeon (or raid) and press the
-- map key, the map shows the dungeon's picture (not the outdoor map) with the entrance, the stairs
-- between levels, the bosses, and a dot in your class colour for "you are here".
-- Pictures: Media/DungeonArt (loaded only while the map is showing a dungeon), data: Data/DungeonMapData.lua,
-- position: Maps/Locator.lua. Nothing of the game's map is changed: our picture covers it while it shows.
local ADDON, NA = ...

local DM = {}
NA.DMap = DM

local ART_DIR = "Interface\\AddOns\\" .. ADDON .. "\\Media\\DungeonArt\\"

local LINK_R, REARM_R = 14, 28 -- yards: coming this close to a stairs mark changes level; this far away arms it again
local DOT = 20-- default size of the player mark (px); the player sets it in the options (dmapDotSize)

local overlay, art, dot, dotFrame, note
local tabs, pins = {}, {}
local data, instId, levels, levelIdx, manual
local openedAt
local stepped = false -- the player right-clicked out of the dungeon picture (until the map is opened again)
local refresh -- forward declaration (defined below)
local baseMap -- the map the world map showed when it was opened: if the player browses elsewhere, we step aside

local function db() return NA.db or {} end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(r)) then return r end
end
local function isSecret(...) return issecretvalue and (function(...) for i = 1, select("#", ...) do if issecretvalue((select(i, ...))) then return true end end end)(...) or false end

-- (tried: asking the game for its map's world rectangle - C_Map.GetWorldPosFromMapPos - gives nothing inside dungeons)
-- a level drawn by Blizzard (Data/BlizzMaps.lua) is placed with Blizzard's own measures, no fit needed
local function canProject(lv) return lv.fit ~= nil or lv.blizz ~= nil end
-- a level we have a picture for: Blizzard's map or Santiago Reyes' (the raids come later)
local function hasPicture(lv) return (NA.BlizzMaps and NA.BlizzMaps[lv.map]) or (NA.ReyesMaps and NA.ReyesMaps[lv.map]) end

-- picture position (0..1) of a world spot (screen yards: x east, y south) on a level
-- "Rubber sheet": the fit is one stretch for the whole picture; near each boss / the entrance (lv.ctrl) it is bent
-- smoothly so it lands exactly where the artist drew them. The pull of a point fades with distance (RUBBER yards);
-- far from all of them (weight of "no bend" RUBBER_KEEP) the plain fit stays.
local RUBBER, RUBBER_KEEP = 45, 0.08
local function projectFit(lv, x, y)
    local f = lv.fit
    local px, py = f[1] * x - f[2] * y + f[3], f[2] * x + f[1] * y + f[4]
    if lv.ctrl then
        local sw, sx, sy = RUBBER_KEEP, 0, 0
        for _, c in ipairs(lv.ctrl) do
            local dx, dy = x - c[1], y - c[2]
            local w = math.exp(-(dx * dx + dy * dy) / (2 * RUBBER * RUBBER))
            sw, sx, sy = sw + w, sx + w * c[3], sy + w * c[4]
        end
        px, py = px + sx / sw, py + sy / sw
    end
    return px / lv.w, py / lv.h
end
-- Blizzard's map: its rectangle in the world is known exactly (region = minX, maxX, minY, maxY; x east = -Y, y south = -X)
local function projectBlizz(lv, x, y)
    local r = lv.blizz.region
    return (r[4] + x) / (r[4] - r[3]), (r[2] + y) / (r[2] - r[1])
end
local function project(lv, x, y)
    if lv.blizz then return projectBlizz(lv, x, y) end
    return projectFit(lv, x, y)
end

-- the level as we use it: with Blizzard's own map when the game holds one for it (picture size = Blizzard's)
local function withBlizz(lv)
    local b = NA.BlizzMaps and NA.BlizzMaps[lv.map]
    if not b then return lv end
    return setmetatable({ blizz = b, w = b.w, h = b.h }, { __index = lv })
end

-- picture pixels per yard on a level
local function pxPerYard(lv)
    if lv.blizz then return lv.w / (lv.blizz.region[4] - lv.blizz.region[3]) end
    return math.sqrt(lv.fit[1] * lv.fit[1] + lv.fit[2] * lv.fit[2])
end

-- which level is the player on? Inside the picture of the level, and at the heights of its bosses.
local function pickLevel(x, y, z)
    local bestI, bestScore, curScore
    for i, lv in ipairs(levels) do
        if canProject(lv) then
            local u, v = project(lv, x, y)
            local out = math.max(0, -u, u - 1, -v, v - 1)
            local dz = 0
            if lv.zlo then
                local lo, hi = lv.zlo - 20, lv.zhi + 20
                dz = (z < lo and lo - z) or (z > hi and z - hi) or 0
            elseif lv.blizz and not lv.fit then
                dz = 25 -- a level only Blizzard draws (no heights known): the game's own map picks it (followGame)
            end
            local score = out * 300 + dz
            if i == levelIdx then curScore = score end
            if not bestScore or score < bestScore then bestI, bestScore = i, score end
        end
    end
    if bestI and curScore and curScore <= bestScore + 12 then return levelIdx end -- stay: no flicker
    return bestI
end

-- ---------------------------------------------------------------- the overlay
local function pinFrame(i)
    local p = pins[i]
    if p then return p end
    p = CreateFrame("Button", nil, overlay)
    p.tex = p:CreateTexture(nil, "OVERLAY")
    p.tex:SetAllPoints()
    p:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.tip, 1, 0.82, 0.2)
        if self.sub then GameTooltip:AddLine(self.sub, 0.8, 0.8, 0.8) end
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p:SetScript("OnClick", function(self)
        if self.target then DM.ShowLevel(self.target, true) end
    end)
    pins[i] = p
    return p
end

local function raise()
    if not overlay then return end
    local top = 2000
    local mgr = WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
    if mgr and mgr.GetValidFrameLevel then
        local ok, lvl = pcall(mgr.GetValidFrameLevel, mgr, "PIN_FRAME_LEVEL_TOPMOST", 1000)
        if ok and type(lvl) == "number" then top = lvl end
    end
    local base = math.min(top + 100, 9000)
    overlay:SetFrameLevel(base)
    for i, p in ipairs(pins) do p:SetFrameLevel(base + 5 + i) end
    for _, t in ipairs(tabs) do t:SetFrameLevel(base + 3) end
    if dotFrame then dotFrame:SetFrameLevel(base + 5 + #pins + 200) end
end

local function build()
    if overlay then return true end
    local container = WorldMapFrame and WorldMapFrame.ScrollContainer
    if not container then return false end
    overlay = CreateFrame("Frame", nil, container)
    overlay:SetAllPoints()
    overlay:EnableMouse(true) -- the game's map underneath is not dragged / clicked
    if overlay.SetClipsChildren then overlay:SetClipsChildren(true) end
    overlay.bg = overlay:CreateTexture(nil, "BACKGROUND")
    overlay.bg:SetAllPoints()
    overlay.bg:SetColorTexture(0, 0, 0, 1)

    art = overlay:CreateTexture(nil, "ARTWORK")

    -- the player mark: a round dot tinted with the class colour (the game gives no facing inside a dungeon, so no arrow)
    dotFrame = CreateFrame("Frame", nil, overlay) -- its own frame, above every pin
    dotFrame:SetAllPoints(overlay)
    dotFrame:EnableMouse(false)
    dot = dotFrame:CreateTexture(nil, "OVERLAY", nil, 7)
    dot:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\DungeonArt\\PlayerDot")
    dot:SetSize(DOT, DOT)
    dot:Hide()

    note = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    note:SetPoint("BOTTOMLEFT", 10, 8)
    note:SetTextColor(1, 0.82, 0.2)

    overlay:SetScript("OnShow", function() raise() end)
    -- right click = one step out, like the game's map: leave the dungeon picture and show the zone the dungeon is in
    overlay:SetScript("OnMouseUp", function(_, button)
        if button ~= "RightButton" then return end
        stepped = true
        -- the zone the dungeon lies in (Data/DungeonMapData.lua, from Leatrix' dungeon entrances)
        local zone = data and data.zone
        if zone and WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(zone) end
        refresh()
    end)
    container:HookScript("OnSizeChanged", function()
        if overlay:IsShown() and levels then DM.ShowLevel(levelIdx) end
    end)
    overlay:Hide()
    return true
end

local function classColor()
    local _, class = UnitClass("player")
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- the level buttons: small "Level 1", "Level 2", ... one under the other in the top left corner, under and right of
-- the game's own buttons there (Map Pin), so they stay off the dungeon at any map size; the level's name in the tooltip
local TAB_H, TAB_GAP = 18, 3
local function topLeftBottom()
    -- the lowest bottom (in overlay units) of the small buttons shown in the map's top left corner, if any
    local os, ol, ot = overlay:GetEffectiveScale(), overlay:GetLeft(), overlay:GetTop()
    if not (os and ol and ot) then return end
    local lowest, right
    local function look(f)
        if not f or f == overlay or not f.IsShown or not f:IsShown() or not f.GetLeft then return end
        local fs, l, t, w, h = f:GetEffectiveScale(), f:GetLeft(), f:GetTop(), f:GetWidth(), f:GetHeight()
        if not (fs and l and t and w and h) or w > 120 or h > 80 then return end
        l, t = l * fs / os, t * fs / os
        if l - ol < -4 or l - ol > 120 or ot - t < -8 or ot - t > 100 then return end
        local b, r = t - h * fs / os, l + w * fs / os
        if not lowest or b < lowest then lowest = b end
        if not right or r > right then right = r end
    end
    for _, f in ipairs(WorldMapFrame.overlayFrames or {}) do look(f) end
    for _, f in ipairs({ WorldMapFrame:GetChildren() }) do look(f) end
    if lowest then return ot - lowest, right - ol end
end

local function layoutTabs()
    for _, t in ipairs(tabs) do t:Hide() end
    if #levels < 2 then return end
    local widest = 40
    for i, lv in ipairs(levels) do
        local t = tabs[i]
        if not t then
            t = CreateFrame("Button", nil, overlay)
            -- opaque, with a thin edge: readable on any background (the map's gold frame grows on the big map)
            t.edge = t:CreateTexture(nil, "BACKGROUND", nil, -1); t.edge:SetAllPoints()
            t.bg = t:CreateTexture(nil, "BACKGROUND", nil, 0)
            t.bg:SetPoint("TOPLEFT", 1, -1); t.bg:SetPoint("BOTTOMRIGHT", -1, 1)
            t.fs = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); t.fs:SetPoint("CENTER")
            t:SetScript("OnClick", function(self) DM.ShowLevel(self.index, true) end)
            t:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(self.tip, 1, 0.82, 0.2)
                GameTooltip:Show()
            end)
            t:SetScript("OnLeave", function() GameTooltip:Hide() end)
            tabs[i] = t
        end
        t.index = i
        t.fs:SetText("Level " .. i)
        t.tip = (lv.name and (lv.name:gsub("%s*%(%d+%)$", ""))) or ("Level " .. i)
        widest = math.max(widest, t.fs:GetStringWidth() + 12)
    end
    -- a fixed spot ON THE PICTURE, under its gold corner (picture px 11, 60 of 1002 x 668): the same place whatever
    -- the map's size, as the gold frame is part of the picture and grows with it; never over the corner buttons
    local lv = levels[levelIdx] or levels[1]
    local scale = art:GetWidth() / (lv.w or 1002)
    local below = topLeftBottom()
    local cw, ch = overlay:GetSize()
    local dx, dy = (cw - art:GetWidth()) / 2, (ch - art:GetHeight()) / 2 -- the picture is centred in the overlay
    local left, top = dx + 11 * scale, math.max(dy + 60 * scale, (below or 0) + 4)
    for i = 1, #levels do
        local t = tabs[i]
        t:SetSize(widest, TAB_H)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", overlay, "TOPLEFT", left, -(top + (i - 1) * (TAB_H + TAB_GAP)))
        t:Show()
    end
end

local function paintTabs()
    for i, t in ipairs(tabs) do
        if t:IsShown() then
            if i == levelIdx then  -- the level shown: gold edge and text on dark red
                t.edge:SetColorTexture(1, 0.82, 0, 1); t.bg:SetColorTexture(0.32, 0.04, 0.03, 1); t.fs:SetTextColor(1, 0.82, 0)
            else
                t.edge:SetColorTexture(0.45, 0.45, 0.45, 1); t.bg:SetColorTexture(0.04, 0.04, 0.04, 1); t.fs:SetTextColor(0.9, 0.9, 0.9)
            end
        end
    end
end

-- show level i (byUser = the player clicked it: we stay there until the map is opened again)
-- Blizzard's map: the game's own picture files, 256 px tiles laid row by row (only the map's part of the last ones)
local tiles = {}
local function hideTiles()
    for _, t in ipairs(tiles) do t:Hide(); t:SetTexture(nil) end
end
local function showTiles(b, scale)
    for i, fileID in ipairs(b.tiles) do
        local t = tiles[i]
        if not t then t = overlay:CreateTexture(nil, "ARTWORK"); tiles[i] = t end
        local col, row = (i - 1) % b.cols, math.floor((i - 1) / b.cols)
        local tw, th = math.min(256, b.w - col * 256), math.min(256, b.h - row * 256)
        if tw > 0 and th > 0 then
            t:SetTexture(fileID)
            t:SetTexCoord(0, tw / 256, 0, th / 256)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", art, "TOPLEFT", col * 256 * scale, -row * 256 * scale)
            t:SetSize(tw * scale, th * scale)
            t:Show()
        else
            t:Hide()
        end
    end
    for i = #b.tiles + 1, #tiles do tiles[i]:Hide() end
end
-- the painted skulls of a Blizzard map, covered by patches made from the picture around them (Maps/BossMarks.lua)
local patches = {}
local function hidePatches() for _, t in ipairs(patches) do t:Hide(); t:SetTexture(nil) end end
local function showPatches(lv, scale)
    hidePatches()
    if not NA.BossMarks then return end
    local list, size = NA.BossMarks.Patches(lv)
    for i, pt in ipairs(list or {}) do
        local t = patches[i]
        if not t then t = overlay:CreateTexture(nil, "ARTWORK", nil, 7); patches[i] = t end
        t:SetTexture(pt[1])
        t:ClearAllPoints()
        t:SetPoint("CENTER", art, "TOPLEFT", pt[2] * scale, -pt[3] * scale)
        t:SetSize(size * scale, size * scale)
        t:Show()
    end
end
local function clearArt() art:SetTexture(nil); hideTiles(); hidePatches() end

function DM.ShowLevel(i, byUser)
    local lv = levels and levels[i]
    if not (overlay and lv) then return end
    levelIdx = i
    if byUser then manual = true end
    local cw, ch = overlay:GetSize()
    if isSecret(cw, ch) or not cw or cw < 10 or ch < 10 then return end
    local scale = math.min(cw / lv.w, ch / lv.h)
    local aw, ah = lv.w * scale, lv.h * scale
    art:ClearAllPoints()
    art:SetPoint("CENTER", overlay, "CENTER", 0, 0)
    art:SetSize(aw, ah)
    if lv.blizz then
        art:SetTexture(nil) -- stays as the frame the pins are placed on
        showTiles(lv.blizz, scale)
        showPatches(lv, scale)
    else -- Santiago Reyes' map (the Forever-only dungeons): his own picture pieces
        art:SetTexture(nil); hidePatches()
        local R = NA.ReyesMaps and NA.ReyesMaps[lv.map]
        if R then showTiles(R, scale) else hideTiles() end
    end
    layoutTabs()

    for _, p in ipairs(pins) do p:Hide() end
    local n = 0
    local function place(p, u, v)
        p:ClearAllPoints()
        p:SetPoint("CENTER", art, "TOPLEFT", u * aw, -v * ah)
        p:Show()
    end
    for _, pin in ipairs(lv.pins) do
        n = n + 1
        local p = pinFrame(n)
        local kind = pin[1]
        p.target, p.tip, p.sub = nil, nil, nil
        p.tex:SetTexCoord(0, 1, 0, 1)
        p.tex:Show()
        if kind == "entrance" or kind == "boss" then
            n = n - 1; p:Hide() -- no mark for the entrance; bosses: our own marks below (Blizzard maps), else the picture's skulls
        else -- level link
            local ls = math.min(math.max(tonumber(db().dmapLinkSize) or 30, 16), 64)
            p:SetSize(ls, ls)
            p.tex:SetTexture(ART_DIR .. (pin[5] and "LevelUp" or "LevelDown"))
            local target
            for j, other in ipairs(levels) do if other.map == pin[4] then target = j end end
            p.target = target
            p.tip = target and ("To: " .. (levels[target].name or ("level " .. target))) or "Stairs"
            p.sub = target and "Click to see that level" or nil
        end
        if kind ~= "entrance" then place(p, pin[2], pin[3]) end
    end
    -- our boss marks, at the bosses' real places (Blizzard's maps; Maps/BossMarks.lua)
    if lv.blizz and NA.BossMarks then
        local BMk = NA.BossMarks
        local bs = BMk.BigSize()
        for _, b in ipairs(BMk.List(lv, project)) do
            n = n + 1
            local p = pinFrame(n)
            p.target = nil
            p:SetSize(bs, bs)
            p.tex:SetTexture(BMk.File())
            p.tex:SetTexCoord(0, 1, 0, 1)
            p.tex:Show()
            p.tip, p.sub = b.name, BMk.Sub(b)
            place(p, b.u, b.v)
        end
    end
    -- quest marks (givers, hand-ins, objectives inside the dungeon): Maps/MapQuests.lua, when present
    if DM.QuestPins then
        for _, q in ipairs(DM.QuestPins(lv.map) or {}) do
            n = n + 1
            local p = pinFrame(n)
            p.target = nil
            p:SetSize(q.size or 20, q.size or 20)
            p.tex:SetTexCoord(0, 1, 0, 1)
            if q.setup then q.setup(p.tex) end
            p.tip, p.sub = q.tip, q.sub
            place(p, q.x, q.y)
        end
    end
    raise()
    paintTabs()
    dot:Hide()
end

-- ---------------------------------------------------------------- following the player
local armed, initDone = true, false
local gameLevel -- the level the game's own map last said we are on

local function setLevel(i)
    levelIdx = i
    if overlay and overlay:IsShown() then DM.ShowLevel(i) end
end

-- a level change made by the add-on (not by a click): standing on the edge between two levels must not flip the map back and
-- forth, so after a change the next one waits AUTO_GAP seconds, and the game's own level must stay the same AUTO_SETTLE seconds
local AUTO_GAP, AUTO_SETTLE = 2.5, 0.6
local lastAuto, pendingLv, pendingAt = 0, nil, 0
local function autoLevel(i, why)
    if i == levelIdx then return true end
    local now = GetTime()
    if now - lastAuto < AUTO_GAP then return false end
    if NA.Verify and levels[levelIdx] and levels[i] then NA.Verify.LevelChanged(levels[levelIdx].map, levels[i].map, why, now - lastAuto) end
    lastAuto = now
    setLevel(i)
    return true
end

-- the game knows which of its dungeon maps we are on (Blizzard's levels): follow it whenever it changes.
-- Returns true while the game tells us the level (then position + height are not needed to pick it).
local function followGame()
    local id = C_Map and call(C_Map.GetBestMapForUnit, "player")
    local found
    if id then for j, lv in ipairs(levels) do if tonumber(lv.map) == id then found = j end end end
    if not found then return false end
    if found == gameLevel then pendingLv = nil; return true end
    local now = GetTime()
    if pendingLv ~= found then pendingLv, pendingAt = found, now end
    if now - pendingAt < AUTO_SETTLE then return true end -- the game's level must hold a moment first
    if not autoLevel(found, "game") then return true end   -- too soon after the last change: later
    gameLevel, manual, initDone, pendingLv = found, false, true, nil
    return true
end

local function hyp(a, b) return math.sqrt(a * a + b * b) end

-- which level are we on? Passing a stairs mark changes level; the first fix (and being outside the picture) use position + height.
local function trackLevel(x, y, z, fixed)
    if not fixed then return end
    if not initDone then
        initDone = true
        local best = pickLevel(x, y, z)
        if best then manual = false; setLevel(best) end
        return
    end
    local lv = levels[levelIdx]
    if not (lv and canProject(lv)) then return end
    local u, v = project(lv, x, y)
    local scale = pxPerYard(lv)
    local nearPin, nearD
    for _, pin in ipairs(lv.pins) do
        if pin[1] == "level" then
            local d = hyp((u - pin[2]) * lv.w, (v - pin[3]) * lv.h) / scale
            if not nearD or d < nearD then nearPin, nearD = pin, d end
        end
    end
    if nearD then
        if armed and nearD <= LINK_R then
            for j, other in ipairs(levels) do
                if other.map == nearPin[4] and canProject(other) then
                    if autoLevel(j, "stairs") then armed, manual = false, false end
                    return
                end
            end
        elseif not armed and nearD >= REARM_R then
            armed = true
        end
    else
        armed = true
    end
    -- far outside the picture of this level (and not chosen by hand): look for the level we are really on
    if not manual and math.max(0, -u, u - 1, -v, v - 1) > 0.08 then
        local best = pickLevel(x, y, z)
        if best and best ~= levelIdx then autoLevel(best, "outside the picture") end
    end
end

local function tick()
    if not (data and levels) then return end
    local x, y, z, sigma, fixed, paused = NA.Locator.Get()
    local byGame = followGame()
    if x and db().dmapDot ~= false and not byGame then trackLevel(x, y, z, fixed) end
    -- the latest position, for the small see-through map (Maps/MiniOverlay.lua)
    if x and db().dmapDot ~= false then DM.pos = DM.pos or {}; DM.pos.x, DM.pos.y, DM.pos.fixed = x, y, fixed else DM.pos = nil end
    if not (overlay and overlay:IsShown()) then return end

    local lv = levels[levelIdx]
    if not lv then return end
    local aw, ah = art:GetSize()
    local noteText = ""
    if not data.center then
        noteText = "Your position is not available in this dungeon yet."
    elseif db().dmapDot ~= false and not NA.Locator.IsRunning() and not NA.Locator.Available() then
        noteText = "Position tracking is not available."
    end

    if x and db().dmapDot ~= false then
        if canProject(lv) then
            local u, v = project(lv, x, y)
            if u > -0.05 and u < 1.05 and v > -0.05 and v < 1.05 then
                local size = math.min(math.max(tonumber(db().dmapDotSize) or DOT, 10), 60)
                dot:SetSize(size, size)
                dot:ClearAllPoints()
                dot:SetPoint("CENTER", art, "TOPLEFT", u * aw, -v * ah)
                dot:SetVertexColor(classColor())
                dot:SetAlpha(fixed and 1 or 0.55)
                dot:Show()
            else
                dot:Hide()
                noteText = "You are on another level."
            end
        else
            dot:Hide()
            noteText = "Your position is not available on this level yet."
        end
        if paused then noteText = "Position paused: another navigation target is active." end
    else
        dot:Hide()
        if data.center and not canProject(lv) and db().dmapDot ~= false then noteText = "Your position is not available on this level yet." end
    end
    note:SetText(noteText)
end

local ticker = CreateFrame("Frame")
local acc = 0
ticker:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 0.05 then return end
    acc = 0
    local ok, err = pcall(tick)
    if not ok then NA.LogError("dmap tick: " .. tostring(err)) end
end)
ticker:Hide()

-- ---------------------------------------------------------------- when to show
local function startLocator()
    if db().dmapDot == false or not (data and data.center) then return end
    local c = data.center
    NA.Locator.Start(c[1], c[2], c[3], data.spread)
end

-- should our picture cover the world map right now?
-- the same dot on the zone map (after a right click out of the dungeon): at the dungeon's entrance
local zdot
local function updateZoneDot()
    local canvas = WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
    local px, py
    if canvas and data and data.zone and data.zx and db().dmapDot ~= false and WorldMapFrame:IsShown() then
        local cur = WorldMapFrame:GetMapID()
        if not isSecret(cur) then
            if cur == data.zone then
                px, py = data.zx, data.zy
            elseif C_Map and C_Map.GetMapRectOnMap then
                -- a bigger map (continent, world) that contains the zone: place the entrance inside it
                local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, data.zone, cur)
                if ok and l and r and t and b and r > l and b > t then
                    px, py = l + data.zx * (r - l), t + data.zy * (b - t)
                end
            end
        end
    end
    if not px then
        if zdot then zdot:Hide() end
        return
    end
    if not zdot then
        zdot = CreateFrame("Frame", nil, canvas)
        zdot:EnableMouse(false)
        zdot.tex = zdot:CreateTexture(nil, "OVERLAY")
        zdot.tex:SetAllPoints()
        zdot.tex:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\DungeonArt\\PlayerDot")
    end
    -- own size for the outer maps, in screen pixels whatever the zoom of the map canvas
    local size = math.min(math.max(tonumber(db().dmapZoneDotSize) or 16, 10), 60)
    local ce, ue = canvas:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if ce and ue and ce > 0 then size = size * ue / ce end
    local top = 2000
    local mgr = WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
    if mgr and mgr.GetValidFrameLevel then
        local ok, lvl = pcall(mgr.GetValidFrameLevel, mgr, "PIN_FRAME_LEVEL_TOPMOST", 1000)
        if ok and type(lvl) == "number" then top = lvl end
    end
    zdot:SetParent(canvas)
    zdot:SetFrameLevel(math.min(top + 200, 9500)) -- above the game's own pins (the dungeon entrance swirl)
    zdot:SetSize(size, size)
    zdot.tex:SetVertexColor(classColor())
    zdot:ClearAllPoints()
    local cw, ch = canvas:GetSize()
    zdot:SetPoint("CENTER", canvas, "TOPLEFT", px * cw, -py * ch)
    zdot:Show()
end

function refresh()
    updateZoneDot()
    if not (WorldMapFrame and WorldMapFrame:IsShown() and data and levels and db().dmapAuto ~= false) then
        if overlay and overlay:IsShown() then
            overlay:Hide(); clearArt() -- the pictures are only kept while shown
        end
        return
    end
    local mapID = WorldMapFrame:GetMapID()
    if isSecret(mapID) then return end
    -- the game picks the player's map just after opening: that choice (first half second) is the base
    if baseMap == nil or GetTime() - (openedAt or 0) < 0.5 then baseMap = mapID end
    if stepped or mapID ~= baseMap then -- the player browsed to another map: show the game's map
        if overlay and overlay:IsShown() then overlay:Hide(); clearArt() end
        return
    end
    if not build() then return end
    if not overlay:IsShown() then
        overlay:Show()
        if not levelIdx or not levels[levelIdx] then levelIdx = 1 end
        DM.ShowLevel(levelIdx)
    end
end

-- entering / leaving an instance
local function checkInstance()
    local inside = IsInInstance()
    local id = inside and select(8, GetInstanceInfo()) or nil
    if NA.MapTest and NA.MapTest.id then inside, id = true, NA.MapTest.id end -- the map test of Runbook_Debug (/rbtest)
    if isSecret(id) then return end
    local d = id and NA.DungeonMapData and NA.DungeonMapData[id]
    if d then -- only dungeons we have pictures for (else the game's own map stays)
        local any = false
        for _, lv in ipairs(d) do if hasPicture(lv) then any = true end end
        if not any then d = nil end
    end
    if not d then
        if data then NA.Locator.Stop() end
        data, instId, levels, levelIdx = nil, nil, nil, nil
        ticker:Hide()
        refresh()
        return
    end
    if instId ~= id then
        NA.Locator.Stop()
        data, instId = d, id
        d.name = d.name or (GetInstanceInfo())
        levels = {}
        for i, lv in ipairs(d) do levels[i] = withBlizz(lv) end
        -- first level: the one with the entrance, else the first that has a position fit
        levelIdx = nil
        for i, lv in ipairs(levels) do
            for _, pin in ipairs(lv.pins) do if pin[1] == "entrance" and not levelIdx then levelIdx = i end end
        end
        if not levelIdx then for i, lv in ipairs(levels) do if canProject(lv) and not levelIdx then levelIdx = i end end end
        levelIdx = levelIdx or 1
        manual, armed, initDone, gameLevel = false, true, false, nil
        ticker:Show()
        startLocator()
    end
    refresh()
end
DM.CheckInstance = checkInstance -- used by Runbook_Debug

-- redraw the showing level (quests changed, a size changed in the options)
function DM.Redraw()
    if overlay and overlay:IsShown() and levels then DM.ShowLevel(levelIdx) end
    updateZoneDot()
end

function DM.InDungeon() return data ~= nil end

-- for the small see-through map (Maps/MiniOverlay.lua): the level the player is followed on, and how to draw / place on it
function DM.Current()
    if not (data and levels) then return nil end
    return levels[levelIdx], levels
end
-- for the party dots (Maps/Party.lua): the level our picture shows on the world map now, its picture and the overlay
function DM.Shown() if overlay and overlay:IsShown() and levels and levels[levelIdx] then return levels[levelIdx], art, overlay end end
DM.Project, DM.CanProject, DM.ClassColor, DM.PxPerYard = project, canProject, classColor, pxPerYard
DM.ART_DIR = ART_DIR

-- the dungeon's name while our picture covers the world map (nil otherwise) - UI/MapTitle.lua
function DM.ShownName()
    if overlay and overlay:IsShown() and data then return data.name end
end

function DM.Toggle()
    if WorldMapFrame then ToggleWorldMap() end
end

local function hookMap()
    if DM.hooked or not WorldMapFrame then return end
    DM.hooked = true
    WorldMapFrame:HookScript("OnShow", function()
        baseMap, manual, openedAt, stepped = nil, false, GetTime(), false
        local ok, err = NA.SafeCall(refresh)
        if not ok then NA.LogError(err) end
    end)
    WorldMapFrame:HookScript("OnHide", function() NA.SafeCall(refresh) end)
    if WorldMapFrame.OnMapChanged then
        hooksecurefunc(WorldMapFrame, "OnMapChanged", function() NA.SafeCall(refresh) end)
    end
end

NA.OnInit(function()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(_, event, arg1)
        if event == "ADDON_LOADED" then
            if arg1 == "Blizzard_WorldMap" then hookMap() end
            return
        end
        local ok, err = NA.SafeCall(checkInstance)
        if not ok then NA.LogError(err) end
    end)
    hookMap()
    NA.SafeCall(checkInstance)
end)

-- options changed: dot on/off
NA.OnChange(function()
    if not data then return end
    if db().dmapDot == false then NA.Locator.Stop() else startLocator() end
    if overlay and overlay:IsShown() then refresh(); DM.Redraw() end
end)
