-- Options page "Outdoor Maps": what the add-on adds to the maps outside dungeons (UI/FlightPins.lua, UI/EntrancePins.lua).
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

    st:Add(W.Section(parent, "Dungeons and raids"), "section")
    st:Add(add(W.Checkbox(parent, "Show dungeon and raid entrances",
        "Where each entrance is, with the game's classic signs: the blue swirl for a dungeon, the green one for a raid.",
        function() return NA.db.showEntrances ~= false end,
        function(v) NA.db.showEntrances = v; NA.Changed() end)), "row")
    local entRow = st:Add(W.Row(parent, "Entrance size"), "row")
    add(entRow:SetControl(W.Slider(entRow, 24, 40, 1, " px",
        function() return tonumber(NA.db.entranceSize) or 28 end,
        function(v) NA.db.entranceSize = v; NA.EntrancePins.Refresh() end,
        nil, { majorEvery = 4 })))
    st:Add(W.Note(parent, "Point at an entrance to see its name."), "note")

    st:Add(W.Section(parent, "Map title"), "section")
    st:Add(add(W.Checkbox(parent, "Show zone level",
        "In the middle of the bar above the map: the level range of the zone (e.g. \"Level 15-27\").",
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
