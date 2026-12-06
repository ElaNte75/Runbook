"""Draws Media/DungeonArt/PlayerDot.tga: the "you are here" dot of the dungeon map. Grey-white fill with a soft
highlight + black outline; the game tints it with the class colour."""
import sys, os
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "Media", "DungeonArt", "PlayerDot.tga")
S = 4
N = 64 * S
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
c = N / 2
d = np.hypot(xx - c, yy - c)
R_OUT, R_IN = N * 0.46, N * 0.40
alpha = np.clip(R_OUT - d, 0, 1) * 1.0
inside = np.clip(R_IN - d, 0, 1)
# fill: sphere-like shading, light from the top left
hl = np.exp(-(((xx - c * 0.80) ** 2 + (yy - c * 0.78) ** 2) / (2 * (N * 0.16) ** 2)))
shade = 0.78 + 0.16 * (1 - d / R_IN).clip(0, 1) + 0.22 * hl
shade = np.clip(shade, 0, 1)
rgb = (shade * inside)[..., None].repeat(3, axis=2)
rgba = np.dstack([rgb, alpha[..., None]])
im = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").resize((64, 64), Image.LANCZOS)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
im.save(OUT)
prev = Image.new("RGBA", (64 * 3 + 40, 84), (50, 60, 40, 255))
for i, col in enumerate([(1.0, 0.49, 0.04), (0.78, 0.61, 0.43), (0.25, 0.78, 0.92)]):
    a = np.asarray(im, dtype=np.float32) / 255
    t = a.copy(); t[..., 0] *= col[0]; t[..., 1] *= col[1]; t[..., 2] *= col[2]
    prev.alpha_composite(Image.fromarray((t * 255).astype(np.uint8), "RGBA"), (10 + i * 74, 10))
prev.save(os.path.join(os.environ.get("TEMP", "."), "dot_preview.png"))
print("ok", OUT)
