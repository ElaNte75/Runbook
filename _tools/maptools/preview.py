import sys
import numpy as np
from PIL import Image
pic, mask, out = sys.argv[1], sys.argv[2], sys.argv[3]
p = Image.open(pic).convert("RGB")
w, h = p.size
side = max(w, h)
m = Image.open(mask).getchannel("A").resize((side, side), Image.BILINEAR)
m = m.crop(((side - w) // 2, (side - h) // 2, (side - w) // 2 + w, (side - h) // 2 + h))
a = np.array(m).astype(float)[..., None] / 255
bg = np.zeros((h, w, 3)); bg[..., 2] = 120; bg[..., 0] = 40
o = np.array(p) * a + bg * (1 - a)
Image.fromarray(o.astype(np.uint8)).save(out)
