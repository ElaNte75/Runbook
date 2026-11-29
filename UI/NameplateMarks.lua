-- UI: our mark on the left of the NAME of an NPC that gives a dungeon quest (the game's nameplate),
-- with a clear gap between them. The game's own "!" over the head stays: the game draws it.
-- The marks need the game's nameplates for friendly NPCs, so the add-on turns them on
-- (setting "nameplateShowFriendlyNPCs"; only outside combat) while it runs, and puts your own
-- setting back when you log out / reload. With "Show the game's nameplates of friendly NPCs" off,
-- every friendly NPC's plate is invisible except the givers' (game plate + our mark); the others nothing, unless
-- "Show the names of all friendly NPCs" (showAllNpcNames) is on - then just their name.
-- "now" mode: only givers with a dungeon quest you can take now; "all": the others greyed.
local ADDON, NA = ...

local NM = {}
NA.NameplateMarks = NM

local GAP = 10 -- px between the mark and the name

local get = (C_CVar and C_CVar.GetCVar) or GetCVar
local set = (C_CVar and C_CVar.SetCVar) or SetCVar

local marks = {} -- [plate] = texture holder

local function plateOf(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or not plate then return nil end
    if plate.IsForbidden and plate:IsForbidden() then return nil end
    return plate
end

local function npcIdOf(unit)
    local guid = UnitGUID(unit)
    if type(guid) ~= "string" or (type(issecretvalue) == "function" and issecretvalue(guid)) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" then return tonumber(id) end
end

local function markOf(plate)
    local m = marks[plate]
    if m then return m end
    local f = CreateFrame("Frame", nil, plate)
    f:SetFrameLevel((plate:GetFrameLevel() or 1) + 10)
    f.icon = f:CreateTexture(nil, "OVERLAY", nil, 7)
    f.icon:SetAllPoints()
    -- the NPC's name, when the game's plate is invisible (the game's own nameplate letters when it has them)
    f.name = f:CreateFontString(nil, "OVERLAY", _G.SystemFont_NamePlate and "SystemFont_NamePlate" or "GameFontNormal")
    f.name:Hide()
    f:Hide()
    marks[plate] = f
    return f
end

local function nameOnly() return not (NA.db and NA.db.showFriendlyPlates == true) end
local function friendlyNpcUnit(unit) return unit and not UnitIsPlayer(unit) and not UnitCanAttack("player", unit) end

-- the game keeps a plate alive for the NPC (needed for the mark) but in name-only mode its drawing is invisible
local hiddenFrames, hooked = {}, {}
local function applyPlateMode(plate, unit, giver)
    local uf = plate.UnitFrame
    if not uf then return end
    -- only the plates of friendly NPCs (never enemies or players); a dungeon-quest giver always keeps the game's plate
    if nameOnly() and friendlyNpcUnit(unit) and not giver then
        if not hooked[uf] and uf.SetAlpha then
            hooked[uf] = true
            hooksecurefunc(uf, "SetAlpha", function(self, a)
                if nameOnly() and hiddenFrames[self] and a ~= 0 then self:SetAlpha(0) end
            end)
        end
        hiddenFrames[uf] = true
        uf:SetAlpha(0)
    elseif hiddenFrames[uf] then
        hiddenFrames[uf] = nil
        uf:SetAlpha(1)
    end
end

local function hide(plate)
    local m = plate and marks[plate]
    if m then
        m:Hide()
        if m.name then m.name:Hide() end
    end
end

-- where the mark stands (like QuestSift's quest-mob mark): on the left of the health bar, at its
-- height (the level number sits on its right); no bar shown = on the left of the name, at its height.
-- Elite / rare NPCs have the game's dragon on the left of the bar: the mark leaves room for it.
-- (The game forbids add-ons to MEASURE a nameplate's parts - tried: error + taint - so the room
-- for the dragon comes from the NPC's kind, which the game tells freely.)
local BAR_GAP = 3       -- px between the mark and the bar
local DRAGON_ROOM = 22  -- elite / rare: room for the dragon

local function shown(f)
    return f and f.IsVisible and f:IsVisible() and (f.GetAlpha == nil or f:GetAlpha() > 0)
end

local function place(m, plate, unit, giver)
    local uf = plate.UnitFrame
    local bar = uf and (uf.healthBar or (uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar))
    m:ClearAllPoints()
    if nameOnly() and friendlyNpcUnit(unit) and not giver then
        -- our own name text, centred where the plate's name would be; the mark stands on its left
        m.name:ClearAllPoints()
        m.name:SetPoint("CENTER", plate, "CENTER", 0, 0)
        m.name:SetText(UnitName(unit) or "")
        local r, g, b = 0.4, 1, 0.4
        if UnitSelectionColor then r, g, b = UnitSelectionColor(unit) end
        m.name:SetTextColor(r or 0.4, g or 1, b or 0.4)
        m.name:Show()
        local w = m.name:GetStringWidth() or 0
        m:SetPoint("RIGHT", plate, "CENTER", -(w / 2) - GAP, 0)
        return
    elseif m.name then
        m.name:Hide()
    end
    if shown(bar) then
        local ok, kind = pcall(UnitClassification, unit)
        local special = ok and (kind == "elite" or kind == "rare" or kind == "rareelite" or kind == "worldboss")
        m:SetPoint("RIGHT", bar, "LEFT", (special and -DRAGON_ROOM or 0) - BAR_GAP, 0)
        return
    end
    local name = uf and (uf.name or uf.Name)
    if shown(name) and (name:GetText() or "") ~= "" then
        -- the name's text can be narrower than its box: stand next to the text itself
        local w = name:GetStringWidth() or 0
        m:SetPoint("RIGHT", name, "CENTER", -(w / 2) - GAP, 0)
        return
    end
    m:SetPoint("RIGHT", uf or plate, "LEFT", -BAR_GAP, 0)
end

function NM.Update(unit)
    if not (unit and UnitExists(unit)) then return end
    local plate = plateOf(unit)
    if not plate then return end
    local IX = NA.Index
    local key = IX.Ready() and IX.NpcGiver(npcIdOf(unit))
    local rows = key and IX.GiverRows(key)
    local giver = rows and #rows > 0
    applyPlateMode(plate, unit, giver)
    -- not a giver: nothing of ours, except (when wanted) the name of a friendly NPC whose plate we keep invisible
    local otherName = nameOnly() and friendlyNpcUnit(unit) and NA.db.showAllNpcNames == true
    if not giver and not otherName then hide(plate); return end
    local m = markOf(plate)
    local size = NA.Size("nameplate") -- picture and size from the options
    m:SetSize(size, size)
    if giver then
        NA.SetIcon(m.icon)
        local any = rows[1].ok
        m.icon:SetDesaturated(not any)
        m.icon:SetAlpha(any and 1 or 0.7)
        m.icon:Show()
    else
        m.icon:Hide()
    end
    place(m, plate, unit, giver)
    m:Show()
end

function NM.RefreshAll()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return end
    for _, plate in ipairs(plates) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit then NA.SafeCall(NM.Update, unit) else hide(plate) end
    end
end

-- turn the game's friendly-NPC nameplates on (they are what our mark stands next to); your own
-- value is kept (friendlyPlatesBefore) and put back when you log out or reload
local CVAR = "nameplateShowFriendlyNPCs"
local function ensureCVar()
    if not (get and set) or InCombatLockdown() then return end
    local v = get(CVAR)
    if v ~= "1" then
        if NA.db and NA.db.friendlyPlatesBefore == nil then NA.db.friendlyPlatesBefore = v end
        pcall(set, CVAR, "1")
    end
end

local function restoreCVar()
    local before = NA.db and NA.db.friendlyPlatesBefore
    if not (get and set) or before == nil then return end
    if get(CVAR) == "1" then pcall(set, CVAR, before) end
end

NA.OnInit(function()
    ensureCVar()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event, unit)
        if event == "NAME_PLATE_UNIT_ADDED" then
            local ok, err = NA.SafeCall(NM.Update, unit)
            if not ok then NA.LogError(err) end
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            hide(plateOf(unit))
        elseif event == "PLAYER_LOGOUT" then
            restoreCVar()
        else
            NA.SafeCall(ensureCVar)
        end
    end)
    NA.Index.OnReady(NM.RefreshAll)
    NA.OnChange(NM.RefreshAll)
end)
