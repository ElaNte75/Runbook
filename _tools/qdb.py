"""Read the QuestieDB add-on's baked data (its .toc metadata store) outside the game (local tool, not shipped).
QuestieDB (GPL-3.0, the Questie team) keeps each row as base64 CBOR in "## X-<Entity>-<id>-<field>: ..." lines.
Usage as a module: db = QDB(path_to_QuestieDB_Forever.toc); db.get("Object", 179485, 1)"""
import base64, zlib, re
import cbor2

FIELDS = {
    "Object": {"name": 1, "questStarts": 2, "questEnds": 3, "spawns": 4, "zoneID": 5},
    "Item": {"name": 1, "npcDrops": 2, "objectDrops": 3, "itemDrops": 4, "startQuest": 5, "relatedQuests": 15},
    "Quest": {"name": 1, "startedBy": 2, "finishedBy": 3, "triggerEnd": 9, "objectives": 10, "sourceItemId": 11,
              "zoneOrSort": 17, "requiredSourceItems": 21},
    "NPC": {"name": 1},
}


def _plain(v):
    # CBOR maps with 1..n keys stand for Lua arrays: turn them into lists (keep real maps as dicts)
    if isinstance(v, dict):
        v = {k: _plain(x) for k, x in v.items()}
        ks = list(v.keys())
        if ks and all(isinstance(k, int) for k in ks) and sorted(ks) == list(range(1, len(ks) + 1)):
            return [v[k] for k in range(1, len(ks) + 1)]
        return v
    if isinstance(v, list):
        return [_plain(x) for x in v]
    return v


class QDB:
    def __init__(self, toc):
        self.meta = {}
        rx = re.compile(r"^## (X-[^:]+): ?(.*)$")
        with open(toc, encoding="utf-8", errors="replace") as f:
            for line in f:
                m = rx.match(line.rstrip("\r\n"))
                if m:
                    self.meta[m.group(1)] = m.group(2)
        self._rows = {}

    def stored(self, key):
        v = self.meta.get(key)
        if v and v.startswith("~"):
            m = re.match(r"^~(\d+)~$", v)
            if m:
                v = "".join(self.meta[key + "-" + str(i)] for i in range(1, int(m.group(1)) + 1))
        return v

    def ids(self, entity):
        raw = base64.b64decode(self.stored("X-" + entity + "-IDS"))
        for wbits in (15, -15, 31):
            try:
                return _plain(cbor2.loads(zlib.decompress(raw, wbits)))
            except zlib.error:
                pass
        raise ValueError("cannot decompress ids")

    def row(self, entity, id_):
        k = (entity, id_)
        if k not in self._rows:
            s = self.stored("X-%s-%s-S" % (entity, id_))
            self._rows[k] = _plain(cbor2.loads(base64.b64decode(s))) if s else None
        return self._rows[k]

    def get(self, entity, id_, field):
        if isinstance(field, str):
            field = FIELDS[entity][field]
        r = self.row(entity, id_)
        if r is None:
            return None
        if isinstance(r, list):
            r = {i + 1: x for i, x in enumerate(r)}
        if field in r and not isinstance(r.get(field), type(None)) and r.get(field) is not None and field != "p":
            v = r[field]
            if not isinstance(v, (dict, list)):
                return v
        s = self.stored("X-%s-%s-%d" % (entity, id_, field))
        if s is None:
            return r.get(field) if isinstance(r, dict) else None
        return _plain(cbor2.loads(base64.b64decode(s)))
