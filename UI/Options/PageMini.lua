-- Options page "See-through Map": the small see-through dungeon map (Maps/MiniOverlay.lua) and its key.
local ADDON, NA = ...

local COMBAT = {
    { key = "always", label = "Always show" },
    { key = "hide", label = "Hide in a fight" },
    { key = "only", label = "Only in a fight" },
}

NA.Options.AddPage("seethrough", "See-through Map", function(parent)
    local W = NA.Widgets
    local st = W.Stack(parent)
    local refreshers = {}
    local function add(w) refreshers[#refreshers + 1] = w.Refresh; return w end
    local function changed() NA.MiniOverlay.Redraw() end

    st:Add(W.PageHeader(parent, "See-through Map",
        "The level you are on, small and see-through: only the cave is drawn, so you can walk with the map in view. Clicks go through it."), "header")

    st:Add(W.Section(parent, "Key"), "section")
    local keyRow = st:Add(W.Row(parent, "Show / hide"), "row")
    add(keyRow:SetControl(W.KeyBinder(keyRow, "RUNBOOK_MINIOVERLAY")))
    st:Add(W.Note(parent, "Press \"Set key\", then the key you want. It is also saved in the game's Key Bindings (AddOns > Runbook)."), "note")

    st:Add(W.Section(parent, "When it shows"), "section")
    st:Add(add(W.Checkbox(parent, "Open by itself in a dungeon",
        "When you enter a dungeon or raid the map opens without pressing the key.",
        function() return NA.db.dmapMiniAuto == true end,
        function(v) NA.db.dmapMiniAuto = v end)), "row")
    local combatRow = st:Add(W.Row(parent, "In a fight"), "row")
    add(combatRow:SetControl(W.Dropdown(combatRow, COMBAT,
        function() return NA.db.dmapMiniCombat or "always" end,
        function(v) NA.db.dmapMiniCombat = v; changed() end)))
    st:Add(add(W.Checkbox(parent, "Come back after the fight",
        "With \"Hide in a fight\": the map shows again by itself when the fight ends. Off: it stays hidden until you press the key.",
        function() return NA.db.dmapMiniAfterCombat ~= false end,
        function(v) NA.db.dmapMiniAfterCombat = v end)), "sub")

    st:Add(W.Section(parent, "Look"), "section")
    local sizeRow = st:Add(W.Row(parent, "Size"), "row")
    add(sizeRow:SetControl(W.Slider(sizeRow, 150, 1000, 10, " px",
        function() return tonumber(NA.db.dmapMiniSize) or 300 end,
        function(v) NA.db.dmapMiniSize = v; changed() end,
        nil, { majorEvery = 100 })))
    local alphaRow = st:Add(W.Row(parent, "Map visibility"), "row")
    add(alphaRow:SetControl(W.Slider(alphaRow, 5, 100, 5, "%",
        function() return tonumber(NA.db.dmapMiniAlpha) or 20 end,
        function(v) NA.db.dmapMiniAlpha = v; changed() end,
        nil, { majorEvery = 10 })))
    local dotRow = st:Add(W.Row(parent, "Dot size"), "row")
    add(dotRow:SetControl(W.Slider(dotRow, 8, 40, 1, " px",
        function() return tonumber(NA.db.dmapMiniDotSize) or 14 end,
        function(v) NA.db.dmapMiniDotSize = v end,
        nil, { majorEvery = 8 })))
    local bossRow = st:Add(W.Row(parent, "Boss mark size"), "row")
    add(bossRow:SetControl(W.Slider(bossRow, 8, 48, 1, " px",
        function() return tonumber(NA.db.dmapMiniBossSize) or 18 end,
        function(v) NA.db.dmapMiniBossSize = v; changed() end,
        nil, { majorEvery = 8 })))
    local qobjRow = st:Add(W.Row(parent, "Quest object mark size"), "row")
    add(qobjRow:SetControl(W.Slider(qobjRow, 8, 48, 1, " px",
        function() return tonumber(NA.db.dmapMiniQObjSize) or 14 end,
        function(v) NA.db.dmapMiniQObjSize = v end,
        nil, { majorEvery = 8 })))
    st:Add(W.Note(parent, "Size: the longer side of the map. Visibility: how much the map covers what is behind it. Your dot always stays clear."), "note")

    st:Add(W.Section(parent, "Rotation"), "section")
    local rotRow = st:Add(W.Row(parent, "Turn this level"), "row")
    add(rotRow:SetControl(W.Slider(rotRow, 0, 355, 5, "\194\176",
        function() return NA.MiniOverlay.GetAngle() end,
        function(v) NA.MiniOverlay.SetAngle(v) end,
        nil, { majorEvery = 45 })))
    local rotNote = st:Add(W.Note(parent, ""), "note")
    -- which level the slider turns (the one you are on now)
    refreshers[#refreshers + 1] = function()
        local lv, name, canTurn = NA.MiniOverlay.CurrentLevel()
        if not lv then
            rotNote.text:SetText("Each level keeps its own angle. Enter a dungeon to turn the level you are on.")
        elseif not canTurn then
            rotNote.text:SetText("Now: " .. name .. " - this map can't be turned yet (it has no Blizzard map in the add-on).")
        else
            rotNote.text:SetText("Now: " .. name .. ". Each level keeps its own angle; the others are not changed.")
        end
    end

    st:Add(W.Section(parent, "Position"), "section")
    st:Add(add(W.Checkbox(parent, "Lock position",
        "The map can't be moved, not even with Shift.",
        function() return NA.db.dmapMiniLock == true end,
        function(v) NA.db.dmapMiniLock = v end)), "row")
    local posRow = st:Add(W.Row(parent, "Starting place"), "row")
    posRow:SetControl(W.ControlButton(posRow, "Reset", function() NA.MiniOverlay.ResetPosition() end))
    st:Add(W.Note(parent, "To move it: hold Shift and drag it with the mouse."), "note")

    return function()
        for _, r in ipairs(refreshers) do r() end
    end
end)
