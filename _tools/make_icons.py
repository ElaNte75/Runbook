# "Premium" marks: a polished gem set in a bevelled gold rim, with an embossed gold "!",
# soft light, specular shine and a faint outer glow. Shaded per pixel (no flat paint).
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT, PREVIEW = sys.argv[1], sys.argv[2]
S = 512
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
u = (xx + 0.5) / S * 2 - 1      # -1..1, right +
v = (yy + 0.5) / S * 2 - 1      # -1..1, down +
LIGHT = np.array([-0.55, -0.65, 0.52]); LIGHT /= np.linalg.norm(LIGHT)

def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

def sdf_shape(shape):
    if shape == "round":
        return np.sqrt(u * u + v * v) - 1.0
    if shape == "diamond":
        return (np.abs(u) + np.abs(v)) / 1.0 - 1.0
    if shape == "hex":
        q = np.abs(u); w = np.abs(v)
        return np.maximum(q * 0.8660254 + w * 0.5, w) - 0.93

def sdf_bang():
    # tapered bar from y=-0.52 to 0.16, dot at y=0.40
    top, bot = -0.55, 0.15
    t = np.clip((v - top) / (bot - top), 0, 1)
    half = 0.18 - 0.07 * t
    bar = np.maximum(np.abs(u) - half, np.maximum(top - v, v - bot))
    dot = np.sqrt(u * u + (v - 0.42) ** 2) - 0.15
    return np.minimum(bar, dot)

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

def render(shape, gem_dark, gem_light, rim="gold", bang_col="gold"):
    d = sdf_shape(shape) * 0.92                # outer edge at ~0.92 of the square
    scale = 1 / 0.92
    d = sdf_shape(shape)
    # radii (in sdf units, 0 = outer edge, negative inside)
    RIM_IN = -0.20
    # --- metal rim: bevelled tube between d=-0.20 and d=0
    rim_t = np.clip((d - RIM_IN) / (0 - RIM_IN), 0, 1)       # 0 inner edge .. 1 outer edge
    rim_h = np.sin(rim_t * np.pi) * 0.10                     # rounded profile
    gold_dark, gold_light = np.array([0.55, 0.36, 0.08]), np.array([1.0, 0.86, 0.45])
    if rim == "silver":
        gold_dark, gold_light = np.array([0.42, 0.44, 0.50]), np.array([0.95, 0.97, 1.0])
    metal_base = mix(gold_dark, gold_light, smooth(-1, 1, -(u + v) * 0.7))
    # --- gem: domed, darker at the edge, lighter low-right (inner glow), sunk under the rim
    gem_r = np.clip(-d / (1 + RIM_IN * -1), 0, 1)
    gem_h = np.sqrt(np.clip(1 - (1 - np.clip(-(d - RIM_IN) / 0.8, 0, 1)) ** 2, 0, 1)) * 0.06
    glow = np.exp(-(((u - 0.15) ** 2 + (v - 0.25) ** 2) / 0.35))
    gem_base = mix(np.array(gem_dark), np.array(gem_light), glow * 0.9)
    edge_dark = smooth(RIM_IN - 0.18, RIM_IN, d)              # inner shadow under the rim
    gem_base = gem_base * (1 - 0.55 * edge_dark)[..., None]
    # --- "!" embossed
    b = sdf_bang()
    bang_mask = smooth(0.012, -0.012, b)
    bang_h = np.clip(-b / 0.05, 0, 1) ** 0.5 * 0.05
    # height field for normals
    inside_rim = (d > RIM_IN)
    h = np.where(inside_rim, rim_h, gem_h + bang_h * bang_mask)
    n = normal_from(h * 6)
    rim_col = lit(n, metal_base, spec_pow=25, spec_k=0.75, amb=0.30)
    gem_col = lit(n, gem_base, spec_pow=60, spec_k=0.35, amb=0.55)
    bang_base = mix(np.array([0.95, 0.68, 0.18]), np.array([1.0, 0.93, 0.58]), smooth(0.7, -0.6, v))
    if bang_col == "white":
        bang_base = mix(np.array([0.82, 0.82, 0.88]), np.array([1, 1, 1]), smooth(0.7, -0.6, v))
    bang_c = lit(n, bang_base, spec_pow=30, spec_k=0.6, amb=0.45)
    # drop shadow of the "!" on the gem
    bs = sdf_bang_shift = None
    sh_u, sh_v = u - 0.035, v - 0.045
    tmp_u, tmp_v = u.copy(), v.copy()
    globals_u, globals_v = u, v
    col = gem_col
    # shadow: re-evaluate bang sdf at shifted coords
    def bang_at(x, y):
        top, bot = -0.55, 0.15
        t = np.clip((y - top) / (bot - top), 0, 1)
        half = 0.18 - 0.07 * t
        bar = np.maximum(np.abs(x) - half, np.maximum(top - y, y - bot))
        dot = np.sqrt(x * x + (y - 0.42) ** 2) - 0.15
        return np.minimum(bar, dot)
    shadow = smooth(0.06, -0.02, bang_at(sh_u, sh_v)) * 0.55
    col = col * (1 - shadow)[..., None]
    # dark outline of the "!"
    outline = smooth(0.045, 0.02, b) * (1 - bang_mask)
    col = mix(col, np.array([0.08, 0.04, 0.08]), outline * 0.85)
    col = mix(col, bang_c, bang_mask)
    # specular shine on the gem (soft arc top-left)
    shine = np.exp(-(((u + 0.28) ** 2) / 0.10 + ((v + 0.42) ** 2) / 0.025)) * (d < RIM_IN - 0.05)
    col = np.clip(col + shine[..., None] * 0.35 * (1 - bang_mask)[..., None], 0, 1)
    # rim over gem
    rim_mask = smooth(RIM_IN - 0.006, RIM_IN + 0.006, d)
    col = mix(col, rim_col, rim_mask)
    # thin dark line between rim and gem, and around the outside
    col = mix(col, np.array([0.12, 0.07, 0.02]), np.exp(-((d - RIM_IN) / 0.012) ** 2) * 0.8)
    alpha_body = smooth(0.012, -0.012, d)
    edge_line = np.exp(-((d + 0.006) / 0.014) ** 2) * 0.9
    col = mix(col, np.array([0.10, 0.06, 0.02]), edge_line * alpha_body)
    # faint outer glow in the gem colour, for maps / dark ground
    glow_out = np.exp(-np.clip(d, 0, None) / 0.035) * (d > 0) * 0.45
    glow_rgb = np.array(gem_light)
    a = np.clip(alpha_body + glow_out * (1 - alpha_body), 0, 1)
    rgb = np.where((alpha_body > 0.001)[..., None], col, glow_rgb)
    rgb = mix(glow_rgb * np.ones_like(col), col, np.clip(alpha_body / np.maximum(a, 1e-6), 0, 1))
    img = np.dstack([rgb, a])
    return Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA")

def place(img, shrink=0.86):
    # leave room for the glow
    w = int(S * shrink)
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.alpha_composite(img.resize((w, w), Image.LANCZOS), ((S - w) // 2, (S - w) // 2))
    return out

variants = [
    ("Amethyst", "round",   (0.20, 0.05, 0.35), (0.70, 0.40, 1.00), "gold", "gold"),
    ("Sapphire", "round",   (0.03, 0.10, 0.35), (0.30, 0.65, 1.00), "gold", "gold"),
    ("Ruby",     "round",   (0.30, 0.02, 0.05), (1.00, 0.30, 0.30), "gold", "gold"),
    ("Emerald",  "round",   (0.02, 0.22, 0.12), (0.30, 0.95, 0.55), "gold", "gold"),
    ("Diamond",  "diamond", (0.20, 0.05, 0.35), (0.70, 0.40, 1.00), "gold", "gold"),
    ("Obsidian", "hex",     (0.05, 0.04, 0.07), (0.45, 0.30, 0.65), "silver", "white"),
]

os.makedirs(OUT, exist_ok=True)
bigs = []
for name, shape, dk, lt, rim, bc in variants:
    im = place(render(shape, dk, lt, rim, bc))
    im.resize((64, 64), Image.LANCZOS).save(os.path.join(OUT, name + ".tga"))
    bigs.append((name, im))

W, H = 6 * 190 + 20, 350
sheet = Image.new("RGBA", (W, H), (32, 30, 34, 255))
dd = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arialbd.ttf", 22)
except Exception:
    font = ImageFont.load_default()
for k, (name, big) in enumerate(bigs):
    x = 20 + k * 190
    dd.text((x + 4, 8), f"{k + 1}. {name}", fill=(255, 220, 120), font=font)
    sheet.alpha_composite(big.resize((140, 140), Image.LANCZOS), (x + 15, 40))
    dd.rectangle((x, 190, x + 170, 260), fill=(70, 85, 50))
    sheet.alpha_composite(big.resize((28, 28), Image.LANCZOS), (x + 30, 211))
    sheet.alpha_composite(big.resize((20, 20), Image.LANCZOS), (x + 100, 215))
    dd.rectangle((x, 270, x + 170, 340), fill=(10, 10, 12))
    sheet.alpha_composite(big.resize((28, 28), Image.LANCZOS), (x + 30, 291))
    sheet.alpha_composite(big.resize((20, 20), Image.LANCZOS), (x + 100, 295))
sheet.save(PREVIEW)
print("ok")
