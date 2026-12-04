-- Options page "Combat": "In combat" (threat numbers, nameplates; UI/ThreatPlates.lua) and
-- "Out of combat" (empty for now: room for later ideas, e.g. checking your buffs).
-- Every option has its explanation under it in small grey text (desc), as tall as the text needs.
local ADDON, NA = ...

NA.Options.AddPage("combat", "Combat", function(parent)
    local W = NA.Widgets
    local st = W.Stack(parent)
    local refreshers = {}
    local function add(w) refreshers[#refreshers + 1] = w.Refresh; return w end
    local threatParts = {} -- greyed while the threat numbers are off

    local function desc(text, indent)
        local f = W.Note(parent, text)
        local w = (parent:GetWidth() or 0) > 50 and parent:GetWidth() or 440
        f.text:SetWidth(w - (indent or 0))
        f.text:ClearAllPoints()
        f.text:SetPoint("TOPLEFT", indent or 0, 0)
        f:SetHeight(math.ceil(f.text:GetStringHeight() or 12) + 8)
        return st:Add(f, "note")
    end

    -- ===== In combat =====
    st:Add(W.PageHeader(parent, "In combat",
        "What the add-on shows while you fight."), "header")

    st:Add(W.Section(parent, "Threat"), "section")
    local function setThreatParts(on)
        for _, p in ipairs(threatParts) do W.SetActive(p, on) end
    end
    local tip = "Above the name of every enemy NPC in the fight: how much of its attention (threat) is on you, in %."
    st:Add(add(W.Checkbox(parent, "Show my threat on enemy NPCs", tip,
        function() return NA.db.showThreat == true end,
        function(v) NA.db.showThreat = v; setThreatParts(v); NA.Changed() end)), "row")
    desc(tip .. " Turning this on also turns on the game's nameplates of enemy NPCs (the numbers need them); "
        .. "turning it off puts your own setting back. The game allows that only outside a fight: in a fight, it happens when the fight ends.")

    local roleRow = st:Add(W.Row(parent, "My role"), "sub")
    add(roleRow:SetControl(W.Dropdown(roleRow, {
            { key = "auto", label = "Automatic" },
            { key = "tank", label = "Tank" },
            { key = "dps", label = "Damage or healer" },
        },
        function() return NA.db.threatRole or "auto" end,
        function(v) NA.db.threatRole = v; NA.Changed() end)))
    threatParts[#threatParts + 1] = roleRow
    threatParts[#threatParts + 1] = desc("The colours of the numbers. Damage or healer: green = safe, yellow = close to pulling it, "
        .. "red = it is attacking you. Tank: the other way round - green = it is on you, yellow = you are losing it, red = you lost it. "
        .. "Automatic: the role you picked for the group (group finder / role check); with none, your stance tells it: "
        .. "warrior in Defensive Stance, druid in Bear Form, paladin with Righteous Fury = tank.", 0)

    threatParts[#threatParts + 1] = st:Add(add(W.Checkbox(parent, "Hide when I'm not in a group",
        "The numbers show only in a party or raid.",
        function() return NA.db.threatSoloHide == true end,
        function(v) NA.db.threatSoloHide = v; NA.Changed() end)), "sub")
    threatParts[#threatParts + 1] = desc("Playing alone every enemy is on you anyway, so the numbers tell you nothing new: "
        .. "with this on they show only when you are in a party or raid.", 0)

    threatParts[#threatParts + 1] = desc("Good to know: in a fight the game shows add-ons the exact threat only of your target. "
        .. "Your target gets all the colours; the other NPCs show their number with two colours only (on you / not on you).", 0)

    st:Add(W.Section(parent, "Nameplates"), "section")
    local stackTip = "When NPCs stand close, their nameplates move one above the other instead of piling on the same spot."
    st:Add(add(W.Checkbox(parent, "Keep nameplates from covering each other", stackTip,
        function() return NA.db.stackPlates == true end,
        function(v) NA.db.stackPlates = v; NA.Changed() end)), "row")
    desc(stackTip .. " So every name and number can be read. This is the game's own \"stacking nameplates\" setting, "
        .. "for all nameplates of the game; turning it off puts your own setting back (in a fight, when the fight ends).")

    -- ===== Out of combat (nothing yet) =====
    st:Add(W.PageHeader(parent, "Out of combat",
        "What the add-on shows when you are not fighting."), "section")

    return function()
        for _, r in ipairs(refreshers) do r() end
        setThreatParts(NA.db.showThreat == true)
    end
end)
