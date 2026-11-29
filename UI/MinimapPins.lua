-- UI: on the minimap, the same mark on dungeon-quest givers near you (Data/Index.lua).
-- Our own little frames on the minimap, placed from your position and the giver's, in yards
-- (the game's world coordinates), so they move as you walk, zoom the minimap or turn
-- (with "rotate minimap" on). Indoors the minimap shows less ground: that is taken into account.
-- Marks past the edge of the minimap are hidden.
local ADDON, NA = ...

local MP = {}
NA.MinimapPins = MP

local TICK = 0.05       -- how often the marks move (seconds)
local SCAN = 2          -- how often the list of givers near you is made again (seconds)
local SCAN_YARDS = 600  -- givers further than this are not even looked at
-- how many yards the WHOLE minimap shows, per zoom level (same numbers as the usual map libraries)
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }

local worldOf = {}     -- [mapID .. ":" .. x .. ":" .. y] = { instance, north, west } or false
local near = {}        -- givers near you: { { keys, any, north, west } }
local pool = {}

local function worldPos(p)
    local id = p.mapID .. ":" .. p.x .. ":" .. p.y
    local w = worldOf[id]
    if w == nil then
        w = false
        if C_Map.GetWorldPosFromMapPos and CreateVector2D then
            local ok, inst, pos = pcall(C_Map.GetWorldPosFromMapPos, p.mapID, CreateVector2D(p.x, p.y))
            if ok and inst and pos then
                -- pos.x goes north, pos.y goes west (the same axes as UnitPosition's two values)
                w = { inst, pos.x, pos.y }
            end
        end
        worldOf[id] = w
    end
    return w or nil
end

local function playerPos()
    local north, west, _, inst = UnitPosition("player")
    if not north then return nil end
    return north, west, inst
end

-- which maps to look at: the map you are on and the maps above it (zone of a city, ...)
local function mapsHere()
    local list = {}
    local id = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local guard = 0
    while id and id > 0 and guard < 4 do
        list[#list + 1] = id
        local info = C_Map.GetMapInfo(id)
        if not info or (info.mapType and info.mapType <= 2) then break end -- stop at the continent
        id = info.parentMapID
        guard = guard + 1
    end
    return list
end

function MP.Scan()
    wipe(near)
    local IX = NA.Index
    if not (IX and IX.Ready()) then return end
    local pn, pw, pinst = playerPos()
    if not pn then return end
    local seen, shown = {}, {}
    for _, mapID in ipairs(mapsHere()) do
        for _, p in ipairs(IX.PinsOnMap(mapID)) do
            local s = shown[p.key]
            if s == nil then
                local rows = IX.GiverRows(p.key)
                s = #rows > 0 and rows[1].ok or (#rows > 0 and "grey") or false
                shown[p.key] = s
            end
            if s then
                local w = worldPos(p)
                if w and w[1] == pinst then
                    local dn, dw = w[2] - pn, w[3] - pw
                    if dn * dn + dw * dw < SCAN_YARDS * SCAN_YARDS then
                        -- one mark per spot (the same giver listed on two maps, or two givers together)
                        local id = math.floor(w[2] + 0.5) .. ":" .. math.floor(w[3] + 0.5)
                        local m = seen[id]
                        if m then
                            local has = false
                            for _, k in ipairs(m.keys) do if k == p.key then has = true end end
                            if not has then m.keys[#m.keys + 1] = p.key end
                            m.any = m.any or s == true
                        else
                            m = { keys = { p.key }, any = s == true, north = w[2], west = w[3] }
                            seen[id] = m
                            near[#near + 1] = m
                        end
                    end
                end
            end
        end
    end
end

local function mark(i)
    local b = pool[i]
    if b then return b end
    b = CreateFrame("Button", nil, Minimap)
    b:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetAllPoints()
    b:SetScript("OnEnter", function(s) NA.Tooltip.Show(s, s.keys or {}) end)
    b:SetScript("OnLeave", function() NA.Tooltip.Hide() end)
    pool[i] = b
    return b
end

local function minimapYards()
    local zoom = Minimap:GetZoom() or 0
    local indoors = type(IsIndoors) == "function" and IsIndoors()
    return (indoors and INDOOR[zoom] or OUTDOOR[zoom]) or 400
end

function MP.Place()
    local used = 0
    local pn, pw = playerPos()
    if pn and #near > 0 and Minimap:IsVisible() then
        local radiusYards = minimapYards() / 2
        local radiusPx = Minimap:GetWidth() / 2
        local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
        local facing = rotate and GetPlayerFacing and GetPlayerFacing() or 0
        local c, s = math.cos(facing), math.sin(facing)
        for _, m in ipairs(near) do
            local east = pw - m.west          -- west goes up the further west: east = player - giver
            local north = m.north - pn
            if rotate then
                -- turn the world so the way you face points up (facing: radians, 0 = north, to the left)
                east, north = east * c + north * s, north * c - east * s
            end
            local dist = math.sqrt(east * east + north * north)
            if dist <= radiusYards then
                used = used + 1
                local b = mark(used)
                b.keys = m.keys
                local size = NA.Size("minimap") -- picture and size from the options
                b:SetSize(size, size)
                NA.SetIcon(b.icon)
                b.icon:SetDesaturated(not m.any)
                b.icon:SetAlpha(m.any and 1 or 0.7)
                b:ClearAllPoints()
                b:SetPoint("CENTER", Minimap, "CENTER", east / radiusYards * radiusPx, north / radiusYards * radiusPx)
                b:Show()
            end
        end
    end
    for i = used + 1, #pool do pool[i]:Hide() end
end

function MP.Refresh()
    local ok, err = NA.SafeCall(MP.Scan)
    if not ok then NA.LogError(err) end
    ok, err = NA.SafeCall(MP.Place)
    if not ok then NA.LogError(err) end
end

NA.OnInit(function()
    if not (Minimap and UnitPosition) then return end
    local acc, scan = 0, 0
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + (elapsed or 0)
        scan = scan + (elapsed or 0)
        if acc < TICK then return end
        acc = 0
        if scan >= SCAN then
            scan = 0
            local ok, err = NA.SafeCall(MP.Scan)
            if not ok then NA.LogError(err) end
        end
        local ok, err = NA.SafeCall(MP.Place)
        if not ok then NA.LogError(err) end
    end)
    MP.driver = f
    NA.Index.OnReady(MP.Refresh)
    NA.OnChange(MP.Refresh)
end)
