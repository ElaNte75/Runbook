# every boss of every Blizzard map: inside its cave mask? (run from the Runbook folder)
import numpy as np
from PIL import Image
from lupa import LuaRuntime
lua = LuaRuntime(); lua.execute("NA = {}")
lua.eval("function(s) assert(load(s))('Runbook', NA) end")(open("Data/BlizzMaps.lua", encoding="utf-8").read())
BM = lua.globals().NA.BlizzMaps
for key in sorted(BM.keys()):
    b = BM[key]; r = b.region; minX, maxX, minY, maxY = r[1], r[2], r[3], r[4]
    m = np.array(Image.open(f"Media/Masks/{b.mask}.tga").getchannel("A")).astype(float)
    w, h = b.w, b.h; side = max(w, h); c = b.crop
    for i in range(1, len(b.bosses) + 1):
        n, x, y = b.bosses[i][1], b.bosses[i][2], b.bosses[i][3]
        u = (maxY + x) / (maxY - minY); v = (maxX + y) / (maxX - minX)
        px = ((side - w) / 2 + u * w) / side * 512; py = ((side - h) / 2 + v * h) / side * 512
        inm = 0 <= px < 512 and 0 <= py < 512 and m[int(py), int(px)] > 128
        inc = c[1] <= u <= c[3] and c[2] <= v <= c[4]
        print(key, f"{n:24s} {u:6.3f} {v:6.3f}", "in cave" if inm else "OUTSIDE CAVE", "" if inc else "OUTSIDE CROP")
