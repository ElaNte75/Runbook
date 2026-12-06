"""Read files of the installed game (local CASC storage), by FileDataID - READ ONLY, nothing is written there.
Usage: python _tools/maptools/casc.py <out_dir> <fileDataID> [...]   (product wowf = WoW Forever)
Local tool, not part of the add-on."""
import os, sys, struct, zlib, glob

WOW = r"D:\Battlenet Games\World of Warcraft"
DATA = os.path.join(WOW, "Data", "data")

def build_config(product="wowf"):
    for line in open(os.path.join(WOW, ".build.info"), encoding="utf-8").read().splitlines()[1:]:
        f = line.split("|")
        if f[-1] == product and f[1] == "1":
            h = f[2]
            txt = open(os.path.join(WOW, "Data", "config", h[:2], h[2:4], h), encoding="utf-8").read()
            return dict(l.split(" = ", 1) for l in txt.splitlines() if " = " in l)
    raise SystemExit("product not found")

INDEX = {}
def load_indexes():
    best = {}
    for p in glob.glob(os.path.join(DATA, "*.idx")):
        n = os.path.basename(p); b = int(n[:2], 16); v = int(n[2:10], 16)
        if b not in best or v > best[b][0]: best[b] = (v, p)
    for _, p in best.values():
        d = open(p, "rb").read()
        hlen = struct.unpack_from("<I", d, 0)[0]
        o = 8 + hlen
        o = (o + 15) & ~15
        elen = struct.unpack_from("<I", d, o)[0]; o += 8
        for i in range(elen // 18):
            e = d[o + i * 18:o + i * 18 + 18]
            key = e[:9]; off = int.from_bytes(e[9:14], "big"); size = struct.unpack_from("<I", e, 14)[0]
            INDEX.setdefault(key, (off >> 30, off & 0x3FFFFFFF, size))

def blte(d):
    assert d[:4] == b"BLTE", d[:4]
    hs = struct.unpack_from(">I", d, 4)[0]
    if hs == 0:
        chunks = [(len(d) - 8, None)]; o = 8
    else:
        cnt = int.from_bytes(d[9:12], "big"); chunks = []
        for i in range(cnt):
            c, u = struct.unpack_from(">II", d, 12 + i * 24); chunks.append((c, u))
        o = hs
    out = bytearray()
    for c, _ in chunks:
        blk = d[o:o + c]; o += c
        m = blk[:1]
        if m == b"N": out += blk[1:]
        elif m == b"Z": out += zlib.decompress(blk[1:])
        else: raise ValueError("chunk mode %r" % m)
    return bytes(out)

def read_ekey(ek):
    a, off, size = INDEX[ek[:9]]
    with open(os.path.join(DATA, "data.%03d" % a), "rb") as f:
        f.seek(off); d = f.read(size)
    return blte(d[30:])

def load_encoding(ek):
    d = read_ekey(ek)
    assert d[:2] == b"EN"
    ch, eh = d[3], d[4]
    cps, eps = struct.unpack_from(">HH", d, 5)
    cpc, epc = struct.unpack_from(">II", d, 9)
    espec = struct.unpack_from(">I", d, 18)[0]
    o = 22 + espec + cpc * 32
    enc = {}
    for p in range(cpc):
        po = o + p * cps * 1024; end = po + cps * 1024
        while po < end:
            kc = d[po]
            if kc == 0: break
            ck = d[po + 6:po + 6 + ch]
            enc[ck] = d[po + 6 + ch:po + 6 + ch + eh]
            po += 6 + ch + kc * eh
    return enc

def load_root(d):
    roots = {}
    o = 0
    if d[:4] == b"TSFM":
        hsize, ver = struct.unpack_from("<II", d, 4)
        if hsize > 100: hsize, ver = 12, 0  # very old MFST
        o = hsize
    else:
        ver = 0
    while o < len(d):
        if ver >= 2:
            n, loc, f1, f2 = struct.unpack_from("<IIII", d, o); f3 = d[o + 16]; o += 17
            content = f1 | f2 | (f3 << 17)
        else:
            n, content, loc = struct.unpack_from("<III", d, o); o += 12
        ids = struct.unpack_from("<%di" % n, d, o); o += 4 * n
        cks = [d[o + i * 16:o + i * 16 + 16] for i in range(n)]; o += 16 * n
        if not (content & 0x10000000): o += 8 * n  # name hashes
        fid = -1
        for i in range(n):
            fid += ids[i] + 1
            if loc & 0x2 or loc == 0xFFFFFFFF or fid not in roots:  # enUS or all locales
                roots[fid] = cks[i]
    return roots

def main():
    out = sys.argv[1]; ids = [int(x) for x in sys.argv[2:]]
    os.makedirs(out, exist_ok=True)
    cfg = build_config()
    load_indexes()
    enc_ck, enc_ek = cfg["encoding"].split()
    enc = load_encoding(bytes.fromhex(enc_ek))
    root = load_root(read_ekey(enc[bytes.fromhex(cfg["root"].split()[0])]))
    for i in ids:
        ck = root.get(i)
        if not ck: print(i, "not in root"); continue
        ek = enc.get(ck)
        if not ek or ek[:9] not in INDEX: print(i, "not stored locally"); continue
        open(os.path.join(out, "%d.blp" % i), "wb").write(read_ekey(ek))
    print("ok")

if __name__ == "__main__":
    main()
