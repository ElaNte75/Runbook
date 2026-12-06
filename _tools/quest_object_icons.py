"""Quest-object marks for the dungeon map - design candidates (local tool, not shipped).
A diamond badge (silver rim, deep teal face) so they never look like the round gold boss marks or the
round black/yellow stairs marks. Drawn at 1024 and scaled down.
Usage: python _tools/quest_object_icons.py <out_dir> [tga_dir]   (tga_dir: Media/QuestObjects)"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 1240
C = S / 2
Y, X = np.mgrid[0:S, 0:S].astype(float)
X -= C; Y -= C


def lerp(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.array(a, float) * (1 - t) + np.array(b, float) * t


def diamond_sdf(h, r):
    # signed distance to a square of half-size h (corners rounded by r), turned 45 degrees
    u = np.abs((X + Y) / np.sqrt(2)); v = np.abs((Y - X) / np.sqrt(2))
    qx, qy = u - (h - r), v - (h - r)
    out = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    return out + np.minimum(np.maximum(qx, qy), 0) - r


def fill(sdf):
    return np.clip(0.5 - sdf, 0, 1)


def blur(m, r):
    return np.array(Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))).astype(float) / 255


def grow(m, r):
    return np.array(Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * r + 1))).astype(float) / 255


def shrink(m, r):
    return np.array(Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(2 * r + 1))).astype(float) / 255


def shade(mask, top, bottom, edge, hi=0.45):
    col = lerp(top, bottom, (Y + C) / S)
    inner = shrink(mask, 5)
    col = lerp(edge, col, inner)
    light = np.clip(1 - np.hypot(X + 90, Y + 150) / 300, 0, 1) ** 1.5 * hi
    return lerp(col, (255, 252, 240), light * inner)


def shadow(mask, off=10, b=10, k=0.55):
    a = blur(mask, b)
    return np.roll(np.roll(a, off, 0), off // 2, 1) * k


def canvas():
    return Image.new("L", (S, S), 0)


def as_mask(img, b=2):
    return blur(np.array(img).astype(float) / 255, b)


# ---------- symbols (white on black masks) ----------

def gear():
    m = canvas(); d = ImageDraw.Draw(m)
    teeth, r_out, r_mid = 8, 255, 205
    for k in range(teeth):
        a = k * 2 * np.pi / teeth
        ca, sa = np.cos(a), np.sin(a); px, py = -sa, ca
        w0, w1 = 52, 40
        pts = [(C + ca * 150 + px * w0, C + sa * 150 + py * w0), (C + ca * r_out + px * w1, C + sa * r_out + py * w1),
               (C + ca * r_out - px * w1, C + sa * r_out - py * w1), (C + ca * 150 - px * w0, C + sa * 150 - py * w0)]
        d.polygon(pts, fill=255)
    d.ellipse((C - r_mid, C - r_mid, C + r_mid, C + r_mid), fill=255)
    d.ellipse((C - 80, C - 80, C + 80, C + 80), fill=0)
    return as_mask(m)


def hand():
    # an open gauntlet hand, palm towards you ("use / interact")
    m = canvas(); d = ImageDraw.Draw(m)
    d.rounded_rectangle((C - 150, C - 40, C + 140, C + 230), 70, fill=255)          # palm
    for x, top in ((-118, -250), (-42, -290), (36, -275), (108, -220)):              # four fingers
        d.rounded_rectangle((C + x - 34, C + top, C + x + 34, C + 20), 34, fill=255)
    th = Image.new("L", (S, S), 0); ImageDraw.Draw(th).rounded_rectangle((C - 36, C - 150, C + 36, C + 40), 36, fill=255)
    th = th.rotate(48, center=(C, C + 40), resample=Image.BICUBIC)
    th = Image.fromarray(np.roll(np.roll(np.array(th), 60, 0), -165, 1))
    m = Image.fromarray(np.maximum(np.array(m), np.array(th)))
    d = ImageDraw.Draw(m)
    for x in (-80, -4, 72):                                                           # gaps between fingers
        d.line((C + x, C - 120, C + x, C + 10), fill=0, width=10)
    d.rectangle((C - 130, C + 200, C + 120, C + 300), fill=255)                      # cuff
    return as_mask(m)


def hand_lines():
    m = canvas(); d = ImageDraw.Draw(m)
    d.line((C - 140, C + 205, C + 130, C + 205), fill=255, width=12)
    d.line((C - 140, C + 255, C + 130, C + 255), fill=255, width=8)
    return as_mask(m)


def book():
    # an open book, pages fanned up at the middle
    cover = canvas(); d = ImageDraw.Draw(cover)
    d.polygon([(C - 300, C - 150), (C - 20, C - 115), (C, C - 95), (C + 20, C - 115), (C + 300, C - 150),
               (C + 300, C + 190), (C + 20, C + 225), (C, C + 245), (C - 20, C + 225), (C - 300, C + 190)], fill=255)
    pages = canvas(); p = ImageDraw.Draw(pages)
    p.polygon([(C - 275, C - 185), (C - 120, C - 205), (C - 10, C - 160), (C - 10, C + 205),
               (C - 120, C + 165), (C - 275, C + 160)], fill=255)
    p.polygon([(C + 275, C - 185), (C + 120, C - 205), (C + 10, C - 160), (C + 10, C + 205),
               (C + 120, C + 165), (C + 275, C + 160)], fill=255)
    lines = canvas(); ln = ImageDraw.Draw(lines)
    for i in range(6):
        y = C - 120 + i * 48
        ln.line((C - 235, y, C - 50, y + 12), fill=255, width=12)
        ln.line((C + 50, y + 12, C + 235, y), fill=255, width=12)
    return as_mask(cover), as_mask(pages), as_mask(lines) * as_mask(pages)


def exclamation():
    m = canvas(); d = ImageDraw.Draw(m)
    d.polygon([(C - 85, C - 300), (C + 85, C - 300), (C + 48, C + 110), (C - 48, C + 110)], fill=255)
    d.ellipse((C - 90, C - 330, C + 90, C - 230), fill=255)
    d.ellipse((C - 78, C + 160, C + 78, C + 316), fill=255)
    return as_mask(m)


def star(cx, cy, r, w):
    pts = []
    for k in range(8):
        a = k * np.pi / 4 - np.pi / 2
        rr = r if k % 2 == 0 else w
        pts.append((cx + np.cos(a) * rr, cy + np.sin(a) * rr))
    return pts


def sparkle():
    m = canvas(); d = ImageDraw.Draw(m)
    d.polygon(star(C - 30, C + 20, 290, 62), fill=255)
    d.polygon(star(C + 200, C - 185, 110, 26), fill=255)
    d.polygon(star(C + 210, C + 210, 70, 18), fill=255)
    return as_mask(m)


def magnifier():
    rim = canvas(); d = ImageDraw.Draw(rim)
    cx, cy, r = C - 60, C - 60, 200
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    d.ellipse((cx - r + 48, cy - r + 48, cx + r - 48, cy + r - 48), fill=0)
    glass = canvas(); ImageDraw.Draw(glass).ellipse((cx - r + 40, cy - r + 40, cx + r - 40, cy + r - 40), fill=255)
    handle = canvas(); h = ImageDraw.Draw(handle)
    a0 = (cx + 150, cy + 150); a1 = (C + 285, C + 285)
    h.line((*a0, *a1), fill=255, width=88)
    h.ellipse((a1[0] - 44, a1[1] - 44, a1[0] + 44, a1[1] + 44), fill=255)
    return as_mask(rim), as_mask(glass), as_mask(handle)


# ---------- badge ----------

def badge(symbol_layers):
    h_out, h_in = 430, 362
    layers = []
    out_sdf = diamond_sdf(h_out, 70); in_sdf = diamond_sdf(h_in, 50)
    layers.append(((0, 0, 0), np.clip((26 - out_sdf) / 34, 0, 1) * 0.55))          # soft outer shadow
    layers.append(((14, 16, 20), fill(out_sdf - 8)))                                # dark edge
    # silver rim, light from the top left
    t = np.clip(0.5 - (X + Y) / (2 * h_out * 1.41), 0, 1)
    rim = lerp((70, 78, 90), (236, 240, 246), t)
    band = 1 - np.abs(out_sdf + (h_out - h_in) / 2) / ((h_out - h_in) / 2)
    rim = lerp(rim, (255, 255, 255), np.clip((band - 0.7) * 3, 0, 1) * t * 0.6)
    layers.append((rim, fill(out_sdf)))
    layers.append(((10, 14, 18), fill(in_sdf - 7) * 0.9))                         # inner dark line
    face = lerp((34, 112, 122), (8, 34, 42), np.clip(np.hypot(X, Y + 60) / 470, 0, 1) ** 1.3)
    layers.append((face, fill(in_sdf)))
    inside = fill(in_sdf)
    for col, a in symbol_layers:
        layers.append((col, a * inside))
    sheen = np.clip(1 - np.hypot(X + 120, Y + 170) / 360, 0, 1) ** 2 * 0.2 * inside
    layers.append(((255, 255, 255), sheen))
    img = np.zeros((S, S, 4))
    for col, alpha in layers:
        a = alpha[..., None]
        img[..., :3] = img[..., :3] * (1 - a) + np.asarray(col, float) * a
        img[..., 3] = img[..., 3] * (1 - alpha) + alpha
    img[..., 3] *= 255
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA").resize((256, 256), Image.LANCZOS)


def raised(mask, top, bottom, edge, outline_col=(6, 20, 24)):
    return [(outline_col, grow(mask, 9) * 0.9), ((0, 0, 0), shadow(mask)), (shade(mask, top, bottom, edge), mask)]


def make(key):
    if key == "gear":
        g = gear()
        return badge(raised(g, (250, 250, 252), (140, 150, 166), (50, 56, 66)))
    if key == "hand":
        hm = hand()
        return badge(raised(hm, (252, 234, 196), (196, 160, 104), (98, 70, 36)) + [((120, 88, 44), hand_lines() * hm * 0.8)])
    if key == "book":
        cover, pages, lines = book()
        return badge(raised(cover, (170, 70, 40), (92, 30, 16), (40, 12, 6)) +
                     [((0, 0, 0), shadow(pages, 6, 6, 0.35) * cover), (shade(pages, (255, 250, 232), (222, 204, 160), (150, 120, 80)), pages),
                      ((120, 92, 60), lines * 0.75)])
    if key == "excl":
        e = exclamation()
        return badge(raised(e, (255, 236, 110), (232, 150, 20), (110, 60, 0), (40, 20, 0)))
    if key == "sparkle":
        s = sparkle()
        return badge([((255, 240, 160), blur(s, 30) * 0.7)] + raised(s, (255, 255, 236), (255, 200, 70), (150, 90, 10), (60, 34, 0)))
    if key == "magnifier":
        rim, glass, handle = magnifier()
        return badge([((6, 20, 24), grow(np.maximum(rim, handle), 9) * 0.9), ((0, 0, 0), shadow(np.maximum(rim, handle))),
                      (shade(handle, (150, 90, 50), (80, 40, 18), (30, 14, 4)), handle),
                      ((170, 230, 240), glass * 0.35),
                      ((255, 255, 255), glass * np.clip(1 - np.hypot(X + 160, Y + 170) / 150, 0, 1) * 0.8),
                      (shade(rim, (255, 236, 150), (200, 140, 40), (90, 56, 10)), rim)])
    raise KeyError(key)


KEYS = ["gear", "hand", "book", "excl", "sparkle", "magnifier"]

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    tga = sys.argv[2] if len(sys.argv) > 2 else None
    for k in KEYS:
        im = make(k)
        im.save(os.path.join(out, f"QObj_{k}.png"))
        if tga:
            os.makedirs(tga, exist_ok=True)
            im.resize((128, 128), Image.LANCZOS).save(os.path.join(tga, f"Mark_{k}.tga"))
    print("ok")
