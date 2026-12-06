#!/usr/bin/env python3
"""Builds Data/DungeonMapData.lua and Data/Anchors.lua for the "you are here" dungeon map.

INFORMATION taken from other add-ons (mechanisms are ours):
  * Leatrix_Maps  : which map picture/level each dungeon has, where on the 4096x4096 sheets it sits,
                    entrance / level-link / boss pins (0..1 on the picture).
  * DungeonMaps   : real world position of every boss (Data/Bosses.lua, screen yards x=east y=south),
                    and the flight points used as GPS anchors (Data/Anchors.lua).
For every level we fit  picture = f(world)  (rotation + uniform scale + shift) from the bosses both
sources know. Walked trails (Maps/Trails.lua, saved by the add-on) add extra "rubber sheet" points: trailctrl.py.
Run:  python make_dungeonmaps.py  [AddOns folder] [--sv <SavedVariables file>] [--preview <inst> <level> <out.png>]
"""
import math, re, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trailctrl

_args = sys.argv[1:]
if "--sv" in _args:
    _i = _args.index("--sv"); trailctrl.sv_path = _args[_i + 1]; del _args[_i:_i + 2]
if "--preview" in _args:
    _i = _args.index("--preview"); trailctrl.PREVIEW = (int(_args[_i + 1]), _args[_i + 2], _args[_i + 3]); del _args[_i:_i + 4]
ADDONS = _args[0] if _args else os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEATRIX = os.path.join(ADDONS, "Leatrix_Maps", "Leatrix_Maps.lua")
DM_BOSSES = os.path.join(ADDONS, "DungeonMaps", "Data", "Bosses.lua")
DM_ANCHORS = os.path.join(ADDONS, "DungeonMaps", "Data", "Anchors.lua")
OUT = os.path.join(os.path.dirname(__file__), "..", "Data")

# ---------------------------------------------------------------- tiny Lua table parser
TOK = re.compile(r'\s+|--[^\n]*|(\.\.)|(-?\d+\.?\d*(?:[eE][-+]?\d+)?)|"((?:[^"\\]|\\.)*)"|([A-Za-z_]\w*)|([{}\[\],=])')

def tokenize(text):
    out, pos = [], 0
    while pos < len(text):
        m = TOK.match(text, pos)
        if not m:
            raise ValueError("bad token at %r" % text[pos:pos + 40])
        pos = m.end()
        if m.group(1): out.append(("op", ".."))
        elif m.group(2) is not None: out.append(("num", float(m.group(2))))
        elif m.group(3) is not None: out.append(("str", m.group(3).replace('\\"', '"')))
        elif m.group(4): out.append(("id", m.group(4)))
        elif m.group(5): out.append(("op", m.group(5)))
    return out

class P:
    def __init__(self, toks): self.t, self.i = toks, 0
    def peek(self): return self.t[self.i] if self.i < len(self.t) else (None, None)
    def nxt(self): v = self.t[self.i]; self.i += 1; return v
    def expr(self):
        v = self.term()
        while self.peek() == ("op", ".."):
            self.nxt(); v = str(v) + str(self.term())
        return v
    def term(self):
        k, v = self.nxt()
        if k in ("num", "str"): return v
        if k == "id":
            if v == "nil": return None
            if v == "true": return True
            if v == "false": return False
            if v == "L" and self.peek() == ("op", "["):
                self.nxt(); s = self.expr(); self.nxt(); return s
            return ("id", v)
        if (k, v) == ("op", "{"): return self.table()
        raise ValueError("unexpected %r" % ((k, v),))
    def table(self):
        arr, rec = [], {}
        while True:
            if self.peek() == ("op", "}"): self.nxt(); break
            if self.peek() == ("op", "["):
                self.nxt(); key = self.expr(); self.nxt(); self.nxt()  # ] =
                rec[key] = self.expr()
            elif self.peek()[0] == "id" and self.t[self.i + 1] == ("op", "="):
                key = self.nxt()[1]; self.nxt(); rec[key] = self.expr()
            else:
                arr.append(self.expr())
            if self.peek() == ("op", ","): self.nxt()
        return {"arr": arr, "rec": rec}

def parse_table_at(text, start):
    """parse the table whose '{' is the first brace at/after start"""
    i = text.index("{", start)
    # find matching brace (skipping strings)
    depth, j, instr = 0, i, False
    while True:
        c = text[j]
        if instr:
            if c == "\\": j += 1
            elif c == '"': instr = False
        elif c == '"': instr = True
        elif c == "-" and text.startswith("--", j):
            j = text.index("\n", j)
            continue
        elif c == "{": depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0: break
        j += 1
    return P(tokenize(text[i:j + 1])).term()

# ---------------------------------------------------------------- read Leatrix
lt = open(LEATRIX, encoding="utf-8").read()
art = parse_table_at(lt, lt.index("local dungeonArt = {"))
pins = parse_table_at(lt, lt.index("local dungeonPins = {"))

def norm(s): return re.sub(r"[^a-z0-9]", "", s.lower())

# ---------------------------------------------------------------- read DungeonMaps bosses
dm = open(DM_BOSSES, encoding="utf-8").read()
dmboss = {}
dmcenter = {}
for m in re.finditer(r"^B\[(\d+)\] = \{", dm, re.M):
    t = parse_table_at(dm, m.start() + len(m.group(0)) - 1)
    inst = int(m.group(1))
    allpos = []
    names = {}   # normalized name -> (x,y,z)
    ids = {}     # creature id -> (x,y,z)
    for sect in ("bosses", "rares"):
        for row in t["rec"].get(sect, {"arr": []})["arr"]:
            a = row["arr"]
            if sect == "bosses":
                name, poss, flags = a[2], a[4]["arr"], a[7] if len(a) > 7 else 0
                if not poss or (int(flags or 0) & 3): continue
            else:
                name, poss, flags = a[1], a[3]["arr"], 0
                if not poss: continue
            if len(poss) != 1: continue
            xyz = tuple(poss[0]["arr"][:3])
            allpos.append(xyz)
            names[norm(name)] = xyz
            if sect == "rares": ids[int(a[0])] = xyz
    dmboss[inst] = (names, ids)
    dmcenter[inst] = allpos

# ---------------------------------------------------------------- read DungeonMaps portals (the instance's entrance)
# Maps.lua: M[id] = { ... portals = {{x, y, z}, ...} ... } in screen yards (x east, y south) - the same frame as the bosses
DM_MAPS = os.path.join(ADDONS, "DungeonMaps", "Data", "Maps.lua")
dmportals = {}
_mt = open(DM_MAPS, encoding="utf-8", errors="replace").read()
for m in re.finditer(r"^M\[(\d+)\] = \{", _mt, re.M):
    end = _mt.find("\nM[", m.end())
    block = _mt[m.end(): end if end > 0 else len(_mt)]
    pm = re.search(r"portals = \{(.*?)\},\s*\n", block)
    if pm:
        pts_ = [tuple(float(v) for v in t.split(",")) for t in re.findall(r"\{([-\d.]+,[-\d.]+,[-\d.]+)\}", pm.group(1))]
        if pts_: dmportals[int(m.group(1))] = pts_

ENTRANCE_WEIGHT = 2 # the entrance counts like two bosses: its position is exact (game data), and it lies at the map's edge

# ---------------------------------------------------------------- fit
def fit_similarity(pts):
    """pts: [(sx, sy, px, py)] -> (a, b, tx, ty): px = a*sx - b*sy + tx ; py = b*sx + a*sy + ty"""
    n = len(pts)
    mx = sum(p[0] for p in pts) / n; my = sum(p[1] for p in pts) / n
    mu = sum(p[2] for p in pts) / n; mv = sum(p[3] for p in pts) / n
    num_a = num_b = den = 0.0
    for sx, sy, px, py in pts:
        x, y, u, v = sx - mx, sy - my, px - mu, py - mv
        num_a += x * u + y * v
        num_b += x * v - y * u
        den += x * x + y * y
    if den < 1e-6: return None
    a, b = num_a / den, num_b / den
    return a, b, mu - (a * mx - b * my), mv - (b * mx + a * my)

def residuals(f, pts):
    a, b, tx, ty = f
    return [math.hypot(a * sx - b * sy + tx - px, b * sx + a * sy + ty - py) for sx, sy, px, py in pts]

# ---------------------------------------------------------------- build
SHEET = {None: "1", "2": "2", "3": "3", "4": "4"}
report, instances = [], []
for inst_key, lvls in sorted(art["rec"].items()):
    inst = int(inst_key)
    names, ids = dmboss.get(inst, ({}, {}))
    levels = []
    for lv in lvls["arr"]:
        a = lv["arr"]
        while len(a) < 8: a.append(None)
        mapid, lname, _, cx, cy, _, h, sheetkey = a[:8]
        mapkey = str(int(mapid)) if isinstance(mapid, float) else str(mapid)
        pr = pins["rec"].get(float(mapid) if isinstance(mapid, float) else mapid) or pins["rec"].get(mapkey)
        pr = pr["arr"] if pr else []
        h = int(h or 683); W = 1024
        outpins, pts, zs = [], [], []
        entrance_uv = None
        seen = {}
        for p in pr:
            pa = p["arr"]
            if pa[0] == "boss": seen[int(pa[3])] = seen.get(int(pa[3]), 0) + 1
        for p in pr:
            pa = p["arr"]
            kind = pa[0]
            if kind == "entrance":
                outpins.append(("entrance", pa[1], pa[2]))
                entrance_uv = (pa[1] * W, pa[2] * h)
            elif kind == "level":
                outpins.append(("level", pa[1], pa[2], str(int(pa[3])) if isinstance(pa[3], float) else str(pa[3]), bool(len(pa) > 4 and pa[4])))
            elif kind == "boss":
                nm = re.sub(r"\s*<.*?>", "", pa[4]).strip()
                disp = int(pa[6]) if len(pa) > 6 and isinstance(pa[6], (int, float)) else 0
                sty = int(pa[7]) if len(pa) > 7 and isinstance(pa[7], (int, float)) else 0
                outpins.append(("boss", pa[1], pa[2], int(pa[3]), nm, int(pa[5]), disp, sty))
                if seen[int(pa[3])] != 1: continue
                world = ids.get(int(pa[3]))
                if not world:
                    for part in re.split(r"\s*/\s*", nm):
                        world = names.get(norm(part))
                        if world: break
                if world:
                    pts.append((world[0], world[1], pa[1] * W, pa[2] * h)); zs.append(world[2])
        portals = dmportals.get(inst, [])
        if entrance_uv and portals:
            pick = portals[0] if len(portals) == 1 else None
            if pick is None and len(pts) >= 2:
                f0 = fit_similarity(pts)
                if f0:
                    pick = min(portals, key=lambda q: residuals(f0, [(q[0], q[1], entrance_uv[0], entrance_uv[1])])[0])
            if pick:
                for _ in range(ENTRANCE_WEIGHT):
                    pts.append((pick[0], pick[1], entrance_uv[0], entrance_uv[1]))
        f = None; res = None; used = len(pts)
        if len(pts) >= 2:
            f = fit_similarity(pts)
            if f and len(pts) >= 4:
                r = residuals(f, pts)
                keep = [p for p, e in zip(pts, r) if e < 70]
                if 3 <= len(keep) < len(pts):
                    pts = keep; f = fit_similarity(pts); used = len(pts)
            if f: res = sum(residuals(f, pts)) / len(pts)
        if f and (res > 45 or abs(math.degrees(math.atan2(f[1], f[0]))) > 30):
            report.append("inst %-5d map %-8s %-28s REJECTED (err=%.0fpx rot=%.0f)" % (inst, mapkey, (lname or "")[:28], res, math.degrees(math.atan2(f[1], f[0]))))
            f = None
        if f:
            ang = math.degrees(math.atan2(f[1], f[0])); sc = math.hypot(f[0], f[1])
            report.append("inst %-5d map %-8s %-28s bosses=%d  err=%.0fpx (%.1f yd)  scale=%.2f px/yd  rot=%.0f  z=%.0f..%.0f" % (
                inst, mapkey, (lname or "")[:28], used, res, res / sc, sc, ang, min(zs), max(zs)))
        else:
            report.append("inst %-5d map %-8s %-28s NOT CALIBRATED (matched %d)" % (inst, mapkey, (lname or "")[:28], len(pts)))
        # "rubber sheet": at each control point (boss / entrance) how far the picture is from the fit, so the game can
        # bend the fit locally until it lands exactly on the drawing there (Maps/MapWindow.lua project())
        ctrl = []
        if f:
            a_, b_, tx_, ty_ = f
            seen_c = set()
            for sx, sy, px, py in pts:
                if (sx, sy) in seen_c: continue
                seen_c.add((sx, sy))
                ctrl.append((sx, sy, px - (a_ * sx - b_ * sy + tx_), py - (b_ * sx + a_ * sy + ty_)))
            # where players walked off the drawn corridors: more points (unchanged when there are no trails)
            ctrl = trailctrl.refine(inst, mapkey, SHEET[sheetkey], int(cx), int(cy), W, h, f, ctrl)
        levels.append(dict(map=mapkey, name=lname, sheet=SHEET[sheetkey], cx=int(cx), cy=int(cy), w=W, h=h,
                           fit=f, ctrl=ctrl, zlo=min(zs) if zs else None, zhi=max(zs) if zs else None, pins=outpins, matched=used))
    instances.append((inst, levels))


# ---------------------------------------------------------------- outdoor zone of every dungeon (for the right click "one step out")
icons = open(os.path.join(ADDONS, "Leatrix_Maps", "Leatrix_Maps_Icons.lua"), encoding="utf-8", errors="replace").read()
names_by_inst = {}
for m in re.finditer(r'\{(\d+), "([^"]+)"\}', lt[lt.index("local previewList = {"):][:6000]):
    names_by_inst[int(m.group(1))] = m.group(2)
zone_of_name = {}
curzone = None
for line in icons.splitlines():
    zm = re.search(r'\[(\d{3,4})\] = \{\s*$', line)
    if zm: curzone = int(zm.group(1))
    for dm in re.finditer(r'\{"Dunraid", ([0-9.]+), ([0-9.]+), L\["[^"]+"\], (.*?), (?:dnTex|rdTex|dtTex|[a-zA-Z]+Tex)', line):
        for nm in re.findall(r'L\["([^"]+)"\]', dm.group(3)):
            zone_of_name.setdefault(nm, (curzone, float(dm.group(1)) / 100, float(dm.group(2)) / 100))
    for dm in re.finditer(r'\{"(?:Dungeon|Raid)", ([0-9.]+), ([0-9.]+), (.*?), (?:dnTex|rdTex)', line):
        for nm in re.findall(r'L\["([^"]+)"\]', dm.group(3)):
            zone_of_name.setdefault(nm, (curzone, float(dm.group(1)) / 100, float(dm.group(2)) / 100))
    for dm in re.finditer(r'\{"(?:Dungeon|Raid)", ([0-9.]+), ([0-9.]+), L\["([^"]+)"\]', line):
        zone_of_name.setdefault(dm.group(3), (curzone, float(dm.group(1)) / 100, float(dm.group(2)) / 100))
def zone_for(inst):
    z = zone_full(inst)
    return z[0] if z else None
def zone_pos(inst):
    z = zone_full(inst)
    return ("zx=%.4f, zy=%.4f, " % (z[1], z[2])) if z else ""
def zone_full(inst):
    nm = names_by_inst.get(inst)
    if not nm: return None
    if nm in zone_of_name: return zone_of_name[nm]
    for k, v in zone_of_name.items():
        if k.startswith(nm) or nm.startswith(k.split(" (")[0]): return v
    base = lambda t: re.sub(r"^The ", "", t).lower()
    for k, v in zone_of_name.items():
        if base(nm) in base(k) or base(k) in base(nm): return v


# ---------------------------------------------------------------- write Lua
def num(v): return ("%.4f" % v).rstrip("0").rstrip(".") if isinstance(v, float) else str(v)
def q(s): return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'

out = ["-- GENERATED by _tools/make_dungeonmaps.py — do not edit by hand.",
       "-- Pictures/pins: Leatrix_Maps (art from the game, DungeonJournal/Exehn, Santiago Reyes). Boss world positions: cMaNGOS classic-db (GPL-3.0), read from DungeonMaps/Data/Bosses.lua.",
       "-- level: map = id, sheet = Media/DungeonArt/Sheet<N>.blp, cx,cy,w,h = rectangle on the 4096x4096 sheet,",
       "-- fit = {a,b,tx,ty}: px = a*x - b*y + tx ; py = b*x + a*y + ty  (x,y = screen yards: x east, y south), zlo/zhi = boss heights.",
       "-- pins: {\"entrance\",u,v} {\"level\",u,v,toMap,up} {\"boss\",u,v,npcId,name,level}   (u,v = 0..1 on the picture)",
       "local _, NA = ...", "NA.DungeonMapData = {"]
for inst, levels in instances:
    ap = dmcenter.get(inst) or []
    if ap:
        xs=[p[0] for p in ap]; ys=[p[1] for p in ap]; zs_=[p[2] for p in ap]
        out.append("  [%d] = { zone=%s, %scenter={%.1f,%.1f,%.1f}, spread=%d," % (inst, zone_for(inst) or "nil", zone_pos(inst), (min(xs)+max(xs))/2, (min(ys)+max(ys))/2, sum(zs_)/len(zs_), max(max(xs)-min(xs), max(ys)-min(ys))/2+80))
    else:
        out.append("  [%d] = { zone=%s, %s" % (inst, zone_for(inst) or "nil", zone_pos(inst)))
    for lv in levels:
        f = lv["fit"]
        fit = "{%s}" % ",".join("%.5f" % x for x in f) if f else "nil"
        if lv.get("ctrl"):
            fit += ", ctrl={%s}" % ",".join("{%.1f,%.1f,%.1f,%.1f}" % c for c in lv["ctrl"])
        z = "zlo=%s, zhi=%s, " % (num(lv["zlo"]), num(lv["zhi"])) if lv["zlo"] is not None else ""
        ps = []
        for p in lv["pins"]:
            if p[0] == "entrance": ps.append('{"entrance",%s,%s}' % (num(p[1]), num(p[2])))
            elif p[0] == "level": ps.append('{"level",%s,%s,%s,%s}' % (num(p[1]), num(p[2]), q(p[3]), "true" if p[4] else "false"))
            else: ps.append('{"boss",%s,%s,%d,%s,%d,%d,%d}' % (num(p[1]), num(p[2]), p[3], q(p[4]), p[5], p[6], p[7]))
        out.append("    {map=%s, name=%s, sheet=%s, cx=%d, cy=%d, w=%d, h=%d, %sfit=%s,\n      pins={%s}}," % (
            q(lv["map"]), q(lv["name"]) if lv["name"] else "nil", q(lv["sheet"]), lv["cx"], lv["cy"], lv["w"], lv["h"], z, fit, ",".join(ps)))
    out.append("  },")
out.append("}")
open(os.path.join(OUT, "DungeonMapData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")

# anchors (flight points): copy the table body
an = open(DM_ANCHORS, encoding="utf-8").read()
body = an[an.index("{", an.index("ns.Anchors")):]
open(os.path.join(OUT, "Anchors.lua"), "w", encoding="utf-8", newline="\n").write(
    "-- GENERATED: the game's flight points (TaxiNodes data, read from DungeonMaps/Data/Anchors.lua), world X=north Y=west: {taxiNodeId, X, Y, Z, continent}\n"
    "local _, NA = ...\nNA.Anchors = " + body)

print("\n".join(report + trailctrl.report))
print("instances:", len(instances), " levels:", sum(len(l) for _, l in instances),
      " calibrated:", sum(1 for _, l in instances for x in l if x["fit"]))
