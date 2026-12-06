-- Party and raid members on the dungeon maps: everyone in the group who also has Runbook sends their own
-- position (Maps/Locator.lua: screen yards + the level map) to the group now and then, only inside a dungeon.
-- The others draw it as a dot in that member's class colour on the big map (Maps/MapWindow.lua) and on the
-- see-through map (Maps/MiniOverlay.lua), placed the same way as your own dot. Pointing at a dot shows the name.
local ADDON, NA = ...

local P = {}
NA.Party = P

local PREFIX = "RunbookP"
local VERSION = "2"
local SEND_MIN = 1.0   -- s: never more often than this
local SEND_MOVE = 3    -- yd: moved this far since the last message: send (not before SEND_MIN)
local SEND_STILL = 5   -- s: standing still: send this often anyway (so the others know you are still there)
local FORGET = 15      -- s without a message: the dot goes
local GLIDE = 0.6      -- s: how quickly a shown dot follows the newest position (no hops between messages)
local DOT_TEX = "Interface\\AddOns\\" .. ADDON .. "\\Media\\DungeonArt\\PlayerDot"

-- a random mark of this game session in every message: our own messages come back to us on the group channel, and the
-- sender's name cannot be trusted to spot them (on Forever it can differ from the name the game gives us, e.g. "Feral" / "Feral Hoof")
local ME = ""
for _ = 1, 8 do ME = ME .. string.char(math.random(97, 122)) end

local members = {} -- [name] = { inst, map, x, y, fixed, class, t = time received, sx, sy = shown }
local ready = false
local lastSend, lastX, lastY = 0, nil, nil
local bigDots, miniDots = {}, {}
local bigFrame, miniFrame

local function db() return NA.db or {} end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(r)) then return r end
end

local function instanceId()
    if NA.MapTest and NA.MapTest.id then return NA.MapTest.id end -- the map test of Runbook_Debug (/rbtest)
    if not IsInInstance() then return nil end
    return call(function() return select(8, GetInstanceInfo()) end)
end

-- the group channel to send on (nil = not in a group)
local function channel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    if GetNumPartyMembers and GetNumPartyMembers() > 0 then return "PARTY" end
end

-- the level we are on: the game's own map when it is one of the dungeon's levels, else the one the add-on follows
local function myLevelMap()
    local DM = NA.DMap
    if not (DM and DM.Current) then return nil end
    local lv, levels = DM.Current()
    if not lv then return nil end
    local id = C_Map and call(C_Map.GetBestMapForUnit, "player")
    if id and levels then
        for _, l in ipairs(levels) do if tonumber(l.map) == id then return tostring(l.map) end end
    end
    return tostring(lv.map)
end

-- ---------------------------------------------------------------- receiving
local function receive(name, msg)
    local v, inst, map, x, y, fixed, class, who, ver = msg:match("^(%d+)|([^|]+)|([^|]+)|([-%d.]+)|([-%d.]+)|([01])|(%u*)|(%l+)|([^|]*)$")
    if v ~= VERSION then return end
    x, y = tonumber(x), tonumber(y)
    if not (x and y) then return end
    if who == ME then return end -- our own message, back from the group channel
    if NA.Verify and tostring(inst) == tostring(instanceId()) then NA.Verify.Met(ver) end
    local m = members[name] or {}
    members[name] = m
    if m.map ~= map or not m.sx or (m.sx - x) ^ 2 + (m.sy - y) ^ 2 > 40 * 40 then m.sx, m.sy = x, y end -- new level / far jump: at once
    m.inst, m.map, m.x, m.y, m.fixed, m.class, m.t = inst, map, x, y, fixed == "1", class, GetTime()
end

-- ---------------------------------------------------------------- sending
local function send(now)
    local DM = NA.DMap
    local pos = DM and DM.pos
    local inst = instanceId()
    local ch = channel()
    if not (pos and inst and ch) then return end
    local map = myLevelMap()
    if not map then return end
    local moved = not lastX or (pos.x - lastX) ^ 2 + (pos.y - lastY) ^ 2 >= SEND_MOVE * SEND_MOVE
    if not moved and now - lastSend < SEND_STILL then return end
    lastSend, lastX, lastY = now, pos.x, pos.y
    local _, class = UnitClass("player")
    local function message(x, y)
        return table.concat({ VERSION, tostring(inst), map, string.format("%.1f", x), string.format("%.1f", y),
            pos.fixed and "1" or "0", class or "", ME, NA.Verify and NA.Verify.Version() or "?" }, "|")
    end
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, message(pos.x, pos.y), ch)
end

-- ---------------------------------------------------------------- drawing
local function colorOf(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function showTip(owner, name, m)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(name, colorOf(m.class))
    GameTooltip:Show()
end

-- a dot on the big map: a button, the big map takes the mouse anyway
local function bigDot(i, parent)
    local d = bigDots[i]
    if d then return d end
    d = CreateFrame("Button", nil, parent)
    d.tex = d:CreateTexture(nil, "OVERLAY", nil, 6)
    d.tex:SetAllPoints()
    d.tex:SetTexture(DOT_TEX)
    d:SetScript("OnEnter", function(self) if self.name then showTip(self, self.name, self.m) end end)
    d:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bigDots[i] = d
    return d
end

-- a dot on the see-through map: no mouse (clicks go through that map), the name shows while the pointer is on it
local miniTipOwner
local function miniDot(i, parent)
    local d = miniDots[i]
    if d then return d end
    d = CreateFrame("Frame", nil, parent)
    d:EnableMouse(false)
    d.tex = d:CreateTexture(nil, "OVERLAY", nil, 6)
    d.tex:SetAllPoints()
    d.tex:SetTexture(DOT_TEX)
    miniDots[i] = d
    return d
end

local function hideFrom(list, n)
    for i = n, #list do list[i]:Hide(); list[i].name = nil end
end

local function drawBig(inst, list)
    local DM = NA.DMap
    if not (DM and DM.Shown) then hideFrom(bigDots, 1); return end
    local lv, art, overlay = DM.Shown()
    local n = 0
    if lv and DM.CanProject(lv) and db().dmapDot ~= false then
        local aw, ah = art:GetSize()
        local size = math.min(math.max(tonumber(db().dmapDotSize) or 20, 10), 60) * 0.85
        for _, e in ipairs(list) do
            local m = e.m
            if m.map == tostring(lv.map) then
                local u, v = DM.Project(lv, m.sx, m.sy)
                if u > -0.05 and u < 1.05 and v > -0.05 and v < 1.05 then
                    n = n + 1
                    local d = bigDot(n, overlay)
                    d:SetFrameLevel(overlay:GetFrameLevel() + 150) -- above the map's marks, under your own dot
                    d:SetSize(size, size)
                    d:ClearAllPoints()
                    d:SetPoint("CENTER", art, "TOPLEFT", u * aw, -v * ah)
                    d.tex:SetVertexColor(colorOf(m.class))
                    d.tex:SetAlpha(m.fixed and 1 or 0.55)
                    d.name, d.m = e.name, m
                    d:Show()
                end
            end
        end
    end
    hideFrom(bigDots, n + 1)
end

local function drawMini(inst, list)
    local MO, DM = NA.MiniOverlay, NA.DMap
    local frame, lv, spot
    if MO and MO.Shown then frame, lv, spot = MO.Shown() end
    local n, over = 0, nil
    if frame and lv and spot and DM.CanProject(lv) and db().dmapDot ~= false then
        local size = math.min(math.max(tonumber(db().dmapMiniDotSize) or 14, 8), 40) * 0.85
        for _, e in ipairs(list) do
            local m = e.m
            if m.map == tostring(lv.map) then
                local u, v = DM.Project(lv, m.sx, m.sy)
                if u > -0.05 and u < 1.05 and v > -0.05 and v < 1.05 then
                    n = n + 1
                    local d = miniDot(n, frame)
                    d:SetFrameLevel(frame:GetFrameLevel() + 18) -- above the boss marks, under your own dot
                    d:SetSize(size, size)
                    d:ClearAllPoints()
                    local x, y = spot(u * lv.w, v * lv.h)
                    d:SetPoint("CENTER", frame, "CENTER", x, y)
                    d.tex:SetVertexColor(colorOf(m.class))
                    d.tex:SetAlpha(m.fixed and 1 or 0.55)
                    d.name, d.m = e.name, m
                    d:Show()
                    if not over and d:IsMouseOver() then over = d end
                end
            end
        end
    end
    hideFrom(miniDots, n + 1)
    if over then
        if miniTipOwner ~= over or not GameTooltip:IsOwned(over) then miniTipOwner = over; showTip(over, over.name, over.m) end
    elseif miniTipOwner then
        if GameTooltip:IsOwned(miniTipOwner) then GameTooltip:Hide() end
        miniTipOwner = nil
    end
end

local function update(dt)
    local now = GetTime()
    local inst = instanceId()
    if inst and NA.DMap and NA.DMap.InDungeon and NA.DMap.InDungeon() and now - lastSend >= SEND_MIN then send(now) end
    local list = {}
    local k = 1 - math.exp(-dt / GLIDE)
    for name, m in pairs(members) do
        if now - m.t > FORGET then
            members[name] = nil
        elseif inst and m.inst == tostring(inst) then
            m.sx, m.sy = m.sx + (m.x - m.sx) * k, m.sy + (m.y - m.sy) * k
            list[#list + 1] = { name = name, m = m }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    drawBig(inst, list)
    drawMini(inst, list)
end

local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 0.05 then return end
    local step = acc
    acc = 0
    if not ready then return end
    local ok, err = NA.SafeCall(update, step)
    if not ok then NA.LogError("party: " .. tostring(err)) end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:SetScript("OnEvent", function(_, event, prefix, msg, _, sender)
    if event == "GROUP_ROSTER_UPDATE" then
        lastX = nil -- someone joined: send soon, so they see you
        if not (IsInGroup and IsInGroup()) then wipe(members) end
        return
    end
    if prefix ~= PREFIX or type(msg) ~= "string" or type(sender) ~= "string" then return end
    local name = Ambiguate and Ambiguate(sender, "none") or sender
    receive(name, msg)
end)

NA.OnInit(function()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
    ready = true
end)

