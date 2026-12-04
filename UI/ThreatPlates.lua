-- UI: your threat on every enemy NPC of the fight, above its name on the game's nameplate
-- (option "Show my threat on enemy NPCs", page Combat). Damage / healer: green = safe, yellow = close to
-- pulling it, orange = it is on you but about to turn, red = it is attacking you. Tank: turned
-- around (green = on you, yellow = you are losing it, red = you lost it). Role "auto": the group role,
-- else the stance (Defensive Stance / Bear Form / Righteous Fury). "Hide when I'm not in a group".
-- Also here: "Keep nameplates from covering each other" = the game's setting nameplateMotion 1.
-- In a fight the game hides the numbers of every NPC but your target from add-ons (secret values):
-- those show the number as it is and only two colours (on you / not on you), see TP.Update.
-- The numbers need the game's nameplates of enemies, so turning the option on turns them on
-- (setting "nameplateShowEnemies"; only outside combat); turning it off puts your own value back.
local ADDON, NA = ...

local TP = {}
NA.ThreatPlates = TP

local get = (C_CVar and C_CVar.GetCVar) or GetCVar
local set = (C_CVar and C_CVar.SetCVar) or SetCVar
local CVAR = "nameplateShowEnemies"

local GREEN, YELLOW, ORANGE, RED = { 0.3, 1, 0.3 }, { 1, 0.9, 0.2 }, { 1, 0.55, 0.1 }, { 1, 0.2, 0.2 }
-- by the game's threat status: 0 not on you, low / 1 not on you, you are above the one it hits /
-- 2 on you, someone else is above you / 3 on you, safely
local COLORS = {
    dps  = { [0] = GREEN, [1] = YELLOW, [2] = ORANGE, [3] = RED },
    tank = { [0] = RED, [1] = RED, [2] = YELLOW, [3] = GREEN },
}
-- tank stances: warrior Defensive Stance (form 18), druid Bear / Dire Bear Form (5, 8), paladin Righteous Fury
local RIGHTEOUS_FURY = 25780
local function hasAura(spellId)
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        return C_UnitAuras.GetPlayerAuraBySpellID(spellId) ~= nil
    end
    for i = 1, 40 do
        local name, _, _, _, _, _, _, _, _, id = UnitBuff("player", i)
        if not name then return false end
        if id == spellId then return true end
    end
    return false
end

local function autoTank()
    local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
    if role == "TANK" then return true end
    if role == "DAMAGER" or role == "HEALER" then return false end
    local _, class = UnitClass("player")
    local form = GetShapeshiftFormID and GetShapeshiftFormID()
    if class == "WARRIOR" then return form == 18 end
    if class == "DRUID" then return form == 5 or form == 8 end
    if class == "PALADIN" then return hasAura(RIGHTEOUS_FURY) end
    return false
end

local function tank()
    local r = NA.db and NA.db.threatRole or "auto"
    if r == "tank" then return true end
    if r == "dps" then return false end
    local ok, v = pcall(autoTank)
    return ok and v == true
end
local function colors() return tank() and COLORS.tank or COLORS.dps end

local texts = {} -- [plate] = font string


local function on() return NA.db and NA.db.showThreat == true end

local function secret(v) return type(issecretvalue) == "function" and issecretvalue(v) end

local function plateOf(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or not plate then return nil end
    if plate.IsForbidden and plate:IsForbidden() then return nil end
    return plate
end

local function textOf(plate)
    local t = texts[plate]
    if t then return t end
    local holder = CreateFrame("Frame", nil, plate)
    holder:SetAllPoints(plate)
    holder:SetFrameLevel((plate:GetFrameLevel() or 1) + 12)
    t = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local font, size = t:GetFont()
    if font then t:SetFont(font, (size or 12) + 1, "OUTLINE") end
    -- a second copy: the two colours of a hidden "is it on you" (one shown, one invisible)
    local t2 = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if font then t2:SetFont(font, (size or 12) + 1, "OUTLINE") end
    t2:SetAllPoints(t)
    t2:Hide()
    t.other = t2
    t.holder = holder
    texts[plate] = t
    return t
end

local function hide(plate)
    local t = plate and texts[plate]
    if t then t:Hide(); t.other:Hide() end
end

local function shown(f)
    return f and f.IsVisible and f:IsVisible() and (f.GetAlpha == nil or f:GetAlpha() > 0)
end

-- above the NPC's name (the game's), or above the plate when the name isn't shown
local function place(t, plate)
    local uf = plate.UnitFrame
    local name = uf and (uf.name or uf.Name)
    t:ClearAllPoints()
    if shown(name) then
        t:SetPoint("BOTTOM", name, "TOP", 0, 1)
    else
        t:SetPoint("BOTTOM", plate, "TOP", 0, 0)
    end
end

function TP.Update(unit)
    if not (unit and UnitExists(unit)) then return end
    local plate = plateOf(unit)
    if not plate then return end
    if not on() or UnitIsPlayer(unit) or not UnitCanAttack("player", unit) then hide(plate); return end
    if NA.db.threatSoloHide == true and not IsInGroup() then hide(plate); return end
    -- your target: asked by its "target" name, which the game answers openly even in a fight
    local asked = UnitIsUnit(unit, "target") and "target" or unit
    local ok, onYou, status, percent = pcall(UnitDetailedThreatSituation, "player", asked)
    if not ok then hide(plate); return end
    if secret(status) or secret(percent) then
        -- in a fight the game hides the numbers of the other NPCs from add-ons: we can't read them or
        -- pick a colour by them, only hand them to the screen as they are. The colour: two copies of the
        -- text (on you / not on you), the game shows one and hides the other by the hidden "on you".
        local okT, txt = pcall(string.format, "%d%%", percent)
        local t = textOf(plate)
        local t2 = t.other
        local okS = okT and pcall(t.SetText, t, txt) and pcall(t2.SetText, t2, txt)
        if not okS then hide(plate); return end
        local on, off = colors()[3], colors()[0]
        t:SetTextColor(on[1], on[2], on[3])
        t2:SetTextColor(off[1], off[2], off[3])
        local okA = t.SetAlphaFromBoolean and pcall(t.SetAlphaFromBoolean, t, onYou, 1, 0)
            and pcall(t2.SetAlphaFromBoolean, t2, onYou, 0, 1)
        if okA then
            t2:Show()
        else
            -- the game refused: the number alone, in white
            t:SetAlpha(1)
            t:SetTextColor(1, 1, 1)
            t2:Hide()
        end
        place(t, plate)
        t:Show()
        return
    end
    -- nothing = this NPC isn't fighting you (or your group)
    if status == nil or percent == nil then hide(plate); return end
    local t = textOf(plate)
    local c = colors()[status] or colors()[0]
    t:SetText(string.format("%d%%", math.floor(percent + 0.5)))
    t:SetTextColor(c[1], c[2], c[3])
    t:SetAlpha(1)
    t.other:Hide()
    place(t, plate)
    t:Show()
end

function TP.RefreshAll()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return end
    for _, plate in ipairs(plates) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit then
            local ok2, err = NA.SafeCall(TP.Update, unit)
            if not ok2 then NA.LogError("threat: " .. tostring(err)) end
        else
            hide(plate)
        end
    end
end

-- the game's settings we turn on while an option is on (your own value kept in db[before],
-- put back when the option is turned off). The game allows the change only outside combat.
--   nameplateShowEnemies: the enemy nameplates the threat numbers stand on
--   nameplateMotion 1: nameplates move one above the other instead of overlapping
local CVARS = {
    { cvar = CVAR, before = "enemyPlatesBefore", wanted = on },
    { cvar = "nameplateMotion", before = "stackPlatesBefore", wanted = function() return NA.db and NA.db.stackPlates == true end },
}
local function applyCVar()
    if not (get and set) or InCombatLockdown() or not NA.db then return end
    for _, c in ipairs(CVARS) do
        if c.wanted() then
            local v = get(c.cvar)
            if v ~= "1" then
                if NA.db[c.before] == nil then NA.db[c.before] = v end
                pcall(set, c.cvar, "1")
            end
        elseif NA.db[c.before] ~= nil then
            pcall(set, c.cvar, NA.db[c.before])
            NA.db[c.before] = nil
        end
    end
end

NA.OnInit(function()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_THREAT_LIST_UPDATE",
        "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
        "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "UPDATE_SHAPESHIFT_FORM", "UNIT_AURA" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event, unit)
        if event == "NAME_PLATE_UNIT_REMOVED" then
            hide(plateOf(unit))
        elseif event == "NAME_PLATE_UNIT_ADDED" then
            NA.SafeCall(TP.Update, unit)
        elseif event == "PLAYER_REGEN_ENABLED" then
            NA.SafeCall(applyCVar)
            TP.RefreshAll()
        elseif not on() or (event == "UNIT_AURA" and unit ~= "player") then
            return
        elseif unit and unit:find("^nameplate") then
            NA.SafeCall(TP.Update, unit)
        else
            TP.RefreshAll()
        end
    end)
    -- the game doesn't report every change of the percentage: a calm refresh while fighting
    local elapsed = 0
    ev:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.3 then return end
        elapsed = 0
        if on() and InCombatLockdown() then
            local ok, err = NA.SafeCall(TP.RefreshAll)
            if not ok then NA.LogError("threat: " .. tostring(err)) end
        end
    end)
    NA.SafeCall(applyCVar)
    TP.RefreshAll()
    NA.OnChange(function()
        applyCVar()
        TP.RefreshAll()
    end)
end)
