"""Draws Media/DungeonArt/LevelUp.tga and LevelDown.tga: the marks on the dungeon map where you go up / down to
another level (round badge, gold ring, big arrow). Not tinted by the game."""
import sys, os
import numpy as np
from PIL import Image, ImageDraw

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "Media", "DungeonArt")
S = 4
N = 64 * S

def badge(up):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = N / 2
    d.ellipse([c - N * 0.48, c - N * 0.48, c + N * 0.48, c + N * 0.48], fill=(0, 0, 0, 255))          # black edge
    d.ellipse([c - N * 0.44, c - N * 0.44, c + N * 0.44, c + N * 0.44], fill=(242, 190, 64, 255))      # gold ring
    d.ellipse([c - N * 0.36, c - N * 0.36, c + N * 0.36, c + N * 0.36], fill=(22, 22, 30, 255))        # dark inside
    # arrow: head + stem
    w = N * 0.26
    top, mid, bot = N * 0.20, N * 0.50, N * 0.80
    if up:
        head = [(c, top), (c - w, mid), (c + w, mid)]
        stem = [c - N * 0.09, mid - 2, c + N * 0.09, bot]
    else:
        head = [(c, bot), (c - w, mid), (c + w, mid)]
        stem = [c - N * 0.09, top, c + N * 0.09, mid + 2]
    d.polygon(head, fill=(255, 255, 255, 255))
    d.rectangle(stem, fill=(255, 255, 255, 255))
    return img.resize((64, 64), Image.LANCZOS)

os.makedirs(OUT, exist_ok=True)
a, b = badge(True), badge(False)
a.save(os.path.join(OUT, "LevelUp.tga"))
b.save(os.path.join(OUT, "LevelDown.tga"))
prev = Image.new("RGBA", (180, 84), (110, 90, 60, 255))
prev.alpha_composite(a, (10, 10)); prev.alpha_composite(b, (100, 10))
prev.save(os.path.join(os.environ.get("TEMP", "."), "level_preview.png"))
print("ok")
