-- Options UI: choose a key for one of our key bindings (Bindings.xml) from our own window.
-- "Set key" -> press a key (with Shift / Ctrl / Alt if you like); Esc cancels. The key is written into the
-- game's own Key Bindings (so it shows there too). A key that already does something else asks first.
-- The game does not allow changing keys during a fight.
local ADDON, NA = ...

local W = NA.Widgets
local C, S = W.colors, W.size

local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true }
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function combo(key)
    local s = ""
    if IsAltKeyDown() then s = s .. "ALT-" end
    if IsControlKeyDown() then s = s .. "CTRL-" end
    if IsShiftKeyDown() then s = s .. "SHIFT-" end
    return s .. key
end

local function keyText(key)
    if not key or key == "" then return "Not set" end
    return (GetBindingText and GetBindingText(key)) or key
end

local function say(msg) UIErrorsFrame:AddMessage("Dungeon Copilot: " .. msg, 1, 0.82, 0.2) end

-- write the key for the command (and take the command's old keys away); save into the game's key set
local function bind(command, key)
    if InCombatLockdown() then say("keys can't be changed during a fight."); return false end
    local k1, k2 = GetBindingKey(command)
    if k1 then SetBinding(k1) end
    if k2 then SetBinding(k2) end
    if key then SetBinding(key, command) end
    SaveBindings(GetCurrentBindingSet())
    return true
end

StaticPopupDialogs["DUNGEONCOPILOT_REBIND"] = {
    text = "%s already does: %s\n\nUse it for this instead?",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data) if data and bind(data.command, data.key) and data.done then data.done() end end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- the frame that waits for the key (one, shared)
local catcher
local function capture(command, done)
    if InCombatLockdown() then say("keys can't be changed during a fight."); return end
    if not catcher then
        catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("FULLSCREEN_DIALOG")
        catcher:EnableKeyboard(true)
        if catcher.SetPropagateKeyboardInput then catcher:SetPropagateKeyboardInput(false) end
        catcher.bg = catcher:CreateTexture(nil, "BACKGROUND")
        catcher.bg:SetAllPoints()
        catcher.bg:SetColorTexture(0, 0, 0, 0.45)
        catcher.text = catcher:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        catcher.text:SetPoint("CENTER")
        catcher.text:SetText("Press the key you want (with Shift / Ctrl / Alt if you like)\nEsc: cancel")
        catcher:RegisterForClicks("AnyUp")
        catcher:Hide()
    end
    local function finish(key)
        catcher:Hide()
        if not key then return end
        local old = GetBindingAction(key)
        if old and old ~= "" and old ~= command then
            local name = _G["BINDING_NAME_" .. old] or old
            StaticPopup_Show("DUNGEONCOPILOT_REBIND", keyText(key), name, { command = command, key = key, done = done })
            return
        end
        if bind(command, key) and done then done() end
    end
    catcher:SetScript("OnKeyDown", function(_, key)
        if MODIFIERS[key] then return end
        if key == "ESCAPE" then finish(nil) else finish(combo(key)) end
    end)
    catcher:SetScript("OnMouseDown", function(_, button)
        if MOUSE[button] then finish(combo(MOUSE[button])) end
    end)
    catcher:SetScript("OnMouseWheel", function(_, d) finish(combo(d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")) end)
    catcher:Show()
end

-- control for a Row: the key now + "Set key" + "Clear". ctl.Refresh() re-reads.
function W.KeyBinder(parent, command)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(S.controlW + 80, S.controlH)
    local text = W.Text(f, S.font, C.gold)
    local set = W.Button(f, "Set key", 80, S.controlH, nil)
    local clear = W.Button(f, "Clear", 60, S.controlH, nil)
    set:SetPoint("LEFT", 0, 0)
    clear:SetPoint("LEFT", set, "RIGHT", 6, 0)
    text:SetPoint("LEFT", clear, "RIGHT", 10, 0)
    function f.Refresh() text:SetText(keyText((GetBindingKey(command)))) end
    set:SetScript("OnClick", function() capture(command, f.Refresh) end)
    clear:SetScript("OnClick", function() if bind(command, nil) then f.Refresh() end end)
    f.Refresh()
    return f
end
