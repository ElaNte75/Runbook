#!/usr/bin/env python3
"""Walked trails -> extra "rubber sheet" points for the dungeon map pictures.

The add-on records where players really walked (Maps/Trails.lua, SavedVariables RunbookDB.trails, screen yards
x east / y south, in half yards). The pictures are drawn by hand, so the plain fit puts some walked spots on a wall.
For every level that has trails:
  1. the drawn floor = the lightest colour group of the picture (k-means) inside the game's room boxes
     (DungeonMaps/Data/Maps.lua "rooms"), cleaned;
  2. each trail point is projected with the level's fit + its current ctrl (the same math as projectFit() in
     Maps/MapWindow.lua); a point off the floor is pulled to the nearest floor spot a little inside the edge;
  3. points are grouped in world cells; a cell with enough points gets one control point (median pull, so a cell
     where people walk on the drawn floor keeps its shape);
  4. all control values (bosses / entrance + new ones) are solved together so the bent fit lands on the targets.
Used by make_dungeonmaps.py (refine()):  python _tools/make_dungeonmaps.py [--sv <file>] [--preview <inst> <level> <out.png>]
On its own it only lists what was recorded:  python _tools/trailctrl.py [--sv <SavedVariables file>]
"""
import math, os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.abspath(os.path.join(HERE, ".."))
ADDONS = os.path.abspath(os.path.join(ADDON, ".."))
SV_DEFAULT = os.path.join(ADDONS, "..", "..", "WTF", "Account", "CHRGEO75", "SavedVariables", "Runbook.lua")
DM_MAPS = os.path.join(ADDONS, "DungeonMaps", "Data", "Maps.lua")

RUBBER, RUBBER_KEEP = 45.0, 0.08   # MUST match Maps/MapWindow.lua projectFit()
K = 6                # colour groups per picture; the lightest one is the floor
ROOM_PAD = 4         # yd around each room box
INSIDE_YD = 1.5      # a pulled point lands this far inside the floor edge
MAX_PULL_YD = 12     # farther from any floor: the drawing (lake, coloured room) is not understood -> point ignored
CELL_YD = 16         # world cell for grouping points
MIN_PTS = 4          # points a cell needs
MAX_CTRL = 80        # control points per level at most
RIDGE = 0.05         # keeps the solved values close to their targets
PASSES = 5           # pull -> solve rounds (a wide room only shows the shift at its edges: it takes a few)

sv_path = SV_DEFAULT

# ---------------------------------------------------------------- reading
def _lua_table(text, i):
    """tiny parser for SavedVariables tables starting at text[i] == '{' -> (dict|list, end index)"""
    assert text[i] == "{"
    i += 1
    arr, rec = [], {}
    tok = re.compile(r'\s*(?:\["((?:[^"\\]|\\.)*)"\]|\[(-?\d+)\])\s*=\s*')
    while True:
        while text[i] in " \t\r\n,": i += 1
        if text[i] == "}": break
        key = None
        m = tok.match(text, i)
        if m:
            key = m.group(1) if m.group(1) is not None else int(m.group(2))
            i = m.end()
        if text[i] == "{":
            val, i = _lua_table(text, i)
        elif text[i] == '"':
            j = i + 1
            while text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            val, i = text[i + 1:j], j + 1
        else:
            m2 = re.compile(r"[^,}\s]+").match(text, i)
            raw = m2.group(0); i = m2.end()
            if raw in ("true", "false", "nil"): val = {"true": True, "false": False, "nil": None}[raw]
            else:
                try: val = float(raw)
                except ValueError: val = raw
        if key is None: arr.append(val)
        else: rec[key] = val
        # skip a "-- [n]" comment the game writes after list items
        while True:
            while i < len(text) and text[i] in " \t\r\n,": i += 1
            if text.startswith("--", i): i = text.index("\n", i)
            else: break
    return (rec if rec else arr), i + 1

_trails = None
def trails():
    """{ inst(int): { level(str): [ [(x, y), ...] per segment ] } } from the SavedVariables file (empty when none)"""
    global _trails
    if _trails is not None: return _trails
    _trails = {}
    if not os.path.exists(sv_path): return _trails
    text = open(sv_path, encoding="utf-8", errors="replace").read()
    s = text.find("RunbookDB = {")
    if s < 0: return _trails
    m = re.compile(r'\["trails"\]\s*=\s*\{').search(text, s)
    if not m: return _trails
    t, _ = _lua_table(text, m.end() - 1)
    if not isinstance(t, dict) or t.get("v") != 1: return _trails
    for inst, lvls in t.items():
        if inst == "v" or not isinstance(lvls, dict): continue
        for level, segs in lvls.items():
            out = []
            for seg in (segs if isinstance(segs, list) else []):
                pts = []
                for p in str(seg).split():
                    a = p.split(",")
                    if len(a) == 2:
                        try: pts.append((float(a[0]) / 2, float(a[1]) / 2))
                        except ValueError: pass
                if pts: out.append(pts)
            if out: _trails.setdefault(int(inst), {})[str(level)] = out
    return _trails

_rooms = {}
def rooms_of(inst):
    if inst in _rooms: return _rooms[inst]
    r = []
    if os.path.exists(DM_MAPS):
        maps = open(DM_MAPS, encoding="utf-8", errors="replace").read()
        s = maps.find("M[%d] = {" % inst)
        if s >= 0:
            e = maps.find("\nM[", s + 5)
            block = maps[s: e if e > 0 else len(maps)]
            m = re.search(r"rooms = \{(.*?)\n  \}", block, re.S)
            if m: r = [list(map(float, x.split(","))) for x in re.findall(r"\{([-\d.,]+)\}", m.group(1))]
    _rooms[inst] = r
    return r

_sheets = {}
def picture(sheet, cx, cy, w, h):
    if sheet not in _sheets:
        _sheets[sheet] = Image.open(os.path.join(ADDON, "Media", "DungeonArt", "Sheet%s.blp" % sheet)).convert("RGB")
    return _sheets[sheet].crop((cx, cy, cx + w, cy + h))

# ---------------------------------------------------------------- the same projection as the game
def bend(ctrl, x, y):
    sw, sx, sy = RUBBER_KEEP, 0.0, 0.0
    for c in ctrl:
        wgt = math.exp(-((x - c[0]) ** 2 + (y - c[1]) ** 2) / (2 * RUBBER * RUBBER))
        sw += wgt; sx += wgt * c[2]; sy += wgt * c[3]
    return sx / sw, sy / sw

def project(fit, ctrl, x, y):
    a, b, tx, ty = fit
    bx, by = bend(ctrl, x, y)
    return a * x - b * y + tx + bx, b * x + a * y + ty + by

def floor_mask(pic, fit, rooms):
    w, h = pic.size
    X = np.asarray(pic, dtype=np.float32).reshape(-1, 3) / 255
    rng = np.random.default_rng(0)
    sample = X[rng.choice(len(X), min(20000, len(X)), replace=False)]
    C = sample[rng.choice(len(sample), K, replace=False)]
    for _ in range(20):
        lab = ((sample[:, None, :] - C[None]) ** 2).sum(-1).argmin(1)
        C = np.array([sample[lab == k].mean(0) if (lab == k).any() else C[k] for k in range(K)])
    lab = ((X[:, None, :] - C[None]) ** 2).sum(-1).argmin(1).reshape(h, w)
    floor = lab == int(C.sum(1).argmax())
    rm = Image.new("L", (w, h), 0); d = ImageDraw.Draw(rm)
    a, b, tx, ty = fit
    P = lambda x, y: (a * x - b * y + tx, b * x + a * y + ty)
    for r in rooms:
        x0, y0 = min(r[0], r[4]) - ROOM_PAD, min(r[1], r[5]) - ROOM_PAD
        x1, y1 = max(r[0], r[4]) + ROOM_PAD, max(r[1], r[5]) + ROOM_PAD
        d.polygon([P(x0, y0), P(x1, y0), P(x1, y1), P(x0, y1)], fill=255)
    mask = floor & (np.asarray(rm) > 0)
    mi = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5))
    mi = mi.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.MinFilter(5))
    return np.asarray(mi) > 100

def in_rooms(rooms, x, y):
    for r in rooms:
        if min(r[0], r[4]) - ROOM_PAD <= x <= max(r[0], r[4]) + ROOM_PAD and min(r[1], r[5]) - ROOM_PAD <= y <= max(r[1], r[5]) + ROOM_PAD:
            return True
    return False

# ---------------------------------------------------------------- the work
class Level:
    """everything needed for one level (and for its preview)"""
    def __init__(self, inst, mapkey, sheet, cx, cy, w, h, fit, ctrl):
        self.inst, self.mapkey, self.fit, self.ctrl0 = inst, mapkey, fit, list(ctrl or [])
        self.w, self.h = w, h
        self.scale = math.hypot(fit[0], fit[1])
        self.rooms = rooms_of(inst)
        self.pts = [p for seg in trails().get(inst, {}).get(mapkey, []) for p in seg]
        if self.rooms: self.pts = [p for p in self.pts if in_rooms(self.rooms, *p)]
        self.pic = picture(sheet, cx, cy, w, h)
        self.floor = floor_mask(self.pic, fit, self.rooms) if self.rooms else np.ones((h, w), bool)
        m = max(1, round(INSIDE_YD * self.scale))
        inner = Image.fromarray((self.floor * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(2 * m + 1))
        self.inner = np.asarray(inner) > 100

    def pull(self, px, py):
        """(dx, dy) px from (px, py) onto the drawn floor; (0, 0) when on it; None when not understood"""
        ix, iy = int(round(px)), int(round(py))
        if not (0 <= ix < self.w and 0 <= iy < self.h): return None
        if self.floor[iy, ix]: return 0.0, 0.0
        R = int(math.ceil(MAX_PULL_YD * self.scale))
        x0, x1, y0, y1 = max(0, ix - R), min(self.w, ix + R + 1), max(0, iy - R), min(self.h, iy + R + 1)
        ys, xs = np.nonzero(self.inner[y0:y1, x0:x1])
        if len(xs) == 0: return None
        d2 = (xs + x0 - px) ** 2 + (ys + y0 - py) ** 2
        k = int(d2.argmin())
        if d2[k] > R * R: return None
        return float(xs[k] + x0 - px), float(ys[k] + y0 - py)

    def score(self, ctrl):
        """share of trail points on the drawn floor, mean distance (yd) off it"""
        on, dist, n = 0, 0.0, 0
        for x, y in self.pts:
            px, py = project(self.fit, ctrl, x, y)
            p = self.pull(px, py)
            if p is None: continue
            n += 1
            if p == (0.0, 0.0): on += 1
            dist += math.hypot(*p) / self.scale
        return (on / n if n else 0.0), (dist / n if n else 0.0), n

    def solve(self):
        """the ctrl list: bosses / entrance + one point per walked cell; the boss list itself when it does not help"""
        if len(self.pts) < MIN_PTS: return self.ctrl0
        # cells (fixed): where the trail points are
        cells = {}
        for x, y in self.pts:
            cells.setdefault((math.floor(x / CELL_YD), math.floor(y / CELL_YD)), []).append((x, y))
        groups = [c for c in sorted(cells.values(), key=len, reverse=True) if len(c) >= MIN_PTS]
        groups = groups[:max(0, MAX_CTRL - len(self.ctrl0))]
        if not groups: return self.ctrl0
        locs = [(sum(p[0] for p in g) / len(g), sum(p[1] for p in g) / len(g)) for g in groups]
        n0 = len(self.ctrl0)
        P = np.array([[c[0], c[1]] for c in self.ctrl0] + locs)
        D2 = ((P[:, None, :] - P[None, :, :]) ** 2).sum(-1)
        Wm = np.exp(-D2 / (2 * RUBBER * RUBBER))
        A = Wm / (RUBBER_KEEP + Wm.sum(1, keepdims=True))
        M = np.vstack([A, math.sqrt(RIDGE) * np.eye(len(P))])
        cur, best, best_score = self.ctrl0, self.ctrl0, self.score(self.ctrl0)
        for _ in range(PASSES):
            # target at each cell: the bend there now + the mean pull of its points onto the floor (points on the
            # floor pull 0, so a cell where people walk on the drawing keeps its shape)
            T = [[c[2], c[3]] for c in self.ctrl0]
            for g, (lx, ly) in zip(groups, locs):
                bx, by = bend(cur, lx, ly)
                pulls = [p for p in (self.pull(*project(self.fit, cur, x, y)) for x, y in g) if p is not None]
                if pulls:
                    bx += sum(p[0] for p in pulls) / len(pulls)
                    by += sum(p[1] for p in pulls) / len(pulls)
                T.append([bx, by])
            T = np.array(T)
            V = np.linalg.lstsq(M, np.vstack([T, math.sqrt(RIDGE) * T]), rcond=None)[0]
            lim = np.abs(T).max() * 3 + 5
            V = np.clip(V, -lim, lim)
            cur = [(float(P[i, 0]), float(P[i, 1]), float(V[i, 0]), float(V[i, 1])) for i in range(len(P))]
            sc = self.score(cur)
            if (sc[0], -sc[1]) > (best_score[0], -best_score[1]): best, best_score = cur, sc
        return best

    def preview(self, ctrl, out):
        def panel(cc, title):
            im = self.pic.convert("RGBA")
            ov = np.zeros((self.h, self.w, 4), np.uint8)
            ov[self.floor] = (0, 255, 0, 60)
            im = Image.alpha_composite(im, Image.fromarray(ov, "RGBA"))
            d = ImageDraw.Draw(im)
            for x, y in self.pts:
                px, py = project(self.fit, cc, x, y)
                p = self.pull(px, py)
                col = (40, 120, 255) if p == (0.0, 0.0) else (255, 40, 40)
                d.ellipse((px - 2, py - 2, px + 2, py + 2), fill=col)
            for c in cc:
                px, py = project(self.fit, cc, c[0], c[1])
                d.rectangle((px - 3, py - 3, px + 3, py + 3), outline=(255, 220, 0))
            on, dist, n = self.score(cc)
            d.rectangle((0, 0, self.w, 22), fill=(0, 0, 0, 200))
            d.text((6, 5), "%s   on floor %.0f%%   off by %.1f yd avg   points %d   ctrl %d" % (title, on * 100, dist, n, len(cc)), fill=(255, 255, 255))
            return im
        a, b = panel(self.ctrl0, "BEFORE"), panel(ctrl, "AFTER")
        both = Image.new("RGBA", (self.w * 2 + 8, self.h), (0, 0, 0, 255))
        both.paste(a, (0, 0)); both.paste(b, (self.w + 8, 0))
        both.convert("RGB").save(out)

report = []
PREVIEW = None  # (inst, mapkey, out.png): set by make_dungeonmaps.py --preview
def refine(inst, mapkey, sheet, cx, cy, w, h, fit, ctrl):
    """called by make_dungeonmaps.py for every calibrated level: the ctrl list to write (unchanged without trails)"""
    want = PREVIEW and PREVIEW[0] == inst and PREVIEW[1] == mapkey
    if not fit or (mapkey not in trails().get(inst, {}) and not want): return ctrl
    lv = Level(inst, mapkey, sheet, cx, cy, w, h, fit, ctrl)
    new = lv.solve()
    if want:
        lv.preview(new, PREVIEW[2])
        report.append("trails preview: " + PREVIEW[2])
    if new is lv.ctrl0:
        report.append("trails inst %d map %s: %d points, nothing to change" % (inst, mapkey, len(lv.pts)))
        return ctrl
    b, a = lv.score(lv.ctrl0), lv.score(new)
    report.append("trails inst %d map %s: %d points, ctrl %d -> %d, on floor %.0f%% -> %.0f%%, off %.1f -> %.1f yd" % (
        inst, mapkey, len(lv.pts), len(lv.ctrl0), len(new), b[0] * 100, a[0] * 100, b[1], a[1]))
    return new

# ---------------------------------------------------------------- on its own: what was recorded
if __name__ == "__main__":
    args = sys.argv[1:]
    if "--sv" in args: sv_path = args[args.index("--sv") + 1]
    t = trails()
    if not t:
        print("no trails yet in", os.path.abspath(sv_path), "- play a dungeon with the add-on, /reload, run again")
    for inst, lvls in sorted(t.items()):
        for mapkey, segs in sorted(lvls.items()):
            print("inst %d map %s: %d segments, %d points" % (inst, mapkey, len(segs), sum(len(s) for s in segs)))
