-- Part of Runbook_Debug (game folder only, never published). Test the dungeon maps from anywhere, without entering the dungeon:
-- /rbtest opens a small window: pick a dungeon (acts as if you were inside it), switch the see-through map and the
-- big dungeon map on / off, X closes it and everything goes back to normal. A pretend "you are here" dot visits the
-- bosses of the level shown, one by one. Nothing is written to chat.
-- While testing, the real position finder is not started (it would touch the game's navigation) and no trails are recorded.
local NA -- Runbook's shared table, handed over at login

local T = {}
RBDBG.Add(function(ns) NA = ns; NA.MapTest = T end)

local STEP = 3 -- seconds on each boss (nothing is written to chat while it walks)

local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffRunbook test:|r " .. msg) end
local function db() return NA.db or {} end

local NAMES = { [33] = "Shadowfang Keep", [34] = "The Stockade", [36] = "The Deadmines", [43] = "Wailing Caverns",
    [47] = "Razorfen Kraul", [48] = "Blackfathom Deeps", [70] = "Uldaman", [90] = "Gnomeregan", [109] = "Sunken Temple",
    [129] = "Razorfen Downs", [189] = "Scarlet Monastery", [209] = "Zul'Farrak", [229] = "Blackrock Spire",
    [230] = "Blackrock Depths", [249] = "Onyxia's Lair", [289] = "Scholomance", [309] = "Zul'Gurub", [329] = "Stratholme",
    [349] = "Maraudon", [389] = "Ragefire Chasm", [409] = "Molten Core", [429] = "Dire Maul", [469] = "Blackwing Lair",
    [509] = "Ruins of Ahn'Qiraj", [531] = "Temple of Ahn'Qiraj", [533] = "Naxxramas",
    [2999] = "Ruins of Lordaeron", [3065] = "The Hall of Thanes", [2959] = "City of Dalaran", [2970] = "The Drowned City",
    [2974] = "Blackmaw Hold", [2994] = "Alcaz Prison", [2998] = "Excavation Site: Wetlands", [3001] = "The Shaper's Terrace",
    [3039] = "Krol'dok Stronghold" }

-- the Forever-only dungeons: Santiago Reyes' maps ("Reyes" in the list), shown as they are
local REYES = { [2959] = true, [2970] = true, [2974] = true, [2994] = true, [2998] = true, [2999] = true, [3001] = true,
    [3039] = true, [3065] = true }

-- the usual level range of each dungeon (classic; the Forever-only ones as the user gave them, 2026-11-30;
-- Blackmaw Hold, Alcaz Prison, The Shaper's Terrace still from DungeonMaps), for the list's order
local LEVELS = { [389] = { 13, 18 }, [3065] = { 13, 20 }, [2999] = { 15, 22 }, [43] = { 17, 24 }, [36] = { 17, 26 },
    [33] = { 22, 30 }, [48] = { 24, 32 }, [34] = { 24, 32 }, [2998] = { 26, 33 }, [90] = { 29, 38 }, [47] = { 29, 38 },
    [189] = { 34, 45 }, [129] = { 37, 46 }, [70] = { 41, 51 }, [209] = { 44, 54 }, [349] = { 46, 55 },
    [109] = { 50, 56 }, [230] = { 52, 60 }, [229] = { 55, 60 }, [429] = { 56, 60 }, [289] = { 58, 60 },
    [329] = { 58, 60 }, [249] = { 60, 60 }, [309] = { 60, 60 }, [409] = { 60, 60 }, [469] = { 60, 60 },
    [509] = { 60, 60 }, [531] = { 60, 60 }, [533] = { 60, 60 },
    [2959] = { 28, 35 }, [2970] = { 35, 42 }, [2974] = { 45, 60 }, [2994] = { 48, 53 }, [3001] = { 55, 60 }, [3039] = { 40, 47 } }

local function nameOf(id)
    local d = NA.DungeonMapData[id]
    if d and d.name then return d.name end
    if NAMES[id] then return NAMES[id] end
    local ok, n = pcall(GetRealZoneText, id)
    -- (a client that ignores the number answers with the place you stand in: not a dungeon's name)
    if ok and n and n ~= "" and n ~= GetRealZoneText() then return n end
    return "Dungeon " .. id
end

-- the dungeons with at least one level on a Blizzard map, and the Reyes ones, from the lowest level up ("13-18  Ragefire Chasm")
local function list()
    local out = {}
    for id, d in pairs(NA.DungeonMapData or {}) do
        local n = 0
        for _, lv in ipairs(d) do if NA.BlizzMaps and NA.BlizzMaps[lv.map] then n = n + 1 end end
        if n > 0 or REYES[id] then
            local lv = LEVELS[id] or { 99, 99 }
            local shown = nameOf(id) .. (REYES[id] and "  (Reyes)" or "")
            out[#out + 1] = { id = id, name = nameOf(id), shown = shown, blizz = n, levels = #d, lo = lv[1], hi = lv[2],
                pre = LEVELS[id] and (lv[1] .. "-" .. lv[2]) or "",
                label = (LEVELS[id] and (lv[1] .. "-" .. lv[2] .. "  ") or "") .. shown }
        end
    end
    table.sort(out, function(a, b)
        if a.lo ~= b.lo then return a.lo < b.lo end
        if a.hi ~= b.hi then return a.hi < b.hi end
        return a.name < b.name
    end)
    return out
end

-- the pretend position: the bosses of the level shown, one after another
local saved
local function fakeGet()
    local DM = NA.DMap
    local lv = DM and DM.Current and DM.Current()
    local b = lv and lv.blizz and lv.blizz.bosses
    if not (b and #b > 0) then return nil end
    local i = math.floor(GetTime() / STEP) % #b + 1
    local z = (lv.zlo and lv.zhi) and (lv.zlo + lv.zhi) / 2 or 0
    return b[i][2], b[i][3], z, 0.5, true, false
end

local function stubLocator()
    local L = NA.Locator
    if saved or not L then return end
    saved = { Start = L.Start, Stop = L.Stop, Get = L.Get, IsRunning = L.IsRunning, Available = L.Available }
    if L.IsRunning() then L.Stop() end
    L.Start = function() return true end
    L.Stop = function() end
    L.Get = fakeGet
    L.IsRunning = function() return true end
    L.Available = function() return true end
end

local function restoreLocator()
    if not saved then return end
    for k, f in pairs(saved) do NA.Locator[k] = f end
    saved = nil
end

local function start(entry)
    local d = NA.DungeonMapData[entry.id]
    d.name = d.name or entry.name -- else the map would take the name of the place you stand in
    if T.id and T.id ~= entry.id then T.id = nil; NA.DMap.CheckInstance() end -- leave the previous one cleanly
    stubLocator()
    T.id = entry.id
    NA.DMap.CheckInstance()
end

local function stop()
    if not T.id then return end
    T.id = nil
    NA.DMap.CheckInstance()
    restoreLocator()
    NA.DMap.CheckInstance() -- inside a real dungeon: start the real position finder again
end

-- ---------------------------------------------------------------- the test window
local win, pick, miniBox, bigBox, keptMini, W_SetActive

local function bigShown() return WorldMapFrame and WorldMapFrame:IsShown() or false end

local function refreshWindow()
    if not win then return end
    pick.Refresh()
    miniBox.Refresh(); bigBox.Refresh()
    W_SetActive(miniBox, T.id ~= nil); W_SetActive(bigBox, T.id ~= nil)
end

local hooked
local function hookWorldMap()
    if hooked or not WorldMapFrame then return end
    hooked = true
    WorldMapFrame:HookScript("OnShow", function() NA.SafeCall(refreshWindow) end)
    WorldMapFrame:HookScript("OnHide", function() NA.SafeCall(refreshWindow) end)
end

local function build()
    local W = NA.Widgets
    local C, S = W.colors, W.size
    W_SetActive = W.SetActive
    win = CreateFrame("Frame", "RunbookMapTestWindow", UIParent)
    win:SetSize(300, 176)
    win:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -160)
    win:SetFrameStrata("FULLSCREEN_DIALOG"); win:SetFrameLevel(5) -- above the world map, under drop-down lists
    win:EnableMouse(true); win:SetMovable(true); win:SetClampedToScreen(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    W.Fill(win, C.frameBg)
    W.Outline(win, C.border)

    local title = W.Text(win, S.font + 1, C.gold)
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("Runbook - map test (local only)")

    local close = W.Button(win, "X", 22, 20, function() T.Close() end)
    close:SetPoint("TOPRIGHT", -8, -7)

    local items = { { key = 0, label = "- pick a dungeon -" } }
    for _, e in ipairs(list()) do items[#items + 1] = { key = e.id, label = e.label, pre = e.pre, name = e.shown, entry = e } end
    pick = W.Dropdown(win, items, function() return T.id or 0 end, function(key)
        if key == 0 then stop() else
            for _, it in ipairs(items) do if it.key == key then start(it.entry) end end
        end
        refreshWindow()
    end, 276, { perColumn = 999, maxRows = 10, colW = 300, preW = 52 })
    pick:SetPoint("TOPLEFT", 12, -38)

    miniBox = W.Checkbox(win, "See-through map", nil,
        function() return T.id ~= nil and db().dmapMiniShown end,
        function(v) if (db().dmapMiniShown and true or false) ~= v and Runbook_ToggleMiniOverlay then Runbook_ToggleMiniOverlay() end
            refreshWindow() end)
    miniBox:SetPoint("TOPLEFT", 12, -80)

    bigBox = W.Checkbox(win, "Dungeon map (big)", nil, bigShown,
        function(v) if bigShown() ~= v then ToggleWorldMap() end; hookWorldMap(); refreshWindow() end)
    bigBox:SetPoint("TOPLEFT", 12, -108)

    local note = W.Text(win, S.font - 1, C.textDim)
    note:SetPoint("TOPLEFT", 12, -140)
    note:SetPoint("RIGHT", -12, 0)
    note:SetText("The dot walks from boss to boss (3 s each).")
end

function T.Open()
    if not win then build() end
    hookWorldMap()
    if keptMini == nil then keptMini = db().dmapMiniShown and true or false end -- given back on close
    win:Show()
    refreshWindow()
end

function T.Close()
    -- the see-through map back as it was before the test (switched while still "inside", where the key works both ways)
    if keptMini ~= nil then
        if (db().dmapMiniShown and true or false) ~= keptMini then
            if T.id and Runbook_ToggleMiniOverlay then Runbook_ToggleMiniOverlay() else db().dmapMiniShown = keptMini end
        end
        keptMini = nil
    end
    if bigShown() then ToggleWorldMap() end
    stop()
    if win then win:Hide() end
end

SLASH_RUNBOOKMAPTEST1 = "/rbtest"
SlashCmdList.RUNBOOKMAPTEST = function()
    local ok, err = pcall(T.Open)
    if not ok then say("error: " .. tostring(err)) end
end
