# After the CurseForge app replaced the Runbook folder: brings back what the add-on zip leaves out
# (.git, NOTES.md, AGENTS.md, _tools, _dev) from GitHub, and the Runbook_Debug add-on next to it.
# The add-on files themselves are not touched. Run:  powershell -ExecutionPolicy Bypass -File restore.ps1 -AddonDir "<...\AddOns\Runbook>"
param([Parameter(Mandatory = $true)][string]$AddonDir)
$ErrorActionPreference = "Stop"
$tmp = Join-Path $env:TEMP ("Runbook-restore-" + [guid]::NewGuid().ToString("N"))
git clone --quiet https://github.com/ElaNte75/Runbook.git $tmp
foreach ($name in ".git", "NOTES.md", "AGENTS.md", "_tools", "_dev") {
    $src = Join-Path $tmp $name
    $dst = Join-Path $AddonDir $name
    if ((Test-Path -LiteralPath $src) -and -not (Test-Path -LiteralPath $dst)) {
        Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
        Write-Host "restored $name"
    }
}
# the local git settings: debug lines never go into a commit (except inside _dev)
Copy-Item -LiteralPath (Join-Path $AddonDir "_dev\git\nodebug.py") -Destination (Join-Path $AddonDir ".git\nodebug.py") -Force
Copy-Item -LiteralPath (Join-Path $AddonDir "_dev\git\attributes") -Destination (Join-Path $AddonDir ".git\info\attributes") -Force
git -C $AddonDir config core.autocrlf false
git -C $AddonDir config filter.nodebug.clean "python .git/nodebug.py"
git -C $AddonDir config filter.nodebug.smudge cat
# the debug add-on next to Runbook
$dbg = Join-Path (Split-Path $AddonDir -Parent) "Runbook_Debug"
if (-not (Test-Path -LiteralPath $dbg)) {
    Copy-Item -LiteralPath (Join-Path $AddonDir "_dev\Runbook_Debug") -Destination $dbg -Recurse
    Write-Host "restored Runbook_Debug"
}
Remove-Item -LiteralPath $tmp -Recurse -Force
Write-Host "done (git status shows what differs from GitHub)"
