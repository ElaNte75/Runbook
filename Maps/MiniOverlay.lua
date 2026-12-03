-- Small see-through dungeon map: a key shows / hides, in a corner of the screen, the whole level you are on in
-- miniature (it changes level with you), with your dot and the stairs, so you can walk with the map in view.
-- See-through: only the cave itself is drawn (Media/Masks: its shape cut out of Blizzard's picture, the
-- parchment around it is left out). Clicks go through it; hold Shift and drag to move it. Only inside a dungeon or raid.
-- Options (UI/Options/PageMini.lua): key, in a fight (always / hidden / only then), back after the fight, opens by
-- itself in a new dungeon, size, how visible, brightness, dot size, boss mark size, position locked.
-- Brightness: the same cave once more on top, added as light (glow) - it stands out against a dark dungeon while
-- the map stays see-through. The maps are Blizzard's own, as they are (no hand work per map).
-- Rotation: each level keeps its own angle (dmapMiniRot[level map]); the game turns no whole frame, so every piece
-- (picture tiles, both masks, stairs, dot) is turned around the middle of the shown part and placed again.
-- Picture / level / position come from Maps/MapWindow.lua (NA.DMap); nothing is measured twice.
local ADDON, NA = ...

local MO = {}
NA.MiniOverlay = MO

local MASK_DIR = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Masks\\"
local DEF_SIZE, DEF_ALPHA, DEF_GLOW = 300, 20, 50 -- px (longer side), % (the dot stays clear), %

local frame, dot, border, markFrame
local marks = {} -- our boss marks (Maps/BossMarks.lua)
-- two copies of the map: "base" (normal; how visible = its see-through) and "glow" (added as light = brightness)
-- each: its frame, the Blizzard picture tiles, the older picture (art), its own cave shape mask
local layers = {}
local pins = {}
local shownLv, shownKey -- what is drawn now (redraw when it changes)

local inCombat = false

local function db() return NA.db or {} end
-- may it show now, as far as fights go? "always" / "hide" (hidden in a fight) / "only" (only in a fight)
local function combatOK()
    local m = db().dmapMiniCombat
    if m == "hide" then return not inCombat end
    if m == "only" then return inCombat end
    return true
end
local function size() return math.min(math.max(tonumber(db().dmapMiniSize) or DEF_SIZE, 150), 1000) end
local function alpha() return math.min(math.max(tonumber(db().dmapMiniAlpha) or DEF_ALPHA, 5), 100) / 100 end
-- Brightness is off for now: it lit the whole map, not only the floors you can walk on (rooms, corridors). It comes
-- back when there is a way to light only those (e.g. from the corridors players walk, Share/Collect.lua).
local GLOW_ON = false
local function glow()
    if not GLOW_ON then return 0 end
    return math.min(math.max(tonumber(db().dmapMiniGlow) or DEF_GLOW, 0), 100) / 100
end
-- the angle (degrees, clockwise) of a level: its own, kept per level map; only Blizzard's maps turn
local function angleOf(lv)
    if not (lv and lv.blizz) then return 0 end
    local t = db().dmapMiniRot
    return (type(t) == "table" and tonumber(t[lv.map])) or 0
end
local function drawKey(lv)
    local BMk = NA.BossMarks
    return size() .. ":" .. alpha() .. ":" .. glow() .. ":" .. angleOf(lv) .. ":" .. (BMk and (BMk.MiniSize() .. BMk.File()) or "")
end

-- ---------------------------------------------------------------- the frame
local function savePos()
    local p, _, rp, x, y = frame:GetPoint(1)
    if p then db().dmapMiniPos = { p, rp, x, y } end
end

local function place()
    frame:ClearAllPoints()
    local p = db().dmapMiniPos
    if type(p) == "table" and p[1] then
        frame:SetPoint(p[1], UIParent, p[2] or p[1], tonumber(p[3]) or 0, tonumber(p[4]) or 0)
    else
        frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -230) -- under the game's minimap
    end
end

-- Shift held: the map can be grabbed (and shows a thin frame); otherwise every click goes through it
local function shiftState()
    if not frame then return end
    local grab = IsShiftKeyDown() and frame:IsShown() and not db().dmapMiniLock
    frame:EnableMouse(grab and true or false)
    border:SetShown(grab and true or false)
    if not grab and frame.moving then frame:StopMovingOrSizing(); frame.moving = nil; savePos() end
end

local function build()
    if frame then return end
    frame = CreateFrame("Frame", "RunbookMiniOverlay", UIParent)
    frame:SetFrameStrata("LOW") -- under menus, bags and tooltips
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(false)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then self.moving = true; self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing(); self.moving = nil; savePos()
    end)
    frame:SetSize(DEF_SIZE, DEF_SIZE)

    -- the whole map of the level, twice (own frames: their see-through settings leave the dot clear)
    frame:SetClipsChildren(true) -- only the part of the picture the cave lies in shows
    for i, blend in ipairs({ "BLEND", "ADD" }) do
        local L = { blend = blend, tiles = {}, masked = {}, patches = {} }
        L.frame = CreateFrame("Frame", nil, frame)
        L.frame:SetAllPoints(frame)
        L.frame:SetFrameLevel(frame:GetFrameLevel() + i)
        L.art = L.frame:CreateTexture(nil, "ARTWORK")
        L.art:SetAllPoints()
        L.art:SetBlendMode(blend)
        L.mask = L.frame:CreateMaskTexture()
        layers[i] = L
    end

    border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    border:SetAllPoints()
    border:SetFrameLevel(frame:GetFrameLevel() + 30)
    if border.SetBackdrop then
        border:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
        border:SetBackdropBorderColor(1, 0.82, 0.2, 0.9)
    end
    border:Hide()

    markFrame = CreateFrame("Frame", nil, frame) -- the boss marks: above the map, under the dot
    markFrame:SetAllPoints()
    markFrame:SetFrameLevel(frame:GetFrameLevel() + 15)

    local dotFrame = CreateFrame("Frame", nil, frame)
    dotFrame:SetAllPoints()
    dotFrame:SetFrameLevel(frame:GetFrameLevel() + 20)
    dot = dotFrame:CreateTexture(nil, "OVERLAY", nil, 7)
    dot:SetTexture(NA.DMap.ART_DIR .. "PlayerDot")
    dot:Hide()

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("MODIFIER_STATE_CHANGED")
    ev:SetScript("OnEvent", function() NA.SafeCall(shiftState) end)

    place()
    frame:Hide()
end

-- put on / take off the cave shape (the game cuts a picture with one mask only: with two on, nothing shows)
local function setMask(L, tex, on)
    if on and not L.masked[tex] then tex:AddMaskTexture(L.mask) elseif not on and L.masked[tex] then tex:RemoveMaskTexture(L.mask) end
    L.masked[tex] = on or nil
end

-- ---------------------------------------------------------------- drawing a level
local function hideTiles(L)
    for _, t in ipairs(L.tiles) do t:Hide(); t:SetTexture(nil) end
    for _, t in ipairs(L.patches) do t:Hide(); t:SetTexture(nil) end
end

-- where a picture point lands: picture px (x right, y down) -> offset from the middle of the frame (screen px).
-- Turned clockwise by the level's angle around the middle of the shown part (crop).
local spot, turn -- set by draw(): spot(px, py) -> x, y; turn = angle in radians
-- one copy of the map: k = screen px per picture px
local function drawLayer(L, lv, k, maskFile) -- maskFile: the cave shape
    local DM = NA.DMap
    local function put(tex, px, py, w, h)
        local x, y = spot(px, py)
        tex:ClearAllPoints()
        tex:SetPoint("CENTER", frame, "CENTER", x, y)
        tex:SetSize(w, h)
        -- (only when turned, or turned before: a rotation resets the texture coordinates)
        if tex.SetRotation and (turn ~= 0 or tex.turned) then tex:SetRotation(-turn); tex.turned = turn ~= 0 end
    end
    if maskFile then
        -- the mask file is a square of the map's longer side, the map in its middle (_tools/make_masks.py)
        L.mask:SetTexture(MASK_DIR .. maskFile, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        local side = math.max(lv.w, lv.h) * k
        put(L.mask, lv.w / 2, lv.h / 2, side, side)
    end
    if lv.blizz then
        L.art:SetTexture(nil)
        local b = lv.blizz
        for i, fileID in ipairs(b.tiles) do
            local t = L.tiles[i]
            if not t then t = L.frame:CreateTexture(nil, "ARTWORK"); t:SetBlendMode(L.blend); L.tiles[i] = t end
            local col, row = (i - 1) % b.cols, math.floor((i - 1) / b.cols)
            local tw, th = math.min(256, b.w - col * 256), math.min(256, b.h - row * 256)
            if tw > 0 and th > 0 then
                t:SetTexture(fileID)
                if maskFile then -- whole square tiles (turn cleanly); the mask hides what lies past the map
                    tw, th = 256, 256
                end
                t:SetTexCoord(0, tw / 256, 0, th / 256)
                put(t, col * 256 + tw / 2, row * 256 + th / 2, tw * k, th * k)
                setMask(L, t, maskFile ~= nil)
                t:Show()
            else
                t:Hide()
            end
        end
        for i = #b.tiles + 1, #L.tiles do L.tiles[i]:Hide() end
        setMask(L, L.art, false)
        -- the painted skulls: cut out of the cave shape (see draw), their patches fill the holes
        for _, t in ipairs(L.patches) do t:Hide() end
        local list, ps
        if NA.BossMarks then list, ps = NA.BossMarks.Patches(lv) end
        for i, pt in ipairs(list or {}) do
            local t = L.patches[i]
            if not t then t = L.frame:CreateTexture(nil, "ARTWORK", nil, 7); t:SetBlendMode(L.blend); L.patches[i] = t end
            t:SetTexture(pt[1])
            put(t, pt[2], pt[3], ps * k, ps * k)
            t:Show()
        end
    else -- Santiago Reyes' map (no Blizzard map): his own picture pieces, not turned, cut to the dungeon's shape
        L.art:SetTexture(nil); setMask(L, L.art, false)
        for _, t in ipairs(L.patches) do t:Hide() end
        local R = NA.ReyesMaps and NA.ReyesMaps[lv.map]
        local list = R and R.tiles or {}
        for i, file in ipairs(list) do
            local t = L.tiles[i]
            if not t then t = L.frame:CreateTexture(nil, "ARTWORK"); t:SetBlendMode(L.blend); L.tiles[i] = t end
            local col, row = (i - 1) % R.cols, math.floor((i - 1) / R.cols)
            local tw, th = math.min(256, R.w - col * 256), math.min(256, R.h - row * 256)
            if tw > 0 and th > 0 then
                t:SetTexture(file)
                t:SetTexCoord(0, tw / 256, 0, th / 256)
                put(t, col * 256 + tw / 2, row * 256 + th / 2, tw * k, th * k)
                setMask(L, t, maskFile ~= nil)
                t:Show()
            else
                t:Hide()
            end
        end
        for i = #list + 1, #L.tiles do L.tiles[i]:Hide() end
    end
end

local function draw(lv)
    local DM = NA.DMap
    local s = size()
    -- the part of the picture shown: where the cave lies (Data/BlizzMaps.lua crop), else all of it
    local R = not lv.blizz and NA.ReyesMaps and NA.ReyesMaps[lv.map] -- Santiago Reyes' map: its own cut-out
    local c = (lv.blizz and lv.blizz.crop) or (R and R.crop) or { 0, 0, 1, 1 }
    local cw, ch = (c[3] - c[1]) * lv.w, (c[4] - c[2]) * lv.h
    local mx, my = (c[1] + c[3]) / 2 * lv.w, (c[2] + c[4]) / 2 * lv.h
    turn = math.rad(angleOf(lv))
    local co, si = math.cos(turn), math.sin(turn)
    -- the same size at every angle: the longer side of the part shown = Size; the frame is a square as wide as
    -- that part's diagonal, so it fits whole at any angle (the room around it is see-through)
    local k = s / math.max(cw, ch)
    local side = math.sqrt(cw * cw + ch * ch) * k
    frame:SetSize(side, side)
    spot = function(px, py)
        local dx, dy = (px - mx) * k, (py - my) * k -- y down
        return dx * co - dy * si, -(dx * si + dy * co) -- clockwise on screen; y up for the game
    end
    -- the cave shape, with the painted skulls cut out where the map has any (Media/Masks/Cave<map>G): both copies are
    -- see-through, so a patch on top could not hide a skull - the patch fills the hole instead
    local maskFile = lv.blizz and lv.blizz.mask
    if maskFile and lv.blizz.skulls then maskFile = maskFile .. "G" end
    if R then maskFile = R.mask end
    local base, light = layers[1], layers[2]
    drawLayer(base, lv, k, maskFile)
    base.frame:SetAlpha(alpha())
    local g = glow()
    if g > 0 then
        drawLayer(light, lv, k, maskFile)
        light.frame:SetAlpha(g)
        light.frame:Show()
    else
        hideTiles(light); light.art:SetTexture(nil); light.frame:Hide()
    end

    -- the stairs marks; they stay upright
    for _, p in ipairs(pins) do p:Hide() end
    local n = 0
    local ps = math.max(10, math.floor(s / 20 + 0.5))
    for _, pin in ipairs(lv.pins) do
        if pin[1] == "level" then
            n = n + 1
            local p = pins[n]
            if not p then
                p = base.frame:CreateTexture(nil, "OVERLAY", nil, 2); pins[n] = p
            end
            p:SetTexture(DM.ART_DIR .. (pin[5] and "LevelUp" or "LevelDown"))
            p:SetSize(ps, ps)
            p:ClearAllPoints()
            local x, y = spot(pin[2] * lv.w, pin[3] * lv.h)
            p:SetPoint("CENTER", frame, "CENTER", x, y)
            p:Show()
        end
    end
    -- our boss marks at the bosses' real places (upright, like the stairs)
    for _, m in ipairs(marks) do m:Hide() end
    local BMk = NA.BossMarks
    if BMk and lv.blizz then
        local bs = BMk.MiniSize()
        for i, b in ipairs(BMk.List(lv, DM.Project)) do
            local m = marks[i]
            if not m then m = markFrame:CreateTexture(nil, "OVERLAY"); marks[i] = m end
            m:SetTexture(BMk.File())
            m:SetSize(bs, bs)
            m:ClearAllPoints()
            local x, y = spot(b.u * lv.w, b.v * lv.h)
            m:SetPoint("CENTER", frame, "CENTER", x, y)
            m:Show()
        end
    end
    shownLv = lv
    shownKey = drawKey(lv)
end

local function clear()
    if not frame then return end
    for _, L in ipairs(layers) do hideTiles(L); L.art:SetTexture(nil) end
    for _, m in ipairs(marks) do m:Hide() end
    shownLv, shownKey = nil, nil
end

-- ---------------------------------------------------------------- following
local function update()
    local DM = NA.DMap
    local lv = DM and DM.Current and DM.Current()
    if not lv or not combatOK() then -- not in a dungeon with a map (it comes back in the next one) / not in this fight state
        if frame and frame:IsShown() then frame:Hide(); clear() end
        return
    end
    build()
    if not frame:IsShown() then frame:Show(); shiftState() end
    if lv ~= shownLv or drawKey(lv) ~= shownKey then draw(lv) end

    local pos = DM.pos
    if pos and DM.CanProject(lv) then
        local u, v = DM.Project(lv, pos.x, pos.y)
        if u > -0.05 and u < 1.05 and v > -0.05 and v < 1.05 then
            local ds = math.min(math.max(tonumber(db().dmapMiniDotSize) or 14, 8), 40)
            dot:SetSize(ds, ds)
            dot:ClearAllPoints()
            local x, y = spot(u * lv.w, v * lv.h)
            dot:SetPoint("CENTER", frame, "CENTER", x, y)
            dot:SetVertexColor(DM.ClassColor())
            dot:SetAlpha(pos.fixed and 1 or 0.55)
            dot:Show()
            return
        end
    end
    dot:Hide()
end

local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 0.05 then return end
    acc = 0
    local ok, err = NA.SafeCall(update)
    if not ok then NA.LogError("mini map: " .. tostring(err)) end
end)
driver:Hide()

local function apply()
    if db().dmapMiniShown then
        driver:Show()
    else
        driver:Hide()
        if frame then frame:Hide(); clear() end
    end
end

-- the key: on / off (stays on for the next dungeons and after /reload until pressed again)
function MO.Toggle()
    if not db().dmapMiniShown and not (NA.DMap and NA.DMap.Current and NA.DMap.Current()) then
        UIErrorsFrame:AddMessage("Runbook: the see-through map works inside a dungeon or raid.", 1, 0.82, 0.2)
        return
    end
    db().dmapMiniShown = not db().dmapMiniShown
    apply()
    if db().dmapMiniShown and not combatOK() then
        UIErrorsFrame:AddMessage(inCombat and "Runbook: the see-through map comes back after the fight."
            or "Runbook: the see-through map shows when a fight starts.", 1, 0.82, 0.2)
    end
end

-- options: size / see-through / brightness / position changed
function MO.Redraw()
    shownLv = nil
    if frame then place() end
end
-- for the party dots (Maps/Party.lua): the shown map, its level and how a picture pixel is placed on it
function MO.Shown() if frame and frame:IsShown() and shownLv and spot then return frame, shownLv, spot end end
-- options page: the level you are on now (its name) and its angle; set its angle
function MO.CurrentLevel()
    local DM = NA.DMap
    local lv, levels = DM and DM.Current and DM.Current()
    if not lv then return nil end
    local name = GetInstanceInfo() or "Dungeon"
    if levels and #levels > 1 then
        for i, other in ipairs(levels) do
            if other == lv then name = name .. " - " .. ((lv.name and lv.name:gsub("%s*%(%d+%)$", "")) or ("level " .. i)) end
        end
    end
    return lv, name, lv.blizz ~= nil
end
function MO.GetAngle()
    local lv = MO.CurrentLevel()
    return angleOf(lv)
end
function MO.SetAngle(deg)
    local lv = MO.CurrentLevel()
    if not (lv and lv.blizz) then return end
    if type(db().dmapMiniRot) ~= "table" then db().dmapMiniRot = {} end
    db().dmapMiniRot[lv.map] = (deg ~= 0) and deg or nil
end
function MO.ResetPosition()
    db().dmapMiniPos = nil
    if frame then place() end
end

-- the key binding (Bindings.xml)
BINDING_HEADER_RUNBOOK = "Runbook"
BINDING_NAME_RUNBOOK_MINIOVERLAY = "See-through dungeon map (show / hide)"
function Runbook_ToggleMiniOverlay()
    local ok, err = NA.SafeCall(MO.Toggle)
    if not ok then NA.LogError(err) end
end

-- fights: hidden ones may stay off afterwards (option "back after the fight" off)
-- a new dungeon: opens by itself (option), once per dungeon you enter
local lastInst
local function enteredWorld()
    local inside = IsInInstance()
    local id = inside and select(8, GetInstanceInfo()) or nil
    if issecretvalue and issecretvalue(id) then return end
    if id and id ~= lastInst and db().dmapMiniAuto and NA.DungeonMapData and NA.DungeonMapData[id] then
        db().dmapMiniShown = true
        apply()
    end
    lastInst = id
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
        if db().dmapMiniCombat == "hide" and db().dmapMiniAfterCombat == false and db().dmapMiniShown then
            db().dmapMiniShown = false
            apply()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
    else
        NA.SafeCall(enteredWorld)
    end
end)

NA.OnInit(function()
    inCombat = InCombatLockdown() and true or false
    apply()
end)
