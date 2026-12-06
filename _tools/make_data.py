# Turns the saved RunbookExportDB (SavedVariables) into the add-on's own Data/DungeonData.lua
import sys, re
sv, out = sys.argv[1], sys.argv[2]
text = open(sv, encoding="utf-8").read()
m = re.search(r"^RunbookExportDB = \{", text, re.M)
if not m:
    sys.exit("RunbookExportDB not found")
start = m.end() - 1
depth, i, instr = 0, start, None
while i < len(text):
    c = text[i]
    if instr:
        if c == "\\": i += 1
        elif c == instr: instr = None
    elif c in "\"'": instr = c
    elif c == "{": depth += 1
    elif c == "}":
        depth -= 1
        if depth == 0: break
    i += 1
body = text[start:i + 1]
header = ("-- Data: the add-on's own copy of the dungeon-quest data (made by Data/Export.lua from the\n"
          "-- add-on QuestieDB, GPL-3.0, the Questie team). Generated - do not edit by hand;\n"
          "-- refresh with /dqg export (QuestieDB loaded), /reload, then regenerate this file.\n"
          "local ADDON, NA = ...\n\nNA.DungeonData = ")
open(out, "w", encoding="utf-8", newline="\n").write(header + body + "\n")
print("ok", len(body), "chars")
