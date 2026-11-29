-- Options page "Dungeon Map": the map window shown inside dungeons and raids, and the
-- "you are here" dot (Maps/MapWindow.lua, Maps/Locator.lua).
local ADDON, NA = ...

NA.Options.AddPage("dungeonmap", "Dungeon Map", function(parent)
    local W = NA.Widgets
    local st = W.Stack(parent)
    local refreshers = {}
    local function add(w) refreshers[#refreshers + 1] = w.Refresh; return w end

    st:Add(W.PageHeader(parent, "Dungeon Map",
        "Inside a dungeon, the map key shows the dungeon: where you are (a dot in your class colour), the bosses, the stairs and the entrance."), "header")

    st:Add(W.Section(parent, "Map"), "section")
    st:Add(add(W.Checkbox(parent, "Show the dungeon map in the world map",
        "Inside a dungeon or raid, the map key opens the map of the dungeon instead of the outdoor map.",
        function() return NA.db.dmapAuto ~= false end,
        function(v) NA.db.dmapAuto = v; NA.Changed() end)), "row")

    st:Add(add(W.Checkbox(parent, "Show dungeon quests in boss tooltips",
        "Point at a boss on the dungeon map: the quests that need it (and whether they are in your log or done) are listed under its name.",
        function() return NA.db.dmapQuests ~= false end,
        function(v) NA.db.dmapQuests = v; NA.Changed() end)), "row")

    local bossRow = st:Add(W.Row(parent, "Boss mark size"), "row")
    add(bossRow:SetControl(W.Slider(bossRow, 16, 64, 1, " px",
        function() return tonumber(NA.db.dmapBossSize) or 30 end,
        function(v) NA.db.dmapBossSize = v; NA.DMap.Redraw() end,
        nil, { majorEvery = 8 })))

    local linkRow = st:Add(W.Row(parent, "Stairs mark size"), "row")
    add(linkRow:SetControl(W.Slider(linkRow, 16, 64, 1, " px",
        function() return tonumber(NA.db.dmapLinkSize) or 30 end,
        function(v) NA.db.dmapLinkSize = v; NA.DMap.Redraw() end,
        nil, { majorEvery = 8 })))

    st:Add(W.Section(parent, "You are here"), "section")
    st:Add(add(W.Checkbox(parent, "Show the dot",
        "Inside a dungeon the game gives no position, so the add-on measures it with the game's navigation (it briefly borrows the pin you are tracking and gives it back). Off: the map only shows the pictures.",
        function() return NA.db.dmapDot ~= false end,
        function(v) NA.db.dmapDot = v; NA.Changed() end)), "row")
    local sizeRow = st:Add(W.Row(parent, "Mark size"), "row")
    add(sizeRow:SetControl(W.Slider(sizeRow, 10, 60, 1, " px",
        function() return tonumber(NA.db.dmapDotSize) or 20 end,
        function(v) NA.db.dmapDotSize = v end,
        nil, { majorEvery = 10 })))
    local zoneRow = st:Add(W.Row(parent, "Mark size on outer maps"), "row")
    add(zoneRow:SetControl(W.Slider(zoneRow, 10, 60, 1, " px",
        function() return tonumber(NA.db.dmapZoneDotSize) or 16 end,
        function(v) NA.db.dmapZoneDotSize = v; NA.DMap.Redraw() end,
        nil, { majorEvery = 10 })))
    st:Add(W.Note(parent, "Needs a few seconds after you enter to find your place. Dungeons new in Forever have no known boss positions yet, so they show the map without the dot."), "note")

    return function()
        for _, r in ipairs(refreshers) do r() end
    end
end)
