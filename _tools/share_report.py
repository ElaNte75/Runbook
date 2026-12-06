"""What the players' games have passed on (Share/, RunbookShareDB in the SavedVariables file), summed up:
  bosses: where each stands (mean of the close sightings), against our Data/BlizzMaps.lua places (yards apart)
  objects / quest items: where they were used, and for which quest
  corridors: how many 4-yard cells are known per dungeon
Usage (from the Runbook folder): python _tools/share_report.py [SavedVariables/Runbook.lua]
Local tool, not part of the add-on."""
import glob, math, os, sys
from collections import defaultdict
from lupa import LuaRuntime

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sv = sys.argv[1] if len(sys.argv) > 1 else glob.glob(os.path.join(ROOT, "..", "..", "..", "WTF", "Account", "*", "SavedVariables", "Runbook.lua"))[0]
lua = LuaRuntime()
lua.execute(open(sv, encoding="utf-8").read())
db = lua.globals().RunbookShareDB
if not db:
    sys.exit("no shared data yet")
recs = [k for k in db.recs.keys()] if db.recs else []
print(f"records: {len(recs)}  (ours {db.mine or 0}, heard {db.heard or 0})  reporters: {len({r.split(';')[-1] for r in recs})}")

# our places: npc name -> (map, x, y)
lua.execute("NA = {}")
lua.eval("function(s) assert(load(s))('Runbook', NA) end")(open(os.path.join(ROOT, "Data", "BlizzMaps.lua"), encoding="utf-8").read())
ours = {}
for key, b in lua.globals().NA.BlizzMaps.items():
    for i in range(1, len(b.bosses) + 1):
        ours[b.bosses[i][1]] = (key, b.bosses[i][2], b.bosses[i][3])

boss = defaultdict(list); objs = defaultdict(list); items = defaultdict(list); cells = defaultdict(set)
for r in recs:
    f = r.split(";")
    t = f[0]
    try:
        if t == "B":
            boss[(f[1], f[2], f[3])].append((float(f[4]), float(f[5]), float(f[6]), int(f[7]), f[8]))
        elif t == "O":
            objs[(f[1], f[2])].append((float(f[3]), float(f[4]), float(f[5]), f[6], f[7], f[8]))
        elif t == "U":
            items[(f[1], f[2])].append((float(f[3]), float(f[4]), float(f[5]), f[6], f[7]))
        elif t == "R":
            cells[f[1]].add((int(f[2]), int(f[3]), int(f[4])))
    except (ValueError, IndexError):
        pass

print("\nBOSSES (instance, npc, name: sightings, reporters, mean place; ours)")
for (inst, npc, name), pts in sorted(boss.items()):
    best = [p for p in pts if p[3] == 1] or pts
    x = sum(p[0] for p in best) / len(best); y = sum(p[1] for p in best) / len(best); z = sum(p[2] for p in best) / len(best)
    spread = max(math.hypot(p[0] - x, p[1] - y) for p in best)
    o = ours.get(name)
    vs = f"ours {o[0]} {o[1]:.1f},{o[2]:.1f}: {math.hypot(o[1] - x, o[2] - y):.1f} yd apart" if o else "NOT IN OUR DATA"
    print(f"  {inst:>5} {npc:>6} {name[:28]:28s} {len(pts):3d} seen, {len({p[4] for p in pts})} players, at {x:.1f},{y:.1f},{z:.1f} (+-{spread:.0f}) | {vs}")

# our quest-object marks (Data/QuestObjects.lua): key -> [(level map, x, y)]
lua.eval("function(s) assert(load(s))('Runbook', NA) end")(open(os.path.join(ROOT, "Data", "QuestObjects.lua"), encoding="utf-8").read())
qmarks = defaultdict(list)
for lvmap, lst in lua.globals().NA.QuestObjects.levels.items():
    for i in range(1, len(lst) + 1):
        qmarks[lst[i][1]].append((lvmap, lst[i][2], lst[i][3]))

def vs_ours(key, x, y):
    m = qmarks.get(key)
    if not m: return "NOT IN OUR DATA"
    d, lvmap = min((math.hypot(mx - x, my - y), lv) for lv, mx, my in m)
    return f"our nearest mark {d:.1f} yd apart (level {lvmap})"

print("\nQUEST OBJECTS (where, object: uses, quests, place; inside dungeons: against our marks)")
for (where, obj), pts in sorted(objs.items()):
    qs = sorted({p[3] for p in pts if p[3] != "0"})
    x = sum(p[0] for p in pts) / len(pts); y = sum(p[1] for p in pts) / len(pts)
    cmp = vs_ours("o" + obj, x, y) if where.startswith("i") else ""
    print(f"  {where:>8} {obj:>7} {len(pts):3d} x {sorted({p[4] for p in pts})} quests {qs} at {x:.1f},{y:.1f} {cmp}")

print("\nQUEST ITEMS USED (where, item: uses, quests, place)")
for (where, item), pts in sorted(items.items()):
    qs = sorted({p[3] for p in pts if p[3] != "0"})
    cmp = vs_ours("u" + item, pts[0][0], pts[0][1]) if where.startswith("i") else ""
    print(f"  {where:>8} {item:>7} {len(pts):3d} x quests {qs} at {pts[0][0]:.1f},{pts[0][1]:.1f} {cmp}")

print("\nCORRIDORS (instance: 4-yard cells walked)")
for inst, c in sorted(cells.items()):
    print(f"  {inst:>5}: {len(c)} cells")

# ---- checks (Share/Verify.lua)
outs = defaultdict(list); flips = defaultdict(list); visits = defaultdict(list); met = defaultdict(set)
for r in recs:
    f = r.split(";")
    try:
        if f[0] == "X": outs[(f[1], f[2])].append((int(f[3]), int(f[4]), int(f[5]), int(f[6]), f[7]))
        elif f[0] == "L": flips[f[1]].append((f[2], f[3], f[4], int(f[5]), f[6], f[7]))
        elif f[0] == "S": visits[f[1]].append((int(f[2]), int(f[3]), f[4]))
        elif f[0] == "P": met[f[1]].add(f[2])
    except (ValueError, IndexError):
        pass

print("\nOUTSIDE THE PICTURE (instance, our level: 6-yard spots, game's level, x/y range)")
for (inst, lv), pts in sorted(outs.items()):
    xs = [p[1] for p in pts]; ys = [p[2] for p in pts]
    print(f"  {inst:>5} {lv:>5}: {len(pts):4d} spots, game says {sorted({p[0] for p in pts})}, x {min(xs)}..{max(xs)}, y {min(ys)}..{max(ys)}, versions {sorted({p[4] for p in pts})}")

print("\nLEVEL CHANGES BY THE ADD-ON (instance: count, quick ones < 10 s, by reason)")
for inst, ch in sorted(flips.items()):
    quick = [c for c in ch if c[3] < 10]
    why = defaultdict(int)
    for c in ch: why[c[2]] += 1
    print(f"  {inst:>5}: {len(ch)} changes, {len(quick)} quick, {dict(why)}")
    for c in quick[:10]: print(f"         {c[0]} -> {c[1]} ({c[2]}, {c[3]} s) at {c[4]},{c[5]}")

print("\nVISITS (instance: visits, mean % of time with a sure position, minutes)")
for inst, vs in sorted(visits.items()):
    print(f"  {inst:>5}: {len(vs)} visits, sure {sum(v[0] for v in vs) / len(vs):.0f}%, {sum(v[1] for v in vs)} min, versions {sorted({v[2] for v in vs})}")

print("\nRUNBOOK PLAYERS MET IN GROUPS (instance: their versions)")
for inst, vs in sorted(met.items()):
    print(f"  {inst:>5}: {sorted(vs)}")

# ---- dungeon quests (Share/VerifyQuests.lua) against Data/DungeonData.lua
lua.eval("function(s) assert(load(s))('Runbook', NA) end")(open(os.path.join(ROOT, "Data", "DungeonData.lua"), encoding="utf-8").read())
DD = lua.globals().NA.DungeonData
dq = {int(k): v for k, v in DD.quests.items()}
dname = {int(k): v.name for k, v in DD.dungeons.items()}
givers = defaultdict(list)  # quest -> [(npc key, name, [(map, x, y)])]
for key, g in DD.givers.items():
    spots = [(int(s[1]), float(s[2]), float(s[3])) for s in (g.s.values() if g.s else [])]
    for q in (g.q.values() if g.q else []):
        givers[int(q)].append((key, g.n, spots))

taken = defaultdict(list); handed = defaultdict(list); moved = defaultdict(set)
for r in recs:
    f = r.split(";")
    try:
        if f[0] == "A": taken[int(f[1])].append((f[2], f[3], f[4], f[5]))
        elif f[0] == "T": handed[int(f[1])].append((f[2], f[3], f[4], f[5]))
        elif f[0] == "D": moved[(f[1], f[2])].add((int(f[3]), f[4]))
    except (ValueError, IndexError):
        pass

def giver_check(q, giver, where, x, y):
    ours = givers.get(q, [])
    if not ours: return "not a dungeon quest in our data" if q not in dq else "dungeon quest, NO GIVER in our data"
    if not giver.startswith("c"): return f"giver {giver}; ours: {[o[1] for o in ours]}"
    match = [o for o in ours if o[0] == "n" + giver[1:]]
    if not match: return f"OTHER GIVER {giver}; ours: {[o[1] for o in ours]}"
    if where.startswith("m") and x and y:
        m = int(where[1:]); px, py = int(x) / 10000, int(y) / 10000
        d = [math.hypot(sx - px, sy - py) * 100 for (sm, sx, sy) in match[0][2] if sm == m]
        return f"right giver ({match[0][1]}), {min(d):.1f}% of the map from our mark" if d else f"right giver ({match[0][1]}), our mark is on another map"
    return f"right giver ({match[0][1]})"

print("\nQUESTS TAKEN (quest: giver, check against our data)")
for q, lst in sorted(taken.items()):
    for giver, where, x, y in lst[:3]:
        print(f"  {q:>6} {dq[q].n if q in dq else '':30.30s} {giver:>8} at {where} {x},{y}: {giver_check(q, giver, where, x, y)}")

print("\nQUESTS HANDED IN (quest: to whom)")
for q, lst in sorted(handed.items()):
    if q in dq: print(f"  {q:>6} {dq[q].n:30.30s} to {sorted({l[0] for l in lst})} at {lst[0][1]}")

print("\nQUESTS MOVED ON INSIDE DUNGEONS (instance name: quest, ours says)")
for (inst, name), qs in sorted(moved.items()):
    for q, how in sorted(qs):
        ours = dq.get(q)
        say = "NOT IN OUR DATA" if not ours else ("same dungeon" if dname.get(int(ours.d)) == name else f"OURS SAYS {dname.get(int(ours.d), ours.d)}")
        print(f"  {inst:>5} {name[:24]:24s} {q:>6} {how} {(ours.n if ours else ''):30.30s} {say}")
