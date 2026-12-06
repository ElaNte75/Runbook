# Ring around the round boss portrait: Media/DungeonArt/BossRing.tga (64x64, white-ish gold ring, tintable)
import numpy as np
from PIL import Image
N = 64; c = (N - 1) / 2
y, x = np.mgrid[0:N, 0:N]; r = np.hypot(x - c, y - c) / N
img = np.zeros((N, N, 4), np.float32)
def put(mask, rgb):
    for i in range(3): img[..., i] = np.where(mask, rgb[i], img[..., i])
    img[..., 3] = np.where(mask, 1, img[..., 3])
put(r < 0.50, (0, 0, 0))            # black outer edge
put(r < 0.485, (0.85, 0.7, 0.3))    # gold ring
put(r < 0.44, (0.5, 0.38, 0.12))    # darker inner edge
img[r < 0.415] = 0                  # transparent inside (portrait shows through)
img = np.clip(img * 255, 0, 255).astype(np.uint8)
Image.fromarray(img, "RGBA").save("Media/DungeonArt/BossRing.tga")
