-- Options page "Outdoor Maps": what the add-on adds to the maps outside dungeons (UI/FlightPins.lua).
local ADDON, NA = ...

NA.Options.AddPage("outdoor", "Outdoor Maps", function(parent)
    local W = NA.Widgets
    local st = W.Stack(parent)
    local refreshers = {}
    local function add(w) refreshers[#refreshers + 1] = w.Refresh; return w end

    st:Add(W.PageHeader(parent, "Outdoor Maps",
        "What the add-on shows on the zone maps outside dungeons."), "header")

    st:Add(W.Section(parent, "Flight paths"), "section")
    local other
    st:Add(add(W.Checkbox(parent, "Show flight paths",
        "Where the flight masters are: yours and the ones both factions use (gold). The game's own signs: blue Alliance, red Horde.",
        function() return NA.db.showFlightPaths ~= false end,
        function(v) NA.db.showFlightPaths = v; if other then W.SetActive(other, v) end; NA.Changed() end)), "row")
    other = st:Add(add(W.Checkbox(parent, "Also show the other faction's",
        "The flight paths of the other faction too (you can't use them), so you know where they are.",
        function() return NA.db.showFlightPathsOther == true end,
        function(v) NA.db.showFlightPathsOther = v; NA.Changed() end)), "sub")
    st:Add(W.Note(parent, "Point at a flight path to see its name and whose it is (Alliance, Horde or Neutral)."), "note")

    st:Add(W.Section(parent, "Map title"), "section")
    st:Add(add(W.Checkbox(parent, "Show zone level and dungeon name",
        "In the middle of the bar above the map: the level range of the zone (e.g. \"Level 15-27\"), or \"Dungeon: <name>\" / \"Raid: <name>\" on the dungeon map.",
        function() return NA.db.showMapTitle ~= false end,
        function(v) NA.db.showMapTitle = v; NA.Changed() end)), "row")
    local titleRow = st:Add(W.Row(parent, "Map title size"), "row")
    add(titleRow:SetControl(W.Slider(titleRow, 10, 32, 1, " px",
        function() return tonumber(NA.db.mapTitleSize) or 18 end,
        function(v) NA.db.mapTitleSize = v; NA.MapTitle.Refresh() end,
        nil, { majorEvery = 4 })))

    return function()
        for _, r in ipairs(refreshers) do r() end
        W.SetActive(other, NA.db.showFlightPaths ~= false)
    end
end)
