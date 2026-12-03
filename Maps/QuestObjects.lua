-- Quest objects on the dungeon maps: the things you use for a quest inside a dungeon (a book, a paper, a chest...)
-- and the places where a quest item from your bags is used. Data/QuestObjects.lua holds them (made by
-- _tools/make_questobjects.py). Drawn on the big map (Maps/MapWindow.lua) and on the see-through map
-- (Maps/MiniOverlay.lua), only on levels whose spots we can place; pointing at one shows its name, its quests and
-- whether each is in your log or done. Options: page "Dungeon Map" (show, which quests, mark, size) and
-- "See-through Map" (size there).
local ADDON, NA = ...

local QO = {}
NA.QObjMarks = QO

local DIR = "Interface\\AddOns\\" .. ADDON .. "\\Media\\QuestObjects\\"

-- the marks the player can pick (Media/QuestObjects/Mark_<key>), the first is the default
QO.MARKS = {
    { key = "gear", label = "Gear" },
    { key = "hand", label = "Hand" },
    { key = "book", label = "Book" },
    { key = "excl", label = "Gold exclamation mark" },
    { key = "sparkle", label = "Sparkle" },
    { key = "magnifier", label = "Magnifier" },
}
local valid = {}
for _, m in ipairs(QO.MARKS) do valid[m.key] = true end

local function db() return NA.db or {} end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(r)) then return r end
end

function QO.File(key)
    key = key or db().dmapQObjMark
    if not valid[key] then key = QO.MARKS[1].key end
    return DIR .. "Mark_" .. key
end
function QO.Icon(key, size) return "|T" .. QO.File(key) .. ":" .. (size or 18) .. "|t" end
function QO.BigSize() return math.min(math.max(tonumber(db().dmapQObjSize) or 22, 12), 64) end
function QO.MiniSize() return math.min(math.max(tonumber(db().dmapMiniQObjSize) or 14, 8), 48) end

-- ---------------------------------------------------------------- quests
local function inLog(q) return call(C_QuestLog.GetLogIndexForQuestID, q) ~= nil or call(C_QuestLog.IsOnQuest, q) == true end
local function turnedIn(q) return call(C_QuestLog.IsQuestFlaggedCompleted, q) == true end

local function questName(q)
    local data = NA.QuestObjects
    return (data and data.quests and data.quests[q]) or call(C_QuestLog.GetTitleForQuestID, q) or ("Quest " .. q)
end

-- the object's tooltip lines, and whether one of its quests is in your log now
local function describe(obj)
    local lines, mine = {}, false
    for _, q in ipairs(obj.q or {}) do
        local tag
        if inLog(q) then
            mine = true
            tag = call(C_QuestLog.IsComplete, q) and "  (in your log, complete)" or "  (in your log)"
        elseif turnedIn(q) then
            tag = "  (done)"
        end
        lines[#lines + 1] = "for: " .. questName(q) .. (tag or "")
    end
    if obj.use then table.insert(lines, 1, "Use a quest item here") end
    return table.concat(lines, "\n"), mine
end

-- the marks of a level: { name, sub, u, v } (u, v = 0..1 on the picture); empty when off / not placeable
local cache = {} -- [level] = its list, until options or quests change
local NONE = {}
local function marksFor(lv)
    local DM = NA.DMap
    local data = NA.QuestObjects
    if db().dmapQObj == false or not (lv and data and DM and DM.CanProject and DM.CanProject(lv)) then return NONE end
    if cache[lv] then return cache[lv] end
    local out = {}
    local all = db().dmapQObjAll == true
    for _, s in ipairs((data.levels and data.levels[tostring(lv.map)]) or {}) do
        local obj = data.objects[s[1]]
        if obj then
            local sub, mine = describe(obj)
            if all or mine then
                local u, v = DM.Project(lv, s[2], s[3])
                if u > -0.02 and u < 1.02 and v > -0.02 and v < 1.02 then
                    out[#out + 1] = { name = obj.n, sub = sub, u = u, v = v }
                end
            end
        end
    end
    cache[lv] = out
    return out
end

-- ---------------------------------------------------------------- drawing
local bigMarks, miniMarks = {}, {}

local function showTip(owner, m)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(m.name, 1, 0.82, 0.2)
    if m.sub and m.sub ~= "" then GameTooltip:AddLine(m.sub, 0.8, 0.8, 0.8) end
    GameTooltip:Show()
end

-- on the big map: buttons (the big map takes the mouse anyway)
local function bigMark(i, parent)
    local b = bigMarks[i]
    if b then
        if b:GetParent() ~= parent then b:SetParent(parent) end
        return b
    end
    b = CreateFrame("Button", nil, parent)
    b.tex = b:CreateTexture(nil, "OVERLAY", nil, 4)
    b.tex:SetAllPoints()
    b:SetScript("OnEnter", function(self) if self.m then showTip(self, self.m) end end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bigMarks[i] = b
    return b
end

-- on the see-through map: no mouse (clicks go through that map); the tooltip shows while the pointer is on it
local function miniMark(i, parent)
    local m = miniMarks[i]
    if m then
        if m:GetParent() ~= parent then m:SetParent(parent) end
        return m
    end
    m = CreateFrame("Frame", nil, parent)
    m:EnableMouse(false)
    m.tex = m:CreateTexture(nil, "OVERLAY", nil, 4)
    m.tex:SetAllPoints()
    miniMarks[i] = m
    return m
end

local function hideFrom(list, n)
    for i = n, #list do list[i]:Hide(); list[i].m = nil end
end

local bigKey, miniKey
local function drawBig()
    local DM = NA.DMap
    local lv, art, overlay
    if DM and DM.Shown then lv, art, overlay = DM.Shown() end
    if not (lv and art and overlay) then
        if bigKey then hideFrom(bigMarks, 1); bigKey = nil end
        return
    end
    local aw, ah = art:GetSize()
    local list = marksFor(lv)
    local key = tostring(list) .. ":" .. aw .. ":" .. ah .. ":" .. QO.BigSize() .. QO.File() .. ":" .. overlay:GetFrameLevel()
    if key == bigKey then return end
    bigKey = key
    local size = QO.BigSize()
    for i, m in ipairs(list) do
        local b = bigMark(i, overlay)
        b:SetFrameLevel(overlay:GetFrameLevel() + 4) -- under the boss and stairs marks, above the picture
        b:SetSize(size, size)
        b.tex:SetTexture(QO.File())
        b:ClearAllPoints()
        b:SetPoint("CENTER", art, "TOPLEFT", m.u * aw, -m.v * ah)
        b.m = m
        b:Show()
    end
    hideFrom(bigMarks, #list + 1)
end

local miniTipOwner
local function drawMini()
    local MO = NA.MiniOverlay
    local frame, lv, spot
    if MO and MO.Shown then frame, lv, spot = MO.Shown() end
    if not (frame and lv and spot) then
        if miniKey then hideFrom(miniMarks, 1); miniKey = nil end
        if miniTipOwner then if GameTooltip:IsOwned(miniTipOwner) then GameTooltip:Hide() end; miniTipOwner = nil end
        return
    end
    local list = marksFor(lv)
    -- spot is made anew each time that map is drawn (size, angle, level): a new one = place the marks again
    local key = tostring(list) .. ":" .. tostring(spot) .. ":" .. QO.MiniSize() .. QO.File()
    if key ~= miniKey then
        miniKey = key
        local size = QO.MiniSize()
        for i, m in ipairs(list) do
            local f = miniMark(i, frame)
            f:SetFrameLevel(frame:GetFrameLevel() + 14) -- under the boss marks and the dots
            f:SetSize(size, size)
            f.tex:SetTexture(QO.File())
            f:ClearAllPoints()
            local x, y = spot(m.u * lv.w, m.v * lv.h)
            f:SetPoint("CENTER", frame, "CENTER", x, y)
            f.m = m
            f:Show()
        end
        hideFrom(miniMarks, #list + 1)
    end
    local over
    for _, f in ipairs(miniMarks) do
        if f:IsShown() and f.m and f:IsMouseOver() then over = f; break end
    end
    if over then
        if miniTipOwner ~= over or not GameTooltip:IsOwned(over) then miniTipOwner = over; showTip(over, over.m) end
    elseif miniTipOwner then
        if GameTooltip:IsOwned(miniTipOwner) then GameTooltip:Hide() end
        miniTipOwner = nil
    end
end

-- options changed / quests changed: work the lists out again
function QO.Redraw()
    wipe(cache)
end

local ready = false
local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 0.1 or not ready then return end
    acc = 0
    local ok, err = NA.SafeCall(function() drawBig(); drawMini() end)
    if not ok and NA.LogError then NA.LogError("quest objects: " .. tostring(err)) end
end)

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function() QO.Redraw() end)

NA.OnInit(function() ready = true end)
