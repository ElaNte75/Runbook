-- Options page "General": the options window itself (colour theme, how it behaves, its size)
-- and the add-on's own minimap button. The marks are on the Quest Marking page.
local ADDON, NA = ...

NA.Options.AddPage("general", "General", function(parent)
    local W = NA.Widgets
    local st = W.Stack(parent)
    local refreshers = {}
    local function add(w) refreshers[#refreshers + 1] = w.Refresh; return w end

    st:Add(W.PageHeader(parent, "General", "How this window looks and behaves, and the minimap button."), "header")

    -- colour theme
    st:Add(W.Section(parent, "Look"), "section")
    local themeRow = st:Add(W.Row(parent, "Colour theme"), "row")
    add(themeRow:SetControl(W.Dropdown(themeRow, NA.Theme.PRESETS,
        function() return NA.Theme.Current().key end,
        function(key) NA.Theme.Set(key) end)))
    st:Add(W.Note(parent, "Colours of this window only. The marks and their tooltips keep their own colours."), "note")

    -- window
    st:Add(W.Section(parent, "Window"), "section")
    local reopen
    st:Add(add(W.Checkbox(parent, "Hide this window during combat",
        "The window closes when a fight starts.",
        function() return NA.db.hideInCombat ~= false end,
        function(v) NA.db.hideInCombat = v; if reopen then W.SetActive(reopen, v) end end)), "row")
    reopen = st:Add(add(W.Checkbox(parent, "Open it again after combat",
        "Only if the window was open when the fight started. Off: it stays closed until you open it again.",
        function() return NA.db.reopenAfterCombat == true end,
        function(v) NA.db.reopenAfterCombat = v end)), "sub")
    st:Add(add(W.Checkbox(parent, "Lock the window position",
        "The window can't be dragged by its title bar, so it doesn't move by accident.",
        function() return NA.db.lockWindow == true end,
        function(v) NA.db.lockWindow = v end)), "row")
    local resetRow = st:Add(W.Row(parent, "Position"), "row")
    resetRow:SetControl(W.ControlButton(resetRow, "Reset position", function() NA.Options.ResetPosition() end))
    local scaleRow = st:Add(W.Row(parent, "Window scale"), "row")
    add(scaleRow:SetControl(W.Slider(scaleRow, 70, 130, 5, "%",
        function() return NA.db.optionsScale or 100 end,
        function(v) NA.db.optionsScale = v end,
        function() NA.Options.ApplyScale(); NA.Options.RestorePosition() end, -- on letting go: no jump under the mouse
        { majorEvery = 30 })))

    -- minimap button
    st:Add(W.Section(parent, "Minimap"), "section")
    st:Add(add(W.Checkbox(parent, "Show the minimap button",
        "The add-on is always in the game's add-on menu next to the minimap. Tick this to also have its own button on the edge of the minimap (click: open these options, drag: move it).",
        function() return NA.db.minimapButton == true end,
        function(v) NA.db.minimapButton = v; NA.MinimapButton.Update() end)), "row")

    -- shared map data (Share/)
    st:Add(W.Section(parent, "Help improve the maps"), "section")
    st:Add(add(W.Checkbox(parent, "Share what you see in dungeons",
        "In the background, the add-on passes on to other players of it where bosses stand, the quest objects you use and the corridors you walk (no names, nothing about you), so the dungeon maps get more exact in future versions. Nothing changes in what you see.",
        function() return NA.db.shareData ~= false end,
        function(v) NA.db.shareData = v end)), "row")

    return function()
        for _, r in ipairs(refreshers) do r() end
        W.SetActive(reopen, NA.db.hideInCombat ~= false)
    end
end)
