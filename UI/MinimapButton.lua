-- UI: the add-on's button on the edge of the minimap (click: open / close the options window,
-- drag: move it around the minimap). The add-on is always in the game's add-on menu next to the
-- minimap, so this button is OFF by default; the General options page shows it.
-- It wears the add-on's own icon (Media/Icons/DungeonCopilot.tga: round, with its own rim, so no extra border).
-- Settings: minimapButton (false), minimapButtonAngle (degrees, nil = default).
local ADDON, NA = ...

local MB = {}
NA.MinimapButton = MB

local DEFAULT_ANGLE = 225 -- degrees: lower left of the minimap

local button

function MB.IsOn() return NA.db and NA.db.minimapButton == true end

-- puts the button on the edge of the minimap, at its saved angle
local function place()
    if not button or not Minimap then return end
    local angle = math.rad((NA.db and NA.db.minimapButtonAngle) or DEFAULT_ANGLE)
    local x, y = math.cos(angle), math.sin(angle)
    local half = (Minimap:GetWidth() or 140) / 2 + 5
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then -- a square minimap: the edge is the square, not the circle
        local s = math.max(math.abs(x), math.abs(y))
        x, y = x / s, y / s
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * half, y * half)
end

local function showTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:AddLine(NA.title, 1, 0.82, 0)
    GameTooltip:AddLine("Click: open or close the options.", 1, 1, 1, true)
    GameTooltip:AddLine("Drag: move this button around the minimap.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
end

local function create()
    if button or not Minimap then return end
    button = CreateFrame("Button", "NewAddonDQGMinimapButton", Minimap)
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")

    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(30, 30)
    button.icon:SetPoint("CENTER", 0, 0)
    button.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Icons\\DungeonCopilot")

    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    button:SetScript("OnClick", function() if NA.Options then NA.Options.Toggle() end end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- dragging: the button follows the mouse around the minimap (only its angle is kept)
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            if not (mx and my and cx and cy and scale and scale ~= 0) then return end
            NA.db.minimapButtonAngle = math.deg((math.atan2 or math.atan)(cy / scale - my, cx / scale - mx)) % 360
            place()
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
end

-- shows or hides the button as the setting says (and gives it the chosen mark)
function MB.Update()
    if not MB.IsOn() then
        if button then button:Hide() end
        return
    end
    create()
    if not button then return end
    place()
    button:Show()
end

NA.OnInit(function()
    MB.Update()
    NA.OnChange(MB.Update) -- another mark picked
end)
