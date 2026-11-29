-- Dungeon map: where you are inside an instance (our own mechanism).
-- Inside an instance the game gives add-ons no position, but its navigation still reports the
-- distance to the map pin you track. We point the navigation, one after another, at flight points
-- whose world position is known (Data/Anchors.lua: the game's own flight-point data) and collect
-- the distances. The position is the spot that agrees best with the distances of the last few
-- seconds (least squares over a sliding window; while you move, your speed is fitted as well).
-- Output: "screen yards" (x = east, y = south) = what Data/DungeonMapData.lua uses.
local ADDON, NA = ...

local sqrt, abs, max, min, exp, atan2, pi = math.sqrt, math.abs, math.max, math.min, math.exp, math.atan2, math.pi

local L = {}
NA.Locator = L

-- ---------------------------------------------------------------- settings
local ROTATION = 6          -- flight points measured in turn
local WAIT_SWITCH = 0.12    -- s after pointing the navigation at a new point, before reading
local GIVE_UP = 1.0         -- s without a usable distance: the point failed this turn
local GIVE_UP_ZERO = 0.35   -- s when the game answers 0 (no route to that point)
local FAILS_TO_DROP = 2     -- failed turns in a row, never a good reading = the point is dropped
local SNAPSHOT = 1.2        -- s: while you move, the newest distance of each flight point not older than this
local WINDOW_STILL = 10     -- s of readings used while you stand still
local MAX_READINGS = 48
local NOISE = 1.5           -- yd: usual error of one distance
local OUTLIER_STILL = 2.5   -- yd: standing, the game's distances agree to a few hundredths: one this far off is wrong
local OUTLIER_MOVING = 6    -- yd: moving, the readings are a moment apart, so they may disagree a little more
local GOOD_SIGMA = 10       -- yd: below this the position counts as reliable
local MIN_POINTS = 4        -- different flight points needed for a reliable position
local RUN_SPEED = 8         -- yd/s: how far the position may wander between two fits
local MAX_MISFIT = 4        -- yd: a fit whose distances disagree more than this is not shown (the last good place stays)
local TRUST_AGAIN = 1.5     -- s: after this long without a good fit, the next one is taken anyway
local SPEED_FOLLOW = 0.8    -- s: how quickly the speed follows the fixes
local MAX_SPEED = 60
local FOLLOW_MOVING, FOLLOW_STILL = 0.05, 0.2 -- s: how quickly the shown dot follows the fit (moving: a light touch, ~0.35 yd behind)
local JUMP = 25             -- yd: bigger changes are shown at once
local GIVE_WAY = 20         -- s: we step aside while you navigate to something of your own

local PIN_TYPE = (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2
local TYPE_MAPPIN = (Enum and Enum.SuperTrackingType and Enum.SuperTrackingType.MapPin) or 6

local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end
local function secret(v) return issecretvalue and issecretvalue(v) or false end

-- ---------------------------------------------------------------- state
local running = false
local points, spare = {}, {}   -- flight points in rotation / in reserve
local goodCont, badCont = {}, {} -- continents whose points answer / fail
local turn = 0
local cur, prevPoint            -- point measured now / the one before
local since, before = 0, nil    -- when we switched, the distance read just before switching
local blockedUntil = 0
local paused, pausedSince = false, 0
local readings = {}             -- { p = point, d = yards, t = time }
local est                       -- { X, Y, Z, VX, VY, t =, sigma =, n = points used }
local moving, stoppedAt = false, 0
local giveBack                  -- what you were navigating to before we started
local shownX, shownY, shownT
local shownMoving               -- the shown dot was following you on the move (to notice the moment you stop)
local still                     -- standing still: running average of the fits { sx, sy, sw, t = time of the last fit added }

local anchorIds
local function isAnchor(kind, id)
    if kind ~= PIN_TYPE or not id then return false end
    if not anchorIds then
        anchorIds = {}
        for _, a in ipairs(NA.Anchors or {}) do anchorIds[a[1]] = true end
    end
    return anchorIds[id] == true
end

local function isMoving() return moving or Call(IsFalling) == true end
-- the speed only counts up to this moment: now while you move, the moment you stopped once you stand
-- (so after stopping the dot is not carried on past you and then pulled back)
local function moveEnd(now) return isMoving() and now or min(now, stoppedAt) end

-- ---------------------------------------------------------------- small linear algebra
-- solves A x = b (n x n, A is changed); nil when A is singular
local function solve(A, b, n)
    for c = 1, n do
        local p, best = c, abs(A[c][c])
        for r = c + 1, n do if abs(A[r][c]) > best then p, best = r, abs(A[r][c]) end end
        if best < 1e-12 then return nil end
        A[c], A[p] = A[p], A[c]; b[c], b[p] = b[p], b[c]
        for r = c + 1, n do
            local f = A[r][c] / A[c][c]
            if f ~= 0 then
                for k = c, n do A[r][k] = A[r][k] - f * A[c][k] end
                b[r] = b[r] - f * b[c]
            end
        end
    end
    local x = {}
    for r = n, 1, -1 do
        local v = b[r]
        for k = r + 1, n do v = v - A[r][k] * x[k] end
        x[r] = v / A[r][r]
    end
    return x
end

local function zeros(n)
    local A = {}
    for i = 1, n do A[i] = {}; for j = 1, n do A[i][j] = 0 end end
    return A
end
local function copy(A, n)
    local B = {}
    for i = 1, n do B[i] = {}; for j = 1, n do B[i][j] = A[i][j] end end
    return B
end

-- ---------------------------------------------------------------- the fit
-- the readings to use now. Standing still: all of them since you stopped (once they reach enough flight points).
-- Moving (or just stopped): a "snapshot" - the newest distance of each flight point, all taken within a moment, so
-- old places along your way do not pull the fit (the idea of Forever Dungeon Routes' locator, Checkov23, MIT).
local function window(now)
    if not isMoving() then
        local from = max(now - WINDOW_STILL, stoppedAt + 0.2)
        local list, seen, np = {}, {}, 0
        for _, r in ipairs(readings) do
            if r.t >= from then
                list[#list + 1] = r
                if not seen[r.p] then seen[r.p] = true; np = np + 1 end
            end
        end
        if np >= MIN_POINTS then return list, true end
    end
    local newest = {}
    for _, r in ipairs(readings) do
        if r.t >= now - SNAPSHOT and (not newest[r.p] or r.t > newest[r.p].t) then newest[r.p] = r end
    end
    local list = {}
    for _, r in pairs(newest) do list[#list + 1] = r end
    return list, false
end

-- one fit: the position that agrees best with the readings, pulled gently toward where the last fit says you
-- should be now. A reading taken a moment earlier while you ran is moved along by your speed (worked out from the
-- fixes, not fitted), up to the moment you stopped.
local function fit(now)
    local list, standing = window(now)
    if #list == 0 then return end
    local n = 3
    local vx0, vy0 = est[4], est[5]
    -- starting point and the pull toward it
    local dt = now - est.t
    local tEnd = moveEnd(now)
    local dtMove = max(0, tEnd - est.t)
    local px, py, pz = est[1] + est[4] * dtMove, est[2] + est[5] * dtMove, est[3]
    local posSig = (est.sigma or 50) + RUN_SPEED * dt
    local zSig = 40
    local x = { px, py, pz }

    local A, b
    for _ = 1, 5 do
        A, b = zeros(n), {}
        for i = 1, n do b[i] = 0 end
        local w = 1 / (NOISE * NOISE)
        for _, r in ipairs(list) do
            local age = min(r.t - tEnd, 0)
            local ex = x[1] + vx0 * age - r.p.x
            local ey = x[2] + vy0 * age - r.p.y
            local ez = x[3] - r.p.z
            local h = sqrt(ex * ex + ey * ey + ez * ez)
            if h > 1 then
                local J = { ex / h, ey / h, ez / h }
                local res = r.d - h
                for i = 1, n do
                    b[i] = b[i] + w * J[i] * res
                    for j = 1, n do A[i][j] = A[i][j] + w * J[i] * J[j] end
                end
            end
        end
        -- the gentle pull (keeps the fit steady with few readings)
        local wp, wz = 1 / (posSig * posSig), 1 / (zSig * zSig)
        A[1][1] = A[1][1] + wp; b[1] = b[1] + wp * (px - x[1])
        A[2][2] = A[2][2] + wp; b[2] = b[2] + wp * (py - x[2])
        A[3][3] = A[3][3] + wz; b[3] = b[3] + wz * (pz - x[3])
        local step = solve(copy(A, n), { unpack(b, 1, n) }, n)
        if not step then return end
        local size = 0
        for i = 1, n do x[i] = x[i] + step[i]; size = size + step[i] * step[i] end
        if size < 0.01 then break end
    end

    -- how far off are the readings? throw away the worst one if it is clearly wrong
    local sum, worst, worstR, used = 0, 0, nil, {}
    for _, r in ipairs(list) do
        local age = min(r.t - tEnd, 0)
        local ex = x[1] + vx0 * age - r.p.x
        local ey = x[2] + vy0 * age - r.p.y
        local ez = x[3] - r.p.z
        local res = abs(r.d - sqrt(ex * ex + ey * ey + ez * ez))
        sum = sum + res * res
        if res > worst then worst, worstR = res, r end
        used[r.p] = true
    end
    local rms = sqrt(sum / #list)
    local nPoints = 0
    for _ in pairs(used) do nPoints = nPoints + 1 end
    if #list > MIN_POINTS and worstR and worst > (standing and OUTLIER_STILL or OUTLIER_MOVING) then
        for i, r in ipairs(readings) do if r == worstR then table.remove(readings, i); break end end
        return fit(now) -- once more without it
    end

    -- uncertainty of x, y from the fit itself
    local c1 = solve(copy(A, n), { 1, 0, 0, 0, 0 }, n)
    local c2 = solve(copy(A, n), { 0, 1, 0, 0, 0 }, n)
    local sigma = (c1 and c2) and sqrt(max(0, c1[1]) + max(0, c2[2])) * max(1, rms / NOISE) or 50

    -- distances that do not agree on one place: keep the last good place (for a moment)
    local good = (est.n or 0) >= MIN_POINTS
    if rms > MAX_MISFIT and good and now - est.t < TRUST_AGAIN then return end

    -- the speed: followed from fix to fix while you move; kept as it was once you stop (for the readings before that)
    local vx, vy = vx0, vy0
    if isMoving() and good then
        local dtv = now - est.t
        if dtv > 0.03 then
            local k = 1 - exp(-dtv / SPEED_FOLLOW)
            vx, vy = vx + ((x[1] - est[1]) / dtv - vx) * k, vy + ((x[2] - est[2]) / dtv - vy) * k
        end
    end
    local v = sqrt(vx * vx + vy * vy)
    if v > MAX_SPEED then vx, vy = vx * MAX_SPEED / v, vy * MAX_SPEED / v end
    est = { x[1], x[2], x[3], vx, vy, t = now, sigma = sigma, n = nPoints, standing = standing }
end

-- ---------------------------------------------------------------- choosing flight points
-- the nearest point first, then each time the point whose direction is furthest from the chosen ones
local function choosePoints(X, Y)
    local all = {}
    for _, a in ipairs(NA.Anchors or {}) do
        local p = { id = a[1], x = a[2], y = a[3], z = a[4], c = a[5] or 0, fails = 0, good = 0 }
        p.dir = atan2(p.y - Y, p.x - X)
        p.dist = sqrt((p.x - X) ^ 2 + (p.y - Y) ^ 2)
        all[#all + 1] = p
    end
    table.sort(all, function(a, b) return a.dist < b.dist end)
    local chosen = {}
    local taken = {}
    if all[1] then chosen[1] = all[1]; taken[1] = true end
    while #chosen < ROTATION and #chosen < #all do
        local bestI, bestGap
        for i, p in ipairs(all) do
            if not taken[i] then
                local gap = pi
                for _, q in ipairs(chosen) do
                    local d = abs((p.dir - q.dir + pi) % (2 * pi) - pi)
                    if d < gap then gap = d end
                end
                if not bestGap or gap > bestGap then bestI, bestGap = i, gap end
            end
        end
        taken[bestI] = true
        chosen[#chosen + 1] = all[bestI]
    end
    local rest = {}
    for i, p in ipairs(all) do if not taken[i] then rest[#rest + 1] = p end end
    return chosen, rest -- the reserve stays nearest first
end

-- a point that never answers is replaced, preferably by one from a continent that does answer
local function drop(p)
    p.dropped = true
    badCont[p.c] = (badCont[p.c] or 0) + 1
    local pick
    for i, q in ipairs(spare) do if goodCont[q.c] then pick = i; break end end
    if not pick then
        for i, q in ipairs(spare) do if (badCont[q.c] or 0) < 3 then pick = i; break end end
    end
    pick = pick or (spare[1] and 1)
    for i, q in ipairs(points) do
        if q == p then
            if pick then points[i] = table.remove(spare, pick) end
            return
        end
    end
end

-- ---------------------------------------------------------------- your own navigation
-- what you navigate to (never one of our flight points)
local function readTracking()
    local T = C_SuperTrack
    local st = {}
    local kind, id = Call(T.GetSuperTrackedMapPin)
    if kind and id and not isAnchor(kind, id) then st.pinKind, st.pinId = kind, id end
    if Call(T.IsSuperTrackingUserWaypoint) then st.waypoint = true end
    local q = Call(T.GetSuperTrackedQuestID)
    if type(q) == "number" and q ~= 0 then st.quest = q end
    return st
end

local function restoreTracking(st)
    local T = C_SuperTrack
    local kind, id = Call(T.GetSuperTrackedMapPin)
    if isAnchor(kind, id) then pcall(T.ClearSuperTrackedMapPin) end
    if type(st) ~= "table" then return end
    if st.pinKind and st.pinId then
        pcall(T.SetSuperTrackedMapPin, st.pinKind, st.pinId)
    elseif st.waypoint then
        pcall(T.SetSuperTrackedUserWaypoint, true)
    elseif st.quest then
        pcall(T.SetSuperTrackedQuestID, st.quest)
    end
end

-- kept in the saved settings too: after a /reload or a disconnect inside the dungeon it is still given back
local function keepGiveBack(st)
    giveBack = st
    if NA.db then NA.db.locatorGiveBack = st end
end

-- the on-screen navigation marker would jump between our flight points: it is hidden while we measure
local markerHidden, markerHooked = false, false
local function hideMarker(on)
    markerHidden = on
    local f = SuperTrackedFrame
    if type(f) ~= "table" or not f.SetAlpha then return end
    if not markerHooked then
        markerHooked = true
        local busy = false
        hooksecurefunc(f, "SetAlpha", function(self)
            if markerHidden and not busy then busy = true; self:SetAlpha(0); busy = false end
        end)
    end
    f:SetAlpha(on and 0 or 1)
end

-- is the navigation pointed at our current point (and nothing of yours above it)?
local function navigationIsOurs()
    local kind, id = Call(C_SuperTrack.GetSuperTrackedMapPin)
    if not (cur and kind == PIN_TYPE and id == cur.id) then return false end
    local top = Call(C_SuperTrack.GetHighestPrioritySuperTrackingType)
    return top == nil or top == TYPE_MAPPIN
end

-- ---------------------------------------------------------------- measuring
local function point(p, now)
    prevPoint, cur = cur, p
    since = now
    before = Call(C_Navigation.GetDistance)
    if not pcall(C_SuperTrack.SetSuperTrackedMapPin, PIN_TYPE, p.id) then blockedUntil = now + 1 end
end

local function nextPoint(now)
    for _ = 1, #points do
        turn = turn % #points + 1
        local p = points[turn]
        if p and not p.dropped then return point(p, now) end
    end
end

local function failed(now)
    cur.fails = cur.fails + 1
    if cur.good == 0 and cur.fails >= FAILS_TO_DROP then drop(cur) end
    nextPoint(now)
end

local function predicted(p)
    if not est or (est.n or 0) < MIN_POINTS then return nil end
    local ex, ey, ez = est[1] - p.x, est[2] - p.y, est[3] - p.z
    return sqrt(ex * ex + ey * ey + ez * ez)
end

local function step(now)
    if not cur then return nextPoint(now) end
    local waited = now - since
    if waited < WAIT_SWITCH then return end

    -- you picked something else to navigate to: we step aside (and give it back to you later)
    if waited > 0.3 and not navigationIsOurs() then
        if not paused then
            paused, pausedSince = true, now
            local st = readTracking()
            if next(st) then keepGiveBack(st) end
            hideMarker(false)
        end
        -- you stopped navigating (nothing of yours is tracked any more): carry on at once
        local stillYours = next(readTracking()) ~= nil
        if stillYours and now - pausedSince < GIVE_WAY then return end
        paused = false
        hideMarker(true)
        return point(cur, now)
    end
    if paused then paused = false; hideMarker(true) end

    local ok, d = pcall(C_Navigation.GetDistance)
    if not ok then blockedUntil = now + 1; return end
    if secret(d) then blockedUntil = now + 2; return end
    if type(d) ~= "number" or d <= 0 then
        if waited > ((d == 0) and GIVE_UP_ZERO or GIVE_UP) then failed(now) end
        return
    end

    -- the first moment after switching, the game may still answer for the previous point
    if waited < 0.5 and before and abs(d - before) < 0.05 then return end
    local pc, pp = predicted(cur), prevPoint and prevPoint ~= cur and predicted(prevPoint)
    if pc and pp and abs(pc - pp) > 3 and abs(d - pp) < abs(d - pc) then
        if waited > GIVE_UP then failed(now) end
        return
    end

    readings[#readings + 1] = { p = cur, d = d, t = now }
    while #readings > MAX_READINGS do table.remove(readings, 1) end
    while readings[1] and readings[1].t < now - WINDOW_STILL - 1 do table.remove(readings, 1) end
    cur.good, cur.fails = cur.good + 1, 0
    goodCont[cur.c] = true
    fit(now)
    nextPoint(now)
end

local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function()
    local now = GetTime()
    if now < blockedUntil then return end
    local ok, err = pcall(step, now)
    if not ok then
        blockedUntil = now + 1
        NA.LogError("locator: " .. tostring(err))
    end
end)

local motion = CreateFrame("Frame")
motion:RegisterEvent("PLAYER_STARTED_MOVING")
motion:RegisterEvent("PLAYER_STOPPED_MOVING")
motion:SetScript("OnEvent", function(_, event)
    moving = (event == "PLAYER_STARTED_MOVING")
    if moving and est then est[4], est[5] = 0, 0 end
    if not moving then stoppedAt = GetTime() end
end)

-- ---------------------------------------------------------------- API
function L.Available()
    return C_SuperTrack and C_SuperTrack.SetSuperTrackedMapPin and C_Navigation and C_Navigation.GetDistance
        and NA.Anchors and #NA.Anchors >= MIN_POINTS and true or false
end

-- start for an instance whose middle (screen yards x, y; height z) and half-size are known
function L.Start(centerX, centerY, centerZ, spread)
    if running then return true end
    if not L.Available() then return false end
    local X, Y = -centerY, -centerX -- screen -> world: X = -y, Y = -x
    est = { X, Y, centerZ or 0, 0, 0, t = GetTime(), sigma = (spread or 200) + 50, n = 0 }
    points, spare = choosePoints(X, Y)
    goodCont, badCont, readings = {}, {}, {}
    turn, cur, prevPoint, paused = 0, nil, nil, false
    shownX, shownY, still = nil, nil, nil
    -- left over from a /reload inside the dungeon: that is still what you had before
    if NA.db and type(NA.db.locatorGiveBack) == "table" then giveBack = NA.db.locatorGiveBack
    else keepGiveBack(readTracking()) end
    hideMarker(true)
    running = true
    driver:Show()
    return true
end

function L.Stop()
    if not running then return end
    running = false
    driver:Hide()
    restoreTracking(giveBack)
    keepGiveBack(nil)
    hideMarker(false)
    paused = false
end

function L.IsRunning() return running end

-- screen x, y (yards), height z, sigma (yards), reliable?, paused?  — nil until the first fit
function L.Get()
    if not running or not est or (est.n or 0) == 0 then return nil end
    local now = GetTime()
    local dt = min(max(0, moveEnd(now) - est.t), 0.5)
    local X, Y = est[1] + est[4] * dt, est[2] + est[5] * dt
    local fixed = (est.n or 0) >= MIN_POINTS and est.sigma <= GOOD_SIGMA
    local x, y = -Y, -X
    -- standing still (one full round of readings since you stopped): show the average of all fits since then, each counted by how sure
    -- it is. Every new reading moves the average less and less, so the dot comes to rest instead of wobbling.
    if fixed and not isMoving() and est.standing then
        if still and still.sw > 0 and (x - still.sx / still.sw) ^ 2 + (y - still.sy / still.sw) ^ 2 > JUMP * JUMP then
            still = nil -- moved without "moving" (teleport, knock back): start again
        end
        still = still or { sx = 0, sy = 0, sw = 0 }
        if still.t ~= est.t then
            local w = 1 / max(est.sigma, 0.3) ^ 2
            still.sx, still.sy, still.sw, still.t = still.sx + w * x, still.sy + w * y, still.sw + w, est.t
        end
        x, y = still.sx / still.sw, still.sy / still.sw
    else
        still = nil
    end
    -- moving: a light touch only (the fits come about ten a second, each within half a yard): it smooths the small
    -- hops between fits but stays well under a yard behind you, so there is next to nothing to catch up when you stop
    -- the moment you stop: straight to the newest fit carried on to that moment - no catching up from the light
    -- glide behind you (measured: about half the slide you saw on stopping came from that)
    local stoppedNow = shownMoving and not isMoving()
    shownMoving = isMoving()
    if not fixed or not shownX or stoppedNow or (x - shownX) ^ 2 + (y - shownY) ^ 2 > JUMP * JUMP then
        shownX, shownY = x, y
    else
        local k = 1 - exp(-(now - shownT) / (isMoving() and FOLLOW_MOVING or FOLLOW_STILL))
        shownX, shownY = shownX + (x - shownX) * k, shownY + (y - shownY) * k
    end
    shownT = now
    return shownX, shownY, est[3], est.sigma, fixed, paused
end

-- after a /reload or a disconnect inside a dungeon and then logging in outside: give your navigation back
NA.OnInit(function()
    C_Timer.After(3, function()
        if not running and NA.db and type(NA.db.locatorGiveBack) == "table" then
            restoreTracking(NA.db.locatorGiveBack)
            NA.db.locatorGiveBack = nil
        end
    end)
end)
