# usage: bosscheck.py <addons dir> <instance id> <map>=<minX,minY,maxX,maxY (FDR order)> ...
import sys
from lupa import LuaRuntime
A, inst = sys.argv[1], int(sys.argv[2])
regions = {}
for a in sys.argv[3:]:
    k, v = a.split("="); regions[k] = [float(t) for t in v.split(",")]
lua = LuaRuntime()
lua.execute("NA = {}; ns = {}")
lua.eval("function(s) assert(load(s))(nil, ns) end")(open(A + "/DungeonMaps/Data/Bosses.lua", encoding="utf-8").read())
lua.eval("function(s) assert(load(s))(nil, NA) end")(open(A + "/Runbook/Data/DungeonMapData.lua", encoding="utf-8").read())
B = lua.globals().ns.BossData[inst]
D = lua.globals().NA.DungeonMapData[inst]
pins = {}
for i in range(1, len(D) + 1):
    lv = D[i]
    for j in range(1, len(lv.pins) + 1):
        p = lv.pins[j]
        if p[1] == "boss": pins[p[5]] = (lv.map, p[2], p[3])
for i in range(1, len(B.bosses) + 1):
    b = B.bosses[i]; name = b[3]; pos = b[5]
    if not pos or len(pos) == 0: print(name, "no position"); continue
    x, y, z = pos[1][1], pos[1][2], pos[1][3]
    out = [f"{name:28s} ({x:7.1f},{y:7.1f},{z:6.1f})"]
    for k, (minX, minY, maxX, maxY) in regions.items():
        u = (maxY + x) / (maxY - minY); v = (maxX + y) / (maxX - minX)
        out.append(f"{k}: {u:6.3f},{v:6.3f}")
    pk = [p for n, p in pins.items() if n.split(" /")[0] == name or name in n]
    out.append(f"pin {pk[0] if pk else '-'}")
    print("  ".join(out))
