# The add-on's own icon (Runbook): a closed leather book with a gold compass and a glowing "you are here" dot,
# in a round metal frame, shaded per pixel.
# Run from the add-on folder: python _tools/make_runbook_icon.py <out_dir> [preview.png]
#   writes <out_dir>/Runbook.tga (64x64) and Runbook_400.png (400x400, for CurseForge)
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 512
B = S * 4  # drawing size of the book (then smoothed down)
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
u = (xx + 0.5) / S * 2 - 1
v = (yy + 0.5) / S * 2 - 1
LIGHT = np.array([-0.55, -0.65, 0.52]); LIGHT /= np.linalg.norm(LIGHT)

def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

def mix(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 else t
    return a * (1 - t) + b * t

def normal_from(h):
    gy, gx = np.gradient(h)
    n = np.stack([-gx * S * 0.5, -gy * S * 0.5, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)

def lit(n, base, spec_pow=40, spec_k=0.9, amb=0.35):
    diff = np.clip((n * LIGHT).sum(-1), 0, 1)
    h = LIGHT + np.array([0, 0, 1.0]); h /= np.linalg.norm(h)
    spec = np.clip((n * h).sum(-1), 0, 1) ** spec_pow
    return np.clip(base * (amb + (1 - amb) * diff[..., None]) + spec_k * spec[..., None], 0, 1)


def book_layers(kind=None):
    W = B
    rng = np.random.default_rng(7)
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # book rectangle (portrait), page block on the right / bottom
    x0, y0, x1, y1 = int(W * 0.22), int(W * 0.12), int(W * 0.76), int(W * 0.84)
    pg = int(W * 0.028)
    d.rounded_rectangle((x0 + pg, y0 + pg, x1 + pg, y1 + pg), radius=int(W * 0.03), fill=(236, 222, 186, 255))
    for i in range(1, 9):  # page lines
        o = int(pg * i / 9)
        d.line((x1 + o, y0 + pg, x1 + o, y1 + o), fill=(196, 178, 140, 255), width=max(2, W // 700))
        d.line((x0 + pg, y1 + o, x1 + o, y1 + o), fill=(196, 178, 140, 255), width=max(2, W // 700))
    # leather cover: dark red-brown, lighter at the top left, grain noise
    cov = np.zeros((W, W, 4), np.float32)
    yy2, xx2 = np.mgrid[0:W, 0:W].astype(np.float32)
    t = np.clip(((xx2 - x0) + (yy2 - y0)) / ((x1 - x0) + (y1 - y0)), 0, 1)[..., None]
    base = np.array([0.50, 0.17, 0.09]) * (1 - t) + np.array([0.24, 0.07, 0.04]) * t
    grain = np.asarray(Image.fromarray((rng.random((W // 8, W // 8)) * 255).astype(np.uint8)).resize((W, W), Image.BICUBIC), np.float32)[..., None] / 255
    base = base * (0.86 + 0.22 * grain)
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).rounded_rectangle((x0, y0, x1, y1), radius=int(W * 0.03), fill=255)
    ma = np.asarray(m, np.float32) / 255
    # soft bevel at the cover edge
    blur = np.asarray(m.filter(ImageFilter.GaussianBlur(W * 0.012)), np.float32) / 255
    nrm = normal_from(blur * 0.06)
    shade = np.clip((nrm * LIGHT).sum(-1), 0, 1)[..., None]
    base = base * (0.75 + 0.45 * shade)
    cov[..., :3] = base
    cov[..., 3] = ma
    # spine band on the left
    sp = (xx2 >= x0) & (xx2 < x0 + W * 0.07)
    cov[..., :3] = np.where(sp[..., None], cov[..., :3] * 0.62, cov[..., :3])
    covimg = Image.fromarray((np.clip(cov, 0, 1) * 255).astype(np.uint8), "RGBA")
    img.alpha_composite(covimg)
    d = ImageDraw.Draw(img)
    gold, goldd = (236, 190, 92, 255), (150, 104, 34, 255)
    for k in range(3):  # spine ridges
        yk = int(y0 + (y1 - y0) * (0.18 + 0.32 * k))
        d.rectangle((x0, yk, x0 + int(W * 0.07), yk + int(W * 0.012)), fill=goldd)
    # gold border line inset
    ins = int(W * 0.035)
    d.rounded_rectangle((x0 + int(W * 0.07) + ins // 2, y0 + ins, x1 - ins, y1 - ins), radius=int(W * 0.015), outline=gold, width=int(W * 0.007))
    # gold corner guards on the right corners
    c = int(W * 0.09)
    d.polygon([(x1 - c, y0), (x1, y0), (x1, y0 + c)], fill=gold)
    d.polygon([(x1 - c, y1), (x1, y1), (x1, y1 - c)], fill=gold)
    # compass on the cover
    cx, cy = (x0 + int(W * 0.07) + x1) // 2, (y0 + y1) // 2
    R = int(W * 0.17)
    d.ellipse((cx - R, cy - R, cx + R, cy + R), outline=gold, width=int(W * 0.014))
    d.ellipse((cx - R * 0.80, cy - R * 0.80, cx + R * 0.80, cy + R * 0.80), outline=goldd, width=int(W * 0.005))
    def star(r_long, r_short, rot, col):
        pts = []
        for i in range(8):
            a = rot + i * math.pi / 4
            r = r_long if i % 2 == 0 else r_short
            pts.append((cx + r * math.sin(a), cy - r * math.cos(a)))
        d.polygon(pts, fill=col)
    star(R * 0.95, R * 0.22, math.pi / 4, goldd)          # small diagonal points
    star(R * 1.30, R * 0.26, 0, gold)                    # main N/E/S/W points
    # north point brighter
    d.polygon([(cx, cy - R * 1.30), (cx - R * 0.26 * 0.7, cy - R * 0.26 * 0.7), (cx + R * 0.26 * 0.7, cy - R * 0.26 * 0.7)], fill=(255, 232, 150, 255))
    # "you are here" dot: glowing cyan
    glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    rg = int(W * 0.10)
    gd.ellipse((cx - rg, cy - rg, cx + rg, cy + rg), fill=(80, 230, 255, 200))
    glow = glow.filter(ImageFilter.GaussianBlur(W * 0.035))
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img)
    rd = int(W * 0.052)
    d.ellipse((cx - rd, cy - rd, cx + rd, cy + rd), fill=(20, 60, 80, 255))
    rd2 = int(W * 0.042)
    d.ellipse((cx - rd2, cy - rd2, cx + rd2, cy + rd2), fill=(90, 235, 255, 255))
    rd3 = int(W * 0.016)
    d.ellipse((cx - rd3 - W * 0.012, cy - rd3 - W * 0.012, cx + rd3 - W * 0.012, cy + rd3 - W * 0.012), fill=(235, 255, 255, 255))
    return img.resize((S, S), Image.LANCZOS)

def render(kind, bg_dark, bg_light, rim_dark, rim_light, glow):
    d = np.sqrt(u * u + v * v) - 1.0
    RIM_IN = -0.16
    # background disc: radial glow behind the book
    rr = np.sqrt(u * u + (v + 0.05) ** 2)
    bgc = mix(np.array(bg_light), np.array(bg_dark), smooth(0.0, 0.85, rr))
    bgc = bgc + np.array(glow) * (np.exp(-((u ** 2) / 0.25 + ((v + 0.10) ** 2) / 0.12)) * 0.55)[..., None]
    bgc = bgc * (1 - 0.5 * smooth(RIM_IN - 0.20, RIM_IN, d))[..., None]
    # the book, scaled into the disc
    book = book_layers(kind)
    bw = int(S * 0.80)
    book = book.resize((bw, bw), Image.LANCZOS)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    layer.alpha_composite(book, ((S - bw) // 2, (S - bw) // 2 - int(S * 0.005)))
    bk = np.asarray(layer).astype(np.float32) / 255
    # soft drop shadow of the book
    shadow = np.asarray(Image.fromarray((bk[..., 3] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(S * 0.02)), dtype=np.float32) / 255
    shadow = np.roll(np.roll(shadow, int(S * 0.025), 0), int(S * 0.015), 1)
    col = bgc * (1 - shadow * 0.55)[..., None]
    # light the book a little (top-left brighter)
    lightk = (1.08 - 0.18 * smooth(-0.8, 0.8, (u + v) * 0.6))[..., None]
    col = mix(col, np.clip(bk[..., :3] * lightk, 0, 1), bk[..., 3])
    # metal rim
    rim_t = np.clip((d - RIM_IN) / (0 - RIM_IN), 0, 1)
    rim_h = np.sin(rim_t * np.pi) * 0.10
    n = normal_from(np.where(d > RIM_IN, rim_h, 0) * 6)
    metal = mix(np.array(rim_dark), np.array(rim_light), smooth(-1, 1, -(u + v) * 0.7))
    rim_col = lit(n, metal, spec_pow=25, spec_k=0.75, amb=0.30)
    col = mix(col, rim_col, smooth(RIM_IN - 0.006, RIM_IN + 0.006, d))
    col = mix(col, np.array([0.08, 0.06, 0.04]), np.exp(-((d - RIM_IN) / 0.012) ** 2) * 0.8)
    # glass shine over the disc
    shine = np.exp(-(((u + 0.30) ** 2) / 0.12 + ((v + 0.52) ** 2) / 0.02)) * (d < RIM_IN - 0.04)
    col = np.clip(col + shine[..., None] * 0.22, 0, 1)
    alpha = smooth(0.012, -0.012, d)
    col = mix(col, np.array([0.06, 0.05, 0.04]), np.exp(-((d + 0.006) / 0.014) ** 2) * 0.9 * alpha)
    img = np.dstack([col, alpha])
    return Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA")


out = sys.argv[1]
os.makedirs(out, exist_ok=True)
im = render(None, (0.02, 0.04, 0.12), (0.10, 0.22, 0.45), (0.55, 0.36, 0.08), (1.0, 0.86, 0.45), (1.0, 0.85, 0.5))
im.resize((64, 64), Image.LANCZOS).save(os.path.join(out, "Runbook.tga"))
im.resize((400, 400), Image.LANCZOS).save(os.path.join(out, "Runbook_400.png"))
if len(sys.argv) > 2:
    sheet = Image.new("RGBA", (560, 320), (30, 30, 34, 255))
    sheet.alpha_composite(im.resize((280, 280), Image.LANCZOS), (20, 20))
    dk = Image.new("RGBA", (220, 280), (12, 12, 14, 255)); sheet.alpha_composite(dk, (320, 20))
    sheet.alpha_composite(im.resize((64, 64), Image.LANCZOS), (340, 40))
    sheet.alpha_composite(im.resize((32, 32), Image.LANCZOS), (430, 56))
    sheet.alpha_composite(im.resize((22, 22), Image.LANCZOS), (490, 61))
    sheet.alpha_composite(im.resize((16, 16), Image.LANCZOS), (360, 160))
    sheet.save(sys.argv[2])
print("ok")
