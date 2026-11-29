-- UI: in the NPC's quest list (gossip / quest greeting), "(Dungeon)" (or "(Raid)") in light
-- blue right AFTER the title of each dungeon quest, so you can tell which one it is when the NPC
-- offers several. Point at the word: a small tooltip names the dungeon.
-- Nothing of the game is changed: its "!" / "?", the titles and their text stay as they are -
-- our word is a separate little label laid next to the title.
--   * gossip dialog (NPCs with talk options): the quest IDs come with the list
--   * quest greeting (NPCs with quests only): titles only - the title WRITTEN on each line is matched to the
--     NPC's quests by name, so the word can never land on another line than the one it names
-- The marks are put the moment the game has drawn its list (its OnShow), not after a fixed wait: the first
-- time you talk to an NPC the game can take a moment to get the quests from the server.
local ADDON, NA = ...

local DM = {}
NA.DialogMarks = DM

local GAP = 6                          -- px between the end of the title and the word
local BLUE = { 0.45, 0.80, 1.00 }      -- same light blue as the dungeon line in the map tooltip

local labels = setmetatable({}, { __mode = "k" }) -- [button] = label frame

local function call(obj, method, ...)
    local fn = obj and obj[method]
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, obj, ...)
    return ok and a or nil
end

-- the title's text on the button
local function textOf(button)
    return call(button, "GetFontString") or button.Text or button.text
end

local function showTip(self)
    local d = self.dungeon
    if not d then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(d.name, BLUE[1], BLUE[2], BLUE[3])
    GameTooltip:Show()
end

local function labelOf(button)
    local l = labels[button]
    if l then return l end
    -- its own little frame above the button: the button's own layers and fading never dim it;
    -- it only listens to the mouse pointing at it (clicks still go to the quest)
    l = CreateFrame("Frame", nil, button)
    l:SetFrameLevel(button:GetFrameLevel() + 5)
    if l.SetIgnoreParentAlpha then l:SetIgnoreParentAlpha(true) end
    l.text = l:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    l.text:SetPoint("LEFT")
    l.text:SetTextColor(BLUE[1], BLUE[2], BLUE[3])
    if l.SetMouseMotionEnabled and l.SetMouseClickEnabled then
        l:SetMouseMotionEnabled(true)
        l:SetMouseClickEnabled(false)
    end
    l:SetScript("OnEnter", showTip)
    l:SetScript("OnLeave", function() GameTooltip:Hide() end)
    labels[button] = l
    return l
end

-- puts the word after the title of this button (questID = a dungeon quest), or hides it
local function mark(button, questID)
    local d = questID and NA.Index.Dungeon(questID)
    local fs = textOf(button)
    if not (d and fs) then
        if labels[button] then labels[button]:Hide() end
        return
    end
    local l = labelOf(button)
    l.dungeon = d
    -- same letters as the title, our colour
    local font, size, flags = fs:GetFont()
    if font then l.text:SetFont(font, size, flags) end
    -- in brackets, like the game's own quest tags ("(Elite)"), so it can't read as part of the title
    l.text:SetText(d.raid and "(Raid)" or "(Dungeon)")
    l:SetSize((l.text:GetStringWidth() or 50) + 2, (l.text:GetStringHeight() or 14) + 2)
    -- right after the last letter (a title on one line: its width; on two lines: the box's edge)
    local w = math.min(fs:GetStringWidth() or 0, fs:GetWidth() or 0)
    l:ClearAllPoints()
    l:SetPoint("LEFT", fs, "LEFT", w + GAP, 0)
    l:Show()
end

-- ---------------------------------------------------------------- gossip dialog

local function availableSet()
    local set, list = {}, {}
    if C_GossipInfo and C_GossipInfo.GetAvailableQuests then
        local ok, r = pcall(C_GossipInfo.GetAvailableQuests)
        if ok and type(r) == "table" then list = r end
    end
    for _, q in ipairs(list) do if q.questID then set[q.questID] = true end end
    return set, list
end

function DM.Gossip()
    if not (GossipFrame and GossipFrame:IsShown()) then return end
    local set, list = availableSet()
    local box = GossipFrame.GreetingPanel and GossipFrame.GreetingPanel.ScrollBox
    if box and box.ForEachFrame then
        box:ForEachFrame(function(button)
            local data = call(button, "GetElementData")
            local info = type(data) == "table" and data.info
            local qid = type(info) == "table" and info.questID
            mark(button, (qid and set[qid]) and qid or nil)
        end)
        return
    end
    -- older dialog: numbered buttons, type "Available", their ID = place in the list
    for i = 1, 32 do
        local button = _G["GossipTitleButton" .. i]
        if not button then break end
        local q = button:IsShown() and button.type == "Available" and list[button:GetID()]
        mark(button, q and q.questID or nil)
    end
end

-- ---------------------------------------------------------------- quest greeting

local function npcID()
    local guid = UnitGUID("npc")
    if type(guid) ~= "string" then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" then return tonumber(id) end
end

-- the NPC's dungeon quest whose name is the title written on this line (the line may carry more, e.g. a level)
local function questOnLine(id, text)
    if type(text) ~= "string" or text == "" then return nil end
    local q = NA.Index.NpcQuestByTitle(id, text)
    if q then return q end
    -- exact match failed: look for a quest name inside the line's text
    local best, bestLen
    for _, cand in ipairs(NA.Index.NpcQuests(id)) do
        local name = NA.Index.QuestName(cand)
        if name and #name > (bestLen or 0) and text:find(name, 1, true) then best, bestLen = cand, #name end
    end
    return best
end

local function greetingButton(button, id)
    if not button:IsShown() or button.isActive == 1 then mark(button, nil); return end -- "?" = yours already
    local fs = textOf(button)
    local text = fs and fs:GetText()
    local q = questOnLine(id, text)
    mark(button, q)
end

function DM.Greeting()
    local panel = QuestFrameGreetingPanel
    if not (panel and panel:IsShown()) then return end
    local id = npcID()
    local pool = panel.titleButtonPool
    if pool and pool.EnumerateActive then
        for button in pool:EnumerateActive() do greetingButton(button, id) end
        return
    end
    for i = 1, 32 do
        local button = _G["QuestTitleButton" .. i]
        if not button then break end
        greetingButton(button, id)
    end
end

-- ---------------------------------------------------------------- events

local function soon(fn)
    -- the game fills its buttons right after the event: look now-ish and once a moment later
    C_Timer.After(0, function() NA.SafeCall(fn) end)
    C_Timer.After(0.15, function() NA.SafeCall(fn) end)
end

NA.OnInit(function()
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "GOSSIP_SHOW")
    pcall(ev.RegisterEvent, ev, "QUEST_GREETING")
    -- right when the game has drawn its lists (it draws them in OnShow)
    local function after(fn) return function() if NA.Index.Ready() then NA.SafeCall(fn) end end end
    if QuestFrameGreetingPanel then QuestFrameGreetingPanel:HookScript("OnShow", after(DM.Greeting)) end
    if type(QuestFrameGreetingPanel_OnShow) == "function" then hooksecurefunc("QuestFrameGreetingPanel_OnShow", after(DM.Greeting)) end
    if GossipFrame then
        GossipFrame:HookScript("OnShow", after(DM.Gossip))
        if type(GossipFrame.Update) == "function" then hooksecurefunc(GossipFrame, "Update", after(DM.Gossip)) end
    end
    ev:SetScript("OnEvent", function(_, event)
        if not NA.Index.Ready() then return end
        if event == "GOSSIP_SHOW" then soon(DM.Gossip) else soon(DM.Greeting) end
    end)
    -- the gossip list can redraw itself (scrolling): sign the new buttons too
    local box = GossipFrame and GossipFrame.GreetingPanel and GossipFrame.GreetingPanel.ScrollBox
    if box and box.RegisterCallback and BaseScrollBoxEvents and BaseScrollBoxEvents.OnDataRangeChanged then
        pcall(box.RegisterCallback, box, BaseScrollBoxEvents.OnDataRangeChanged, function()
            if NA.Index.Ready() then soon(DM.Gossip) end
        end, DM)
    end
end)
