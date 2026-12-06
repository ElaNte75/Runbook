"""Painted skulls on the game's own dungeon pictures: find them and make the patches that cover them.
The pictures are the installed game's (casc.py -> stitch.py -> _tools/publish/local/<map>.png).
  python -I _tools/maptools/skulls.py find <map> ...        list the skulls found (picture px, score)
  python -I _tools/maptools/skulls.py patch <out.lua> <map> ...  write Media/BossMarks/Patch<map>_<n>.tga and the Lua table
  python -I _tools/maptools/skulls.py sheet <out.png> <map> ...  before / after crops to look at
Local tool, not part of the add-on."""
import os, sys
import cv2, numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PIC = os.path.join(ROOT, "_tools", "publish", "local", "%s.png")
OUT = os.path.join(ROOT, "Media", "BossMarks")
R, FEATHER, HALF = 13, 4, 18  # skull radius, soft edge, patch half size (picture px)

def load(m): return cv2.imread(PIC % m)[:668, :1002]
def hp(img):
    g = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY).astype(np.float32)
    return g - cv2.GaussianBlur(g, (0, 0), 4)

TEMPLATE = hp(load("213"))[376:397, 399:418]  # the skull at Ragefire's crossroads (408, 386)

def find(m):
    r = cv2.matchTemplate(hp(load(m)), TEMPLATE, cv2.TM_CCOEFF_NORMED)
    out = []
    while True:
        _, mx, _, (x, y) = cv2.minMaxLoc(r)
        if mx < 0.6: break
        out.append((x + 9, y + 10, round(float(mx), 2)))
        r[max(0, y - 15):y + 16, max(0, x - 15):x + 16] = -1
    return out

def cleaned(m, pts):
    img = load(m)
    mask = np.zeros(img.shape[:2], np.uint8)
    for x, y, _ in pts: cv2.circle(mask, (x, y - 1), R, 255, -1)
    out = cv2.inpaint(img, mask, 6, cv2.INPAINT_TELEA).astype(np.float32)
    # the grain of the picture: taken from beside the skull (the side most like the ring round it) and laid in
    f = img.astype(np.float32); grain = f - cv2.GaussianBlur(f, (0, 0), 2)
    yy, xx = np.mgrid[-R:R + 1, -R:R + 1]; disc = (xx * xx + yy * yy) <= R * R
    for x, y, _ in pts:
        best = None
        for a in range(0, 360, 30):
            dx, dy = int(round(np.cos(np.radians(a)) * 2.3 * R)), int(round(np.sin(np.radians(a)) * 2.3 * R))
            sx, sy = x + dx, y - 1 + dy
            if not (R <= sx < 1002 - R and R <= sy < 668 - R): continue
            src = f[sy - R:sy + R + 1, sx - R:sx + R + 1][disc]
            if mask[sy - R:sy + R + 1, sx - R:sx + R + 1].any(): continue
            gs = np.abs(grain[sy - R:sy + R + 1, sx - R:sx + R + 1][disc]).max()  # an edge / line there: big
            d = np.abs(src.mean(0) - out[y - 1 - R:y + R, x - R:x + R + 1][disc].mean(0)).sum() * 0.2 + gs
            if best is None or d < best[0]: best = (d, sx, sy)
        if best:
            _, sx, sy = best
            g = grain[sy - R:sy + R + 1, sx - R:sx + R + 1]
            region = out[y - 1 - R:y + R, x - R:x + R + 1]
            region[disc] += np.clip(g[disc], -10, 10) * 0.9
    return np.clip(out, 0, 255).astype(np.uint8)

def patches(m, pts):
    img = cleaned(m, pts)
    yy, xx = np.mgrid[-HALF:HALF, -HALF:HALF] + 0.5
    rr = np.hypot(xx, yy + 1)
    alpha = (np.clip((R + FEATHER - rr) / FEATHER, 0, 1) * 255).astype(np.uint8)
    res = []
    for i, (x, y, _) in enumerate(pts, 1):
        bgr = img[y - HALF:y + HALF, x - HALF:x + HALF]
        rgba = np.dstack([bgr[..., 2], bgr[..., 1], bgr[..., 0], alpha])
        name = "Patch%s_%d" % (m, i)
        # 64 x 64 file (the game wants powers of two): the whole 36 x 36 patch scaled to fill it (so it turns cleanly)
        Image.fromarray(rgba, "RGBA").resize((64, 64), Image.LANCZOS).save(os.path.join(OUT, name + ".tga"))
        res.append((name, x, y))
    return res

if __name__ == "__main__":
    cmd, maps = sys.argv[1], sys.argv[2:]
    if cmd == "find":
        for m in maps: print(m, find(m))
    elif cmd == "patch":
        out, maps = maps[0], maps[1:]
        os.makedirs(OUT, exist_ok=True)
        lines = []
        for m in maps:
            res = patches(m, find(m))
            lines.append('    ["%s"] = { %s },' % (m, ", ".join("{ %d, %d }" % (x, y) for _, x, y in res)))
        open(out, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
        print("ok")
    elif cmd == "glowmask":
        # Media/Masks/Cave<map>G.tga: the cave shape with soft holes where the skulls are, for the see-through map's
        # glow copy (added light: a patch can't cover a skull there, so the skull is cut out of it instead)
        for m in maps:
            src = Image.open(os.path.join(ROOT, "Media", "Masks", "Cave%s.tga" % m)).convert("RGBA")
            a = np.array(src).astype(np.float32)
            side = 1002; oy = (side - 668) / 2; k = 512 / side
            yy, xx = np.mgrid[0:512, 0:512] + 0.5
            for x, y, _ in find(m):
                rr = np.hypot(xx - x * k, yy - (y - 1 + oy) * k)
                keep = np.clip((rr - R * k) / (FEATHER * k), 0, 1)
                a[..., 3] *= keep; a[..., :3] *= keep[..., None]
            Image.fromarray(a.astype(np.uint8), "RGBA").save(os.path.join(ROOT, "Media", "Masks", "Cave%sG.tga" % m))
        print("ok")
    elif cmd == "sheet":
        out, maps = maps[0], maps[1:]
        rows = []
        for m in maps:
            pts = find(m); a = load(m); b = cleaned(m, pts)
            for x, y, _ in pts:
                c = lambda im: cv2.resize(im[y - 26:y + 27, x - 26:x + 27], (159, 159), interpolation=cv2.INTER_NEAREST)
                rows.append(np.hstack([c(a), c(b)]))
        sheet = []
        for i in range(0, len(rows), 4):
            r = rows[i:i + 4]; r += [np.zeros_like(rows[0])] * (4 - len(r))
            sheet.append(np.hstack([np.pad(x, ((3, 3), (3, 3), (0, 0))) for x in r]))
        cv2.imwrite(out, np.vstack(sheet))
