import sys
import numpy as np
from PIL import Image, ImageFilter
src = Image.open(sys.argv[1]).convert("RGB")
bl = np.array(src.filter(ImageFilter.GaussianBlur(3))).astype(float)
R, G, B = bl[..., 0], bl[..., 1], bl[..., 2]
cand = ((R + G + B) < 255) | (G / np.maximum(R, 1) < 0.66)
o = np.array(src).astype(float) * 0.5
o[cand] = [255, 0, 0]
im = Image.fromarray(o.astype(np.uint8))
from PIL import ImageDraw
d = ImageDraw.Draw(im)
for x in range(0, 1002, 50): d.line([(x, 0), (x, 6)], fill=(255,255,255)); d.text((x+1, 8), str(x), fill=(255,255,255))
for y in range(0, 668, 50): d.line([(0, y), (6, y)], fill=(255,255,255)); d.text((8, y+1), str(y), fill=(255,255,255))
im.save(sys.argv[2])
