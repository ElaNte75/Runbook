-- Options page "Quest Marking": which dungeon-quest givers get a mark, how it looks and how big
-- (Data/Index.lua, UI/WorldMapPins.lua, UI/MinimapPins.lua, UI/NameplateMarks.lua).
local ADDON, NA = ...

local MODES = {
    { key = "now", label = "Can take now" },
    { key = "faction", label = "All, my faction" },
    { key = "all", label = "All, both factions" },
}

NA.Options.AddPage("marking", "Quest Marking", function(parent)
    local W = NA.Widgets
    local st = W.Stack(parent)
    local refreshers = {}
    local function add(w) refreshers[#refreshers + 1] = w.Refresh; return w end

    st:Add(W.PageHeader(parent, "Quest Marking",
        "Our mark on the NPCs that give quests done inside a dungeon: world map, minimap and next to their name."), "header")

    st:Add(W.Section(parent, "Show"), "section")
    local row = st:Add(W.Row(parent, "Givers to show"), "row")
    add(row:SetControl(W.Dropdown(row, MODES,
        function() return NA.Index.Mode() end,
        function(key) NA.db.showMode = key; NA.Index.SettingChanged() end)))
    st:Add(W.Note(parent, "Can take now: only givers with a dungeon quest you can take right now (level, faction, class, earlier quests)."), "note")
    st:Add(W.Note(parent, "All, my faction: every giver of your faction; the ones with nothing for you now are greyed (the tooltip says why)."), "note")
    st:Add(W.Note(parent, "All, both factions: the same, with the other faction's givers and quests too (greyed)."), "note")

    -- two independent choices, both stored the other way round (showAllNpcNames / showFriendlyPlates = for all
    -- friendly NPCs), so earlier choices are kept. A nameplate always carries the name, so with nameplates for
    -- all the names choice has nothing to do and is greyed.
    local allNames
    st:Add(add(W.Checkbox(parent, "Show nameplates only for dungeon quest givers",
        "On: only the friendly NPCs who give a dungeon quest show their nameplate, with our mark next to it. Off: every friendly NPC shows its nameplate as the game draws it; the givers still get our mark.",
        function() return NA.db.showFriendlyPlates ~= true end,
        function(v) NA.db.showFriendlyPlates = not v; if allNames then W.SetActive(allNames, v) end; NA.Changed() end)), "row")
    allNames = st:Add(add(W.Checkbox(parent, "Show names only for dungeon quest givers",
        "On: the other friendly NPCs show no name. Off: they show just their name (no nameplate, no mark). Greyed while every friendly NPC shows its nameplate, which already carries the name.",
        function() return NA.db.showAllNpcNames ~= true end,
        function(v) NA.db.showAllNpcNames = not v; NA.Changed() end)), "row")
    st:Add(add(W.Checkbox(parent, "Group nearby givers on the world map",
        "Givers standing close together share one mark. Point at it to see how many dungeon quests are there, and which.",
        function() return NA.db.groupNearby ~= false end,
        function(v) NA.db.groupNearby = v; NA.Changed() end)), "row")

    st:Add(W.Section(parent, "Look"), "section")
    local iconRow = st:Add(W.Row(parent, "Icon"), "row")
    add(iconRow:SetControl(W.Dropdown(iconRow, NA.ICONS,
        function() return NA.db.iconStyle end,
        function(key) NA.db.iconStyle = key; NA.Changed() end)))
    local function sizeRow(label, key)
        local r = st:Add(W.Row(parent, label), "row")
        add(r:SetControl(W.Slider(r, NA.SIZE_MIN, NA.SIZE_MAX, 1, " px",
            function() return tonumber(NA.db[key]) or 20 end,
            function(v) NA.db[key] = v; NA.Changed() end,
            nil, { majorEvery = 12 })))
    end
    sizeRow("Minimap size", "sizeMinimap")
    sizeRow("Next to name", "sizeNameplate")
    sizeRow("World map size", "sizeWorldMap")
    st:Add(W.Note(parent, "The mark shows on the minimap, next to the NPC's name and on the world map. Changes show at once."), "note")

    st:Add(W.Section(parent, "Quest data"), "section")
    local status = st:Add(W.Note(parent, ""), "note")

    return function()
        for _, r in ipairs(refreshers) do r() end
        W.SetActive(allNames, NA.db.showFriendlyPlates ~= true)
        local s = NA.Index.Status()
        if s == "ready" then
            status.text:SetText("The add-on's own quest data is in use (made " .. tostring(NA.Index.Made()) .. ").")
        elseif s == "making" then
            status.text:SetText("Copying the quest data, a moment...")
        else
            status.text:SetText("No quest data: nothing can be marked.")
        end
    end
end)
