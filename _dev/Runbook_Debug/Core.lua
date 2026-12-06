-- Runbook Debug: our local helpers for Runbook (silent log, /rbtest map test). Game folder only, never published;
-- a separate add-on so that updating Runbook from CurseForge leaves it alone. Runbook works the same without it.
-- Each file adds fn(NA) with RBDBG.Add; Runbook calls RunbookDebug_Attach(NA) at login, before its own start-up.
RBDBG = { fns = {} }
function RBDBG.Add(fn) RBDBG.fns[#RBDBG.fns + 1] = fn end
function RunbookDebug_Attach(NA)
    RBDBG.NA = NA
    for _, fn in ipairs(RBDBG.fns) do
        local ok, err = pcall(fn, NA)
        if not ok then RunbookProbeDB = RunbookProbeDB or {}; RunbookProbeDB.attachError = tostring(err) end
    end
end
