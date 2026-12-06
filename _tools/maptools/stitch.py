import sys
from PIL import Image
d, out = sys.argv[1], sys.argv[2]
ids = [int(x) for x in sys.argv[3].split(",")]
img = Image.new("RGB", (1024, 768))
for i, fid in enumerate(ids):
    t = Image.open(f"{d}/{fid}.blp").convert("RGB")
    img.paste(t, ((i % 4) * 256, (i // 4) * 256))
img.crop((0, 0, 1002, 668)).save(out)
print("ok")
