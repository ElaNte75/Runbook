# Local-only git "clean" filter: what goes into a commit never carries our debug hooks.
# Removes: the Core/Debug.lua and Core/MapTest.lua lines, lines ending in "-- @maptest", and the ...ProbeDB from the .toc; whole-line NA.Debug(...) calls
# and the empty NA.Debug stub from .lua files. The files on disk keep them (smudge = cat).
# Works on raw bytes so line endings stay exactly as they are.
import re, sys
DROP = [
    re.compile(rb"^Core/Debug\.lua\s*$"),
    re.compile(rb"^Core/MapTest\.lua\s*$"),
    re.compile(rb"--\s*@maptest\s*$"),
    re.compile(rb"--\s*TEMP debug\s*$"),
    re.compile(rb"^\s*NA\.Debug\(.*\)\s*(--.*)?$"),
    re.compile(rb"^\s*if NA\.Debug then NA\.Debug\(.*\) end\s*$"),
    re.compile(rb"^function NA\.Debug\(\) end\s*$"),
    re.compile(rb"^-- Debug log: does nothing unless Core/Debug\.lua"),
]
out = []
for line in sys.stdin.buffer.read().splitlines(keepends=True):
    if any(p.search(line) for p in DROP):
        continue
    if line.startswith(b"## SavedVariables:"):
        line = line.replace(b", RunbookProbeDB", b"").replace(b", CopilotProbeDB", b"").replace(b", DungeonCopilotProbeDB", b"")
    out.append(line)
sys.stdout.buffer.write(b"".join(out))
