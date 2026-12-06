-- Silent log of Runbook (topic | values) into RunbookProbeDB, read from the SavedVariables file
-- (WTF\...\SavedVariables\Runbook_Debug.lua) after /reload. Nothing is printed to chat.
-- Runs when Runbook hands over its shared table at login (RunbookDebug_Attach in Core.lua).
RBDBG.Add(function(NA)

    local MAX = 4000

    local lastOk = 0 -- "loc" lines that say ok: at most one a second (rejections always)
    function NA.Debug(topic, ...)
        if topic == "loc" and tostring((...)):find(" ok$") and tostring((...)):find("moving false") then
            if GetTime() - lastOk < 1 then return end -- standing: one a second; moving: every fit
            lastOk = GetTime()
        end
        RunbookProbeDB = RunbookProbeDB or {}
        local log = RunbookProbeDB.log or {}
        RunbookProbeDB.log = log
        local parts = { date("%H:%M:%S"), tostring(topic) }
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        log[#log + 1] = table.concat(parts, " | ")
        while #log > MAX do table.remove(log, 1) end
    end

    -- TEMP (boss marks): SafeCall that keeps the real error text (the normal one can lose it: "error in error handling")
    do
        local function h(err)
            local ok, st = pcall(function() return debugstack and debugstack(2, 6, 0) or "" end)
            return tostring(err) .. " || " .. tostring(ok and st or "")
        end
        function NA.SafeCall(fn, ...)
            local args, n = { ... }, select("#", ...)
            return xpcall(function() return fn(unpack(args, 1, n)) end, h)
        end
    end

    -- errors go to the same file
    local logError = NA.LogError
    function NA.LogError(msg)
        logError(msg)
        NA.Debug("ERROR", msg)
    end

    NA.Debug("login", "QuestieDB", NA.Index and NA.Index.Status())
end)
