"""Makes Data/QuestObjects.lua: the quest objects inside the dungeons (local tool, not shipped).
  WHICH objects and their quests: the QuestieDB add-on (GPL-3.0, the Questie team), read offline (_tools/qdb.py):
    objects that are a quest objective, start or end a quest, or drop an item a quest needs.
  WHERE (classic dungeons): cMaNGOS classic-db (GPL-3.0), table gameobject (+ gameobject_spawn_entry).
  WHERE (anything the players' games passed on, also the dungeons new in Forever): the collector's "O" and "U"
    records (Share/Collect.lua, RunbookShareDB in the SavedVariables), when a quest moved on right after.
  Each spot goes on the level whose picture holds it (inside the cave's shape, at the height of that level).
Usage (from the Runbook folder):
  python _tools/make_questobjects.py [classic-db folder] [SavedVariables/Runbook.lua]
  (classic-db folder default: Interface/_data/cmangos-classic-db, with ClassicDB_*.sql.gz from github.com/cmangos/classic-db)"""
import glob, gzip, json, math, os, re, sys
from collections import defaultdict
import numpy as np
from PIL import Image
from lupa import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from qdb import QDB

ROOT = os.path.dirname(HERE)
ADDONS = os.path.dirname(ROOT)
DBDIR = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ADDONS, "..", "_data", "cmangos-classic-db")
SVS = glob.glob(os.path.join(ADDONS, "..", "..", "WTF", "Account", "*", "SavedVariables", "Runbook.lua"))
SV = sys.argv[2] if len(sys.argv) > 2 else (SVS[0] if SVS else None)


def s(v):
    return v.decode("utf-8", "replace") if isinstance(v, bytes) else v


# ---------------------------------------------------------------- the add-on's own map data
lua = LuaRuntime()
lua.execute("NA = {}")
load = lua.eval("function(s) assert(load(s))('Runbook', NA) end")
for f in ("DungeonMapData", "BlizzMaps"):
    load(open(os.path.join(ROOT, "Data", f + ".lua"), encoding="utf-8").read())
NA = lua.globals().NA
DMD, BM = NA.DungeonMapData, NA.BlizzMaps


def tolist(t):
    return [t[i] for i in range(1, len(t) + 1)] if t is not None else []


class Level:
    def __init__(self, inst, lv):
        self.inst, self.map = inst, str(lv.map)
        self.b = BM[self.map]
        self.fit = tolist(lv.fit) if lv.fit is not None else None
        self.ctrl = [tolist(c) for c in tolist(lv.ctrl)] if lv.ctrl is not None else []
        self.zlo, self.zhi = lv.zlo, lv.zhi
        self.zs = []  # heights of the bosses on this level (cMaNGOS)
        if self.b is not None:
            self.w, self.h = self.b.w, self.b.h
            self.mask = np.array(Image.open(os.path.join(ROOT, "Media", "Masks", self.b.mask + ".tga")).getchannel("A")) if self.b.mask else None
        else:
            self.w, self.h, self.mask = lv.w, lv.h, None
        if self.zlo is not None:
            self.zs += [self.zlo, self.zhi]

    def can(self):
        return self.b is not None or self.fit is not None

    def project(self, x, y):
        if self.b is not None:
            r = self.b.region
            return (r[4] + x) / (r[4] - r[3]), (r[2] + y) / (r[2] - r[1])
        f = self.fit
        px, py = f[0] * x - f[1] * y + f[2], f[1] * x + f[0] * y + f[3]
        if self.ctrl:
            sw, sx, sy = 0.08, 0, 0
            for c in self.ctrl:
                w = math.exp(-((x - c[0]) ** 2 + (y - c[1]) ** 2) / (2 * 45 * 45))
                sw, sx, sy = sw + w, sx + w * c[2], sy + w * c[3]
            px, py = px + sx / sw, py + sy / sw
        return px / self.w, py / self.h

    def inside(self, x, y):
        # 0 = in the cave, 1 = in the picture but outside the cave, 2 = outside the picture
        u, v = self.project(x, y)
        if not (0 <= u <= 1 and 0 <= v <= 1):
            return 2
        if self.mask is None:
            return 0
        side = max(self.w, self.h); n = self.mask.shape[0]
        px = ((side - self.w) / 2 + u * self.w) / side * n; py = ((side - self.h) / 2 + v * self.h) / side * n
        if not (0 <= px < n and 0 <= py < n):
            return 2
        # a little room round the cave's edge (objects stand against walls)
        y0, y1, x0, x1 = max(0, int(py) - 3), min(n, int(py) + 4), max(0, int(px) - 3), min(n, int(px) + 4)
        return 0 if self.mask[y0:y1, x0:x1].max() > 128 else 1

    def dz(self, z):
        if not self.zs:
            return None
        lo, hi = min(self.zs) - 15, max(self.zs) + 15
        return lo - z if z < lo else (z - hi if z > hi else 0)


levels = defaultdict(list)
for inst, d in DMD.items():
    for lv in tolist(d):
        L = Level(int(inst), lv)
        if L.can():
            levels[int(inst)].append(L)

# ---------------------------------------------------------------- cMaNGOS: objects and boss heights
cache = os.path.join(DBDIR, "runbook_cache.json")
if os.path.exists(cache):
    CM = json.load(open(cache))
else:
    gz = sorted(glob.glob(os.path.join(DBDIR, "ClassicDB_*.sql.gz")))
    sql = gzip.open(gz[-1], "rt", encoding="utf-8", errors="replace").read() if gz else open(os.path.join(DBDIR, "classicdb.sql"), encoding="utf-8", errors="replace").read()

    def rows(table):
        for m in re.finditer(r"INSERT INTO `%s` VALUES (.*?);\n" % table, sql, re.S):
            for row in re.findall(r"\(([^()]*)\)", m.group(1)):
                yield row.split(",")
    maps = set(levels)
    CM = {"go": [[int(f[0]), int(f[1]), int(f[2]), float(f[4]), float(f[5]), float(f[6])] for f in rows("gameobject") if int(f[2]) in maps],
          "entry": [[int(f[0]), int(f[1])] for f in rows("gameobject_spawn_entry")],
          "cr": [[int(f[1]), int(f[2]), float(f[4]), float(f[5]), float(f[6])] for f in rows("creature") if int(f[2]) in maps]}
    json.dump(CM, open(cache, "w"))

# boss heights for each level: the creature standing where our boss mark is
for inst, lvs in levels.items():
    crs = [c for c in CM["cr"] if c[1] == inst]
    for L in lvs:
        if L.b is None or L.b.bosses is None:
            continue
        for bb in tolist(L.b.bosses):
            bx, by = bb[2], bb[3]
            best = min(crs, key=lambda c: math.hypot(-c[3] - bx, -c[2] - by), default=None)
            if best and math.hypot(-best[3] - bx, -best[2] - by) < 4:
                L.zs.append(best[4])

# ---------------------------------------------------------------- QuestieDB: which objects, for which quests
qdb = QDB(os.path.join(ADDONS, "QuestieDB", "QuestieDB_Forever.toc"))
objq = defaultdict(set)        # object id -> quests
itemq = defaultdict(set)       # item id -> quests that need it
qname = {}


def objects_of(givers):
    # questgivers: { npcs, objects, items } (a list, or a map with the missing parts left out)
    if isinstance(givers, dict):
        return givers.get(2) or []
    if isinstance(givers, list) and len(givers) > 1:
        return givers[1] or []
    return []


def ids_of(lst):
    out = []
    for o in lst or []:
        if isinstance(o, list) and o:
            out.append(o[0])
        elif isinstance(o, int):
            out.append(o)
    return out


for q in qdb.ids("Quest"):
    name = s(qdb.get("Quest", q, "name"))
    if not name:
        continue
    touched = False
    for o in objects_of(qdb.get("Quest", q, "startedBy")) + objects_of(qdb.get("Quest", q, "finishedBy")):
        objq[o].add(q); touched = True
    ob = qdb.get("Quest", q, "objectives") or {}
    if isinstance(ob, list):
        ob = {i + 1: v for i, v in enumerate(ob)}
    for o in ids_of(ob.get(2)):
        objq[o].add(q); touched = True
    for it in ids_of(ob.get(3)) + ids_of(qdb.get("Quest", q, "requiredSourceItems")):
        itemq[it].add(q); touched = True
    if touched:
        qname[q] = name

for it, qs in itemq.items():
    # only quest items (class 12): ore, herbs, cloth and the random chests that also drop them are left out
    if qdb.get("Item", it, 12) != 12:
        continue
    for o in qdb.get("Item", it, "objectDrops") or []:
        objq[o] |= qs

print(f"QuestieDB: {len(objq)} quest objects, {len(itemq)} quest items")

# ---------------------------------------------------------------- spots
entry = defaultdict(list)
for g, e in CM["entry"]:
    entry[g].append(e)
spots = defaultdict(list)       # level map -> [key, x, y]
used = {}                       # key -> { n, q }
report = defaultdict(lambda: defaultdict(int))


def place(inst, key, x, y, z):
    lvs = levels.get(inst)
    if not lvs:
        report[inst]["no level drawn"] += 1
        return
    cands = [(L.inside(x, y), L.dz(z), L) for L in lvs]
    ins = [c for c in cands if c[0] == 0]
    if not ins:
        report[inst]["outside the caves"] += 1
        return
    if len(ins) > 1:
        known = [c for c in ins if c[1] is not None]
        if known:
            ins = sorted(known, key=lambda c: c[1])
            if ins[0][1] > 25:
                report[inst]["height fits no level"] += 1
                return
        else:
            report[inst]["level unsure"] += 1
            return
    L = ins[0][2]
    for k, sx, sy in spots[L.map]:
        if k == key and math.hypot(sx - x, sy - y) < 3:
            return  # the same object twice
    spots[L.map].append([key, round(x, 1), round(y, 1)])
    report[inst]["placed"] += 1


for g, oid, m, px, py, pz in CM["go"]:
    for o in ([oid] if oid else entry.get(g, [])):
        if o in objq:
            key = "o%d" % o
            if key not in used:
                used[key] = {"n": s(qdb.get("Object", o, "name")) or "?", "q": sorted(objq[o])}
            place(m, key, -py, -px, pz)

# the players' own records: an object used / a quest item used inside a dungeon, then a quest moved on
if SV:
    lua2 = LuaRuntime()
    lua2.execute(open(SV, encoding="utf-8").read())
    share = lua2.globals().RunbookShareDB
    recs = list(share.recs.keys()) if share and share.recs else []
    seen = defaultdict(list)
    for r in recs:
        f = r.split(";")
        if f[0] not in ("O", "U") or not f[1].startswith("i"):
            continue
        try:
            inst, idn, x, y, z, q = int(f[1][1:]), int(f[2]), float(f[3]), float(f[4]), float(f[5]), int(f[6])
        except (ValueError, IndexError):
            continue
        if q == 0:
            continue
        key = ("o%d" if f[0] == "O" else "u%d") % idn
        seen[(inst, key)].append((x, y, z, q))
    for (inst, key), pts in seen.items():
        ent = "Object" if key[0] == "o" else "Item"
        name = s(qdb.get(ent, int(key[1:]), "name")) or "?"
        qs = sorted({p[3] for p in pts})
        for q in qs:
            if q not in qname:
                qname[q] = s(qdb.get("Quest", q, "name")) or ("Quest " + str(q))
        u = used.setdefault(key, {"n": name, "q": []})
        u["q"] = sorted(set(u["q"]) | set(qs))
        if key[0] == "u":
            u["use"] = True
        x = sum(p[0] for p in pts) / len(pts); y = sum(p[1] for p in pts) / len(pts); z = sum(p[2] for p in pts) / len(pts)
        place(inst, key, x, y, z)
    print(f"players' records: {len(seen)} objects / items with a quest")

# ---------------------------------------------------------------- write
placed = {k for lv in spots.values() for k, _, _ in lv}
used = {k: v for k, v in used.items() if k in placed}
quests = sorted({q for v in used.values() for q in v["q"]})


def lstr(t):
    return '"' + t.replace("\\", "\\\\").replace('"', '\\"') + '"'


out = ["-- GENERATED by _tools/make_questobjects.py - do not edit by hand.",
       "-- Quest objects inside the dungeons: which objects and their quests from QuestieDB (GPL-3.0, the Questie team),",
       "-- their places from cMaNGOS classic-db (GPL-3.0) and from what the players' games passed on (Share/Collect.lua).",
       "-- objects[key] = { n = name, q = { quests }, use = true for a quest item used there }  (key o<object id> / u<item id>)",
       "-- quests[id]   = name",
       "-- levels[level map id] = { { key, x, y }, ... }  (screen yards: x east, y south)",
       "local ADDON, NA = ...", "", "NA.QuestObjects = {", "    objects = {"]
for k in sorted(used, key=lambda k: (k[0], int(k[1:]))):
    v = used[k]
    out.append("        %s = { n = %s, q = { %s }%s }," % (k, lstr(v["n"]), ", ".join(map(str, v["q"])), ", use = true" if v.get("use") else ""))
out += ["    },", "    quests = {"]
for q in quests:
    out.append("        [%d] = %s," % (q, lstr(qname.get(q, "Quest %d" % q))))
out += ["    },", "    levels = {"]
for m in sorted(spots, key=lambda m: (len(m), m)):
    out.append('        ["%s"] = {' % m)
    for k, x, y in sorted(spots[m]):
        out.append('            { "%s", %.1f, %.1f },' % (k, x, y))
    out.append("        },")
out += ["    },", "}", ""]
open(os.path.join(ROOT, "Data", "QuestObjects.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out))

print("\nper dungeon:")
for inst in sorted(report):
    print(f"  {inst:>5}: " + ", ".join(f"{k} {v}" for k, v in sorted(report[inst].items())))
print(f"\n{len(used)} objects, {sum(len(v) for v in spots.values())} spots on {len(spots)} levels, {len(quests)} quests")
