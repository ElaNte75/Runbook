-- Small see-through dungeon map: a key shows / hides, in a corner of the screen, the whole level you are on in
-- miniature (it changes level with you), with your dot and the stairs, so you can walk with the map in view.
-- See-through: only the cave itself is drawn (Media/Masks: its shape cut out of Blizzard's picture, the
-- parchment around it is left out). Clicks go through it; hold Shift and drag to move it. Only inside a dungeon or raid.
-- Options (UI/Options/PageMini.lua): key, in a fight (always / hidden / only then), back after the fight, opens by
-- itself in a new dungeon, size, how visible, brightness, dot size, position locked.
-- Brightness: the corridors and rooms once more on top, added as light (glow; Media/Masks Floor..., the rock
-- and the rim stay dark) - the way through stands out against a dark dungeon while the map stays see-through.
-- Picture / level / position come from Maps/MapWindow.lua (NA.DMap); nothing is measured twice.
local ADDON, NA = ...

local MO = {}
NA.MiniOverlay = MO

local MASK_DIR = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Masks\\"
local DEF_SIZE, DEF_ALPHA, DEF_GLOW = 300, 20, 50 -- px (longer side), % (the dot stays clear), %

local frame, dot, border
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
local function glow() return math.min(math.max(tonumber(db().dmapMiniGlow) or DEF_GLOW, 0), 100) / 100 end
local function drawKey() return size() .. ":" .. alpha() .. ":" .. glow() end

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
        local L = { blend = blend, tiles = {}, masked = {} }
        L.frame = CreateFrame("Frame", nil, frame)
        L.frame:SetFrameLevel(frame:GetFrameLevel() + i)
        L.art = L.frame:CreateTexture(nil, "ARTWORK")
        L.art:SetAllPoints()
        L.art:SetBlendMode(blend)
        L.mask = L.frame:CreateMaskTexture()
        L.mask:SetAllPoints(L.frame)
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
local function hideTiles(L) for _, t in ipairs(L.tiles) do t:Hide(); t:SetTexture(nil) end end

-- one copy of the map: k = screen px per picture px, c = part shown (crop)
local function drawLayer(L, lv, k, c, maskFile) -- maskFile: the cave shape (base) / the floor (glow)
    local DM = NA.DMap
    local aw, ah = lv.w * k, lv.h * k
    L.frame:SetSize(aw, ah)
    L.frame:ClearAllPoints()
    L.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", -c[1] * aw, c[2] * ah)
    if maskFile then
        L.mask:SetTexture(MASK_DIR .. maskFile, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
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
                t:SetTexCoord(0, tw / 256, 0, th / 256)
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", L.frame, "TOPLEFT", col * 256 * k, -row * 256 * k)
                t:SetSize(tw * k, th * k)
                setMask(L, t, maskFile ~= nil)
                t:Show()
            else
                t:Hide()
            end
        end
        for i = #b.tiles + 1, #L.tiles do L.tiles[i]:Hide() end
        setMask(L, L.art, false)
    else -- an older picture (no Blizzard map yet): no cave shape, the whole picture shows
        hideTiles(L)
        local S = DM.SHEET
        L.art:SetTexture(DM.SHEET_PATH:format(lv.sheet))
        L.art:SetTexCoord(lv.cx / S, (lv.cx + lv.w) / S, lv.cy / S, (lv.cy + lv.h) / S)
        setMask(L, L.art, false)
    end
end

local function draw(lv)
    local DM = NA.DMap
    local s = size()
    -- the part of the picture shown: where the cave lies (Data/BlizzMaps.lua crop), else all of it
    local c = lv.blizz and lv.blizz.crop or { 0, 0, 1, 1 }
    local cw, ch = (c[3] - c[1]) * lv.w, (c[4] - c[2]) * lv.h
    local k = s / math.max(cw, ch)
    local aw, ah = lv.w * k, lv.h * k
    frame:SetSize(cw * k, ch * k)
    local maskFile = lv.blizz and lv.blizz.mask
    local base, light = layers[1], layers[2]
    drawLayer(base, lv, k, c, maskFile)
    base.frame:SetAlpha(alpha())
    local g = glow()
    if g > 0 then
        drawLayer(light, lv, k, c, lv.blizz and lv.blizz.floor or maskFile)
        light.frame:SetAlpha(g)
        light.frame:Show()
    else
        hideTiles(light); light.art:SetTexture(nil); light.frame:Hide()
    end

    -- the stairs marks (the bosses are in the picture itself, as on the big map)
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
            p:SetPoint("CENTER", base.frame, "TOPLEFT", pin[2] * aw, -pin[3] * ah)
            p:Show()
        end
    end
    shownLv = lv
    shownKey = drawKey()
end

local function clear()
    if not frame then return end
    for _, L in ipairs(layers) do hideTiles(L); L.art:SetTexture(nil) end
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
    if lv ~= shownLv or drawKey() ~= shownKey then draw(lv) end

    local pos = DM.pos
    if pos and DM.CanProject(lv) then
        local u, v = DM.Project(lv, pos.x, pos.y)
        if u > -0.05 and u < 1.05 and v > -0.05 and v < 1.05 then
            local aw, ah = layers[1].frame:GetSize()
            local ds = math.min(math.max(tonumber(db().dmapMiniDotSize) or 14, 8), 40)
            dot:SetSize(ds, ds)
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", layers[1].frame, "TOPLEFT", u * aw, -v * ah)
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
