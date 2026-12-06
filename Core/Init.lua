-- Core: shared namespace, saved settings, startup callbacks, small helpers.
-- The add-on marks the quest givers whose quests are done inside a dungeon (or raid):
-- world map (UI/WorldMapPins.lua), minimap (UI/MinimapPins.lua) and next to the NPC's name
-- (UI/NameplateMarks.lua). The game's own dialogs and texts are never touched.
-- Data: our own copy (Data/DungeonData.lua, Data/Index.lua).
local ADDON, NA = ...

NA.name = ADDON
NA.title = "Runbook"
NA.errors = {}
-- our own marks (NOT the game's dungeon swirl: that one means "dungeon entrance here");
-- the player picks one in the options (setting iconStyle)
local ICON_DIR = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Icons\\"
NA.ICONS = {
    { key = "Amethyst", label = "Amethyst" },
    { key = "Sapphire", label = "Sapphire" },
    { key = "Ruby", label = "Ruby" },
    { key = "Emerald", label = "Emerald" },
    { key = "Diamond", label = "Diamond" },
    { key = "Obsidian", label = "Obsidian" },
    { key = "Classic", label = "Classic" },
}
for _, it in ipairs(NA.ICONS) do
    it.path = ICON_DIR .. it.key
    it.label = "|T" .. it.path .. ":16:16|t  " .. it.label -- the picture in front of its name
end

function NA.IconPath()
    local key = NA.db and NA.db.iconStyle
    for _, it in ipairs(NA.ICONS) do if it.key == key then return it.path end end
    return NA.ICONS[1].path
end

-- puts the chosen mark on a texture
function NA.SetIcon(tex)
    tex:SetTexture(NA.IconPath())
    tex:SetTexCoord(0, 1, 0, 1)
end

-- size of the mark (px) in one place: "minimap" / "nameplate" / "worldmap"
NA.SIZE_MIN, NA.SIZE_MAX = 12, 48
local SIZE_KEYS = { minimap = "sizeMinimap", nameplate = "sizeNameplate", worldmap = "sizeWorldMap" }
function NA.Size(where)
    local v = tonumber(NA.db and NA.db[SIZE_KEYS[where]]) or 20
    return math.min(math.max(math.floor(v + 0.5), NA.SIZE_MIN), NA.SIZE_MAX)
end

local MAX_ERRORS = 20

local defaults = {
    -- "now" = only givers of dungeon quests you can take right now
    -- "all" = every giver of a dungeon quest; the ones you can't take now are greyed
    showMode = "now",       -- Data/Index.lua Mode(): "now" / "faction" / "all"
    showAllNpcNames = false,    -- (game's plates off) also the names of friendly NPCs that give no dungeon quest
    showFriendlyPlates = false, -- false: the game's friendly-NPC plate is kept invisible and the mark stands next to the NAME (UI/NameplateMarks.lua)
    showThreat = false,     -- threat numbers above enemy NPCs' names (UI/ThreatPlates.lua, page Combat)
    threatRole = "auto",    -- threat colours: "auto" (group role, else stance) / "tank" / "dps"
    threatSoloHide = false, -- no threat numbers when not in a group
    stackPlates = false,    -- the game's stacking nameplates (nameplateMotion 1) while on
    groupNearby = true,     -- world map: givers close together share one mark (UI/WorldMapPins.lua)
    iconStyle = "Classic",  -- NA.ICONS
    sizeMinimap = 16,       -- px, NA.SIZE_MIN..NA.SIZE_MAX
    sizeNameplate = 22,
    sizeWorldMap = 20,
    -- General page (the options window itself)
    optionsScale = 100,      -- % (70..130)
    theme = "Gold",          -- UI/Theme.lua PRESETS
    hideInCombat = true,     -- the window closes when a fight starts...
    reopenAfterCombat = false, -- ...and opens again after it (if it was open)
    lockWindow = false,      -- the window can't be dragged
    minimapButton = false,   -- own button on the minimap's edge (the add-on is in the game's add-on menu anyway)
    -- Dungeon Map page
    dmapAuto = true,         -- the map key shows the dungeon map inside a dungeon
    dmapDot = true,          -- "you are here" dot
    dmapZoneDotSize = 16,    -- px, size of the "you are here" mark on the zone / continent / world map
    dmapLinkSize = 30,       -- px, size of the stairs / level-change mark
    dmapBossSize = 30,      -- px, size of a boss mark on the big map
    shareData = true,       -- pass on what the game sees in dungeons, to make the maps more exact (Share/)
    dmapBossMark = "1",     -- which boss mark (Maps/BossMarks.lua, Media/BossMarks/Mark<key>); "1" = bone skull
    dmapDotSize = 20,       -- px, size of the "you are here" mark
    dmapMiniShown = false,   -- the see-through dungeon map is on (its key: Bindings.xml, Maps/MiniOverlay.lua)
    dmapMiniSize = 300,      -- px, its longer side
    dmapMiniAlpha = 20,      -- %, how visible the cave is (the dot stays clear)
    dmapMiniGlow = 50,       -- %, brightness: the cave once more, added as light (0 = off)
    dmapMiniDotSize = 14,    -- px, the dot on it
    dmapMiniBossSize = 18,   -- px, the boss marks on it
    dmapMiniCombat = "always", -- in a fight: "always" / "hide" / "only"
    dmapMiniAfterCombat = true, -- ("hide") comes back by itself after the fight; false = stays off until the key
    dmapMiniAuto = false,    -- opens by itself when you enter a dungeon
    dmapMiniLock = false,    -- can't be moved (not even with Shift)
    dmapQuests = true,       -- dungeon quests in the boss tooltips of the dungeon map (Maps/MapQuests.lua)
    dmapQObj = true,         -- quest objects on the dungeon maps (Maps/QuestObjects.lua)
    dmapQObjAll = false,     -- false = only for quests in your log, true = all of them
    dmapQObjMark = "gear",   -- which mark (Media/QuestObjects/Mark_<key>)
    dmapQObjSize = 22,       -- px, on the big map
    dmapMiniQObjSize = 14,   -- px, on the see-through map
    -- Outdoor Maps page
    showFlightPaths = true,       -- flight points on the zone maps (UI/FlightPins.lua): yours + both factions'
    showFlightPathsOther = false, -- ...and the other faction's
    showEntrances = true,         -- dungeon / raid entrances on the zone maps (UI/EntrancePins.lua)
    entranceSize = 28,            -- px, size of those signs
    showMapTitle = true,          -- zone level / dungeon name in the middle of the map's top bar (UI/MapTitle.lua)
    mapTitleSize = 18,            -- px, size of that text
    -- windowPos, dmapPos, dmapMiniPos, minimapButtonAngle: saved when you move them
}

-- Record an error without printing anything to chat.
function NA.LogError(msg)
    local list = NA.errors
    list[#list + 1] = tostring(msg)
    while #list > MAX_ERRORS do table.remove(list, 1) end
end

local function handler(err)
    return debug.traceback(tostring(err), 2)
end

-- Run fn(...) and log (never print) any error. Returns ok, result.
function NA.SafeCall(fn, ...)
    local args = { ... }
    local n = select("#", ...)
    return xpcall(function() return fn(unpack(args, 1, n)) end, handler)
end

-- SetAtlas that never raises. Returns ok, usedName.
function NA.SetAtlasFirst(tex, names)
    if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
    for _, name in ipairs(names) do
        if C_Texture.GetAtlasInfo(name) then
            local ok = pcall(tex.SetAtlas, tex, name)
            if ok then return true, name end
        end
    end
    return false
end


-- Something changed (setting, quest taken / done, level): every part redraws.
local changed = {}
function NA.OnChange(fn) changed[#changed + 1] = fn end
function NA.Changed()
    for _, fn in ipairs(changed) do
        local ok, err = NA.SafeCall(fn)
        if not ok then NA.LogError(err) end
    end
end

-- Startup callbacks run (in load order) at PLAYER_LOGIN.
local initCallbacks = {}
function NA.OnInit(fn)
    initCallbacks[#initCallbacks + 1] = fn
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        RunbookDB = RunbookDB or {}
        for k, v in pairs(defaults) do
            if RunbookDB[k] == nil then RunbookDB[k] = v end
        end
        RunbookDB.threatTank = nil -- replaced by threatRole
        RunbookDB.dmapOwnDot = nil -- removed feature (own dot outside dungeons)
        RunbookDB.dmapStyle = nil -- removed feature ("Precise" map style)
        RunbookDB.dmapBossIcon = nil -- replaced by dmapBossMark (other default)
        RunbookDB.trails = nil -- removed feature (walked-trail recording; Share collects corridors now)
        NA.db = RunbookDB
    elseif event == "PLAYER_LOGIN" then
        -- our local helper add-on (Runbook_Debug: silent log, map test), if it is there: it gets the shared table first
        if type(RunbookDebug_Attach) == "function" then
            local ok, err = pcall(RunbookDebug_Attach, NA)
            if not ok then NA.LogError(err) end
        end
        for _, fn in ipairs(initCallbacks) do
            local ok, err = NA.SafeCall(fn)
            if not ok then NA.LogError(err) end
        end
    end
end)
